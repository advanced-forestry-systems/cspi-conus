#!/usr/bin/env Rscript
# =============================================================================
# Stage 7a v2: Refine BGI_B Model with NPP Improvements (No Soils)
# Author: A. Weiskittel
# Date: 2026-03-29
# Description:
#   1. Load Stage 6 results (bgi_env with BGI_B_mean as response)
#   2. Exclude soil/geology predictors (per fuzzing analysis: soil signal
#      is unreliable from fuzzed FIA coordinates)
#   3. Add improved NPP proxies: radiation-adjusted, Thornthwaite-style,
#      combined multi-driver, and VPD-adjusted variants
#   4. Refit RF with comprehensive climate + water + topo + NPP suite
#   5. Generate CONUS prediction rasters for all predictors
#   6. Save final RF model for Stage 7b CONUS mapping
# =============================================================================

library(data.table)
library(ranger)
library(terra)
library(sf)

# --- Paths ------------------------------------------------------------------
base_dir <- "/users/PUOM0008/crsfaaron/FIA/asym_agb_analysis"
env_dir  <- file.path(base_dir, "environmental_data")
res_dir  <- file.path(base_dir, "results")
ras_dir  <- file.path(base_dir, "rasters_bgi")
dir.create(ras_dir, showWarnings = FALSE, recursive = TRUE)

n_cores <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", "8"))
set.seed(42)

cat("=== Stage 7a v2: Refine BGI_B Model (No Soils + NPP Improvements) ===\n")
cat("Start time:", format(Sys.time()), "\n")
cat("Cores:", n_cores, "\n\n")

# =============================================================================
# SECTION 1: Load Stage 6 results
# =============================================================================
cat("--- 1. Loading Stage 6 results ---\n")

s6 <- readRDS(file.path(res_dir, "stage6_bgi_results.rds"))
bgi_env <- s6$bgi_env
plot_bgi <- s6$plot_bgi

cat("  bgi_env:", nrow(bgi_env), "plots x", ncol(bgi_env), "columns\n")
cat("  BGI_B_mean range:", round(range(bgi_env$BGI_B_mean, na.rm = TRUE), 2), "\n")

# =============================================================================
# SECTION 2: Assemble predictor set WITHOUT soil/geology
# =============================================================================
cat("\n--- 2. Building predictor suite (excluding soil/geology) ---\n")

# Identify all available predictor groups
clim   <- grep("^CNA_", names(bgi_env), value = TRUE)
topo   <- c("ELEV_m","TPI","DEM_ELEV","TERRAIN_RUGGED","TOPO_TWI","HLI","SLOPE_pct")
water  <- grep("^WATER_", names(bgi_env), value = TRUE)
energy <- c("VPD_TC","SRAD","WIND","DIST_COAST_KM")
embed  <- grep("^EMBED_", names(bgi_env), value = TRUE)
si     <- "SI_PRED"
ndep   <- "NDEP"

# EXCLUDE soil/geology: FIA coordinate fuzzing makes soil assignments unreliable
# Stage 8 showed: median 9 unique MUKEYs per fuzz zone, only 34% dominant MUKEY fraction
soil <- grep("^SOIL_", names(bgi_env), value = TRUE)
cat("  EXCLUDED soil/geology predictors:", length(soil), "\n")
cat("    (Reason: FIA fuzzing assigns wrong soil type ~66% of time)\n")

# Build predictor set without soils
all_preds <- unique(c(clim, topo, water, energy, embed, si, ndep))
all_preds <- all_preds[all_preds %in% names(bgi_env)]

cat("  Total candidate predictors (no soils):", length(all_preds), "\n")

# Report NA rates before imputation
na_rates <- sapply(all_preds, function(p) mean(is.na(bgi_env[[p]])))
cat("  NA rate summary:\n")
for (grp in list(c("CNA_","Climate"), c("WATER_","Water"),
                  c("VPD_TC|SRAD|WIND|DIST","Energy"),
                  c("EMBED_","Embedding"))) {
  cols <- all_preds[grepl(grp[1], all_preds)]
  if (length(cols) > 0) {
    cat(sprintf("    %-12s: %d cols, mean NA = %.1f%%, max NA = %.1f%%\n",
                grp[2], length(cols),
                100*mean(na_rates[cols]), 100*max(na_rates[cols])))
  }
}

# Drop predictors with >60% NA
na_threshold <- 0.60
usable_preds <- all_preds[na_rates < na_threshold]
dropped_preds <- all_preds[na_rates >= na_threshold]

if (length(dropped_preds) > 0) {
  cat("  Dropped (>60% NA):", paste(dropped_preds, collapse = ", "), "\n")
}
cat("  Usable predictors:", length(usable_preds), "\n")

# Median imputation
cat("  Imputing NAs with column medians...\n")
impute_medians <- list()
n_imputed <- 0
for (p in usable_preds) {
  col_vals <- bgi_env[[p]]
  na_idx <- which(is.na(col_vals))
  if (length(na_idx) > 0) {
    med_val <- median(col_vals, na.rm = TRUE)
    impute_medians[[p]] <- med_val
    set(bgi_env, i = na_idx, j = p, value = med_val)
    n_imputed <- n_imputed + length(na_idx)
  }
}
cat("  Imputed", n_imputed, "values across", length(impute_medians), "predictors\n")
saveRDS(impute_medians, file.path(res_dir, "stage7_impute_medians.rds"))

# Verify no NAs
na_check <- sapply(usable_preds, function(p) sum(is.na(bgi_env[[p]])))
stopifnot(all(na_check == 0))
cat("  Verified: zero NAs in all usable predictors\n")

# =============================================================================
# SECTION 2b: Compute NPP proxies (original + improved)
# =============================================================================
cat("\n--- 2b. Computing NPP proxies ---\n")

