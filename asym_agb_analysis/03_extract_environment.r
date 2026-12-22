# =============================================================================
# Title: Environmental Covariate Extraction for FIA Plot Locations
# Author: A. Weiskittel
# Date: 2026-03-23
# Description:
#   Extracts a comprehensive suite of environmental covariates at every FIA
#   plot location in CONUS. Designed for relating BLUP asymptotic AGB to
#   environmental drivers and producing wall-to-wall maps.
#
#   Data sources:
#     ClimateNA 1991-2020 normals:    MAT, MAP, MWMT, MCMT, DD5, DD_0, FFP,
#                                      bFFP, eFFP, EMT, EXT, MSP, DD1040,
#                                      plus ~20 derived interaction terms
#     SoilGrids 250m / SSURGO:        pH, SOC, clay, sand, silt, BD, AWC
#     Topography:                     FIA field ELEV/SLOPE/ASPECT + DEM-derived
#     USGS SGMC geology:              generalized lithology class
#     NADP N deposition:              total N deposition
#     EPA Level III ecoregions:       biogeographic regions
#
#   ClimateNA rasters are pre-downloaded on OSC at:
#     {BASE_DIR}/../SiteIndex/rasters/ClimateNA/Normal_1991_2020_bioclim/
#   All other downloads are cached. The script handles missing sources gracefully.
#
#   Runtime: ~5-10 min extraction, ~30-60 min if soils fallback to SDA
#
# Dependencies:
#   blup_plot_asymptotes.rds (from 02_estimate_blups.r)
#   config.r, utils_progress.r
# =============================================================================

# --- Libraries ---------------------------------------------------------------
library(dplyr)
library(terra)
library(ggplot2)
library(jsonlite)   # for ScienceBase API and Macrostrat fallback

# --- Configuration -----------------------------------------------------------
if (!exists("BASE_DIR")) {
  .this_dir <- tryCatch(dirname(sys.frame(1)$ofile), error = function(e) getwd())
  source(file.path(.this_dir, "config.r"))
}

# Subdirectories for environmental data
for (d in c(ENV_DIR,
            file.path(ENV_DIR, "soils"),
            file.path(ENV_DIR, "soils", "polaris"),
            file.path(ENV_DIR, "topo"),
            file.path(ENV_DIR, "geology"),
            file.path(ENV_DIR, "ndep"))) {
  dir.create(d, showWarnings = FALSE, recursive = TRUE)
}

n_cores <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", "4"))
t_total <- timer_start("Stage 3: Environmental covariate extraction")

# Checkpoint file for incremental progress. If Stage 3 is interrupted (e.g.,
# time limit), it resumes from the last completed section on the next run.
checkpoint_file <- file.path(RESULT_DIR, "stage3_checkpoint.rds")
completed_sections <- character(0)
if (file.exists(checkpoint_file)) {
  ck <- readRDS(checkpoint_file)
  completed_sections <- ck$completed_sections
  cat("Resuming from checkpoint. Already completed:", paste(completed_sections, collapse = ", "), "\n")
}

save_checkpoint <- function(section_name, plots_df) {
  completed_sections <<- unique(c(completed_sections, section_name))
  saveRDS(list(
    completed_sections = completed_sections,
    plots_valid = plots_df
  ), checkpoint_file)
  cat("  [Checkpoint saved after section", section_name, "]\n")
}


# =============================================================================
# LOAD PLOT ASYMPTOTES (or resume from checkpoint)
# =============================================================================

blup_file <- file.path(RESULT_DIR, "blup_plot_asymptotes.rds")
if (!file.exists(blup_file)) {
  stop("blup_plot_asymptotes.rds not found. Run 02_estimate_blups.r first.")
}

# If we have a checkpoint with data, resume from there
if (file.exists(checkpoint_file) && length(completed_sections) > 0) {
  ck <- readRDS(checkpoint_file)
  plots_valid <- ck$plots_valid
  cat("Resumed:", nrow(plots_valid), "plots from checkpoint\n")
} else {
  plots <- readRDS(blup_file)
  cat("Loaded:", nrow(plots), "plot asymptotes\n")
  plots_valid <- plots %>% filter(!is.na(LON), !is.na(LAT))
}

# Create terra SpatVector for extraction
plots_vect <- vect(plots_valid, geom = c("LON", "LAT"), crs = "EPSG:4326")
cat("Plots with coordinates:", nrow(plots_vect), "\n")


# =============================================================================
# HELPER FUNCTIONS
# =============================================================================

# Cached download
safe_download <- function(url, destfile, description = "") {
  if (file.exists(destfile)) {
    cat("  Cached:", basename(destfile), "\n")
    return(TRUE)
  }
  cat("  Downloading:", description, "\n")
  result <- tryCatch({
    options(timeout = 600)
    download.file(url, destfile, mode = "wb", quiet = TRUE)
    TRUE
  }, error = function(e) {
    cat("  DOWNLOAD FAILED:", e$message, "\n")
    if (file.exists(destfile)) file.remove(destfile)
    FALSE
  })
  if (result) cat("  OK:", round(file.size(destfile) / 1e6, 1), "MB\n")
  result
}

# Extract raster values at plot locations
extract_raster <- function(raster_path, var_name, plots_sv = plots_vect) {
  if (!file.exists(raster_path)) {
    cat("  ", var_name, ": file not found\n")
    return(rep(NA_real_, nrow(plots_sv)))
  }
  r <- tryCatch(rast(raster_path), error = function(e) {
    cat("  ", var_name, ": read error:", e$message, "\n")
    NULL
  })
  if (is.null(r)) return(rep(NA_real_, nrow(plots_sv)))

  # Project plots if CRS differs
  if (!same.crs(plots_sv, r)) {
    plots_proj <- project(plots_sv, crs(r))
  } else {
    plots_proj <- plots_sv
  }

  vals <- extract(r, plots_proj)

  # Handle multi-layer rasters (e.g., NetCDF with 12 months)
  if (ncol(vals) > 2) {
    result <- rowMeans(vals[, -1, drop = FALSE], na.rm = TRUE)
  } else {
    result <- vals[, 2]
  }

  n_valid <- sum(!is.na(result))
  cat(sprintf("  %-25s %6d / %d values (%.0f%%)\n",
              var_name, n_valid, length(result), 100 * n_valid / length(result)))
  result
}


# =============================================================================
# SECTION A: CLIMATENA 1991-2020 NORMALS
#
# ClimateNA provides high-resolution downscaled climate normals for North
# America. The rasters have already been generated and stored on OSC at:
#   {BASE_DIR}/../SiteIndex/rasters/ClimateNA/Normal_1991_2020_bioclim/
#
# Base variables extracted from rasters:
#   MAT, MAP, MWMT, MCMT, DD5, DD_0, FFP, bFFP, eFFP, EMT, EXT, MSP, DD1040
#
# Derived interaction terms (following Wang et al. 2016 / Weiskittel SI work):
#   tdiff, pratio, adi, sdi, adimindd0, sdimindd0, mmindd0, dd5mtcm,
#   gspdd5, gspmtcm, gsptd, mapdd5, mapmtcm, maptd, mtcmgsp, mtcmmap,
#   tdgsp, tdmap, prdd5, prmtcm
#
# These variables have been shown to be strong predictors of site
# productivity across diverse forest types in the Northeast and CONUS.
# =============================================================================

