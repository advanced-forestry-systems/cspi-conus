###############################################################################
# Data Preparation Module (v4)
#
# Changes from v3:
#   - EPA Level III ecoregion extraction via spatial overlay (terra)
#   - Forest type (FORTYPCD) grouping for species random effects
#   - Crossed random effects prep: ForType + EcoL3 + Plot
###############################################################################

library(dplyr)
library(ggplot2)
library(terra)

# All paths and constants come from config.r (sourced by the calling script).
# Guard: if running standalone, source config.r from the same directory.
if (!exists("BASE_DIR")) {
  source(file.path(dirname(sys.frame(1)$ofile), "config.r"))
}

t_total <- timer_start("Phase 0: Data preparation")


# ============================================================================
# STEP 1: LOAD SUBPLOT DATA + DEDUPLICATE
# ============================================================================

t1 <- timer_start("Load subplot CSV + deduplicate")
subp <- read.csv(SUBP_FILE, stringsAsFactors = FALSE)
cat("Raw subplot data:", nrow(subp), "rows x", ncol(subp), "cols\n")

required <- c("STATECD", "UNITCD", "COUNTYCD", "PLOT", "SUBP", "INVYR",
              "AGB.mt.ha", "TOPHT", "SDI")
missing <- setdiff(required, names(subp))
if (length(missing) > 0) stop("Missing columns: ", paste(missing, collapse = ", "))

# ---- Deduplicate ----
# Unique observation = STATECD + UNITCD + COUNTYCD + PLOT + SUBP + INVYR
n_raw <- nrow(subp)
subp <- subp %>%
  distinct(STATECD, UNITCD, COUNTYCD, PLOT, SUBP, INVYR, .keep_all = TRUE)
n_deduped <- nrow(subp)
n_dupes <- n_raw - n_deduped
cat("Duplicates removed:", n_dupes, "(", round(100 * n_dupes / n_raw, 2), "%)\n")
cat("Unique observations:", n_deduped, "\n")

# ---- Convert units ----
# Drop the imperial AGB column first (avoid name collision with AGB.mt.ha rename)
if ("AGB" %in% names(subp)) {
  subp <- subp %>% select(-AGB)
  cat("Dropped imperial AGB column\n")
}
subp <- subp %>%
  rename(AGB = AGB.mt.ha) %>%
  mutate(
    TOPHT   = TOPHT * 0.3048,        # ft -> m
    SDI     = SDI * 2.47,             # imperial -> metric
    PlotID  = paste(STATECD, UNITCD, COUNTYCD, PLOT, sep = "_")
  )

# ---- Report data quality ----
cat("\nData quality report:\n")
cat("  AGB NAs:", sum(is.na(subp$AGB)), "\n")
cat("  AGB zeros:", sum(subp$AGB == 0, na.rm = TRUE), "\n")
cat("  AGB negative:", sum(subp$AGB < 0, na.rm = TRUE), "\n")
cat("  TOPHT NAs:", sum(is.na(subp$TOPHT)), "\n")
cat("  TOPHT zeros:", sum(subp$TOPHT == 0, na.rm = TRUE), "\n")
cat("  SDI NAs:", sum(is.na(subp$SDI)), "\n")
cat("  SDI zeros:", sum(subp$SDI == 0, na.rm = TRUE), "\n")
cat("  SDI Inf:", sum(is.infinite(subp$SDI)), "\n")

cat("\nAGB (Mg/ha):\n"); print(summary(subp$AGB))
cat("TOPHT (m):\n"); print(summary(subp$TOPHT))
cat("SDI (metric):\n"); print(summary(subp$SDI))
cat("Unique locations:", n_distinct(subp$PlotID), "\n")
cat("Unique location x year:", nrow(distinct(subp, PlotID, INVYR)), "\n")
timer_stop(t1)


# ============================================================================
# STEP 2: JOIN PLOT TABLE
# ============================================================================