# --- (a) Miami model (Lieth 1975) ---
if ("CNA_MAT" %in% names(bgi_env) && "CNA_MAP" %in% names(bgi_env)) {
  bgi_env[, NPP_MIAMI_T := 3000 / (1 + exp(1.315 - 0.119 * CNA_MAT))]
  bgi_env[, NPP_MIAMI_P := 3000 * (1 - exp(-0.000664 * CNA_MAP))]
  bgi_env[, NPP_MIAMI := pmin(NPP_MIAMI_T, NPP_MIAMI_P)]
  bgi_env[, c("NPP_MIAMI_T","NPP_MIAMI_P") := NULL]

  cat("  Miami NPP computed. Range:",
      round(range(bgi_env$NPP_MIAMI, na.rm = TRUE)), "g C/m2/yr\n")
  cat("  Correlation with BGI_B_mean:",
      round(cor(bgi_env$NPP_MIAMI, bgi_env$BGI_B_mean, use = "complete.obs"), 3), "\n")
  usable_preds <- c(usable_preds, "NPP_MIAMI")
}

# --- (b) AET-based productivity proxy (Rosenzweig 1968) ---
if ("WATER_AET" %in% names(bgi_env)) {
  bgi_env[, NPP_AET := fifelse(WATER_AET > 0,
                                 exp(1.66 * log(WATER_AET) - 1.66), 0)]
  cat("  AET-based NPP computed. Range:",
      round(range(bgi_env$NPP_AET, na.rm = TRUE)), "g C/m2/yr\n")
  cat("  Correlation with BGI_B_mean:",
      round(cor(bgi_env$NPP_AET, bgi_env$BGI_B_mean, use = "complete.obs"), 3), "\n")
  usable_preds <- c(usable_preds, "NPP_AET")
} else if ("CNA_MAP" %in% names(bgi_env)) {
  bgi_env[, NPP_AET := fifelse(CNA_MAP > 0,
                                 exp(1.66 * log(CNA_MAP) - 1.66), 0)]
  cat("  AET proxy (from MAP) computed\n")
  usable_preds <- c(usable_preds, "NPP_AET")
}

# --- (c) Radiation-adjusted NPP (Monteith 1977; Zhang et al. 2017) ---
cat("\n  Computing improved NPP proxies...\n")

# Temperature modifier: Gaussian with peak at 18C, sd=12
opt_temp <- 18
temp_sd <- 12
bgi_env[, f_temp := exp(-((CNA_MAT - opt_temp)^2) / (2 * temp_sd^2))]

# Water availability modifier
if ("WATER_AET" %in% names(bgi_env) && "WATER_PET" %in% names(bgi_env)) {
  bgi_env[, water_ratio_npp := fifelse(WATER_PET > 0, WATER_AET / WATER_PET, 0.5)]
} else {
  # Fallback: use MAP and estimated PET from MAT
  bgi_env[, est_PET := 58.93 * CNA_MAT]  # Hamon approximation
  bgi_env[, water_ratio_npp := fifelse(est_PET > 0, pmin(CNA_MAP / est_PET, 1.5), 0.5)]
  bgi_env[, est_PET := NULL]
}
bgi_env[, f_water := pmin(water_ratio_npp, 1)]

# PAR as 45% of SRAD
if ("SRAD" %in% names(bgi_env)) {
  bgi_env[, PAR_MJ := SRAD * 0.45]
} else {
  # Estimate SRAD from latitude and temperature range (Hargreaves)
  bgi_env[, PAR_MJ := fifelse(
    "CNA_MWMT" %in% names(bgi_env),
    0.45 * 0.16 * sqrt(pmax(CNA_MWMT - CNA_MCMT, 0)) * 25,  # rough estimate
    4.5  # default ~4.5 MJ/m2/d PAR for temperate
  )]
}

# Light-use efficiency approach
epsilon <- 0.6
bgi_env[, fAPAR := 0.5 + 0.4 * f_water]
bgi_env[, NPP_RAD := (epsilon * fAPAR * PAR_MJ * f_temp * f_water) * 0.45]
bgi_env[, NPP_RAD := pmin(pmax(NPP_RAD, 0), 4000)]

cat("  NPP_RAD (radiation-adjusted): mean =",
    round(mean(bgi_env$NPP_RAD, na.rm = TRUE), 1), "\n")
cat("    Correlation with BGI_B_mean:",
    round(cor(bgi_env$NPP_RAD, bgi_env$BGI_B_mean, use = "complete.obs"), 3), "\n")
usable_preds <- c(usable_preds, "NPP_RAD")

# --- (d) Thornthwaite-style heat-adjusted NPP ---
if ("CNA_DD5" %in% names(bgi_env)) {
  bgi_env[, GDD_norm := pmin(CNA_DD5 / 1500, 2)]

  if ("WATER_PET" %in% names(bgi_env)) {
    bgi_env[, moisture_index := fifelse(WATER_PET > 0, CNA_MAP / WATER_PET, 1)]
  } else {
    bgi_env[, moisture_index := CNA_MAP / 800]  # assume typical PET
  }
  bgi_env[, f_moisture := 2 * atan(moisture_index) / pi]

  bgi_env[, NPP_THORNTHWAITE := 800 * GDD_norm * f_moisture]
  bgi_env[, NPP_THORNTHWAITE := pmin(pmax(NPP_THORNTHWAITE, 0), 4000)]

  cat("  NPP_THORNTHWAITE (heat-adjusted): mean =",
      round(mean(bgi_env$NPP_THORNTHWAITE, na.rm = TRUE), 1), "\n")
  cat("    Correlation with BGI_B_mean:",
      round(cor(bgi_env$NPP_THORNTHWAITE, bgi_env$BGI_B_mean, use = "complete.obs"), 3), "\n")
  usable_preds <- c(usable_preds, "NPP_THORNTHWAITE")

  # Cleanup temp columns
  bgi_env[, c("GDD_norm", "moisture_index", "f_moisture") := NULL]
}