if ("A_climate" %in% completed_sections) {
  cat("\n\n=== A: ClimateNA — SKIPPING (already in checkpoint) ===\n")
} else {

cat("\n\n=== A: ClimateNA 1991-2020 Normals ===\n")
t_climate <- timer_start("ClimateNA extraction")

# Path to ClimateNA rasters (already on OSC from site index work)
cna_dir <- file.path(dirname(BASE_DIR), "SiteIndex", "rasters", "ClimateNA",
                     "Normal_1991_2020_bioclim")

# Check for the rasters
cna_tifs <- if (dir.exists(cna_dir)) {
  list.files(cna_dir, pattern = "\\.tif$", full.names = TRUE)
} else {
  character(0)
}
cat("ClimateNA raster directory:", cna_dir, "\n")
cat("Found", length(cna_tifs), "ClimateNA raster files\n")

if (length(cna_tifs) == 0) {
  cat("  WARNING: ClimateNA rasters not found. Checking alternate locations...\n")
  # Try alternate paths on OSC
  alt_dirs <- c(
    file.path(BASE_DIR, "environmental_data", "ClimateNA"),
    "/users/PUOM0008/crsfaaron/SiteIndex/rasters/ClimateNA/Normal_1991_2020_bioclim"
  )
  for (ad in alt_dirs) {
    if (dir.exists(ad)) {
      cna_tifs <- list.files(ad, pattern = "\\.tif$", full.names = TRUE)
      if (length(cna_tifs) > 0) {
        cna_dir <- ad
        cat("  Found ClimateNA rasters at:", ad, "\n")
        break
      }
    }
  }
}

# ClimateNA base variables: raster file name -> column name
# File naming convention: Normal_1991_2020_{VAR}.tif
cna_base_vars <- c(
  "MAT"    = "CNA_MAT",     # Mean Annual Temperature (C)
  "MAP"    = "CNA_MAP",     # Mean Annual Precipitation (mm)
  "MWMT"   = "CNA_MWMT",   # Mean Warmest Month Temperature (C)
  "MCMT"   = "CNA_MCMT",   # Mean Coldest Month Temperature (C)
  "DD5"    = "CNA_DD5",     # Degree Days > 5C
  "DD_0"   = "CNA_DD0",    # Degree Days < 0C
  "FFP"    = "CNA_FFP",     # Frost Free Period (days)
  "bFFP"   = "CNA_bFFP",   # Beginning of FFP (Julian day)
  "eFFP"   = "CNA_eFFP",   # End of FFP (Julian day)
  "EMT"    = "CNA_EMT",     # Extreme Minimum Temperature (C)
  "EXT"    = "CNA_EXT",     # Extreme Maximum Temperature (C)
  "MSP"    = "CNA_MSP",     # May to September Precipitation (mm)
  "DD1040" = "CNA_DD1040"  # Degree Days 10-40C (accumulation window)
)

# Extract each base variable from its raster
cna_pv <- NULL  # projected plots (reuse after first CRS match)

for (var_name in names(cna_base_vars)) {
  col_name <- cna_base_vars[var_name]

  # Find the matching raster file
  # Handle both naming conventions: Normal_1991_2020_MAT.tif and just MAT.tif
  pattern <- paste0("_", var_name, "\\.tif$|^", var_name, "\\.tif$")
  matching <- grep(pattern, basename(cna_tifs), value = FALSE)

  if (length(matching) > 0) {
    fpath <- cna_tifs[matching[1]]
    tryCatch({
      r <- rast(fpath)

      # Project plots to raster CRS on first pass
      if (is.null(cna_pv)) {
        cna_pv <- if (!same.crs(plots_vect, r)) {
          project(plots_vect, crs(r))
        } else plots_vect
      }

      vals <- extract(r, cna_pv)
      plots_valid[[col_name]] <- vals[, 2]
      n_valid <- sum(!is.na(plots_valid[[col_name]]))
      cat(sprintf("  %-25s %6d / %d values (%.0f%%)\n",
                  col_name, n_valid, nrow(plots_valid),
                  100 * n_valid / nrow(plots_valid)))
    }, error = function(e) {
      cat(sprintf("  %-25s FAILED: %s\n", col_name, e$message))
      plots_valid[[col_name]] <<- NA_real_
    })
  } else {
    cat(sprintf("  %-25s raster not found (expected *_%s.tif)\n", col_name, var_name))
    plots_valid[[col_name]] <- NA_real_
  }
}

# ---- Derived ClimateNA variables ----
# These interaction terms capture important ecophysiological gradients.
# Following Wang et al. (2016) and existing Weiskittel site index models.
# Variable naming: CNA_ prefix for all ClimateNA-derived predictors.

cat("\n  Computing derived ClimateNA variables...\n")

# Shorthand references (avoid repeated dollar sign access)
mat  <- plots_valid$CNA_MAT
map_ <- plots_valid$CNA_MAP   # underscore to avoid masking base::map
mwmt <- plots_valid$CNA_MWMT
mcmt <- plots_valid$CNA_MCMT
dd5  <- plots_valid$CNA_DD5
dd0  <- plots_valid$CNA_DD0
ffp  <- plots_valid$CNA_FFP
emt  <- plots_valid$CNA_EMT
ext  <- plots_valid$CNA_EXT
msp  <- plots_valid$CNA_MSP

# Temperature range and precipitation ratios
plots_valid$CNA_TDIFF  <- mwmt - mcmt
cat("  CNA_TDIFF (continentality, MWMT - MCMT): computed\n")

plots_valid$CNA_PRATIO <- msp / pmax(map_, 1)
cat("  CNA_PRATIO (growing season ppt fraction, MSP/MAP): computed\n")

# Aridity and summer dryness indices
# ADI = sqrt(DD5) / pmax(MAP, 1)
# SDI = sqrt(DD5) / pmax(MSP, 1)
plots_valid$CNA_ADI <- sqrt(pmax(dd5, 0)) / pmax(map_, 1)
cat("  CNA_ADI (aridity: sqrt(DD5)/MAP): computed\n")

plots_valid$CNA_SDI <- sqrt(pmax(dd5, 0)) / pmax(msp, 1)
cat("  CNA_SDI (summer dryness: sqrt(DD5)/MSP): computed\n")

# Interactions with DD0 (cold stress modifiers)
plots_valid$CNA_ADIMINDD0 <- plots_valid$CNA_ADI * dd0 / 1000
cat("  CNA_ADIMINDD0 (aridity x cold): computed\n")

plots_valid$CNA_SDIMINDD0 <- plots_valid$CNA_SDI * dd0 / 1000
cat("  CNA_SDIMINDD0 (summer dryness x cold): computed\n")

# NOTE: original code had a bug using & (logical AND) instead of * (multiply)
plots_valid$CNA_MMINDD0 <- (emt * dd0) / 1000
cat("  CNA_MMINDD0 (extreme min temp x DD0): computed\n")

# Heat x cold interactions
plots_valid$CNA_DD5MCMT <- dd5 * mcmt / 1000
cat("  CNA_DD5MCMT (growing heat x winter cold): computed\n")

# Growing season precipitation interactions
plots_valid$CNA_GSPDD5  <- msp * dd5 / 1e6
plots_valid$CNA_GSPMCMT <- msp * mcmt / 1000
plots_valid$CNA_GSPTD   <- msp * (mwmt - mcmt) / 1000
cat("  CNA_GSPDD5, CNA_GSPMCMT, CNA_GSPTD (GSP interactions): computed\n")

# Annual precipitation interactions
plots_valid$CNA_MAPDD5  <- map_ * dd5 / 1e6
plots_valid$CNA_MAPMCMT <- map_ * mcmt / 1000
plots_valid$CNA_MAPTD   <- map_ * (mwmt - mcmt) / 1000
cat("  CNA_MAPDD5, CNA_MAPMCMT, CNA_MAPTD (MAP interactions): computed\n")

# Winter temperature x precipitation interactions
plots_valid$CNA_MCMTGSP <- mcmt * msp / 1000
plots_valid$CNA_MCMTMAP <- mcmt * map_ / 1000
cat("  CNA_MCMTGSP, CNA_MCMTMAP (MCMT x ppt): computed\n")

# Temperature range x precipitation interactions
plots_valid$CNA_TDGSP <- (mwmt - mcmt) * msp / 1000
plots_valid$CNA_TDMAP <- (mwmt - mcmt) * map_ / 1000
cat("  CNA_TDGSP, CNA_TDMAP (continentality x ppt): computed\n")

# Precipitation ratio interactions
plots_valid$CNA_PRDD5  <- plots_valid$CNA_PRATIO * dd5 / 1000
plots_valid$CNA_PRMCMT <- plots_valid$CNA_PRATIO * mcmt
cat("  CNA_PRDD5, CNA_PRMCMT (precip ratio interactions): computed\n")

# Clean up temporary vectors
rm(mat, map_, mwmt, mcmt, dd5, dd0, ffp, emt, ext, msp)

# Summary of ClimateNA extraction
cna_cols <- grep("^CNA_", names(plots_valid), value = TRUE)
cna_complete <- sapply(cna_cols, function(v) mean(!is.na(plots_valid[[v]])))
cat(sprintf("\n  ClimateNA summary: %d variables, %d with >90%% coverage\n",
            length(cna_cols), sum(cna_complete > 0.90)))

timer_stop(t_climate)
save_checkpoint("A_climate", as.data.frame(plots_valid))
}  # end if A_climate not in checkpoint


# =============================================================================
# SECTION C: SOILS
#
# Three-tier automated extraction:
#   Tier 1: SoilGrids 250m via VSICURL (reads remote COG tiles on the fly)
#           No download needed. terra reads only the pixels at plot locations.
#   Tier 2: POLARIS 30m tile download (higher resolution, CONUS only)
#           Downloads individual tiles for the CONUS lat/lon extent.
#   Tier 3: soilDB/SSURGO SDA web service (slowest but most authoritative)
#
# Key variables for productivity:
#   pH: nutrient availability
#   SOC (soil organic carbon): nutrient cycling proxy
#   Clay/Sand/Silt: texture affects moisture and nutrient retention
#   Bulk density: compaction and rooting environment
#   Available water capacity: integrates texture and depth (derived)
#   Depth to bedrock: rooting volume (SoilGrids provides this)
# =============================================================================

if ("C_soils" %in% completed_sections) {
  cat("\n\n=== C: Soils — SKIPPING (already in checkpoint) ===\n")
} else {

cat("\n\n=== C: Soils ===\n")
t_soils <- timer_start("Soil data extraction")

soils_dir <- file.path(ENV_DIR, "soils")

# ---- C0: Load partial soil checkpoint if available ----
# This allows resuming within the soils section after a timeout.
# Each soil variable saves a partial checkpoint after successful extraction.
soil_partial_file <- file.path(RESULT_DIR, "stage3_soils_partial.rds")
if (file.exists(soil_partial_file)) {
  soil_partial <- readRDS(soil_partial_file)
  soil_cols_done <- intersect(names(soil_partial), grep("^SOIL_", names(soil_partial), value = TRUE))
  for (sc in soil_cols_done) {
    if (!sc %in% names(plots_valid) || all(is.na(plots_valid[[sc]]))) {
      plots_valid[[sc]] <- soil_partial[[sc]]
    }
  }
  cat("  Resumed", length(soil_cols_done), "soil variables from partial checkpoint:",
      paste(soil_cols_done, collapse = ", "), "\n")
}

save_soil_partial <- function() {
  soil_cols <- grep("^SOIL_", names(plots_valid), value = TRUE)
  saveRDS(plots_valid[, c("PlotID", "LAT", "LON", soil_cols), drop = FALSE],
          soil_partial_file)
  cat("  [soil checkpoint saved:", paste(soil_cols, collapse = ", "), "]\n")
}

# ---- C1: Check for any pre-downloaded rasters first ----
# Files from download_soilgrids_conus.r are named soil_ph.tif, soil_soc.tif, etc.
# We map them to column names SOIL_PH, SOIL_SOC, etc.
soil_tifs <- list.files(soils_dir, pattern = "\\.tif$",
                         recursive = TRUE, full.names = TRUE)
if (length(soil_tifs) > 0) {
  cat("Found", length(soil_tifs), "pre-downloaded soil rasters\n")
  for (sf in soil_tifs) {
    bn <- toupper(tools::file_path_sans_ext(basename(sf)))
    # Avoid double SOIL_ prefix: if file is already named SOIL_*, use as is
    if (grepl("^SOIL_", bn)) {
      vname <- bn
    } else {
      vname <- paste0("SOIL_", bn)
    }
    plots_valid[[vname]] <- extract_raster(sf, vname)
  }
  save_soil_partial()
}


# ---- C2: SoilGrids 250m via remote COG/VRT (primary method) ----
# SoilGrids provides global 250m soil properties as Cloud Optimized GeoTIFFs.
# terra::rast() can open these via VSICURL and extract() reads only the
# pixels needed for our point locations. No full raster download required.
#
# SoilGrids units (need conversion):
#   phh2o: pH * 10 (divide by 10 to get pH)
#   soc:   dg/kg (divide by 10 to get g/kg)
#   clay/sand/silt: g/kg (divide by 10 to get %)
#   bdod:  cg/cm3 (divide by 100 to get g/cm3)
#   ocd:   hg/m2 (organic carbon density)

cat("\n  Extracting soil properties from SoilGrids 250m (remote COGs)...\n")
cat("  (No download needed; reads pixel values directly from ISRIC servers)\n")

# SoilGrids uses standard depth intervals: 0-5, 5-15, 15-30, 30-60, 60-100, 100-200 cm
# We use the 5-15cm layer as representative of the upper rooting zone.
# The COG tiles are the most reliable access method (VRT can fail behind firewalls).
# Try multiple URL patterns: COG tiles first, then VRT as fallback.
sg_base <- "https://files.isric.org/soilgrids/latest/data"
sg_depth <- "5-15cm"

sg_vars <- list(
  SOIL_PH   = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/phh2o/phh2o_", sg_depth, "_mean.vrt"),
      paste0("/vsicurl/", sg_base, "/phh2o/phh2o_0-5cm_mean.vrt")
    ),
    conv = 0.1, units = "pH"
  ),
  SOIL_SOC  = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/soc/soc_", sg_depth, "_mean.vrt"),
      paste0("/vsicurl/", sg_base, "/soc/soc_0-5cm_mean.vrt")
    ),
    conv = 0.1, units = "g/kg"
  ),
  SOIL_CLAY = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/clay/clay_", sg_depth, "_mean.vrt"),
      paste0("/vsicurl/", sg_base, "/clay/clay_0-5cm_mean.vrt")
    ),
    conv = 0.1, units = "%"
  ),
  SOIL_SAND = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/sand/sand_", sg_depth, "_mean.vrt"),
      paste0("/vsicurl/", sg_base, "/sand/sand_0-5cm_mean.vrt")
    ),
    conv = 0.1, units = "%"
  ),
  SOIL_SILT = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/silt/silt_", sg_depth, "_mean.vrt"),
      paste0("/vsicurl/", sg_base, "/silt/silt_0-5cm_mean.vrt")
    ),
    conv = 0.1, units = "%"
  ),
  SOIL_BD   = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/bdod/bdod_", sg_depth, "_mean.vrt"),
      paste0("/vsicurl/", sg_base, "/bdod/bdod_0-5cm_mean.vrt")
    ),
    conv = 0.01, units = "g/cm3"
  ),
  SOIL_OCD  = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/ocd/ocd_", sg_depth, "_mean.vrt"),
      paste0("/vsicurl/", sg_base, "/ocd/ocd_0-5cm_mean.vrt")
    ),
    conv = 0.1, units = "hg/m2"
  ),
  SOIL_OCS = list(
    urls = c(
      "/vsicurl/https://files.isric.org/soilgrids/latest/data_aggregated/ocs/ocs_0-30cm_mean.vrt",
      paste0("/vsicurl/", sg_base, "/ocs/ocs_0-30cm_mean.vrt")
    ),
    conv = 1.0, units = "t/ha"
  ),
  # Total nitrogen
  SOIL_N = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/nitrogen/nitrogen_", sg_depth, "_mean.vrt")
    ),
    conv = 0.01, units = "g/kg"
  ),
  # Cation exchange capacity
  SOIL_CEC = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/cec/cec_", sg_depth, "_mean.vrt")
    ),
    conv = 0.1, units = "cmol(c)/kg"
  ),
  # Volumetric water at field capacity (33 kPa)
  SOIL_WV0033 = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/wv0033/wv0033_", sg_depth, "_mean.vrt")
    ),
    conv = 0.1, units = "vol%"
  ),
  # Volumetric water at wilting point (1500 kPa)
  SOIL_WV1500 = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/wv1500/wv1500_", sg_depth, "_mean.vrt")
    ),
    conv = 0.1, units = "vol%"
  ),
  # Coarse fragments (volumetric): needed for WHC rock fraction
  SOIL_CFVO = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/cfvo/cfvo_", sg_depth, "_mean.vrt"),
      paste0("/vsicurl/", sg_base, "/cfvo/cfvo_0-5cm_mean.vrt")
    ),
    conv = 0.1, units = "%"
  ),
  # Absolute depth to bedrock: needed for WHC soil depth
  SOIL_BDTICM = list(
    urls = c(
      paste0("/vsicurl/", sg_base, "/bdticm/bdticm_mean.vrt")
    ),
    conv = 1.0, units = "cm"
  )
)