t2 <- timer_start("Load PLOT table + join")
plt <- read.csv(PLOT_FILE, stringsAsFactors = FALSE)
cat("PLOT data:", nrow(plt), "rows x", ncol(plt), "cols\n")

# Deduplicate PLOT table too
plt_n_raw <- nrow(plt)
plt <- plt %>%
  distinct(STATECD, UNITCD, COUNTYCD, PLOT, INVYR, .keep_all = TRUE)
cat("PLOT duplicates removed:", plt_n_raw - nrow(plt), "\n")

# Avoid column collisions
subp_existing <- names(subp)
join_keys <- c("STATECD", "UNITCD", "COUNTYCD", "PLOT", "INVYR")
plt_want <- c(join_keys, "CN", "LAT", "LON", "ELEV", "SLOPE", "ASPECT",
              "ECOSUBCD", "FORTYPCD", "FORTYPGRPCD")
plt_safe <- union(join_keys, setdiff(intersect(plt_want, names(plt)), subp_existing))

plt_sub <- plt[, intersect(plt_safe, names(plt))]

n_before <- nrow(subp)
dat <- subp %>% left_join(plt_sub, by = join_keys)

# Check for row multiplication (should not happen after dedup)
if (nrow(dat) > n_before) {
  cat("WARNING: Join created", nrow(dat) - n_before, "extra rows!\n")
  cat("This means PLOT table has duplicate keys. Deduplicating result.\n")
  dat <- dat %>% distinct(STATECD, UNITCD, COUNTYCD, PLOT, SUBP, INVYR, .keep_all = TRUE)
  cat("After dedup:", nrow(dat), "rows\n")
}

cat("Join:", n_before, "->", nrow(dat), "rows\n")
cat("With coordinates:", sum(!is.na(dat$LAT)), "/", nrow(dat), "\n")
timer_stop(t2)
checkpoint_save(dat, file.path(WORK_DIR, "checkpoint_step2.rds"))


# ============================================================================
# STEP 2b: JOIN COND TABLE FOR FORTYPCD
#
# FORTYPCD (forest type code) lives on the COND (condition) table in FIA,
# not on the PLOT table. We join on the plot keys + INVYR and take the
# dominant condition (CONDID = 1) to get the primary forest type.
# ============================================================================

t2b <- timer_start("Load COND table + join FORTYPCD")

if (exists("COND_FILE") && file.exists(COND_FILE)) {
  # Only read the columns we need (COND table can be very large)
  cond_header <- names(read.csv(COND_FILE, nrows = 0))

  if ("FORTYPCD" %in% cond_header) {
    cond_want <- c("STATECD", "UNITCD", "COUNTYCD", "PLOT", "INVYR", "CONDID", "FORTYPCD")
    cond_cols_idx <- which(cond_header %in% cond_want)

    # Set colClasses to only read needed columns (NULL skips others)
    col_classes <- rep("NULL", length(cond_header))
    col_classes[cond_cols_idx] <- NA  # NA = auto-detect type
    cond <- read.csv(COND_FILE, colClasses = col_classes, stringsAsFactors = FALSE)
    cat("COND data:", nrow(cond), "rows\n")

    # Take dominant condition (CONDID = 1) for each plot-year
    if ("CONDID" %in% names(cond)) {
      cond <- cond %>% filter(CONDID == 1)
      cat("After filtering CONDID=1:", nrow(cond), "rows\n")
    }

    # Deduplicate
    cond <- cond %>%
      distinct(STATECD, UNITCD, COUNTYCD, PLOT, INVYR, .keep_all = TRUE)

    # Join to main data
    cond_join <- cond %>% select(STATECD, UNITCD, COUNTYCD, PLOT, INVYR, FORTYPCD)

    # Avoid collision if FORTYPCD already exists
    if ("FORTYPCD" %in% names(dat)) {
      dat <- dat %>% select(-FORTYPCD)
    }

    n_before_cond <- nrow(dat)
    dat <- dat %>% left_join(cond_join, by = c("STATECD", "UNITCD", "COUNTYCD", "PLOT", "INVYR"))

    # Guard against row multiplication
    if (nrow(dat) > n_before_cond) {
      cat("WARNING: COND join created", nrow(dat) - n_before_cond, "extra rows! Deduplicating.\n")
      dat <- dat %>% distinct(STATECD, UNITCD, COUNTYCD, PLOT, SUBP, INVYR, .keep_all = TRUE)
    }

    cat("FORTYPCD assigned:", sum(!is.na(dat$FORTYPCD) & dat$FORTYPCD > 0), "/", nrow(dat), "\n")
    cat("FORTYPCD unique codes:", n_distinct(dat$FORTYPCD[!is.na(dat$FORTYPCD) & dat$FORTYPCD > 0]), "\n")

    rm(cond, cond_join)
    gc(verbose = FALSE)
  } else {
    cat("WARNING: FORTYPCD not found in COND table columns.\n")
    cat("  Available:", paste(head(cond_header, 20), collapse = ", "), "...\n")
  }
} else {
  cat("NOTE: COND file not found. Forest type will be derived from PLOT table if available.\n")
}