# --- (e) Combined radiation-water-temperature NPP ---
if ("SRAD" %in% names(bgi_env) || "PAR_MJ" %in% names(bgi_env)) {
  srad_opt <- 250
  srad_vals <- if ("SRAD" %in% names(bgi_env)) bgi_env$SRAD else bgi_env$PAR_MJ / 0.45
  bgi_env[, f_SRAD := 1 - exp(-srad_vals / srad_opt)]

  if ("WATER_PET" %in% names(bgi_env)) {
    bgi_env[, precip_pet_ratio := fifelse(WATER_PET > 0, CNA_MAP / WATER_PET, 1)]
  } else {
    bgi_env[, precip_pet_ratio := CNA_MAP / 800]
  }
  bgi_env[, f_precip_pet := exp(-((log(pmax(precip_pet_ratio, 0.01)))^2) / (2 * 0.4^2))]

  temp_opt_combo <- 11
  temp_range <- 8
  bgi_env[, f_MAT_combo := 1 - (abs(CNA_MAT - temp_opt_combo) /
            (temp_range + abs(CNA_MAT - temp_opt_combo)))]
  bgi_env[, f_MAT_combo := pmax(f_MAT_combo, 0.1)]

  bgi_env[, NPP_COMBO := 1200 * f_SRAD * f_precip_pet * f_MAT_combo]
  bgi_env[, NPP_COMBO := pmin(pmax(NPP_COMBO, 0), 4000)]

  cat("  NPP_COMBO (multi-driver): mean =",
      round(mean(bgi_env$NPP_COMBO, na.rm = TRUE), 1), "\n")
  cat("    Correlation with BGI_B_mean:",
      round(cor(bgi_env$NPP_COMBO, bgi_env$BGI_B_mean, use = "complete.obs"), 3), "\n")
  usable_preds <- c(usable_preds, "NPP_COMBO")

  # Cleanup temp columns
  bgi_env[, c("f_SRAD", "precip_pet_ratio", "f_precip_pet", "f_MAT_combo") := NULL]
}

# --- (f) VPD-adjusted NPP ---
if ("VPD_TC" %in% names(bgi_env) && "NPP_RAD" %in% names(bgi_env)) {
  vpd_threshold <- 1.5
  vpd_inflection <- 2.5
  bgi_env[, f_VPD := 1 / (1 + exp((VPD_TC - vpd_threshold) /
            (vpd_inflection - vpd_threshold)))]
  bgi_env[, NPP_RAD_VPD := NPP_RAD * f_VPD]

  cat("  NPP_RAD_VPD (VPD-adjusted): mean =",
      round(mean(bgi_env$NPP_RAD_VPD, na.rm = TRUE), 1), "\n")
  cat("    Correlation with BGI_B_mean:",
      round(cor(bgi_env$NPP_RAD_VPD, bgi_env$BGI_B_mean, use = "complete.obs"), 3), "\n")
  usable_preds <- c(usable_preds, "NPP_RAD_VPD")

  bgi_env[, f_VPD := NULL]
}

# Cleanup remaining temp columns
for (tc in c("f_temp", "water_ratio_npp", "f_water", "PAR_MJ", "fAPAR")) {
  if (tc %in% names(bgi_env)) bgi_env[, (tc) := NULL]
}

# Handle any NAs in new NPP columns
for (np in intersect(c("NPP_RAD","NPP_RAD_VPD","NPP_THORNTHWAITE","NPP_COMBO"), usable_preds)) {
  na_idx <- which(is.na(bgi_env[[np]]))
  if (length(na_idx) > 0) {
    med_val <- median(bgi_env[[np]], na.rm = TRUE)
    set(bgi_env, i = na_idx, j = np, value = med_val)
    impute_medians[[np]] <- med_val
    cat("  Imputed", length(na_idx), "NAs in", np, "\n")
  }
}

# --- (g) Attempt MODIS NPP ---
modis_npp_file <- file.path(env_dir, "modis_npp_conus.tif")
if (file.exists(modis_npp_file)) {
  cat("  Found existing MODIS NPP raster\n")
  npp_r <- rast(modis_npp_file)
  pts <- vect(bgi_env[, .(LON, LAT)], geom = c("LON","LAT"), crs = "EPSG:4326")
  npp_vals <- extract(npp_r, pts)[, 2]
  if (max(npp_vals, na.rm = TRUE) > 100) npp_vals <- npp_vals * 0.1
  bgi_env[, NPP_MODIS := npp_vals]
  na_rate_npp <- mean(is.na(bgi_env$NPP_MODIS))
  if (na_rate_npp < 0.60) {
    med_npp <- median(bgi_env$NPP_MODIS, na.rm = TRUE)
    bgi_env[is.na(NPP_MODIS), NPP_MODIS := med_npp]
    impute_medians[["NPP_MODIS"]] <- med_npp
    usable_preds <- c(usable_preds, "NPP_MODIS")
    cat("  MODIS NPP added to predictors\n")
  }
  rm(npp_r, pts); gc()
} else {
  ntsg_url <- "http://files.ntsg.umt.edu/data/NTSG_Products/MOD17/MOD17A3HGF.061/MOD17A3HGF_Npp_2020.tif"
  tryCatch({
    cat("  Trying NTSG MODIS NPP download...\n")
    npp_r <- rast(paste0("/vsicurl/", ntsg_url))
    conus_ext <- ext(-130, -64, 22, 52)
    npp_crop <- crop(npp_r, conus_ext)
    writeRaster(npp_crop, modis_npp_file, overwrite = TRUE, gdal = "COMPRESS=LZW")
    pts <- vect(bgi_env[, .(LON, LAT)], geom = c("LON","LAT"), crs = "EPSG:4326")
    npp_vals <- extract(npp_crop, pts)[, 2]
    if (max(npp_vals, na.rm = TRUE) > 100) npp_vals <- npp_vals * 0.1
    bgi_env[, NPP_MODIS := npp_vals]
    na_rate_npp <- mean(is.na(bgi_env$NPP_MODIS))
    if (na_rate_npp < 0.60) {
      med_npp <- median(bgi_env$NPP_MODIS, na.rm = TRUE)
      bgi_env[is.na(NPP_MODIS), NPP_MODIS := med_npp]
      impute_medians[["NPP_MODIS"]] <- med_npp
      usable_preds <- c(usable_preds, "NPP_MODIS")
    }
    rm(npp_r, npp_crop, pts); gc()
  }, error = function(e) {
    cat("  MODIS NPP download failed:", conditionMessage(e), "\n")
  })
}

cat("  Final predictor count after NPP additions:", length(usable_preds), "\n")

# Print all NPP correlations
cat("\n  NPP proxy correlation summary:\n")
npp_cols <- intersect(c("NPP_MIAMI","NPP_AET","NPP_RAD","NPP_RAD_VPD",
                         "NPP_THORNTHWAITE","NPP_COMBO","NPP_MODIS"), usable_preds)