# Enable GDAL VSICURL caching and retry for performance on HPC
Sys.setenv(
  GDAL_HTTP_MULTIRANGE   = "YES",
  GDAL_HTTP_MERGE_CONSECUTIVE_RANGES = "YES",
  CPL_VSIL_CURL_CACHE_SIZE = "128000000",
  GDAL_HTTP_MAX_RETRY    = "5",
  GDAL_HTTP_RETRY_DELAY  = "5",
  GDAL_HTTP_TIMEOUT      = "120",
  GDAL_DISABLE_READDIR_ON_OPEN = "EMPTY_DIR"
)

pb <- progress_bar(length(sg_vars))
for (i in seq_along(sg_vars)) {
  col_name <- names(sg_vars)[i]

  # Skip if already extracted from local rasters
  if (col_name %in% names(plots_valid) && !all(is.na(plots_valid[[col_name]]))) {
    cat("  ", col_name, ": already have values, skipping\n")
    progress_update(pb, i, col_name)
    next
  }

  sg <- sg_vars[[col_name]]
  # Try each URL in the fallback list
  sg_urls <- if (!is.null(sg$urls)) sg$urls else sg$url
  success <- FALSE

  for (u in sg_urls) {
    if (success) break
    tryCatch({
      r <- rast(u)
      pv <- project(plots_vect, crs(r))

      # Extract in chunks to avoid timeout on large requests
      chunk_size <- 10000
      n_chunks <- ceiling(nrow(pv) / chunk_size)
      all_vals <- rep(NA_real_, nrow(pv))

      for (ch in seq_len(n_chunks)) {
        idx <- ((ch - 1) * chunk_size + 1):min(ch * chunk_size, nrow(pv))
        vals <- extract(r, pv[idx, ])
        all_vals[idx] <- vals[, 2] * sg$conv
      }

      plots_valid[[col_name]] <- all_vals
      n_valid <- sum(!is.na(all_vals))
      cat(sprintf("  %-25s %6d / %d values (%s)\n",
                  col_name, n_valid, nrow(plots_valid), sg$units))
      success <- TRUE
    }, error = function(e) {
      cat(sprintf("  %-25s URL failed: %s\n", col_name, substr(e$message, 1, 80)))
    })
  }

  if (!success) {
    cat(sprintf("  %-25s ALL URLs FAILED (setting to NA)\n", col_name))
    plots_valid[[col_name]] <- rep(NA_real_, nrow(plots_valid))
  }
  # Save partial checkpoint after each variable so we don't lose progress
  tryCatch(save_soil_partial(), error = function(e)
    cat("  [soil checkpoint save failed:", e$message, "]\n"))
  progress_update(pb, i, col_name)
}

# ---- C3: Derived soil variables ----
# Water Holding Capacity via Saxton & Rawls (2006) pedotransfer
# Reference: Rawls et al. 1992, Cosby et al. 1984
# Full implementation from Weiskittel whc.fun()
#
# Required inputs (all as fractions 0-1 except DEPTH in m):
#   SAND, CLAY: texture fractions
#   OM: organic matter fraction (derived from SOC)
#   ROCK: coarse fragment fraction (from CFVO)
#   DEPTH: soil depth in meters (from BDTICM)
#   DF: density adjustment factor (1.0 for undisturbed forest soils)

whc_inputs_available <- all(c("SOIL_CLAY", "SOIL_SAND") %in% names(plots_valid))

if (whc_inputs_available) {
  cat("\n  Computing WHC via Saxton-Rawls pedotransfer...\n")

  # Prepare inputs as fractions
  # SoilGrids SAND/CLAY are in % after our conversion; divide by 100 for fractions
  SAND  <- plots_valid$SOIL_SAND / 100
  CLAY  <- plots_valid$SOIL_CLAY / 100

  # OM from SOC: SOC is in g/kg; convert to fraction via van Bemmelen (1.724)
  # SOC (g/kg) / 1000 = SOC (g/g); OM = SOC * 1.724
  if ("SOIL_SOC" %in% names(plots_valid)) {
    OM <- (plots_valid$SOIL_SOC / 1000) * 1.724
  } else {
    OM <- rep(0.025, nrow(plots_valid))  # default 2.5% OM
  }

  # ROCK from CFVO (coarse fragments, %); convert to fraction
  if ("SOIL_CFVO" %in% names(plots_valid)) {
    ROCK <- pmax(0, pmin(plots_valid$SOIL_CFVO / 100, 0.90))
  } else {
    ROCK <- rep(0.10, nrow(plots_valid))  # default 10% rock
  }

  # DEPTH from BDTICM (cm); convert to meters, cap at reasonable range
  if ("SOIL_BDTICM" %in% names(plots_valid)) {
    DEPTH <- pmax(0.1, pmin(plots_valid$SOIL_BDTICM / 100, 3.0))
  } else {
    DEPTH <- rep(1.0, nrow(plots_valid))  # default 1 m
  }

  DF <- 1.0  # undisturbed forest soils

  # --- Saxton & Rawls (2006) pedotransfer function ---
  # Matches whc.fun() from WPBM package
  OM_pct <- OM * 100  # function works in percent internally

  vwc.1500t <- -0.024 * SAND + 0.487 * CLAY + 0.006 * OM_pct +
    0.005 * (SAND * OM_pct) - 0.013 * (CLAY * OM_pct) +
    0.068 * (SAND * CLAY) + 0.031
  vwc.1500 <- vwc.1500t + (0.14 * vwc.1500t - 0.02)

  vwc.33t <- -0.251 * SAND + 0.195 * CLAY + 0.011 * OM_pct +
    0.006 * (SAND * OM_pct) - 0.027 * (CLAY * OM_pct) +
    0.452 * (SAND * CLAY) + 0.299
  vwc.33 <- vwc.33t + (1.283 * vwc.33t^2 - 0.374 * vwc.33t - 0.015)

  vwc.sat.33t <- 0.278 * SAND + 0.034 * CLAY + 0.022 * OM_pct -
    0.018 * (SAND * OM_pct) - 0.027 * (CLAY * OM_pct) -
    0.584 * (SAND * CLAY) + 0.078
  vwc.sat.33 <- vwc.sat.33t + (0.636 * vwc.sat.33t - 0.107)

  sat.porosity <- vwc.sat.33 + vwc.33
  sand.adj     <- -0.097 * SAND + 0.043
  vwc.sat      <- vwc.33 + vwc.sat.33 + sand.adj
  sat.sand.adj <- sand.adj + sat.porosity
  density.om   <- (1 - sat.sand.adj) * 2.65
  density.comp <- density.om * DF
  norm.density <- (1 - vwc.sat) * 2.65
  adj.density  <- norm.density * DF
  alpha        <- adj.density / 2.65
  vol.rock     <- (alpha * ROCK) / (1 - ROCK * (1 - alpha))
  porosity.change <- (1 - density.comp / 2.65) - (1 - density.om / 2.65)
  vwc.33       <- vwc.33 + 0.2 * porosity.change
  vwc.PAW      <- (vwc.33 - vwc.1500) * (1 - vol.rock)

  # PAW in mm = vwc.PAW * depth(m) * 1000
  PAW <- vwc.PAW * DEPTH * 1000

  # Store results
  plots_valid$SOIL_WHC_PAW  <- PAW        # plant available water (mm)
  plots_valid$SOIL_WHC_VWC  <- vwc.PAW    # volumetric PAW (cm3/cm3)

  # Clamp to physically reasonable bounds
  plots_valid$SOIL_WHC_PAW <- pmax(0, pmin(plots_valid$SOIL_WHC_PAW, 600))
  plots_valid$SOIL_WHC_VWC <- pmax(0, pmin(plots_valid$SOIL_WHC_VWC, 0.40))

  n_valid_whc <- sum(!is.na(plots_valid$SOIL_WHC_PAW) & plots_valid$SOIL_WHC_PAW > 0)
  cat(sprintf("  SOIL_WHC_PAW (plant available water, mm): %d valid values\n", n_valid_whc))
  cat(sprintf("    Range: %.0f - %.0f mm, Median: %.0f mm\n",
              min(plots_valid$SOIL_WHC_PAW, na.rm = TRUE),
              max(plots_valid$SOIL_WHC_PAW, na.rm = TRUE),
              median(plots_valid$SOIL_WHC_PAW, na.rm = TRUE)))
  cat(sprintf("  SOIL_WHC_VWC (volumetric PAW, cm3/cm3): Median: %.3f\n",
              median(plots_valid$SOIL_WHC_VWC, na.rm = TRUE)))

  # Also keep the simple AWC approximation as a backup/comparison
  plots_valid$SOIL_AWC <- vwc.PAW
  cat("  SOIL_AWC (= vwc.PAW from Saxton-Rawls): computed\n")

  # Clean up temporary vectors
  rm(SAND, CLAY, OM, OM_pct, ROCK, DEPTH, DF,
     vwc.1500t, vwc.1500, vwc.33t, vwc.33, vwc.sat.33t, vwc.sat.33,
     sat.porosity, sand.adj, vwc.sat, sat.sand.adj, density.om, density.comp,
     norm.density, adj.density, alpha, vol.rock, porosity.change, vwc.PAW, PAW)
} else {
  cat("  WHC: missing SOIL_CLAY or SOIL_SAND, skipping\n")
}