timer_stop(t2b)


# ============================================================================
# STEP 3: JOIN SDImax + COMPUTE RD
# ============================================================================

t3 <- timer_start("SDImax join + RD")
sdimax <- read.csv(SDIMAX_FILE, stringsAsFactors = FALSE)
cat("SDImax data:", nrow(sdimax), "rows\n")
cat("SDImax columns:", paste(names(sdimax), collapse = ", "), "\n")

# SDImax value column is SDImax.mean in brms.SDImax.1-27-24.csv
if (!"SDImax.mean" %in% names(sdimax)) {
  stop("Expected column 'SDImax.mean' not found in SDImax file.\n",
       "Available columns: ", paste(names(sdimax), collapse = ", "))
}
sdimax <- sdimax %>% rename(SDIMAX = SDImax.mean)
cat("SDImax summary:\n"); print(summary(sdimax$SDIMAX))

# Join on STATECD + UNITCD + COUNTYCD + PLOT
sdimax_keys <- c("STATECD", "UNITCD", "COUNTYCD", "PLOT")
missing_keys <- setdiff(sdimax_keys, names(sdimax))
if (length(missing_keys) > 0) {
  stop("SDImax file missing join keys: ", paste(missing_keys, collapse = ", "))
}
missing_in_dat <- setdiff(sdimax_keys, names(dat))
if (length(missing_in_dat) > 0) {
  stop("Subplot data missing join keys: ", paste(missing_in_dat, collapse = ", "))
}

sdimax_sub <- sdimax[, c(sdimax_keys, "SDIMAX")] %>%
  distinct(STATECD, UNITCD, COUNTYCD, PLOT, .keep_all = TRUE)
cat("Unique SDImax records:", nrow(sdimax_sub), "\n")

n_before <- nrow(dat)
dat <- dat %>% left_join(sdimax_sub, by = sdimax_keys)

# Guard against row multiplication
if (nrow(dat) > n_before) {
  cat("WARNING: SDImax join created", nrow(dat) - n_before, "extra rows! Deduplicating.\n")
  dat <- dat %>% distinct(STATECD, UNITCD, COUNTYCD, PLOT, SUBP, INVYR, .keep_all = TRUE)
}

# Compute RD with guards
dat <- dat %>%
  mutate(
    RD = ifelse(is.na(SDIMAX) | SDIMAX <= 0 | is.na(SDI), NA_real_, SDI / SDIMAX),
    RD = ifelse(is.infinite(RD), NA_real_, RD)
  )

cat("SDImax matched:", sum(!is.na(dat$SDIMAX)), "/", nrow(dat), "\n")
cat("RD computed:", sum(!is.na(dat$RD)), "/", nrow(dat), "\n")
cat("RD:\n"); print(summary(dat$RD))
timer_stop(t3)
checkpoint_save(dat, file.path(WORK_DIR, "checkpoint_step3.rds"))


# ============================================================================
# STEP 4: FILTER AND SCALE
# ============================================================================