for (nc in npp_cols) {
  r_val <- cor(bgi_env[[nc]], bgi_env$BGI_B_mean, use = "complete.obs")
  cat(sprintf("    %-25s r = %.4f\n", nc, r_val))
}

# =============================================================================
# SECTION 3: Refit RF with full predictor suite
# =============================================================================
cat("\n--- 3. Refitting RF with full predictor suite ---\n")

resp <- "BGI_B_mean"

# Remove rows where response is NA or extreme
valid_rows <- !is.na(bgi_env[[resp]]) & is.finite(bgi_env[[resp]]) &
              bgi_env[[resp]] > 0 & bgi_env[[resp]] < quantile(bgi_env[[resp]], 0.999, na.rm = TRUE)
train_dt <- bgi_env[valid_rows, c(resp, usable_preds), with = FALSE]
cat("  Training data:", nrow(train_dt), "rows x", ncol(train_dt) - 1, "predictors\n")

# Fit ranger
mt <- max(1, floor(sqrt(length(usable_preds))))
cat("  mtry:", mt, "\n")

t_rf <- Sys.time()
rf_full <- ranger(
  as.formula(paste(resp, "~", paste(usable_preds, collapse = " + "))),
  data = train_dt,
  num.trees = 1000,
  mtry = mt,
  importance = "impurity",
  num.threads = n_cores,
  seed = 42
)
cat("  RF time:", round(difftime(Sys.time(), t_rf, units = "mins"), 1), "min\n")
cat("  OOB R2:", round(rf_full$r.squared, 4), "\n")
cat("  OOB RMSE:", round(sqrt(rf_full$prediction.error), 4), "\n")

# Variable importance
imp <- sort(rf_full$variable.importance, decreasing = TRUE)
cat("\n  Top 25 variable importance:\n")
for (i in 1:min(25, length(imp))) {
  cat(sprintf("    %2d. %-25s %12.0f\n", i, names(imp)[i], imp[i]))
}

cat("\n  Previous Stage 7a: R2 = 0.3292 with 67 predictors (including soils)\n")
cat("  Stage 7a v2:      R2 =", round(rf_full$r.squared, 4),
    "with", length(usable_preds), "predictors (no soils, + NPP improvements)\n")

# =============================================================================
# SECTION 4: Fit mappable model (CONUS raster-available predictors only)
# =============================================================================
cat("\n--- 4. Fitting mappable model (no soils, no embeddings) ---\n")

npp_preds <- intersect(c("NPP_MIAMI","NPP_AET","NPP_RAD","NPP_RAD_VPD",
                           "NPP_THORNTHWAITE","NPP_COMBO","NPP_MODIS"), usable_preds)

mappable_groups <- list(
  clim = clim[clim %in% usable_preds],
  topo_basic = intersect(c("DEM_ELEV","ELEV_m","TPI","TERRAIN_RUGGED"), usable_preds),
  ndep = intersect("NDEP", usable_preds),
  water = water[water %in% usable_preds],
  energy = intersect(c("VPD_TC","SRAD","WIND","DIST_COAST_KM"), usable_preds),
  npp = npp_preds
)

mappable_preds <- unique(unlist(mappable_groups))
mappable_preds <- mappable_preds[mappable_preds %in% usable_preds]

cat("  Mappable predictors:", length(mappable_preds), "\n")
cat("  Non-mappable excluded:",
    paste(setdiff(usable_preds, mappable_preds), collapse = ", "), "\n")

# Fit mappable RF
mt_map <- max(1, floor(sqrt(length(mappable_preds))))
train_map <- bgi_env[valid_rows, c(resp, mappable_preds), with = FALSE]

t_rf2 <- Sys.time()
rf_mappable <- ranger(
  as.formula(paste(resp, "~", paste(mappable_preds, collapse = " + "))),
  data = train_map,
  num.trees = 1000,
  mtry = mt_map,
  importance = "impurity",
  num.threads = n_cores,
  seed = 42
)
cat("  RF time:", round(difftime(Sys.time(), t_rf2, units = "mins"), 1), "min\n")
cat("  Mappable OOB R2:", round(rf_mappable$r.squared, 4), "\n")
cat("  Mappable OOB RMSE:", round(sqrt(rf_mappable$prediction.error), 4), "\n")

imp_map <- sort(rf_mappable$variable.importance, decreasing = TRUE)
cat("\n  Top 25 mappable variable importance:\n")
for (i in 1:min(25, length(imp_map))) {
  cat(sprintf("    %2d. %-25s %12.0f\n", i, names(imp_map)[i], imp_map[i]))
}

# =============================================================================
# SECTION 4b: Early save (before RFGLS)
# =============================================================================
cat("\n--- 4b. Early save of RF models ---\n")
saveRDS(list(
  rf_full = rf_full,
  rf_mappable = rf_mappable,
  bgi_env = bgi_env,
  impute_medians = impute_medians,
  mappable_preds = mappable_preds,
  full_preds = usable_preds
), file.path(res_dir, "stage7a_bgi_model.rds"))
cat("  Saved RF models to stage7a_bgi_model.rds\n")

# =============================================================================
# SECTION 5: RandomForestsGLS spatial RF (subsample)
# =============================================================================
cat("\n--- 5. RandomForestsGLS spatial RF (subsample) ---\n")

rfgls_available <- require(RandomForestsGLS, quietly = TRUE)