# SoilGrids-direct AWC from wv0033 (field capacity) and wv1500 (wilting point)
if (all(c("SOIL_WV0033", "SOIL_WV1500") %in% names(plots_valid))) {
  # AWC = field capacity - wilting point (both in vol%)
  plots_valid$SOIL_AWC_SG <- plots_valid$SOIL_WV0033 - plots_valid$SOIL_WV1500
  plots_valid$SOIL_AWC_SG <- pmax(0, plots_valid$SOIL_AWC_SG)
  cat(sprintf("  SOIL_AWC_SG (SoilGrids direct, vol%%): Median = %.1f\n",
              median(plots_valid$SOIL_AWC_SG, na.rm = TRUE)))

  # Also compute PAW from SoilGrids if we have depth
  if ("SOIL_BDTICM" %in% names(plots_valid)) {
    depth_m <- pmax(0.1, pmin(plots_valid$SOIL_BDTICM / 100, 3.0))
    # PAW_SG in mm = (FC - WP) * depth * 10 (vol% -> fraction * 1000mm/m)
    plots_valid$SOIL_PAW_SG <- (plots_valid$SOIL_AWC_SG / 100) * depth_m * 1000
    plots_valid$SOIL_PAW_SG <- pmax(0, pmin(plots_valid$SOIL_PAW_SG, 600))
    cat(sprintf("  SOIL_PAW_SG (SoilGrids direct, mm): Median = %.0f\n",
                median(plots_valid$SOIL_PAW_SG, na.rm = TRUE)))
  }
}

# C:N ratio (informative of decomposition and N availability)
if (all(c("SOIL_SOC", "SOIL_N") %in% names(plots_valid))) {
  # SOC in g/kg, N in g/kg
  plots_valid$SOIL_CN <- ifelse(plots_valid$SOIL_N > 0,
                                 plots_valid$SOIL_SOC / plots_valid$SOIL_N,
                                 NA_real_)
  plots_valid$SOIL_CN <- pmin(plots_valid$SOIL_CN, 50)  # cap outliers
  cat(sprintf("  SOIL_CN (C:N ratio): Median = %.1f\n",
              median(plots_valid$SOIL_CN, na.rm = TRUE)))
}

save_soil_partial()

# ---- C4: POLARIS tile download as supplement (30m, if SoilGrids missed) ----
# POLARIS provides 30m CONUS tiles. Download only for variables still missing.
polaris_base <- "http://hydrology.cee.duke.edu/POLARIS/PROPERTIES/v1.0"
polaris_missing <- c("SOIL_PH", "SOIL_CLAY", "SOIL_SAND")[
  sapply(c("SOIL_PH", "SOIL_CLAY", "SOIL_SAND"), function(v)
    if (v %in% names(plots_valid)) mean(is.na(plots_valid[[v]])) > 0.5 else TRUE)
]

if (length(polaris_missing) > 0) {
  cat("\n  SoilGrids coverage incomplete. Trying POLARIS 30m tiles...\n")

  # POLARIS tiles are organized by 1-degree lat/lon blocks
  # URL pattern: {base}/{property}/{depth}/{stat}/lat{lat1}_{lat2}_lon{lon1}_{lon2}.tif
  polaris_map <- list(
    SOIL_PH   = list(prop = "ph",   depth = "0_30", stat = "mean"),
    SOIL_CLAY = list(prop = "clay", depth = "0_30", stat = "mean"),
    SOIL_SAND = list(prop = "sand", depth = "0_30", stat = "mean")
  )

  for (col_name in polaris_missing) {
    if (!col_name %in% names(polaris_map)) next
    pp <- polaris_map[[col_name]]

    # Identify the unique 1-degree tiles needed
    lat_tiles <- sort(unique(floor(plots_valid$LAT)))
    lon_tiles <- sort(unique(floor(plots_valid$LON)))
    cat(sprintf("  %s: need %d tiles (%d lat x %d lon blocks)\n",
                col_name, length(lat_tiles) * length(lon_tiles),
                length(lat_tiles), length(lon_tiles)))

    # For efficiency, try VSICURL tile-by-tile extraction
    vals_polaris <- rep(NA_real_, nrow(plots_valid))
    n_success <- 0

    for (lat_t in lat_tiles) {
      for (lon_t in lon_tiles) {
        tile_url <- sprintf(
          "/vsicurl/%s/%s/%s/%s/lat%d_%d_lon%d_%d.tif",
          polaris_base, pp$prop, pp$depth, pp$stat,
          lat_t, lat_t + 1, lon_t, lon_t + 1
        )

        # Find plots in this tile
        in_tile <- which(floor(plots_valid$LAT) == lat_t &
                           floor(plots_valid$LON) == lon_t &
                           is.na(vals_polaris))
        if (length(in_tile) == 0) next

        tryCatch({
          r <- rast(tile_url)
          tile_vect <- vect(
            as.data.frame(plots_valid[in_tile, ]) %>% select(LON, LAT),
            geom = c("LON", "LAT"), crs = "EPSG:4326"
          )
          tile_vals <- extract(r, tile_vect)
          vals_polaris[in_tile] <- tile_vals[, 2]
          n_success <- n_success + sum(!is.na(tile_vals[, 2]))
        }, error = function(e) NULL)
      }
    }

    # Fill in missing values from POLARIS
    missing_idx <- which(is.na(plots_valid[[col_name]]) & !is.na(vals_polaris))
    if (length(missing_idx) > 0) {
      plots_valid[[col_name]][missing_idx] <- vals_polaris[missing_idx]
      cat(sprintf("    POLARIS filled %d additional values for %s\n",
                  length(missing_idx), col_name))
    }
  }
}

# ---- C5: soilDB/SDA web service as final fallback ----
# Only attempt if significant soil data is still missing
soil_coverage <- sapply(grep("^SOIL_", names(plots_valid), value = TRUE),
                         function(v) mean(!is.na(plots_valid[[v]])))
n_low_coverage <- sum(soil_coverage < 0.5)

if (n_low_coverage > 3 && requireNamespace("soilDB", quietly = TRUE)) {
  cat("\n  Multiple soil variables with low coverage. Querying SSURGO via SDA...\n")
  library(soilDB)

  # Use SDA to get weighted-average soil properties by mukey
  chunk_size <- 1000
  n_chunks <- ceiling(nrow(plots_valid) / chunk_size)
  cat("  Processing", n_chunks, "chunks...\n")
  pb <- progress_bar(n_chunks)

  sda_results <- vector("list", n_chunks)

  for (i in seq_len(n_chunks)) {
    idx <- ((i - 1) * chunk_size + 1):min(i * chunk_size, nrow(plots_valid))
    chunk_df <- as.data.frame(plots_valid[idx, ]) %>%
      filter(!is.na(LON), !is.na(LAT)) %>%
      select(LON, LAT)

    if (nrow(chunk_df) == 0) { progress_update(pb, i); next }

    sda_results[[i]] <- tryCatch({
      pts <- vect(chunk_df, geom = c("LON", "LAT"), crs = "EPSG:4326")
      # Get map unit keys
      mukeys <- SDA_spatialQuery(pts, what = "mukey")
      if (!is.null(mukeys) && nrow(mukeys) > 0) {
        # Query weighted-average properties for these mukeys
        unique_mukeys <- unique(na.omit(mukeys$mukey))
        if (length(unique_mukeys) > 0) {
          q <- sprintf(
            "SELECT c.mukey,
                    AVG(ch.ph1to1h2o_r) as ph, AVG(ch.om_r) as om,
                    AVG(ch.claytotal_r) as clay, AVG(ch.sandtotal_r) as sand,
                    AVG(ch.awc_r) as awc, AVG(ch.dbovendry_r) as bd,
                    MIN(cr.resdept_r) as resdept
             FROM component c
             INNER JOIN chorizon ch ON c.cokey = ch.cokey
             LEFT JOIN corestrictions cr ON c.cokey = cr.cokey
             WHERE c.mukey IN (%s) AND ch.hzdept_r < 30
             GROUP BY c.mukey",
            paste(shQuote(unique_mukeys), collapse = ",")
          )
          SDA_query(q)
        }
      }
    }, error = function(e) NULL)

    progress_update(pb, i)
  }

  # Merge SDA results back (if any succeeded)
  sda_combined <- do.call(rbind, sda_results[!sapply(sda_results, is.null)])
  if (!is.null(sda_combined) && nrow(sda_combined) > 0) {
    cat("  SDA returned properties for", nrow(sda_combined), "map units\n")
  }
}

timer_stop(t_soils)
save_checkpoint("C_soils", as.data.frame(plots_valid))
# Clean up partial soil checkpoint now that the full section is done
if (file.exists(soil_partial_file)) file.remove(soil_partial_file)
}  # end if C_soils not in checkpoint


# =============================================================================
# SECTION D: TOPOGRAPHY
#
# FIA field-recorded ELEV/SLOPE/ASPECT are preferred over DEM extraction
# because FIA coordinates are fuzzed by ~0.5-1 mile. Field measurements
# reflect the actual plot location.
#
# DEM-derived TPI (topographic position index) and TWI (topographic wetness
# index) are still useful because they capture landscape-scale patterns
# that are robust to the coordinate fuzzing.
# =============================================================================

if ("D_topo" %in% completed_sections) {
  cat("\n\n=== D: Topography — SKIPPING (already in checkpoint) ===\n")
} else {

cat("\n\n=== D: Topography ===\n")
t_topo <- timer_start("Topographic variables")

# D1: FIA field-recorded variables (already in the data)
# Elevation: convert ft to m if in imperial, check if already in m
if ("ELEV" %in% names(plots_valid)) {
  elev_range <- range(plots_valid$ELEV, na.rm = TRUE)
  if (elev_range[2] > 5000) {
    # Likely in feet
    plots_valid$ELEV_m <- plots_valid$ELEV * 0.3048
    cat("  ELEV converted ft -> m\n")
  } else {
    plots_valid$ELEV_m <- plots_valid$ELEV
    cat("  ELEV assumed to be in meters\n")
  }
} else {
  plots_valid$ELEV_m <- NA_real_
  cat("  ELEV: not available\n")
}

# Slope (FIA records as percent)
if ("SLOPE" %in% names(plots_valid)) {
  plots_valid$SLOPE_pct <- as.numeric(plots_valid$SLOPE)
  cat("  SLOPE_pct:", sum(!is.na(plots_valid$SLOPE_pct)), "values\n")
} else {
  plots_valid$SLOPE_pct <- NA_real_
}

# Aspect transformations
if ("ASPECT" %in% names(plots_valid)) {
  asp <- as.numeric(plots_valid$ASPECT)
  asp_rad <- asp * pi / 180

  # Heat Load Index (McCune & Keon 2002)
  # SW aspects are warmest, NE coolest
  lat_rad <- plots_valid$LAT * pi / 180
  plots_valid$HLI <- 0.339 + 0.808 * cos(lat_rad) * cos(asp_rad) -
    0.196 * sin(lat_rad) * cos(asp_rad) -
    0.482 * cos(2 * asp_rad)

  # Folded aspect (0 = NE cool, 180 = SW warm)
  plots_valid$ASPECT_folded <- abs(180 - abs(asp - 225))

  # Sine and cosine of aspect (for use in linear models)
  plots_valid$ASPECT_cos <- cos(asp_rad)
  plots_valid$ASPECT_sin <- sin(asp_rad)

  cat("  HLI, ASPECT_folded, ASPECT_cos, ASPECT_sin: computed\n")
} else {
  plots_valid$HLI <- NA_real_
  plots_valid$ASPECT_folded <- NA_real_
  plots_valid$ASPECT_cos <- NA_real_
  plots_valid$ASPECT_sin <- NA_real_
}


# D2: DEM-derived landscape position indices
dem_file <- file.path(ENV_DIR, "topo", "dem_conus_1km.tif")

if (!file.exists(dem_file)) {
  if (requireNamespace("elevatr", quietly = TRUE)) {
    cat("  Downloading DEM via elevatr (zoom=6, ~1km)...\n")
    library(elevatr)
    # Create CONUS bounding box
    conus_bbox <- ext(-125, -66, 24, 50)
    conus_poly <- as.polygons(conus_bbox, crs = "EPSG:4326")
    conus_sf <- sf::st_as_sf(conus_poly)

    dem_elev <- get_elev_raster(conus_sf, z = 6, clip = "bbox")
    dem <- rast(dem_elev)
    writeRaster(dem, dem_file, overwrite = TRUE)
    cat("  DEM saved:", dem_file, "\n")
  } else {
    cat("  elevatr not installed. Skipping DEM-derived indices.\n")
    cat("  Install with: install.packages('elevatr')\n")
  }
}

# Verify DEM is readable (could be corrupted from a failed download)
dem <- NULL
if (file.exists(dem_file)) {
  dem <- tryCatch(rast(dem_file), error = function(e) {
    cat("  WARNING: DEM file corrupted:", e$message, "\n")
    cat("  Removing corrupted file so it re-downloads next run.\n")
    file.remove(dem_file)
    NULL
  })
}

if (!is.null(dem)) {
  cat("  Computing DEM-derived indices...\n")

  # TPI: elevation minus neighborhood mean
  # Uses 11x11 window (~11km at 1km resolution)
  dem_smooth <- focal(dem, w = matrix(1, 11, 11), fun = "mean", na.rm = TRUE)
  tpi <- dem - dem_smooth
  plots_valid$TPI <- extract(tpi, plots_vect)[, 2]
  cat("  TPI (11km window):", sum(!is.na(plots_valid$TPI)), "values\n")

  # DEM elevation for plots (for comparison with FIA field elevation)
  plots_valid$DEM_ELEV <- extract(dem, plots_vect)[, 2]
  cat("  DEM_ELEV:", sum(!is.na(plots_valid$DEM_ELEV)), "values\n")

  # Terrain ruggedness (SD of elevation in neighborhood)
  dem_sd <- focal(dem, w = matrix(1, 5, 5), fun = "sd", na.rm = TRUE)
  plots_valid$TERRAIN_RUGGED <- extract(dem_sd, plots_vect)[, 2]
  cat("  TERRAIN_RUGGED:", sum(!is.na(plots_valid$TERRAIN_RUGGED)), "values\n")

  rm(dem, dem_smooth, tpi, dem_sd)
  gc(verbose = FALSE)
}

timer_stop(t_topo)
save_checkpoint("D_topo", as.data.frame(plots_valid))
}  # end if D_topo not in checkpoint