t4 <- timer_start("Filter + scale")
n_before <- nrow(dat)

# Track what gets removed and why
filter_log <- data.frame(
  reason = c("AGB missing or <= 0", "TOPHT missing or <= 2m",
             "RD missing", "RD out of range (0.05-2.0)",
             "Coordinates missing"),
  removed = c(
    sum(is.na(dat$AGB) | dat$AGB <= 0),
    sum(is.na(dat$TOPHT) | dat$TOPHT <= 2, na.rm = TRUE),
    sum(is.na(dat$RD)),
    sum(!is.na(dat$RD) & (dat$RD <= 0.05 | dat$RD >= 2.0)),
    sum(is.na(dat$LAT) | is.na(dat$LON))
  )
)
cat("\nFilter reasons (may overlap):\n")
print(filter_log)

dat <- dat %>%
  filter(
    !is.na(AGB) & AGB > 0,
    !is.na(TOPHT) & TOPHT > 2,
    !is.na(RD) & RD > 0.05 & RD < 2.0,
    !is.na(LAT) & !is.na(LON)
  )

cat("\nFiltered:", n_before, "->", nrow(dat), "observations\n")
cat("Removed:", n_before - nrow(dat), "(", round(100*(n_before-nrow(dat))/n_before, 1), "%)\n")
cat("Unique locations:", n_distinct(dat$PlotID), "\n")

# Scale
# AGB is scaled by 100 for optimizer stability (Mg/ha -> single digits)
# TopHt is kept in natural meters AND also scaled for legacy compatibility
# Stan models should use TopHt_m (meters) for better k identifiability
dat <- dat %>%
  mutate(
    AGB_s   = AGB / agb_scale,
    TopHt_s = TOPHT / ht_scale,
    TopHt_m = TOPHT,           # meters, unscaled (preferred for Stan)
    PlotID  = factor(PlotID)
  )

cat("Scaled AGB_s:\n"); print(summary(dat$AGB_s))
cat("Scaled TopHt_s:\n"); print(summary(dat$TopHt_s))
cat("TopHt_m (meters):\n"); print(summary(dat$TopHt_m))

# ---- EPA Level III Ecoregion extraction ----
# Spatial overlay of plot coordinates onto EPA L3 ecoregion polygons.
# This captures broad biogeographic variation (~85 ecoregions in CONUS).
t_eco <- timer_start("EPA L3 ecoregion extraction")

if (file.exists(ECO_SHP)) {
  eco_vect <- vect(ECO_SHP)
  plots_vect <- vect(
    dat %>% distinct(PlotID, .keep_all = TRUE) %>% select(PlotID, LAT, LON),
    geom = c("LON", "LAT"), crs = "EPSG:4326"
  )
  plots_proj <- project(plots_vect, crs(eco_vect))
  eco_ext <- extract(eco_vect, plots_proj)

  # Auto detect the L3 code column
  eco_code_col <- intersect(c("NA_L3CODE", "US_L3CODE", "L3_KEY"), names(eco_vect))[1]
  if (!is.na(eco_code_col)) {
    eco_lookup <- data.frame(
      PlotID = plots_vect$PlotID,
      EPA_L3 = eco_ext[[eco_code_col]][match(seq_len(nrow(plots_vect)), eco_ext$id)]
    )
    dat <- dat %>% left_join(eco_lookup, by = "PlotID")
    cat("EPA L3 assigned:", sum(!is.na(dat$EPA_L3)), "/", nrow(dat), "\n")
  } else {
    cat("WARNING: Could not find L3 code column in ecoregion shapefile.\n")
    cat("  Available columns:", paste(names(eco_vect), collapse = ", "), "\n")
    dat$EPA_L3 <- NA_character_
  }

  # Clean up terra objects
  rm(eco_vect, plots_vect, plots_proj, eco_ext, eco_lookup)
  gc(verbose = FALSE)
} else {
  cat("WARNING: EPA L3 shapefile not found at", ECO_SHP, "\n")
  dat$EPA_L3 <- NA_character_
}

