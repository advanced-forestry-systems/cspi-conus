# =============================================================================
# refit_stage10_NEfix.r  (Option A, step A3)
#
# Re-extract the CORRECTED water/NDEP rasters at FIA plots, recompute the
# NPP/water-derived variables with the exact stage10_rs_refit.r formulas, merge
# the RS predictors, and refit the stage10 BGI + Asym random forests so the
# Northeast is trained on REAL water data (previously median-imputed because
# AET/PET were NA there). Saves results/stage10_NEfix_models.rds.
# =============================================================================
suppressPackageStartupMessages({ library(data.table); library(terra); library(ranger) })
setwd("/users/PUOM0008/crsfaaron/FIA/asym_agb_analysis")
RES <- "results"; BGI <- "rasters_bgi"
n_cores <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", "8"))
cat("=== refit stage10 (NE fix) ===\n"); cat("time:", format(Sys.time()), "\n")

s6  <- readRDS(file.path(RES, "stage6_bgi_results.rds"))
dat <- as.data.table(s6$bgi_env)
dat[, PLOT_ID := .I]
cat("stage6:", nrow(dat), "rows\n")

# --- re-extract corrected base rasters at plot coords ---
xy <- as.matrix(dat[, .(LON, LAT)])
get_at <- function(path) terra::extract(rast(path), xy)[, 1]
for (nm in c("WATER_AET","WATER_PET","WATER_WD","WATER_EW","WATER_AW")) {
  dat[[nm]] <- get_at(file.path(BGI, paste0(nm, "_conus.tif")))
}
dat[["NDEP"]] <- get_at(file.path(BGI, "NDEP_conus.tif"))
ne <- c(9,23,25,33,44,50,34,36,42)
cat("NE plots with real WATER_AET now:",
    dat[STATECD %in% ne, sum(is.finite(WATER_AET))], "/", dat[STATECD %in% ne, .N], "\n")

# --- recompute NPP/water-derived (exact stage10_rs_refit.r formulas) ---
dat[, NPP_MIAMI_T := 3000 / (1 + exp(1.315 - 0.119 * CNA_MAT))]
dat[, NPP_MIAMI_P := 3000 * (1 - exp(-0.000664 * CNA_MAP))]
dat[, NPP_MIAMI := pmin(NPP_MIAMI_T, NPP_MIAMI_P)]
dat[, c("NPP_MIAMI_T","NPP_MIAMI_P") := NULL]
dat[, NPP_AET := fifelse(WATER_AET > 0, exp(1.66 * log(WATER_AET) - 1.66), 0)]
dat[, WATER_DEF := WATER_PET - WATER_AET]
dat[, WATER_RATIO := pmin(fifelse(WATER_PET > 0, WATER_AET / WATER_PET, NA_real_), 1)]
dat[, WATER_AI := fifelse(WATER_PET > 0, CNA_MAP / WATER_PET, NA_real_)]
opt_temp <- 18; temp_sd <- 12; epsilon <- 0.6
dat[, f_temp := exp(-((CNA_MAT - opt_temp)^2) / (2 * temp_sd^2))]
dat[, wr := fifelse(WATER_PET > 0, WATER_AET / WATER_PET, 0.5)]
dat[, f_water := pmin(wr, 1)]
dat[, PAR_MJ := fifelse(!is.na(SRAD), SRAD * 0.45, 4.5)]
dat[, fAPAR := 0.5 + 0.4 * f_water]
dat[, NPP_RAD := pmin(pmax(epsilon * fAPAR * PAR_MJ * f_temp * f_water * 0.45, 0), 4000)]
dat[, GDD_norm := pmin(CNA_DD5 / 1500, 2)]
dat[, mi := fifelse(WATER_PET > 0, CNA_MAP / WATER_PET, 1)]
dat[, f_moist := pmin(mi / 1.2, 1)]
dat[, NPP_THORNTHWAITE := pmin(pmax(800 * GDD_norm * f_moist, 0), 4000)]
dat[, f_VPD := 1 / (1 + exp((VPD_TC - 1.5) / (2.5 - 1.5)))]
dat[, NPP_RAD_VPD := NPP_RAD * f_VPD]
dat[, f_SRAD := 1 - exp(-fifelse(!is.na(SRAD), SRAD, PAR_MJ/0.45) / 250)]
dat[, ppr := fifelse(WATER_PET > 0, CNA_MAP / WATER_PET, 1)]
dat[, f_pp := exp(-((log(pmax(ppr, 0.01)))^2) / (2 * 0.4^2))]
dat[, f_MAT_combo := pmax(1 - (abs(CNA_MAT - 11) / (8 + abs(CNA_MAT - 11))), 0.1)]
dat[, NPP_COMBO := pmin(pmax(1200 * f_SRAD * f_pp * f_MAT_combo, 0), 4000)]
for (tc in c("f_temp","wr","f_water","PAR_MJ","fAPAR","GDD_norm","mi","f_moist",
             "f_VPD","f_SRAD","ppr","f_pp","f_MAT_combo")) if (tc %in% names(dat)) dat[, (tc) := NULL]

# --- merge RS predictors ---
gee <- fread(file.path(RES, "gee_s2_modis_combined.csv"))
gee[, GPP_MgC_ha := GPP_kgC_m2 * 10]; gee[, NPP_MODIS_MgC_ha := NPP_kgC_m2 * 10]
rs_vars <- c("S2REP","NDVI","EVI","NDRE","CIre","GPP_MgC_ha","NPP_MODIS_MgC_ha","GPP_CV")
dat <- merge(dat, gee[, c("PLOT_ID", rs_vars), with = FALSE], by = "PLOT_ID", all.x = TRUE)

# --- predictor set = stage10 model's 64; median-fill; fit ---
preds <- readRDS(file.path(RES, "stage10_rs_models.rds"))$rf_bgi_full$forest$independent.variable.names
cat("predictors:", length(preds), "  missing from dat:",
    paste(setdiff(preds, names(dat)), collapse=","), "\n")
for (v in preds) if (v %in% names(dat) && any(is.na(dat[[v]])))
  dat[is.na(get(v)), (v) := median(dat[[v]], na.rm = TRUE)]

fit <- function(tgt, filt) {
  d <- dat[filt, c(tgt, preds), with = FALSE]; d <- d[is.finite(get(tgt))]
  m <- ranger(as.formula(paste(tgt, "~", paste(preds, collapse="+"))),
              data = d, num.trees = 500, importance = "none", num.threads = n_cores)
  cat(sprintf("  %s: n=%d  OOB R2=%.4f\n", tgt, nrow(d), m$r.squared)); m
}
cat("--- fitting ---\n")
rf_bgi  <- fit("BGI_B_mean", dat[, rep(TRUE, .N)])
rf_asym <- fit("Asym_mean",  dat[Asym_mean > 0 & Asym_mean < 2000])

saveRDS(list(rf_bgi_full = rf_bgi, rf_asym_full = rf_asym, full_preds = preds,
             note = "NE-fix refit: corrected AET/PET/water + NDEP, real NE water data"),
        file.path(RES, "stage10_NEfix_models.rds"))
cat("wrote results/stage10_NEfix_models.rds\n"); cat("time:", format(Sys.time()), "\n")