# =============================================================================
# SECTION D2: WATER BALANCE AND ADVANCED TOPOGRAPHY
#
# EarthEnv topographic indices, TerraClimate AET/PET, Koirala climatic water
# deficit/excess, and Thornthwaite bucket model soil water deficit.
# Split from basic topo to allow independent checkpointing.
# =============================================================================

if ("D_water" %in% completed_sections) {
  cat("\n\n=== D2: Water Balance — SKIPPING (already in checkpoint) ===\n")
} else {

cat("\n\n=== D2: Water Balance & Advanced Topography ===\n")
t_water <- timer_start("Water balance extraction")

# D3: EarthEnv topographic indices (Amatulli et al. 2018, ~1km resolution)
# Pre-computed SAGA-style terrain indices from MERIT DEM at ~1 km.
# These are robust to FIA coordinate fuzzing because of the coarse resolution.
# Reference: Amatulli et al. (2018) Scientific Data 5:180040
# Data: https://www.earthenv.org/topography

cat("\n  D3: EarthEnv topographic indices (~1km)...\n")
topo_dir <- file.path(ENV_DIR, "topo")
dir.create(topo_dir, recursive = TRUE, showWarnings = FALSE)

# Enable GDAL settings for remote COG reads
Sys.setenv(
  GDAL_HTTP_MAX_RETRY = "3",
  GDAL_HTTP_RETRY_DELAY = "5",
  GDAL_HTTP_TIMEOUT = "120",
  GDAL_DISABLE_READDIR_ON_OPEN = "EMPTY_DIR"
)

# EarthEnv variables (median aggregation at ~1km)
# Using median statistics for robustness
earthenv_base <- "https://data.earthenv.org/topography"
earthenv_vars <- list(
  TOPO_TWI   = list(url = paste0(earthenv_base, "/twi_1KMmd_GMTEDmd.tif"),
                     desc = "topographic wetness index"),
  TOPO_TRI   = list(url = paste0(earthenv_base, "/tri_1KMmd_GMTEDmd.tif"),
                     desc = "terrain ruggedness index"),
  TOPO_VRM   = list(url = paste0(earthenv_base, "/vrm_1KMmd_GMTEDmd.tif"),
                     desc = "vector ruggedness measure"),
  TOPO_ROUGH = list(url = paste0(earthenv_base, "/roughness_1KMmd_GMTEDmd.tif"),
                     desc = "roughness (max - min elev)"),
  TOPO_SLOPE = list(url = paste0(earthenv_base, "/slope_1KMmd_GMTEDmd.tif"),
                     desc = "slope (degrees)"),
  TOPO_TPIMD = list(url = paste0(earthenv_base, "/tpi_1KMmd_GMTEDmd.tif"),
                     desc = "topographic position index")
)

for (vname in names(earthenv_vars)) {
  ev <- earthenv_vars[[vname]]
  local_file <- file.path(topo_dir, paste0(tolower(vname), ".tif"))

  # Check if already extracted
  if (vname %in% names(plots_valid) && sum(!is.na(plots_valid[[vname]])) > nrow(plots_valid) * 0.5) {
    cat(sprintf("    %-12s already extracted, skipping\n", vname))
    next
  }

  tryCatch({
    # Use local file if pre-downloaded, otherwise read from remote COG
    if (file.exists(local_file)) {
      r <- rast(local_file)
    } else {
      r <- rast(paste0("/vsicurl/", ev$url))
    }

    # CONUS crop for efficiency if remote
    if (!file.exists(local_file)) {
      r <- crop(r, ext(-130, -64, 22, 52))
    }

    vals <- extract(r, plots_vect)[, 2]
    plots_valid[[vname]] <- vals
    n_valid <- sum(!is.na(vals))
    cat(sprintf("    %-12s %6d values (%s)\n", vname, n_valid, ev$desc))
  }, error = function(e) {
    cat(sprintf("    %-12s FAILED: %s\n", vname, substr(e$message, 1, 60)))
    plots_valid[[vname]] <<- NA_real_
  })
}


# D4: AET/PET and Water Balance
# TerraClimate (Abatzoglou et al. 2018) provides monthly AET, PET, and
# climatic water deficit (CWD) at ~4 km. These integrate climate and
# surface properties into biologically meaningful water availability indices.
#
# Alternative: CGIAR Global-AI_PET (Trabucco & Zomer 2019) provides
# mean annual PET and aridity index at ~1 km.
#
# Strategy: check for local pre-downloaded TerraClimate files first
# (from download_terraclimate_conus.r), then fall back to remote reads.

cat("\n  D4: AET/PET water balance...\n")

# TerraClimate base URL for remote fallback
# NOTE: The old URL (climate.northwestknowledge.net/TERRACLIMATE-DATA) returned 404 as of 2026.
# Data moved to THREDDS server as NetCDF files (12 monthly bands per file).
tc_base <- "http://thredds.northwestknowledge.net:8080/thredds/fileServer/TERRACLIMATE_ALL/data"

# Check for local TerraClimate directory (from download_terraclimate_conus.r)
tc_local_dir <- file.path(ENV_DIR, "terraclimate")
tc_local_files <- if (dir.exists(tc_local_dir)) {
  list.files(tc_local_dir, pattern = "\\.tif$", full.names = TRUE)
} else character(0)
if (length(tc_local_files) > 0) {
  cat("    Found", length(tc_local_files), "local TerraClimate files in", tc_local_dir, "\n")
}

# Annual AET and PET extraction
tc_annual_vars <- list(
  WATER_AET = list(
    local_annual = file.path(tc_local_dir, "tc_aet_annual.tif"),
    local_monthly = file.path(tc_local_dir, "tc_aet_monthly.tif"),
    remote = paste0("/vsicurl/", tc_base, "/TerraClimate_aet_2020.nc"),
    desc = "actual evapotranspiration (mm)"
  ),
  WATER_PET = list(
    local_annual = file.path(tc_local_dir, "tc_pet_annual.tif"),
    local_monthly = file.path(tc_local_dir, "tc_pet_monthly.tif"),
    remote = paste0("/vsicurl/", tc_base, "/TerraClimate_pet_2020.nc"),
    desc = "potential evapotranspiration (mm)"
  )
)

for (vname in names(tc_annual_vars)) {
  tc <- tc_annual_vars[[vname]]

  if (vname %in% names(plots_valid) && sum(!is.na(plots_valid[[vname]])) > nrow(plots_valid) * 0.5) {
    cat(sprintf("    %-12s already extracted, skipping\n", vname))
    next
  }

  extracted <- FALSE

  # Try 1: local pre-computed annual sum (fastest)
  if (!extracted && file.exists(tc$local_annual)) {
    tryCatch({
      r <- rast(tc$local_annual)
      vals <- extract(r, plots_vect)[, 2]
      plots_valid[[vname]] <- vals
      n_valid <- sum(!is.na(vals))
      cat(sprintf("    %-12s %6d values (LOCAL annual, %s)\n", vname, n_valid, tc$desc))
      extracted <- TRUE
    }, error = function(e) {
      cat(sprintf("    %-12s local annual read failed: %s\n", vname, substr(e$message, 1, 60)))
    })
  }

  # Try 2: local monthly file, sum 12 bands
  if (!extracted && file.exists(tc$local_monthly)) {
    tryCatch({
      r <- rast(tc$local_monthly)
      r_annual <- sum(r, na.rm = TRUE)
      vals <- extract(r_annual, plots_vect)[, 2]
      plots_valid[[vname]] <- vals
      n_valid <- sum(!is.na(vals))
      cat(sprintf("    %-12s %6d values (LOCAL monthly sum, %s)\n", vname, n_valid, tc$desc))
      extracted <- TRUE
    }, error = function(e) {
      cat(sprintf("    %-12s local monthly read failed: %s\n", vname, substr(e$message, 1, 60)))
    })
  }

  # Try 3: remote COG (slowest)
  if (!extracted) {
    tryCatch({
      r <- rast(tc$remote)
      r_annual <- sum(r, na.rm = TRUE)
      vals <- extract(r_annual, plots_vect)[, 2]
      plots_valid[[vname]] <- vals
      n_valid <- sum(!is.na(vals))
      cat(sprintf("    %-12s %6d values (REMOTE, %s)\n", vname, n_valid, tc$desc))
      extracted <- TRUE
    }, error = function(e) {
      cat(sprintf("    %-12s REMOTE FAILED: %s\n", vname, substr(e$message, 1, 60)))
      plots_valid[[vname]] <<- NA_real_
    })
  }
}

# CGIAR Global Aridity Index as fallback / supplement
# https://figshare.com/articles/dataset/Global_Aridity_Index_and_Potential_Evapotranspiration_ET0_Climate_Database_v2/7504448
cgiar_pet_file <- file.path(topo_dir, "cgiar_ai_pet_v3.tif")
if (file.exists(cgiar_pet_file) &&
    (!"WATER_PET" %in% names(plots_valid) || all(is.na(plots_valid$WATER_PET)))) {
  tryCatch({
    r <- rast(cgiar_pet_file)
    plots_valid$WATER_PET <- extract(r, plots_vect)[, 2]
    cat("    WATER_PET (CGIAR fallback):", sum(!is.na(plots_valid$WATER_PET)), "values\n")
  }, error = function(e) cat("    CGIAR PET failed:", e$message, "\n"))
}

# Derived water balance variables
if (all(c("WATER_AET", "WATER_PET") %in% names(plots_valid))) {
  # Climatic water deficit = PET - AET (mm/yr, higher = drier)
  plots_valid$WATER_DEF <- plots_valid$WATER_PET - plots_valid$WATER_AET
  # AET/PET ratio (0-1, lower = more water limited)
  plots_valid$WATER_RATIO <- ifelse(plots_valid$WATER_PET > 0,
                                     plots_valid$WATER_AET / plots_valid$WATER_PET,
                                     NA_real_)
  plots_valid$WATER_RATIO <- pmin(plots_valid$WATER_RATIO, 1.0)
  cat(sprintf("    WATER_DEF (PET-AET, mm):  Median = %.0f\n",
              median(plots_valid$WATER_DEF, na.rm = TRUE)))
  cat(sprintf("    WATER_RATIO (AET/PET):    Median = %.2f\n",
              median(plots_valid$WATER_RATIO, na.rm = TRUE)))
}

# If we have ClimateNA MAP and PET, compute aridity index
if ("CNA_MAP" %in% names(plots_valid) && "WATER_PET" %in% names(plots_valid)) {
  plots_valid$WATER_AI <- ifelse(plots_valid$WATER_PET > 0,
                                  plots_valid$CNA_MAP / plots_valid$WATER_PET,
                                  NA_real_)
  cat(sprintf("    WATER_AI (MAP/PET):       Median = %.2f\n",
              median(plots_valid$WATER_AI, na.rm = TRUE)))
}


# ---- D5: Monthly Water Balance Indices ----
#
# Two complementary approaches to water availability:
#
# (A) Koirala et al. (2021) climatic water balance:
#     Purely climatic WD/EW/AW computed from monthly PET and precipitation.
#     No soil storage required. Strong predictors of site productivity.
#       WD = sum of monthly (PET - P) in deficit months only
#       EW = sum of monthly (P - PET) in surplus months only
#       AW = EW - WD (net annual water availability)
#
# (B) Thornthwaite & Mather (1955) soil water balance (bucket model):
#     Integrates soil water holding capacity (WHC) to quantify drought
#     as experienced by trees. A site with deep, fine textured soil can
#     buffer seasonal dry spells that would stress a shallow or rocky site.
#       For each month m:
#         net = P_m - PET_m
#         if net >= 0: SM = min(WHC, SM + net)    # recharge, capped at WHC
#         if net <  0: SM = SM * exp(net / WHC)    # exponential drawdown
#         deficit_m = max(0, PET_m - P_m - (SM_prev - SM))  # unmet demand
#
# Outputs (A): WATER_WD, WATER_EW, WATER_AW
# Outputs (B): SOIL_SWD, SOIL_DEF_MO, SOIL_SM_MIN, SOIL_SM_RANGE
#
# References:
#   Koirala, A., Montes, C.R., Bullock, B.P. (2021). Forest Ecol Mgmt 479.
#   Thornthwaite, C.W. & Mather, J.R. (1955). Pub. Climatology 8(1).

cat("\n  D5: Monthly water balance indices...\n")

# --- Check for pre-computed water balance rasters ---
# If download_terraclimate_conus.r was run, it produces CONUS-wide rasters
# for Koirala WD/EW, Thornthwaite SWD, deficit months, and min SM.
# Extract from these directly (fast) instead of computing point by point.

swd_raster   <- file.path(tc_local_dir, "soil_water_deficit.tif")
wd_raster    <- file.path(tc_local_dir, "koirala_water_deficit.tif")
ew_raster    <- file.path(tc_local_dir, "koirala_excess_water.tif")
defmo_raster <- file.path(tc_local_dir, "soil_deficit_months.tif")
smmin_raster <- file.path(tc_local_dir, "soil_sm_min.tif")

use_precomputed <- all(file.exists(c(swd_raster, wd_raster, ew_raster)))

if (use_precomputed) {
  cat("    Found pre-computed water balance rasters, extracting directly...\n")

  # Koirala WD/EW/AW
  plots_valid$WATER_WD <- extract_raster(wd_raster, "WATER_WD")
  plots_valid$WATER_EW <- extract_raster(ew_raster, "WATER_EW")
  plots_valid$WATER_AW <- plots_valid$WATER_EW - plots_valid$WATER_WD
  cat(sprintf("    WATER_AW (EW - WD):       Median = %.0f mm\n",
              median(plots_valid$WATER_AW, na.rm = TRUE)))

  # Thornthwaite SWD
  plots_valid$SOIL_SWD <- extract_raster(swd_raster, "SOIL_SWD")

  if (file.exists(defmo_raster)) {
    plots_valid$SOIL_DEF_MO <- as.integer(extract_raster(defmo_raster, "SOIL_DEF_MO"))
  }
  if (file.exists(smmin_raster)) {
    plots_valid$SOIL_SM_MIN <- extract_raster(smmin_raster, "SOIL_SM_MIN")
  }

  cat("    Pre-computed water balance extraction complete.\n")

} else {

# --- Fall back to point-by-point computation from monthly rasters ---
cat("    No pre-computed rasters found, computing from monthly data...\n")

# --- Extract monthly PET and precipitation from TerraClimate ---
# TerraClimate rasters have 12 bands (Jan-Dec). We need monthly values,
# not annual sums, to run both the climatic and soil water balances.
# Check for local pre-downloaded files first (from download_terraclimate_conus.r).

tc_ppt_local <- file.path(tc_local_dir, "tc_ppt_monthly.tif")
tc_pet_local <- file.path(tc_local_dir, "tc_pet_monthly.tif")
tc_ppt_url <- paste0("/vsicurl/", tc_base, "/TerraClimate_ppt_2020.nc")
tc_pet_url <- paste0("/vsicurl/", tc_base, "/TerraClimate_pet_2020.nc")

monthly_ppt <- NULL
monthly_pet <- NULL

# Extract monthly precipitation (12 bands -> n_plots x 12 matrix)
# Try local first, then remote fallback
ppt_source <- if (file.exists(tc_ppt_local)) tc_ppt_local else tc_ppt_url
tryCatch({
  cat(sprintf("    Extracting monthly precipitation (12 bands, %s)...\n",
              if (file.exists(tc_ppt_local)) "LOCAL" else "REMOTE"))
  r_ppt <- rast(ppt_source)
  vals_ppt <- extract(r_ppt, plots_vect)
  # Columns: ID, band1..band12
  monthly_ppt <- as.matrix(vals_ppt[, -1, drop = FALSE])
  cat(sprintf("    PPT: %d plots x %d months, %d complete rows\n",
              nrow(monthly_ppt), ncol(monthly_ppt),
              sum(complete.cases(monthly_ppt))))
}, error = function(e) {
  cat("    Monthly PPT extraction FAILED:", substr(e$message, 1, 80), "\n")
})

# Extract monthly PET (12 bands -> n_plots x 12 matrix)
pet_source <- if (file.exists(tc_pet_local)) tc_pet_local else tc_pet_url
tryCatch({
  cat(sprintf("    Extracting monthly PET (12 bands, %s)...\n",
              if (file.exists(tc_pet_local)) "LOCAL" else "REMOTE"))
  r_pet <- rast(pet_source)
  vals_pet <- extract(r_pet, plots_vect)
  monthly_pet <- as.matrix(vals_pet[, -1, drop = FALSE])
  cat(sprintf("    PET: %d plots x %d months, %d complete rows\n",
              nrow(monthly_pet), ncol(monthly_pet),
              sum(complete.cases(monthly_pet))))
}, error = function(e) {
  cat("    Monthly PET extraction FAILED:", substr(e$message, 1, 80), "\n")
})


# --- (A) Koirala et al. (2021) climatic water balance indices ---
# Purely climatic WD/EW/AW: no soil storage required, computed from
# monthly PET vs. precipitation only.

if (!is.null(monthly_ppt) && !is.null(monthly_pet) &&
    ncol(monthly_ppt) == 12 && ncol(monthly_pet) == 12) {

  cat("    (A) Computing Koirala et al. (2021) water balance indices...\n")
  n <- nrow(plots_valid)

  # Monthly difference: PET - P (positive = deficit, negative = surplus)
  monthly_diff <- monthly_pet - monthly_ppt  # n x 12 matrix

  # Water Deficit: sum(PET_i - P_i) only for months where PET > P
  wd_monthly <- pmax(monthly_diff, 0)
  water_wd <- rowSums(wd_monthly, na.rm = FALSE)

  # Excess Water: sum(P_i - PET_i) only for months where P > PET
  ew_monthly <- pmax(-monthly_diff, 0)
  water_ew <- rowSums(ew_monthly, na.rm = FALSE)

  # Available Water: net balance (EW - WD)
  water_aw <- water_ew - water_wd

  plots_valid$WATER_WD <- water_wd
  plots_valid$WATER_EW <- water_ew
  plots_valid$WATER_AW <- water_aw

  n_valid <- sum(!is.na(water_wd))
  cat(sprintf("    WATER_WD (climatic water deficit, mm):    %d values, Median = %.0f\n",
              n_valid, median(water_wd, na.rm = TRUE)))
  cat(sprintf("    WATER_EW (excess water, mm):              Median = %.0f\n",
              median(water_ew, na.rm = TRUE)))
  cat(sprintf("    WATER_AW (available water = EW - WD, mm): Median = %.0f\n",
              median(water_aw, na.rm = TRUE)))
}


# --- (B) Thornthwaite bucket model (soil-mediated water balance) ---
# Requires SOIL_WHC_PAW from Section C3 Saxton-Rawls pedotransfer.

has_whc <- "SOIL_WHC_PAW" %in% names(plots_valid) &&
           sum(!is.na(plots_valid$SOIL_WHC_PAW) & plots_valid$SOIL_WHC_PAW > 0) > 100

if (!has_whc) {
  cat("    (B) SKIP: SOIL_WHC_PAW not available (run Section C3 first)\n")
} else if (!is.null(monthly_ppt) && !is.null(monthly_pet) &&
           ncol(monthly_ppt) == 12 && ncol(monthly_pet) == 12) {

    cat("    (B) Running Thornthwaite bucket model...\n")
    n <- nrow(plots_valid)
    whc <- plots_valid$SOIL_WHC_PAW  # plant available water capacity (mm)

    # Initialize output vectors
    soil_swd      <- rep(NA_real_, n)
    soil_def_mo   <- rep(NA_integer_, n)
    soil_sm_min   <- rep(NA_real_, n)
    soil_sm_range <- rep(NA_real_, n)

    # Vectorized monthly water balance
    # Process all plots simultaneously, month by month
    # Start with soil at field capacity (SM = WHC) in January
    sm <- whc  # soil moisture vector (n plots), starting at WHC

    # Replace invalid WHC with NA to propagate through
    sm[is.na(sm) | sm <= 0] <- NA_real_

    # Matrices to accumulate results
    deficit_accum <- rep(0, n)
    deficit_months <- rep(0L, n)
    sm_track <- matrix(NA_real_, nrow = n, ncol = 12)

    for (m in 1:12) {
      ppt_m <- monthly_ppt[, m]
      pet_m <- monthly_pet[, m]
      net_m <- ppt_m - pet_m

      sm_prev <- sm

      # Recharge months (net >= 0): add surplus, cap at WHC
      recharge <- !is.na(net_m) & net_m >= 0 & !is.na(sm)
      sm[recharge] <- pmin(whc[recharge], sm[recharge] + net_m[recharge])

      # Drawdown months (net < 0): exponential soil moisture depletion
      # Thornthwaite-Mather: SM = SM * exp(accumulated_loss / WHC)
      drawdown <- !is.na(net_m) & net_m < 0 & !is.na(sm) & !is.na(whc) & whc > 0
      sm[drawdown] <- sm[drawdown] * exp(net_m[drawdown] / whc[drawdown])

      # Floor at zero
      sm <- pmax(sm, 0)

      # Monthly deficit = unmet PET demand after soil moisture drawdown
      # deficit = max(0, PET - P - (SM_prev - SM))
      actual_et <- ppt_m + (sm_prev - sm)  # water actually consumed
      deficit_m <- pmax(0, pet_m - actual_et)
      deficit_m[is.na(deficit_m)] <- NA_real_

      deficit_accum <- deficit_accum + ifelse(is.na(deficit_m), 0, deficit_m)
      deficit_months <- deficit_months + ifelse(!is.na(deficit_m) & deficit_m > 0, 1L, 0L)
      sm_track[, m] <- sm
    }

    # Propagate NA for plots missing any input
    valid <- !is.na(whc) & whc > 0 & complete.cases(monthly_ppt) & complete.cases(monthly_pet)

    soil_swd[valid]      <- deficit_accum[valid]
    soil_def_mo[valid]   <- deficit_months[valid]
    soil_sm_min[valid]   <- apply(sm_track[valid, , drop = FALSE], 1, min, na.rm = TRUE)
    soil_sm_range[valid] <- apply(sm_track[valid, , drop = FALSE], 1, function(x) diff(range(x, na.rm = TRUE)))

    # Cap extreme values
    soil_swd      <- pmax(0, pmin(soil_swd, 2000))
    soil_sm_min   <- pmax(0, soil_sm_min)
    soil_sm_range <- pmax(0, soil_sm_range)

    # Assign to data frame
    plots_valid$SOIL_SWD      <- soil_swd
    plots_valid$SOIL_DEF_MO   <- soil_def_mo
    plots_valid$SOIL_SM_MIN   <- soil_sm_min
    plots_valid$SOIL_SM_RANGE <- soil_sm_range

    n_valid <- sum(!is.na(soil_swd))
    cat(sprintf("    SOIL_SWD (annual soil water deficit, mm):   %d values, Median = %.0f\n",
                n_valid, median(soil_swd, na.rm = TRUE)))
    cat(sprintf("    SOIL_DEF_MO (deficit months):               Median = %.0f\n",
                median(as.numeric(soil_def_mo), na.rm = TRUE)))
    cat(sprintf("    SOIL_SM_MIN (min monthly SM, mm):           Median = %.0f\n",
                median(soil_sm_min, na.rm = TRUE)))
    cat(sprintf("    SOIL_SM_RANGE (SM seasonal amplitude, mm):  Median = %.0f\n",
                median(soil_sm_range, na.rm = TRUE)))
    cat(sprintf("    Range of SWD: %.0f - %.0f mm\n",
                min(soil_swd, na.rm = TRUE), max(soil_swd, na.rm = TRUE)))

} else {
  cat("    (B) SKIP: Monthly TerraClimate extraction failed, cannot run bucket model\n")
}

}  # end else (fallback point-by-point computation)


timer_stop(t_water)
save_checkpoint("D_water", as.data.frame(plots_valid))
}  # end if D_water not in checkpoint