# Handle missing ecoregion assignments
dat$EPA_L3[is.na(dat$EPA_L3)] <- "UNKNOWN"

# Merge rare ecoregions (< 100 obs) into OTHER
eco_tab <- table(dat$EPA_L3)
cat("\nEPA L3 ecoregions:", length(eco_tab), "unique\n")
small_eco <- names(eco_tab[eco_tab < 100])
if (length(small_eco) > 0) {
  cat("Merging", length(small_eco), "small ecoregions (< 100 obs) into OTHER\n")
  dat$EPA_L3[dat$EPA_L3 %in% small_eco] <- "OTHER"
}
dat$EPA_L3 <- factor(dat$EPA_L3)
cat("Final EPA L3 levels:", nlevels(dat$EPA_L3), "\n")

timer_stop(t_eco)


# ---- Forest type grouping ----
# Strategy: use FORTYPGRPCD (forest type group, ~30 categories) as the primary
# grouping. This provides meaningful species composition groups with adequate
# sample sizes. FORTYPCD (3-digit, ~180 codes) is retained for reference but
# many individual types have too few observations for stable random effects.
#
# FORTYPGRPCD codes (FIA documentation):
#   10=White/red/jack pine, 12=Spruce/fir, 16=Loblolly/shortleaf pine,
#   17=Longleaf/slash pine, 18=Other eastern softwoods, 19=California mixed conifer,
#   20=Douglas fir, 22=Ponderosa pine, 24=Western white pine, 26=Fir/spruce/mountain hemlock,
#   27=Hemlock/Sitka spruce, 28=Western larch, 29=Other western softwoods,
#   36=Other hardwoods, 37=Tropical hardwoods, 38=Exotic hardwoods,
#   39=Oak/pine, 40=Oak/hickory, 42=Oak/gum/cypress, 43=Elm/ash/cottonwood,
#   46=Aspen/birch, 47=Maple/beech/birch, 48=Other northern hardwoods,
#   50=Exotic softwoods, 51=Woodland hardwoods, 52=Woodland softwoods,
#   70=Nonstocked, 99=Unknown
#
# If FORTYPGRPCD is not available, fall back to FORTYPCD collapsed to group level.

has_grpcd <- "FORTYPGRPCD" %in% names(dat)
has_typcd <- "FORTYPCD" %in% names(dat)

if (has_grpcd || has_typcd) {
  if (has_grpcd) {
    cat("\nUsing FORTYPGRPCD for forest type grouping\n")
    dat$FT_GROUP <- dat$FORTYPGRPCD
  } else {
    # Derive forest type group from FORTYPCD using the FIA lookup:
    # FORTYPCD series -> FORTYPGRPCD mapping
    # 100-199: softwood types (White/red/jack pine=100, Spruce/fir=120, Longleaf/slash=140, etc.)
    # 200-299: western softwoods (Douglas-fir=200, Ponderosa=220, etc.)
    # 300-399: other softwoods
    # 400-499: oak/pine and oak types
    # 500-599: oak/hickory types
    # 600-699: bottomland hardwoods (oak/gum/cypress, elm/ash/cottonwood)
    # 700-799: northern hardwoods (maple/beech/birch, aspen/birch)
    # 800-899: boreal (spruce/fir types in some state coding)
    # 900-999: tropical, exotic, nonstocked, woodland
    #
    # Use the hundred-series (FORTYPCD %/% 100) as a broad species composition group
    # This gives ~10 major groups, each with substantial sample size
    cat("\nFORTYPGRPCD not found; grouping by FORTYPCD hundred-series\n")
    dat$FT_GROUP <- (dat$FORTYPCD %/% 100) * 100
  }

  # Handle missing/nonstocked
  dat$FT_GROUP[is.na(dat$FT_GROUP) | dat$FT_GROUP == 0] <- 999

  # Also retain raw FORTYPCD for reference
  if (has_typcd) {
    dat$FORTYPCD[is.na(dat$FORTYPCD) | dat$FORTYPCD == 0] <- 999
  }

  ft_tab <- table(dat$FT_GROUP)
  cat("Forest type groups:", length(ft_tab), "unique\n")
  cat("Distribution:\n")
  print(sort(ft_tab, decreasing = TRUE))

  # Only merge truly tiny groups (< 50 obs) into 999
  small_ft <- names(ft_tab[ft_tab < 50])
  if (length(small_ft) > 0) {
    cat("Merging", length(small_ft), "small groups (< 50 obs) into 999\n")
    dat$FT_GROUP[dat$FT_GROUP %in% as.integer(small_ft)] <- 999
  }

  dat$ForType <- factor(dat$FT_GROUP)
  cat("Final forest type group levels:", nlevels(dat$ForType), "\n")
  cat("Top 10 forest type groups by count:\n")
  print(head(sort(table(dat$ForType), decreasing = TRUE), 10))
} else {
  cat("WARNING: Neither FORTYPGRPCD nor FORTYPCD found in data.\n")
  dat$ForType <- factor(rep(999, nrow(dat)))
}

