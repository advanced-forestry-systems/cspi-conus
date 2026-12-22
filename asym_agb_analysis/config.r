###############################################################################
# config.r — Central configuration for the Asymptotic AGB Pipeline
#
# EDIT THIS FILE ONCE when moving between systems (UMaine, OSC, local).
# Every other script sources this file; no other file has hardcoded paths.
###############################################################################


# ============================================================================
# SYSTEM PATHS — Edit these for your HPC
# ============================================================================

# Base directory containing the R scripts and source CSV files
BASE_DIR <- "/users/PUOM0008/crsfaaron/FIA"

# SDImax file (may be outside BASE_DIR)
SDIMAX_FILE <- "/users/PUOM0008/crsfaaron/SDImax/brms.SDImax.1-27-24.csv"

# EPA Level III ecoregion shapefile (used in Phase 5)
ECO_SHP <- "/users/PUOM0008/crsfaaron/SiteIndex/NA_Eco_L3_WGS84.shp"


# ============================================================================
# DERIVED PATHS — Do not edit unless you change directory structure
# ============================================================================

WORK_DIR    <- file.path(BASE_DIR, "asym_agb_analysis")
MODEL_DIR   <- file.path(WORK_DIR, "models")
RESULT_DIR  <- file.path(WORK_DIR, "results")
ENV_DIR     <- file.path(WORK_DIR, "environmental_data")

SUBP_FILE   <- file.path(BASE_DIR, "GRM.SUBP.2-24-25.csv")
PLOT_FILE   <- file.path(BASE_DIR, "ENTIRE_PLOT.csv")
COND_FILE   <- file.path(BASE_DIR, "ENTIRE_COND.csv")


# ============================================================================
# SCALING CONSTANTS
# ============================================================================

agb_scale  <- 100       # Mg/ha -> single digits for optimizer
ht_scale   <- 30        # m -> 0-1 range
agb_units  <- "Mg/ha"
ht_units   <- "m"
RD_FULL_STOCKING <- 0.60


# ============================================================================
# HPC SETTINGS
# ============================================================================

# Slurm account/project (required on OSC; leave blank if not needed)
SLURM_ACCOUNT <- "PUOM0008"

# Target HPC: OSC Cardinal — cpu partition: 96 cores, ~464 GB RAM, 7-day limit
# reduce_sum in Stan uses STAN_NUM_THREADS = SLURM_CPUS_PER_TASK
# --mem=0 requests all available memory on the node
HPC_CORES <- 96
HPC_MEM_GB <- 464
HPC_HOURS <- 168

# Module load commands (adjust versions for your system)
# OSC Pitzer example: module load R/4.4.0 gnu/12.4.0 gdal/3.7.3
# UMaine example:     module load gcc/12.3.0 R/4.4.0 gdal/3.7.3
MODULE_LOADS <- c(
  "module load gcc/12.3.0",
  "module load R/4.4.0",
  "module load gdal/3.7.3",
  "module load proj/9.2.1",
  "module load geos/3.12.0"
)


# ============================================================================
# ENSURE DIRECTORIES EXIST
# ============================================================================

for (d in c(WORK_DIR, MODEL_DIR, RESULT_DIR, ENV_DIR,
            file.path(WORK_DIR, "logs"), file.path(WORK_DIR, "slurm"),
            file.path(WORK_DIR, "data_splits"))) {
  dir.create(d, showWarnings = FALSE, recursive = TRUE)
}


# ============================================================================
# SOURCE UTILITIES
# ============================================================================

source(file.path(BASE_DIR, "utils_progress.r"))

cat("Config loaded. BASE_DIR =", BASE_DIR, "\n")