# =============================================================================
# SECTION E: GEOLOGY (USGS SGMC)
#
# The USGS State Geologic Map Compilation provides generalized lithology
# at the surface for CONUS. Bedrock type affects soil chemistry, weathering
# rate, and nutrient availability.
#
# Automated download from ScienceBase using the SGMC geodatabase shapefile
# package. The script tries three approaches:
#   1. Use any local .gdb/.shp/.gpkg already in the geology directory
#   2. Download the SGMC generalized shapefile from ScienceBase
#   3. Fall back to Macrostrat API for bedrock lithology at point locations
# =============================================================================

if ("E_geology" %in% completed_sections) {
  cat("\n\n=== E: Geology — SKIPPING (already in checkpoint) ===\n")
} else {

cat("\n\n=== E: Geology ===\n")
t_geol <- timer_start("Geology extraction")

geol_dir <- file.path(ENV_DIR, "geology")

# ---- E1: Check for existing local geology files ----
geol_files <- list.files(geol_dir, pattern = "\\.(shp|gpkg|gdb)$",
                          recursive = TRUE, full.names = TRUE)

# ---- E2: Automated download from ScienceBase if no local files ----
if (length(geol_files) == 0) {
  cat("  No local geology files found. Attempting automated download...\n")

  # The SGMC shapefiles are available from ScienceBase.
  # Item ID: 5888bf4fe4b05ccb964bab9d (note: the 9a endpoint is deprecated)
  # Direct file download for the SGMC shapefiles zip (~634 MB)

  sgmc_shp <- file.path(geol_dir, "SGMC_Geology.shp")

  sgmc_downloaded <- tryCatch({
    # Direct download URL for SGMC shapefiles from ScienceBase
    sgmc_zip <- file.path(geol_dir, "USGS_SGMC_Shapefiles.zip")
    options(timeout = 600)  # large file, generous timeout

    sgmc_urls <- c(
      "https://www.sciencebase.gov/catalog/file/get/5888bf4fe4b05ccb964bab9d?f=__disk__a0/ff/7e/a0ff7e013c776a2f4b408be5b4a3e55ed91176b7",
      "https://pubs.usgs.gov/ds/1052/SGMC_Geology.zip"
    )

    dl_ok <- FALSE
    for (sgmc_url in sgmc_urls) {
      cat("  Downloading: SGMC shapefiles from ScienceBase...\n")
      dl_ok <- safe_download(sgmc_url, sgmc_zip, "SGMC shapefiles")
      if (dl_ok && file.exists(sgmc_zip) && file.size(sgmc_zip) > 1e6) break
    }

    if (dl_ok) {
      cat("  Extracting archive...\n")
      unzip(sgmc_zip, exdir = geol_dir)
    }

    dl_ok
  }, error = function(e) {
    cat("  ScienceBase download failed:", e$message, "\n")

    # Alternate: try legacy URLs (may still work from some mirrors)
    alt_urls <- c(
      "https://pubs.usgs.gov/ds/1052/SGMC_Geology_Generalized.zip"
    )

    for (alt_url in alt_urls) {
      alt_zip <- file.path(geol_dir, basename(alt_url))
      success <- safe_download(alt_url, alt_zip, "SGMC alternate source")
      if (success) {
        cat("  Extracting archive...\n")
        tryCatch({
          unzip(alt_zip, exdir = geol_dir)
          return(TRUE)
        }, error = function(e2) cat("  Unzip failed:", e2$message, "\n"))
      }
    }

    FALSE
  })

  # Refresh file list after download attempts
  geol_files <- list.files(geol_dir, pattern = "\\.(shp|gpkg|gdb)$",
                            recursive = TRUE, full.names = TRUE)
}

# ---- E3: Extract lithology from vector geology data ----
if (length(geol_files) > 0) {
  geol_path <- geol_files[1]
  cat("  Loading geology from:", basename(geol_path), "\n")

  geol_vect <- tryCatch({
    if (grepl("\\.gdb$", geol_path)) {
      lyrs <- vector_layers(geol_path)
      cat("  GDB layers:", paste(lyrs, collapse = ", "), "\n")
      unit_lyr <- grep("unit|poly|lith", lyrs, ignore.case = TRUE, value = TRUE)[1]
      if (is.na(unit_lyr)) unit_lyr <- lyrs[1]
      vect(geol_path, layer = unit_lyr)
    } else {
      vect(geol_path)
    }
  }, error = function(e) { cat("  Load failed:", e$message, "\n"); NULL })

  if (!is.null(geol_vect)) {
    # Auto-detect lithology column
    geol_col <- intersect(
      c("GENERALIZED_LITH", "ROCKTYPE", "LITH", "UNIT_NAME",
        "GeneralLithology", "GEN_LITH", "ROCKTYPE1", "LITH72",
        "ROCKTYPE2", "Unit_Link"),
      names(geol_vect)
    )[1]

    if (!is.na(geol_col)) {
      cat("  Using column:", geol_col, "\n")
      plots_geol <- project(plots_vect, crs(geol_vect))
      geol_ext <- extract(geol_vect, plots_geol)
      plots_valid$GEOL_LITH <- geol_ext[[geol_col]][
        match(seq_len(nrow(plots_vect)), geol_ext$id.y)
      ]
      # Try alternate ID column names
      if (all(is.na(plots_valid$GEOL_LITH))) {
        id_col <- intersect(c("id.y", "ID", "id"), names(geol_ext))[1]
        if (!is.na(id_col)) {
          plots_valid$GEOL_LITH <- geol_ext[[geol_col]][
            match(seq_len(nrow(plots_vect)), geol_ext[[id_col]])
          ]
        }
      }
      cat("  Geology assigned:", sum(!is.na(plots_valid$GEOL_LITH)), "plots\n")
      if (sum(!is.na(plots_valid$GEOL_LITH)) > 0) {
        cat("  Lithology classes:\n")
        print(sort(table(plots_valid$GEOL_LITH), decreasing = TRUE)[1:min(10, length(unique(na.omit(plots_valid$GEOL_LITH))))])
      }
    } else {
      cat("  Could not identify lithology column. Available:",
          paste(names(geol_vect), collapse = ", "), "\n")
    }
    rm(geol_vect); gc(verbose = FALSE)
  }
}

# ---- E4: Macrostrat API fallback for missing geology ----
# If the SGMC download failed or geology is mostly missing, use the Macrostrat
# API which provides bedrock lithology for any lat/lon point. This is slower
# (one API call per plot) but requires no downloads at all.

geol_coverage <- if ("GEOL_LITH" %in% names(plots_valid)) {
  mean(!is.na(plots_valid$GEOL_LITH))
} else 0

if (geol_coverage < 0.5) {
  cat("\n  Geology coverage low (", round(100 * geol_coverage), "%).",
      "Querying Macrostrat API...\n")
  cat("  (This queries bedrock lithology at each plot location via REST API)\n")

  if (!requireNamespace("jsonlite", quietly = TRUE)) {
    cat("  jsonlite package not available. Skipping Macrostrat fallback.\n")
  } else {
    # Only query plots still missing geology
    missing_geol <- which(
      is.na(if ("GEOL_LITH" %in% names(plots_valid))
        plots_valid$GEOL_LITH else rep(NA, nrow(plots_valid)))
    )

    # Macrostrat is free and reliable but rate-limit to ~5 req/sec
    # For large queries, process all plots (important for CONUS coverage)
    if (length(missing_geol) > 50000) {
      cat("  Large query:", length(missing_geol), "plots.",
          "Estimated time:", round(length(missing_geol) / 5 / 60), "min\n")
    }

    cat("  Querying", length(missing_geol), "plot locations...\n")
    pb <- progress_bar(length(missing_geol))
    macro_lith <- character(length(missing_geol))

    for (j in seq_along(missing_geol)) {
      idx <- missing_geol[j]
      lat <- plots_valid$LAT[idx]
      lon <- plots_valid$LON[idx]

      macro_lith[j] <- tryCatch({
        url <- sprintf(
          "https://macrostrat.org/api/geologic_units/map?lat=%f&lng=%f&response=short",
          lat, lon
        )
        resp <- jsonlite::fromJSON(url, simplifyVector = TRUE)
        if (length(resp$success$data) > 0 && "lith" %in% names(resp$success$data)) {
          # Take the first (youngest/shallowest) unit lithology
          resp$success$data$lith[1]
        } else {
          NA_character_
        }
      }, error = function(e) NA_character_)

      # Rate limit: ~5 requests/sec to be respectful
      if (j %% 5 == 0) Sys.sleep(0.2)
      progress_update(pb, j)
    }

    # Assign Macrostrat results
    if (!("GEOL_LITH" %in% names(plots_valid))) {
      plots_valid$GEOL_LITH <- NA_character_
    }
    filled <- !is.na(macro_lith) & macro_lith != ""
    plots_valid$GEOL_LITH[missing_geol[filled]] <- macro_lith[filled]
    cat("  Macrostrat filled", sum(filled), "geology values\n")
  }
}

timer_stop(t_geol)
save_checkpoint("E_geology", as.data.frame(plots_valid))
}  # end if E_geology not in checkpoint