if (rfgls_available) {
  n_gls <- min(2000, nrow(train_map))
  set.seed(42)
  gls_idx <- sample(nrow(train_map), n_gls)
  gls_dt <- train_map[gls_idx, ]
  gls_coords <- as.matrix(bgi_env[valid_rows][gls_idx, .(LON, LAT)])

  cat("  RFGLS subsample:", n_gls, "plots\n")

  X_gls <- as.matrix(gls_dt[, ..mappable_preds])
  Y_gls <- gls_dt[[resp]]

  cat("  Fitting RFGLS...\n")
  t_gls <- Sys.time()

  rfgls_fit <- tryCatch({
    RFGLS_estimate_spatial(
      coords = gls_coords, y = Y_gls, X = X_gls,
      ntree = 100, cov.model = "exponential",
      nthsize = 20, param_estimate = TRUE
    )
  }, error = function(e) {
    cat("  RFGLS ERROR:", conditionMessage(e), "\n")
    NULL
  })

  cat("  RFGLS time:", round(difftime(Sys.time(), t_gls, units = "mins"), 1), "min\n")

  if (!is.null(rfgls_fit)) {
    rfgls_pred <- rfgls_fit$predicted %||% rfgls_fit$P_hat
    if (!is.null(rfgls_pred)) {
      ss_res <- sum((Y_gls - rfgls_pred)^2)
      ss_tot <- sum((Y_gls - mean(Y_gls))^2)
      rfgls_r2 <- 1 - ss_res / ss_tot
      cat("  RFGLS R2:", round(rfgls_r2, 4), "\n")
    }
    if ("Theta" %in% names(rfgls_fit)) {
      cat("  Spatial params: sigma2=", round(rfgls_fit$Theta[1], 4),
          " phi=", round(rfgls_fit$Theta[2], 4),
          " tau2=", round(rfgls_fit$Theta[3], 4), "\n")
    }
  }
} else {
  cat("  RandomForestsGLS not available; skipping.\n")
  rfgls_fit <- NULL
}

# =============================================================================
# SECTION 6: Generate CONUS predictor rasters
# =============================================================================
cat("\n--- 6. Generating CONUS predictor rasters ---\n")

cna_dir <- "/users/PUOM0008/crsfaaron/SiteIndex/rasters/ClimateNA/Normal_1991_2020_bioclim"
dem_file <- file.path(env_dir, "topo", "dem_conus_1km.tif")
ndep_file <- file.path(env_dir, "ndep", "NDEP_TOTALN.tif")
tc_dir <- file.path(env_dir, "terraclimate")

cat("  ClimateNA dir:", dir.exists(cna_dir), "\n")
cat("  DEM file:", file.exists(dem_file), "\n")
cat("  NDEP file:", file.exists(ndep_file), "\n")
cat("  TerraClimate dir:", dir.exists(tc_dir), "\n")

tc_files <- list.files(tc_dir, pattern = "\\.tif$|\\.nc$", full.names = TRUE)
cat("  TerraClimate files:", length(tc_files), "\n")

# --- 6a. Water balance rasters from TerraClimate ---
cat("\n  6a. Generating water balance rasters...\n")

pet_file <- tc_files[grepl("pet", basename(tc_files), ignore.case = TRUE)]
ppt_file <- tc_files[grepl("ppt|pr_", basename(tc_files), ignore.case = TRUE)]
aet_file <- tc_files[grepl("aet", basename(tc_files), ignore.case = TRUE)]