# Final sanity check: no NAs or Infs in scaled columns
stopifnot(!any(is.na(dat$AGB_s)))
stopifnot(!any(is.na(dat$TopHt_s)))
stopifnot(!any(is.na(dat$RD)))
stopifnot(!any(is.infinite(dat$AGB_s)))
stopifnot(!any(is.infinite(dat$TopHt_s)))
stopifnot(!any(is.infinite(dat$RD)))
cat("Sanity check: no NAs or Infs in modeling columns. PASS\n")

# Remeasurement summary
remeas <- dat %>%
  group_by(PlotID) %>%
  summarize(n_meas = n_distinct(INVYR), n_subp = n(), .groups = "drop")
cat("\nMeasurements per location:\n"); print(table(remeas$n_meas))

timer_stop(t4)


# ============================================================================
# STEP 5: SAVE
# ============================================================================

t5 <- timer_start("Save prepared data")
saveRDS(dat, file.path(WORK_DIR, "dat_prepared.rds"))
cat("Saved:", file.path(WORK_DIR, "dat_prepared.rds"), "\n")
cat("  ", nrow(dat), "obs,", n_distinct(dat$PlotID), "plots\n")
cat("  File size:", round(file.size(file.path(WORK_DIR, "dat_prepared.rds")) / 1e6, 1), "MB\n")

saveRDS(list(agb_scale = agb_scale, ht_scale = ht_scale,
             agb_units = "Mg/ha", ht_units = "m",
             rd_full_stocking = 0.60),
        file.path(WORK_DIR, "scale_constants.rds"))
timer_stop(t5)


# ============================================================================
# DIAGNOSTIC PLOTS
# ============================================================================

samp <- dat[sample(nrow(dat), min(nrow(dat), 200000)), ]
p1 <- ggplot(samp, aes(x = TOPHT, y = AGB)) +
  geom_point(alpha = 0.02, size = 0.3) +
  geom_smooth(method = "loess", se = FALSE, color = "red", linewidth = 0.8) +
  facet_wrap(~cut(RD, breaks = c(0, 0.25, 0.40, 0.55, 0.70, 2.0),
                  labels = c("RD<0.25","0.25-0.40","0.40-0.55","0.55-0.70","RD>0.70")),
             nrow = 1) +
  labs(x = "Top Height (m)", y = "AGB (Mg/ha)",
       title = "AGB vs Top Height by Relative Density Class") +
  theme_minimal(base_size = 11)
ggsave(file.path(RESULT_DIR, "phase0_diagnostic.png"), p1,
       width = 16, height = 5, dpi = 150)

wall_total <- timer_stop(t_total)
status_update(WORK_DIR, "Phase0", "COMPLETE",
              sprintf("%d obs, %d plots, %d dupes removed",
                      nrow(dat), n_distinct(dat$PlotID), n_dupes),
              wall_min = wall_total)

cat("\n=== Phase 0 complete. Ready for Phase 1. ===\n")