# =============================================================================
# SECTION F: NITROGEN DEPOSITION (NADP TDep)
# =============================================================================

if ("F_ndep" %in% completed_sections) {
  cat("\n\n=== F: Nitrogen Deposition — SKIPPING (already in checkpoint) ===\n")
} else {

cat("\n\n=== F: Nitrogen Deposition ===\n")
t_ndep <- timer_start("N deposition")

ndep_dir <- file.path(ENV_DIR, "ndep")
ndep_file <- file.path(ndep_dir, "ndep_total.tif")

if (!file.exists(ndep_file)) {
  # NADP Total N deposition GeoTIFF
  # TDep data moved from NADP to EPA CASTNET FTP in 2024
  ndep_urls <- c(
    "https://gaftp.epa.gov/castnet/tdep/CURRENT_grids/n_tw-2023.zip",
    "https://gaftp.epa.gov/castnet/tdep/CURRENT_grids/n_tw-2022.zip",
    "https://nadp.slh.wisc.edu/filelib/tdep/grids/tif/n_tw-0020_tif.zip"
  )
  ndep_zip <- file.path(ndep_dir, "ndep_download.zip")

  dl_ok <- FALSE
  for (ndep_url in ndep_urls) {
    cat("  Trying:", basename(ndep_url), "\n")
    dl_ok <- safe_download(ndep_url, ndep_zip, "NADP total N deposition")
    if (dl_ok && file.exists(ndep_zip) && file.size(ndep_zip) > 1e4) break
  }

  if (dl_ok) {
    unzip(ndep_zip, exdir = ndep_dir)
    ndep_tifs <- list.files(ndep_dir, pattern = "\\.tif$",
                             full.names = TRUE, recursive = TRUE)
    if (length(ndep_tifs) > 0) {
      file.copy(ndep_tifs[1], ndep_file)
      cat("  N deposition raster extracted\n")
    }
  }
}

if (file.exists(ndep_file)) {
  plots_valid$NDEP <- extract_raster(ndep_file, "NDEP")
} else {
  cat("  N deposition not available\n")
}

timer_stop(t_ndep)
save_checkpoint("F_ndep", as.data.frame(plots_valid))
}  # end if F_ndep not in checkpoint