if (length(pet_file) > 0 && length(ppt_file) > 0) {
  cat("  Loading TerraClimate PET and PPT...\n")
  pet_r <- rast(pet_file[1])
  ppt_r <- rast(ppt_file[1])
  cat("  PET bands:", nlyr(pet_r), "  PPT bands:", nlyr(ppt_r), "\n")

  if (nlyr(pet_r) == 12 && nlyr(ppt_r) == 12) {
    water_pet <- sum(pet_r)
    names(water_pet) <- "WATER_PET"
    deficit_monthly <- max(pet_r - ppt_r, 0)
    water_wd <- sum(deficit_monthly)
    names(water_wd) <- "WATER_WD"
    surplus_monthly <- max(ppt_r - pet_r, 0)
    water_aw <- sum(surplus_monthly)
    names(water_aw) <- "WATER_AW"

    writeRaster(water_pet, file.path(ras_dir, "WATER_PET_conus.tif"),
                overwrite = TRUE, gdal = "COMPRESS=LZW")
    writeRaster(water_wd, file.path(ras_dir, "WATER_WD_conus.tif"),
                overwrite = TRUE, gdal = "COMPRESS=LZW")
    writeRaster(water_aw, file.path(ras_dir, "WATER_AW_conus.tif"),
                overwrite = TRUE, gdal = "COMPRESS=LZW")
    cat("  Wrote: WATER_PET, WATER_WD, WATER_AW rasters\n")

    if (length(aet_file) > 0) {
      aet_r <- rast(aet_file[1])
      if (nlyr(aet_r) == 12) {
        water_aet <- sum(aet_r)
        names(water_aet) <- "WATER_AET"
        water_def <- water_pet - water_aet
        names(water_def) <- "WATER_DEF"
        water_ratio <- water_aet / max(water_pet, 1)
        names(water_ratio) <- "WATER_RATIO"
        writeRaster(water_aet, file.path(ras_dir, "WATER_AET_conus.tif"),
                    overwrite = TRUE, gdal = "COMPRESS=LZW")
        writeRaster(water_def, file.path(ras_dir, "WATER_DEF_conus.tif"),
                    overwrite = TRUE, gdal = "COMPRESS=LZW")
        writeRaster(water_ratio, file.path(ras_dir, "WATER_RATIO_conus.tif"),
                    overwrite = TRUE, gdal = "COMPRESS=LZW")
        cat("  Wrote: WATER_AET, WATER_DEF, WATER_RATIO rasters\n")
      }
    }
  }
  rm(pet_r, ppt_r); gc()
} else {
  cat("  TerraClimate PET/PPT not found. Attempting download...\n")
  tc_base <- "http://thredds.northwestknowledge.net:8080/thredds/fileServer/TERRACLIMATE_ALL/data"
  conus_ext <- ext(-130, -64, 22, 52)
  Sys.setenv(GDAL_HTTP_MULTIRANGE="YES", GDAL_HTTP_MAX_RETRY="5",
             GDAL_HTTP_RETRY_DELAY="10", GDAL_HTTP_TIMEOUT="300",
             GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR")

  for (var_name in c("pet", "ppt", "aet")) {
    out_file <- file.path(tc_dir, paste0("tc_", var_name, "_2020.tif"))
    if (file.exists(out_file)) { cat("  Exists:", basename(out_file), "\n"); next }
    url <- paste0(tc_base, "/TerraClimate_", var_name, "_2020.nc")
    tryCatch({
      r <- rast(paste0("/vsicurl/", url))
      r_crop <- crop(r, conus_ext)
      writeRaster(r_crop, out_file, overwrite = TRUE, gdal = "COMPRESS=LZW")
      cat("  Saved:", basename(out_file), "\n")
    }, error = function(e) cat("  Download FAILED for", var_name, "\n"))
  }

  # Retry water raster generation from downloaded files
  pet_file <- file.path(tc_dir, "tc_pet_2020.tif")
  ppt_file <- file.path(tc_dir, "tc_ppt_2020.tif")
  aet_file <- file.path(tc_dir, "tc_aet_2020.tif")

  if (file.exists(pet_file) && file.exists(ppt_file)) {
    pet_r <- rast(pet_file); ppt_r <- rast(ppt_file)
    if (nlyr(pet_r) >= 12 && nlyr(ppt_r) >= 12) {
      pet_r <- pet_r[[1:12]]; ppt_r <- ppt_r[[1:12]]
      water_pet <- sum(pet_r)
      water_wd <- sum(max(pet_r - ppt_r, 0))
      water_aw <- sum(max(ppt_r - pet_r, 0))
      names(water_pet) <- "WATER_PET"; names(water_wd) <- "WATER_WD"; names(water_aw) <- "WATER_AW"
      writeRaster(water_pet, file.path(ras_dir, "WATER_PET_conus.tif"), overwrite=TRUE, gdal="COMPRESS=LZW")
      writeRaster(water_wd, file.path(ras_dir, "WATER_WD_conus.tif"), overwrite=TRUE, gdal="COMPRESS=LZW")
      writeRaster(water_aw, file.path(ras_dir, "WATER_AW_conus.tif"), overwrite=TRUE, gdal="COMPRESS=LZW")
      cat("  Wrote water balance rasters\n")
    }
    if (file.exists(aet_file)) {
      aet_r <- rast(aet_file)
      if (nlyr(aet_r) >= 12) {
        aet_r <- aet_r[[1:12]]
        water_aet <- sum(aet_r)
        water_def <- sum(pet_r) - water_aet
        water_ratio <- water_aet / max(sum(pet_r), 1)
        names(water_aet) <- "WATER_AET"; names(water_def) <- "WATER_DEF"; names(water_ratio) <- "WATER_RATIO"
        writeRaster(water_aet, file.path(ras_dir, "WATER_AET_conus.tif"), overwrite=TRUE, gdal="COMPRESS=LZW")
        writeRaster(water_def, file.path(ras_dir, "WATER_DEF_conus.tif"), overwrite=TRUE, gdal="COMPRESS=LZW")
        writeRaster(water_ratio, file.path(ras_dir, "WATER_RATIO_conus.tif"), overwrite=TRUE, gdal="COMPRESS=LZW")
        cat("  Wrote: WATER_AET, WATER_DEF, WATER_RATIO\n")
      }
    }
    rm(pet_r, ppt_r); gc()
  }
}

# --- 6b. VPD raster ---
cat("\n  6b. VPD raster...\n")
vpd_tc_file <- tc_files[grepl("vpd", basename(tc_files), ignore.case = TRUE)]
if (length(vpd_tc_file) == 0) {
  vpd_out <- file.path(tc_dir, "tc_vpd_2020.tif")
  if (!file.exists(vpd_out)) {
    tryCatch({
      r <- rast(paste0("/vsicurl/http://thredds.northwestknowledge.net:8080/thredds/fileServer/TERRACLIMATE_ALL/data/TerraClimate_vpd_2020.nc"))
      r_crop <- crop(r, ext(-130, -64, 22, 52))
      writeRaster(r_crop, vpd_out, overwrite = TRUE, gdal = "COMPRESS=LZW")
      vpd_tc_file <- vpd_out
    }, error = function(e) cat("  VPD download FAILED\n"))
  } else vpd_tc_file <- vpd_out
}
if (length(vpd_tc_file) > 0 && file.exists(vpd_tc_file[1])) {
  vpd_r <- rast(vpd_tc_file[1])
  vpd_ann <- if (nlyr(vpd_r) >= 12) mean(vpd_r[[1:12]]) else mean(vpd_r)
  names(vpd_ann) <- "VPD_TC"
  writeRaster(vpd_ann, file.path(ras_dir, "VPD_TC_conus.tif"), overwrite=TRUE, gdal="COMPRESS=LZW")
  cat("  Wrote: VPD_TC_conus.tif\n")
  rm(vpd_r, vpd_ann); gc()
}

# --- 6c. SRAD and WIND ---
cat("\n  6c. SRAD and WIND rasters...\n")
for (var_info in list(c("srad", "SRAD"), c("ws", "WIND"))) {
  var_short <- var_info[1]; var_name <- var_info[2]
  tc_f <- tc_files[grepl(var_short, basename(tc_files), ignore.case = TRUE)]
  if (length(tc_f) == 0) {
    tc_out <- file.path(tc_dir, paste0("tc_", var_short, "_2020.tif"))
    if (!file.exists(tc_out)) {
      tryCatch({
        url <- paste0("http://thredds.northwestknowledge.net:8080/thredds/fileServer/TERRACLIMATE_ALL/data/TerraClimate_", var_short, "_2020.nc")
        r <- rast(paste0("/vsicurl/", url))
        r_crop <- crop(r, ext(-130, -64, 22, 52))
        writeRaster(r_crop, tc_out, overwrite=TRUE, gdal="COMPRESS=LZW")
        tc_f <- tc_out
      }, error = function(e) cat("  Download FAILED for", var_name, "\n"))
    } else tc_f <- tc_out
  }
  if (length(tc_f) > 0 && file.exists(tc_f[1])) {
    r <- rast(tc_f[1])
    ann <- if (nlyr(r) >= 12) mean(r[[1:12]]) else mean(r)
    names(ann) <- var_name
    writeRaster(ann, file.path(ras_dir, paste0(var_name, "_conus.tif")), overwrite=TRUE, gdal="COMPRESS=LZW")
    cat("  Wrote:", paste0(var_name, "_conus.tif"), "\n")
    rm(r, ann); gc()
  }
}

# --- 6d. Distance to coast ---
cat("\n  6d. Distance-to-coast raster...\n")
coast_ras <- file.path(ras_dir, "DIST_COAST_KM_conus.tif")
if (!file.exists(coast_ras) && file.exists(dem_file)) {
  tryCatch({
    dem_r <- rast(dem_file)
    ocean_mask <- ifel(is.na(dem_r), 1, NA)
    dist_r <- distance(ocean_mask)
    dist_km <- dist_r / 1000
    names(dist_km) <- "DIST_COAST_KM"
    writeRaster(dist_km, coast_ras, overwrite=TRUE, gdal="COMPRESS=LZW")
    cat("  Wrote: DIST_COAST_KM_conus.tif\n")
    rm(dem_r, ocean_mask, dist_r, dist_km); gc()
  }, error = function(e) cat("  Distance computation failed:", conditionMessage(e), "\n"))
} else {
  cat("  Already exists or DEM not found\n")
}

# --- 6e. NPP proxy rasters ---
cat("\n  6e. Generating NPP proxy rasters...\n")

cna_mat_file <- list.files(cna_dir, pattern = "MAT\\.tif$", full.names = TRUE)
cna_map_file <- list.files(cna_dir, pattern = "MAP\\.tif$", full.names = TRUE)

# Miami NPP raster
if (length(cna_mat_file) > 0 && length(cna_map_file) > 0) {
  mat_r <- rast(cna_mat_file[1])
  map_r <- rast(cna_map_file[1])
  if (!compareGeom(mat_r, map_r, stopOnError = FALSE)) {
    map_r <- resample(map_r, mat_r, method = "bilinear")
  }
  npp_miami <- min(3000 / (1 + exp(1.315 - 0.119 * mat_r)),
                   3000 * (1 - exp(-0.000664 * map_r)))
  names(npp_miami) <- "NPP_MIAMI"
  writeRaster(npp_miami, file.path(ras_dir, "NPP_MIAMI_conus.tif"),
              overwrite=TRUE, gdal="COMPRESS=LZW")
  cat("  Wrote: NPP_MIAMI_conus.tif\n")

  # NPP_THORNTHWAITE raster: needs DD5
  cna_dd5_file <- list.files(cna_dir, pattern = "DD5\\.tif$|DD_5\\.tif$", full.names = TRUE)
  if (length(cna_dd5_file) > 0 && "NPP_THORNTHWAITE" %in% mappable_preds) {
    dd5_r <- rast(cna_dd5_file[1])
    if (!compareGeom(dd5_r, mat_r, stopOnError = FALSE)) {
      dd5_r <- resample(dd5_r, mat_r, method = "bilinear")
    }
    gdd_norm <- min(dd5_r / 1500, 2)
    # Use MAP as moisture proxy (PET not yet available as raster at this point)
    mi <- map_r / 800
    f_moist <- 2 * atan(mi) / pi
    npp_thornt <- 800 * gdd_norm * f_moist
    npp_thornt <- min(max(npp_thornt, 0), 4000)
    names(npp_thornt) <- "NPP_THORNTHWAITE"
    writeRaster(npp_thornt, file.path(ras_dir, "NPP_THORNTHWAITE_conus.tif"),
                overwrite=TRUE, gdal="COMPRESS=LZW")
    cat("  Wrote: NPP_THORNTHWAITE_conus.tif\n")
    rm(dd5_r, gdd_norm, mi, f_moist, npp_thornt); gc()
  }

  # NPP_RAD raster: needs SRAD
  srad_ras <- file.path(ras_dir, "SRAD_conus.tif")
  if (file.exists(srad_ras) && "NPP_RAD" %in% mappable_preds) {
    srad_r <- rast(srad_ras)
    srad_r <- resample(srad_r, mat_r, method = "bilinear")
    par_mj <- srad_r * 0.45
    f_temp_r <- exp(-((mat_r - 18)^2) / (2 * 12^2))
    # Approximate water ratio from MAP
    f_water_r <- min(map_r / 800, 1)
    fAPAR_r <- 0.5 + 0.4 * f_water_r
    npp_rad <- (0.6 * fAPAR_r * par_mj * f_temp_r * f_water_r) * 0.45
    npp_rad <- min(max(npp_rad, 0), 4000)
    names(npp_rad) <- "NPP_RAD"
    writeRaster(npp_rad, file.path(ras_dir, "NPP_RAD_conus.tif"),
                overwrite=TRUE, gdal="COMPRESS=LZW")
    cat("  Wrote: NPP_RAD_conus.tif\n")

    # NPP_RAD_VPD: needs VPD
    vpd_ras <- file.path(ras_dir, "VPD_TC_conus.tif")
    if (file.exists(vpd_ras) && "NPP_RAD_VPD" %in% mappable_preds) {
      vpd_r <- rast(vpd_ras)
      vpd_r <- resample(vpd_r, mat_r, method = "bilinear")
      f_vpd_r <- 1 / (1 + exp((vpd_r - 1.5) / (2.5 - 1.5)))
      npp_rad_vpd <- npp_rad * f_vpd_r
      names(npp_rad_vpd) <- "NPP_RAD_VPD"
      writeRaster(npp_rad_vpd, file.path(ras_dir, "NPP_RAD_VPD_conus.tif"),
                  overwrite=TRUE, gdal="COMPRESS=LZW")
      cat("  Wrote: NPP_RAD_VPD_conus.tif\n")
      rm(vpd_r, f_vpd_r, npp_rad_vpd); gc()
    }

    # NPP_COMBO: multi-driver
    if ("NPP_COMBO" %in% mappable_preds) {
      f_srad <- 1 - exp(-srad_r / 250)
      pp_ratio <- map_r / 800  # approximate
      f_pp <- exp(-((log(max(pp_ratio, 0.01)))^2) / (2 * 0.4^2))
      f_mat_c <- 1 - (abs(mat_r - 11) / (8 + abs(mat_r - 11)))
      f_mat_c <- max(f_mat_c, 0.1)
      npp_combo <- 1200 * f_srad * f_pp * f_mat_c
      npp_combo <- min(max(npp_combo, 0), 4000)
      names(npp_combo) <- "NPP_COMBO"
      writeRaster(npp_combo, file.path(ras_dir, "NPP_COMBO_conus.tif"),
                  overwrite=TRUE, gdal="COMPRESS=LZW")
      cat("  Wrote: NPP_COMBO_conus.tif\n")
      rm(f_srad, pp_ratio, f_pp, f_mat_c, npp_combo); gc()
    }

    rm(srad_r, par_mj, f_temp_r, f_water_r, fAPAR_r, npp_rad); gc()
  }

  rm(mat_r, map_r, npp_miami); gc()
}

# AET-based NPP raster
aet_conus <- file.path(ras_dir, "WATER_AET_conus.tif")
if (file.exists(aet_conus)) {
  aet_r <- rast(aet_conus)
  aet_safe <- max(aet_r, 1)
  npp_aet <- exp(1.66 * log(aet_safe) - 1.66)
  names(npp_aet) <- "NPP_AET"
  writeRaster(npp_aet, file.path(ras_dir, "NPP_AET_conus.tif"),
              overwrite=TRUE, gdal="COMPRESS=LZW")
  cat("  Wrote: NPP_AET_conus.tif\n")
  rm(aet_r, aet_safe, npp_aet); gc()
}

# MODIS NPP
if (file.exists(modis_npp_file)) {
  file.copy(modis_npp_file, file.path(ras_dir, "NPP_MODIS_conus.tif"), overwrite = TRUE)
  cat("  Copied MODIS NPP raster\n")
}

# =============================================================================
# SECTION 7: Raster inventory for Stage 7b
# =============================================================================
cat("\n--- 7. Raster inventory for CONUS mapping ---\n")

raster_registry <- list()

# ClimateNA
cna_tifs <- list.files(cna_dir, pattern = "\\.tif$", full.names = TRUE)
for (f in cna_tifs) {
  pname <- paste0("CNA_", gsub("Normal_1991_2020_", "", tools::file_path_sans_ext(basename(f))))
  raster_registry[[pname]] <- f
}

# Name fixes
for (fix in list(c("CNA_DD0","CNA_DD_0"), c("CNA_DD1040","CNA_DD_1040"), c("CNA_TDIFF","CNA_TD"))) {
  if (fix[2] %in% names(raster_registry) && !fix[1] %in% names(raster_registry)) {
    raster_registry[[fix[1]]] <- raster_registry[[fix[2]]]
  }
}

# DEM/topo
if (file.exists(dem_file)) {
  raster_registry[["DEM_ELEV"]] <- dem_file
  raster_registry[["ELEV_m"]]   <- dem_file
}

# NDEP
if (file.exists(ndep_file)) raster_registry[["NDEP"]] <- ndep_file

# Derived rasters from this stage
for (f in list.files(ras_dir, pattern = "\\.tif$", full.names = TRUE)) {
  pname <- gsub("_conus\\.tif$", "", basename(f))
  raster_registry[[pname]] <- f
}

# Check coverage
model_preds <- rf_mappable$forest$independent.variable.names
have_raster <- model_preds[model_preds %in% names(raster_registry)]
miss_raster <- model_preds[!model_preds %in% names(raster_registry)]

cat("  Model predictors:", length(model_preds), "\n")
cat("  With rasters:", length(have_raster), "\n")

# Derived CNA (computed on the fly in stage7b)
derived_cna <- model_preds[grepl("^CNA_", model_preds) & !model_preds %in% names(raster_registry)]
if (length(derived_cna) > 0) {
  cat("  Derived CNA (compute on fly):", paste(derived_cna, collapse = ", "), "\n")
  # Remove from miss_raster since they'll be computed
  miss_raster <- setdiff(miss_raster, derived_cna)
}
if (length(miss_raster) > 0) {
  cat("  MISSING rasters:", paste(miss_raster, collapse = ", "), "\n")
}

# Save registry
saveRDS(list(
  raster_registry = raster_registry,
  model_preds = model_preds,
  soil_preds = character(0),  # no soils in v2
  derived_cna = derived_cna,
  miss_raster = miss_raster,
  impute_medians = impute_medians
), file.path(res_dir, "stage7a_raster_registry.rds"))

# =============================================================================
# SECTION 8: Final save
# =============================================================================
cat("\n--- 8. Saving final models ---\n")

saveRDS(list(
  rf_full = rf_full,
  rf_mappable = rf_mappable,
  rfgls = if (exists("rfgls_fit")) rfgls_fit else NULL,
  full_preds = usable_preds,
  mappable_preds = mappable_preds,
  impute_medians = impute_medians,
  raster_registry = raster_registry,
  model_preds = model_preds,
  soil_preds = character(0),
  derived_cna = derived_cna,
  miss_raster = miss_raster,
  train_medians = sapply(mappable_preds, function(p) median(train_map[[p]], na.rm = TRUE)),
  no_soils = TRUE,  # flag for stage7b
  summary = data.frame(
    model = c("rf_full", "rf_mappable",
              if (!is.null(rfgls_fit) && exists("rfgls_r2")) "rfgls" else NULL),
    n_preds = c(length(usable_preds), length(mappable_preds),
                if (!is.null(rfgls_fit) && exists("rfgls_r2")) length(mappable_preds) else NULL),
    R2 = c(rf_full$r.squared, rf_mappable$r.squared,
           if (exists("rfgls_r2")) rfgls_r2 else NULL),
    stringsAsFactors = FALSE
  ),
  timestamp = Sys.time()
), file.path(res_dir, "stage7a_bgi_model.rds"))

cat("\n============================================================\n")
cat("  STAGE 7a v2 SUMMARY\n")
cat("============================================================\n")
cat("  Full RF:     R2 =", round(rf_full$r.squared, 4),
    " (", length(usable_preds), "predictors, no soils)\n")
cat("  Mappable RF: R2 =", round(rf_mappable$r.squared, 4),
    " (", length(mappable_preds), "predictors, no soils)\n")
if (exists("rfgls_r2")) {
  cat("  RFGLS:       R2 =", round(rfgls_r2, 4), "\n")
}
cat("  NPP proxies:", paste(npp_cols, collapse = ", "), "\n")
cat("  Derived rasters:", ras_dir, "\n")
cat("  Model saved:", file.path(res_dir, "stage7a_bgi_model.rds"), "\n")
cat("\nFinished:", format(Sys.time()), "\n")
cat("=== Done ===\n")