# =============================================================================
# SECTION G: EPA LEVEL III ECOREGIONS
# =============================================================================

if ("G_ecoregion" %in% completed_sections) {
  cat("\n\n=== G: EPA L3 Ecoregions — SKIPPING (already in checkpoint) ===\n")
} else {

cat("\n\n=== G: EPA L3 Ecoregions ===\n")
gc(verbose = FALSE)  # free memory before loading large shapefile
t_eco <- timer_start("Ecoregion overlay")

# Define ecoregion shapefile path and download if needed
eco_dir <- file.path(ENV_DIR, "ecoregions")
dir.create(eco_dir, showWarnings = FALSE, recursive = TRUE)

# Look for any existing ecoregion shapefile
eco_shp_files <- list.files(eco_dir, pattern = "us_eco_l3.*\\.shp$",
                             full.names = TRUE, recursive = TRUE)
ECO_SHP <- if (length(eco_shp_files) > 0) eco_shp_files[1] else
  file.path(eco_dir, "us_eco_l3.shp")

# Download if not present
if (!file.exists(ECO_SHP)) {
  cat("  Downloading EPA L3 ecoregions shapefile...\n")
  eco_zip <- file.path(eco_dir, "us_eco_l3.zip")
  eco_urls <- c(
    "https://gaftp.epa.gov/EPADataCommons/ORD/Ecoregions/us/us_eco_l3.zip",
    "https://dmap-data-commons-ow.s3.amazonaws.com/ORD/Ecoregions/us/us_eco_l3.zip"
  )
  options(timeout = 300)
  dl_ok <- FALSE
  for (eco_url in eco_urls) {
    dl_ok <- safe_download(eco_url, eco_zip, "EPA L3 ecoregions")
    if (dl_ok && file.exists(eco_zip) && file.size(eco_zip) > 1e5) break
  }
  if (dl_ok) {
    unzip(eco_zip, exdir = eco_dir)
    eco_shp_files <- list.files(eco_dir, pattern = "us_eco_l3.*\\.shp$",
                                 full.names = TRUE, recursive = TRUE)
    if (length(eco_shp_files) > 0) ECO_SHP <- eco_shp_files[1]
  }
}

tryCatch({
  if (file.exists(ECO_SHP)) {
    eco_vect <- vect(ECO_SHP)
    plots_proj <- project(plots_vect, crs(eco_vect))
    eco_ext <- extract(eco_vect, plots_proj)

    eco_code <- intersect(c("NA_L3CODE", "US_L3CODE", "L3_KEY"), names(eco_vect))[1]
    eco_name <- intersect(c("NA_L3NAME", "US_L3NAME", "L3_NAME"), names(eco_vect))[1]

    if (!is.na(eco_code)) {
      plots_valid$EPA_L3_CODE <- eco_ext[[eco_code]][
        match(seq_len(nrow(plots_vect)), eco_ext$id.y)
      ]
      # Try alternate ID column
      if (all(is.na(plots_valid$EPA_L3_CODE))) {
        id_col <- intersect(c("id.y", "ID", "id"), names(eco_ext))[1]
        if (!is.na(id_col)) {
          plots_valid$EPA_L3_CODE <- eco_ext[[eco_code]][
            match(seq_len(nrow(plots_vect)), eco_ext[[id_col]])
          ]
        }
      }
    }
    if (!is.na(eco_name)) {
      plots_valid$EPA_L3_NAME <- eco_ext[[eco_name]][
        match(seq_len(nrow(plots_vect)), eco_ext$id.y)
      ]
    }

    cat("  EPA L3 assigned:", sum(!is.na(plots_valid$EPA_L3_CODE)), "plots\n")
    rm(eco_vect, plots_proj, eco_ext); gc(verbose = FALSE)
  } else {
    cat("  EPA L3 shapefile not found. Download may have failed.\n")
    # Use existing EPA_L3_code from BLUP data (standardize to uppercase)
    if ("EPA_L3_code" %in% names(plots_valid)) {
      plots_valid$EPA_L3_CODE <- plots_valid$EPA_L3_code
      plots_valid$EPA_L3_code <- NULL
      cat("  Using EPA_L3_code from BLUP data (renamed to EPA_L3_CODE)\n")
    }
  }
}, error = function(e) {
  cat("  ERROR in ecoregion overlay:", e$message, "\n")
  cat("  Continuing without ecoregion data.\n")
  if ("EPA_L3_code" %in% names(plots_valid)) {
    plots_valid$EPA_L3_CODE <<- plots_valid$EPA_L3_code
    plots_valid$EPA_L3_code <<- NULL
  }
})

timer_stop(t_eco)
save_checkpoint("G_ecoregion", as.data.frame(plots_valid))
}  # end if G_ecoregion not in checkpoint

# Remove checkpoint file since we completed all sections
if (file.exists(checkpoint_file)) {
  file.remove(checkpoint_file)
  cat("  [Checkpoint file removed - all sections complete]\n")
}


# =============================================================================
# PREDICTOR INVENTORY AND QUALITY REPORT
# =============================================================================

cat("\n\n=== Predictor Inventory ===\n")

# Identify all environmental columns
env_cols <- grep(
  "^CNA_|^SOIL_|^NDEP|^HLI|^TPI|^DEM_|^ELEV_m|^SLOPE_pct|^ASPECT_|^TERRAIN_|^TOPO_|^WATER_|^EPA_L3_CODE|^GEOL_|^LAT$|^LON$",
  names(plots_valid), value = TRUE
)

cat(sprintf("\n  %-30s %8s  %8s  %12s  %12s\n",
            "Variable", "N valid", "Pct", "Min", "Max"))
cat(sprintf("  %s\n", strrep("-", 80)))

for (v in env_cols) {
  vals <- plots_valid[[v]]
  if (is.numeric(vals)) {
    n_valid <- sum(!is.na(vals))
    cat(sprintf("  %-30s %8d  %6.1f%%  %12.2f  %12.2f\n",
                v, n_valid, 100 * n_valid / nrow(plots_valid),
                min(vals, na.rm = TRUE), max(vals, na.rm = TRUE)))
  } else {
    n_valid <- sum(!is.na(vals) & vals != "")
    cat(sprintf("  %-30s %8d  %6.1f%%  (categorical, %d levels)\n",
                v, n_valid, 100 * n_valid / nrow(plots_valid),
                length(unique(na.omit(vals)))))
  }
}

cat("\nTotal predictors:", length(env_cols), "\n")
cat("Predictors with >50% coverage:",
    sum(sapply(env_cols, function(v) mean(!is.na(plots_valid[[v]])) > 0.5)), "\n")
cat("Predictors with >90% coverage:",
    sum(sapply(env_cols, function(v) mean(!is.na(plots_valid[[v]])) > 0.9)), "\n")


# =============================================================================
# SAVE
# =============================================================================

cat("\n\n=== Saving ===\n")

# Standardize column names (ensure consistent EPA_L3_CODE uppercase)
if ("EPA_L3_code" %in% names(plots_valid) && !"EPA_L3_CODE" %in% names(plots_valid)) {
  plots_valid$EPA_L3_CODE <- plots_valid$EPA_L3_code
  plots_valid$EPA_L3_code <- NULL
}

# Convert back to regular data frame (drop SpatVector attributes)
plots_out <- as.data.frame(plots_valid)

checkpoint_save(plots_out, file.path(RESULT_DIR, "plots_with_environment.rds"))
write.csv(plots_out, file.path(RESULT_DIR, "plots_with_environment.csv"),
          row.names = FALSE)

cat("Saved:", nrow(plots_out), "plots x", ncol(plots_out), "columns\n")

wall_total <- timer_stop(t_total)
status_update(WORK_DIR, "Stage3_Env", "COMPLETE",
              sprintf("%d plots, %d env vars, %d with >50%% coverage",
                      nrow(plots_out), length(env_cols),
                      sum(sapply(env_cols, function(v)
                        mean(!is.na(plots_out[[v]])) > 0.5))),
              wall_min = wall_total)

cat("\n=== Stage 3 complete. Ready for Stage 4 (RF modeling + mapping). ===\n")
