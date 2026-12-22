#!/usr/bin/env Rscript
# =============================================================================
# Stage 6: Three-Approach BGI Comparison
# Author: A. Weiskittel
# Date: 2026-03-28
# Description: Compares three BGI (Biomass Growth Index) formulations as
#   response variables for random forest site productivity models:
#   A) AGB Logistic (analytical solution)
#   B) AGB Chapman-Richards (iterative annualization via vectorized RK4)
#   C) Garcia Height-Based (site quality from dominant height growth)
#   Then fits identical RF predictor sets to each BGI and to Asym_mean
#   for head-to-head comparison.
# Dependencies: FIA ENTIRE_TREE.csv, ENTIRE_PLOT.csv, ENTIRE_COND.csv,
#   plots_with_environment_enriched_v2.rds
# =============================================================================

# --- Libraries ---------------------------------------------------------------
library(data.table)
library(ranger)
library(sf)

# --- Paths -------------------------------------------------------------------
base_dir <- "/users/PUOM0008/crsfaaron/FIA/asym_agb_analysis"
fia_dir  <- "/users/PUOM0008/crsfaaron/FIA"
res_dir  <- file.path(base_dir, "results")

cat("=== Stage 6: Three-Approach BGI Comparison ===\n")
cat("Start time:", format(Sys.time()), "\n\n")

# =============================================================================
# SECTION 1: Load FIA data
# =============================================================================
cat("--- 1. Loading FIA data ---\n")

cat("  Loading PLOT table...\n")
plot_dt <- fread(file.path(fia_dir, "ENTIRE_PLOT.csv"),
                 select = c("CN", "PREV_PLT_CN", "INVYR", "MEASYEAR",
                            "STATECD", "UNITCD", "COUNTYCD", "PLOT",
                            "LAT", "LON", "ELEV", "REMPER",
                            "DESIGNCD", "KINDCD", "MANUAL",
                            "ECO_UNIT_PNW"))
setnames(plot_dt, "CN", "PLT_CN")
cat("  PLOT rows:", nrow(plot_dt), "\n")

cat("  Loading COND table...\n")
cond_dt <- fread(file.path(fia_dir, "ENTIRE_COND.csv"),
                 select = c("PLT_CN", "CONDID", "COND_STATUS_CD",
                            "FORTYPCD", "STDSZCD", "STDAGE",
                            "SICOND", "SISP", "SLOPE", "ASPECT",
                            "PHYSCLCD", "OWNGRPCD"))
cat("  COND rows:", nrow(cond_dt), "\n")

# Primary condition per plot (CONDID=1) for forest type stratification
cond_primary <- cond_dt[CONDID == 1 & !is.na(FORTYPCD) & FORTYPCD > 0,
                         .(PLT_CN, FORTYPCD, SICOND, SISP)]
cond_primary[, FORTYPGRPCD := floor(FORTYPCD / 10) * 10]
cond_primary[, ForestClass := fifelse(FORTYPGRPCD < 400, "Softwood",
                               fifelse(FORTYPGRPCD < 500, "Mixed", "Hardwood"))]
cat("  Primary conditions:", nrow(cond_primary), "\n")
cat("  Forest class distribution:\n")
print(table(cond_primary$ForestClass))
rm(cond_dt); gc()

cat("  Loading TREE table (13GB, takes a few minutes)...\n")
tree_dt <- fread(file.path(fia_dir, "ENTIRE_TREE.csv"),
                 select = c("CN", "PLT_CN", "PREV_TRE_CN", "INVYR",
                            "STATECD", "SUBP", "TREE", "CONDID",
                            "STATUSCD", "SPCD", "DIA", "HT", "ACTUALHT",
                            "TPA_UNADJ", "DRYBIO_AG", "CARBON_AG",
                            "CR", "PREVDIA", "PREV_STATUS_CD"))
cat("  TREE rows:", nrow(tree_dt), "\n")

# =============================================================================
# SECTION 2: Compute subplot-level state vectors
# =============================================================================
cat("\n--- 2. Computing subplot state vectors ---\n")

live <- tree_dt[STATUSCD == 1 & !is.na(DIA) & DIA >= 1.0 &
                !is.na(TPA_UNADJ) & TPA_UNADJ > 0 &
                !is.na(DRYBIO_AG) & DRYBIO_AG > 0]
cat("  Live trees:", nrow(live), "\n")
rm(tree_dt); gc()

# Per-tree expansions
# TPA_UNADJ expands to the four-subplot plot; x4 gives a per-subplot, per-acre basis
live[, TPA_UNADJ := TPA_UNADJ * 4]
live[, BA_tree  := (DIA^2) * 0.005454 * TPA_UNADJ]         # ft2/acre
live[, AGB_tree := DRYBIO_AG * TPA_UNADJ / 2000 * 2.2417]  # Mg/ha

# Subplot aggregation
cat("  Aggregating to subplot level...\n")
subplot_state <- live[, .(
  BA      = sum(BA_tree, na.rm = TRUE),
  TPA     = sum(TPA_UNADJ, na.rm = TRUE),
  AGB     = sum(AGB_tree, na.rm = TRUE),
  QMD     = sqrt(sum(DIA^2 * TPA_UNADJ, na.rm = TRUE) /
                 sum(TPA_UNADJ, na.rm = TRUE)),
  TopHt   = max(HT, na.rm = TRUE),
  N_trees = .N,
  CARBON  = sum(CARBON_AG * TPA_UNADJ, na.rm = TRUE) / 2000 * 2.2417
), by = .(PLT_CN, SUBP, INVYR)]

subplot_state[is.infinite(TopHt), TopHt := NA]
rm(live); gc()

cat("  Subplot states:", nrow(subplot_state), "\n")

# =============================================================================
# SECTION 3: Link remeasurements into pairs
# =============================================================================
cat("\n--- 3. Linking remeasurements ---\n")

subplot_state <- merge(subplot_state,
                       plot_dt[, .(PLT_CN, PREV_PLT_CN, MEASYEAR, REMPER,
                                   LAT, LON, ELEV, STATECD, DESIGNCD)],
                       by = "PLT_CN", all.x = TRUE)
subplot_state <- subplot_state[!is.na(LAT) & !is.na(LON)]

# Time 2 (current measurement with known previous)
t2 <- subplot_state[!is.na(PREV_PLT_CN) & !is.na(REMPER) & REMPER > 0]

# Time 1 (previous measurement, keyed for joining)
t1 <- subplot_state[, .(PLT_CN, SUBP, BA, TPA, AGB, QMD, TopHt,
                          N_trees, CARBON, INVYR)]
setnames(t1, c("BA","TPA","AGB","QMD","TopHt","N_trees","CARBON","INVYR"),
         c("BA_1","TPA_1","AGB_1","QMD_1","TopHt_1","N_trees_1","CARBON_1","INVYR_1"))

pairs <- merge(t2, t1,
               by.x = c("PREV_PLT_CN", "SUBP"),
               by.y = c("PLT_CN", "SUBP"),
               all.x = FALSE)
cat("  Raw pairs:", nrow(pairs), "\n")

setnames(pairs, c("BA","TPA","AGB","QMD","TopHt","N_trees","CARBON","INVYR"),
         c("BA_2","TPA_2","AGB_2","QMD_2","TopHt_2","N_trees_2","CARBON_2","INVYR_2"))

pairs[, dt := REMPER]
pairs[is.na(dt) | dt <= 0, dt := INVYR_2 - INVYR_1]

# Filter: sensible intervals and positive states at both times
pairs <- pairs[dt >= 3 & dt <= 20 &
               BA_1 > 0 & BA_2 > 0 &
               AGB_1 > 0 & AGB_2 > 0 &
               TopHt_1 > 0 & TopHt_2 > 0 &
               !is.na(TopHt_1) & !is.na(TopHt_2) &
               TPA_1 > 0 & TPA_2 > 0]
cat("  Filtered pairs:", nrow(pairs), "\n")
cat("  Interval distribution:\n")
print(table(round(pairs$dt)))
rm(t1, t2, subplot_state); gc()

# =============================================================================
# SECTION 4: Estimate asymptotic limits (AGB_max, TopHt_max)
# =============================================================================
cat("\n--- 4. Estimating asymptotic limits ---\n")

# Merge forest type
pairs <- merge(pairs, cond_primary[, .(PLT_CN, FORTYPGRPCD, ForestClass)],
               by = "PLT_CN", all.x = TRUE)

pairs[, AGB_obs_max := pmax(AGB_1, AGB_2)]
pairs[, TopHt_obs_max := pmax(TopHt_1, TopHt_2)]

# --- AGB_max: state x forest class, fallback to state ---
agb_strat <- pairs[!is.na(ForestClass),
                    .(AGB_max_fc = quantile(AGB_obs_max, 0.99), n_fc = .N),
                    by = .(STATECD, ForestClass)]
agb_state <- pairs[, .(AGB_max_st = quantile(AGB_obs_max, 0.99)),
                    by = STATECD]

pairs <- merge(pairs, agb_strat, by = c("STATECD","ForestClass"), all.x = TRUE)
pairs <- merge(pairs, agb_state, by = "STATECD", all.x = TRUE)
pairs[, AGB_max := fifelse(!is.na(AGB_max_fc) & n_fc >= 50,
                            AGB_max_fc, AGB_max_st)]
pairs[, AGB_max := pmax(AGB_max, AGB_obs_max * 1.2)]

# --- TopHt_max: same stratification for height ---
ht_strat <- pairs[!is.na(ForestClass),
                   .(TopHt_max_fc = quantile(TopHt_obs_max, 0.99), n_ht = .N),
                   by = .(STATECD, ForestClass)]
ht_state <- pairs[, .(TopHt_max_st = quantile(TopHt_obs_max, 0.99)),
                   by = STATECD]

pairs <- merge(pairs, ht_strat, by = c("STATECD","ForestClass"), all.x = TRUE)
pairs <- merge(pairs, ht_state, by = "STATECD", all.x = TRUE)
pairs[, TopHt_max := fifelse(!is.na(TopHt_max_fc) & n_ht >= 50,
                              TopHt_max_fc, TopHt_max_st)]
pairs[, TopHt_max := pmax(TopHt_max, TopHt_obs_max * 1.1)]

# Clean temp columns
pairs[, c("AGB_max_fc","AGB_max_st","n_fc","AGB_obs_max",
           "TopHt_max_fc","TopHt_max_st","n_ht","TopHt_obs_max") := NULL]

cat("  AGB_max range:", range(pairs$AGB_max, na.rm=TRUE), "\n")
cat("  TopHt_max range:", range(pairs$TopHt_max, na.rm=TRUE), "\n")

# =============================================================================
# SECTION 5: APPROACH A -- AGB Logistic (analytical)
# =============================================================================
cat("\n--- 5. Approach A: AGB Logistic ---\n")
cat("  ODE: dAGB/dt = alpha * AGB * (1 - AGB/AGB_max)\n")
cat("  Analytical solution for alpha given AGB_1, AGB_2, dt, AGB_max\n")

pairs[, `:=`(
  r1_log = pmin(pmax(AGB_1 / AGB_max, 0.001), 0.999),
  r2_log = pmin(pmax(AGB_2 / AGB_max, 0.001), 0.999)
)]
pairs[, alpha_logistic := (1/dt) * log((r2_log * (1 - r1_log)) /
                                          (r1_log * (1 - r2_log)))]
pairs[, c("r1_log","r2_log") := NULL]

# Filter unreasonable alpha
pairs[!is.finite(alpha_logistic) | alpha_logistic < -0.3 | alpha_logistic > 0.8,
      alpha_logistic := NA]
cat("  Valid logistic alpha:", sum(!is.na(pairs$alpha_logistic)), "of", nrow(pairs), "\n")
cat("  Alpha distribution:\n")
print(summary(pairs$alpha_logistic))

# BGI from logistic: alpha * AGB_max / 4 = max growth rate at inflection
pairs[, BGI_A := alpha_logistic * AGB_max / 4]
# Also store the simpler MAI
pairs[, MAI := (AGB_2 - AGB_1) / dt]

cat("  BGI_A distribution:\n")
print(summary(pairs$BGI_A))

# =============================================================================
# SECTION 6: APPROACH B -- AGB Chapman-Richards (iterative annualization)
# =============================================================================
cat("\n--- 6. Approach B: Chapman-Richards Iterative Annualization ---\n")

# Chapman-Richards: Y(t) = AGB_max * (1 - exp(-k*t))^m
# ODE: dY/dt = m * k * AGB_max * (Y/AGB_max)^((m-1)/m) * (1 - (Y/AGB_max)^(1/m))
#
# We use RK4 with annual steps and a vectorized grid search over k to find
# the rate parameter that, when iterated year-by-year, reproduces AGB_2
# from AGB_1 over the remeasurement interval.

m_cr <- 3  # shape parameter (standard for cumulative biomass)
cat("  Shape parameter m =", m_cr, "\n")

# --- Analytical ADA solution (for comparison/validation) ---
pairs[, `:=`(
  r1_cr = pmin(pmax(AGB_1 / AGB_max, 1e-6), 1 - 1e-6),
  r2_cr = pmin(pmax(AGB_2 / AGB_max, 1e-6), 1 - 1e-6)
)]
pairs[, k_cr_analytical := -(1/dt) * log((1 - r2_cr^(1/m_cr)) /
                                           (1 - r1_cr^(1/m_cr)))]
pairs[!is.finite(k_cr_analytical) | k_cr_analytical < -0.3 | k_cr_analytical > 1.0,
      k_cr_analytical := NA]

cat("  Analytical ADA k distribution:\n")
print(summary(pairs$k_cr_analytical))

# --- Vectorized RK4 grid search (the actual iterative annualization) ---
cat("  Running vectorized RK4 grid search...\n")

# Coarse grid
k_grid <- seq(0.001, 0.8, length.out = 200)
n_p <- nrow(pairs)
dt_vec <- round(pairs$dt)
max_dt <- max(dt_vec)

best_k  <- rep(NA_real_, n_p)
best_err <- rep(Inf, n_p)

# Chapman-Richards ODE derivative (vectorized)
# dY/dt = m * k * AGB_max * (Y/AGB_max)^((m-1)/m) * (1 - (Y/AGB_max)^(1/m))
cr_ode <- function(Y, k_val, AGB_max_vec) {
  r <- pmin(pmax(Y / AGB_max_vec, 1e-8), 1 - 1e-8)
  m_cr * k_val * AGB_max_vec * r^((m_cr - 1)/m_cr) * (1 - r^(1/m_cr))
}

t_grid_start <- Sys.time()

for (ig in seq_along(k_grid)) {
  k_val <- k_grid[ig]
  AGB_proj <- pairs$AGB_1

  for (yr in 1:max_dt) {
    active <- yr <= dt_vec

    k1 <- cr_ode(AGB_proj, k_val, pairs$AGB_max)
    k2 <- cr_ode(AGB_proj + 0.5 * k1, k_val, pairs$AGB_max)
    k3 <- cr_ode(AGB_proj + 0.5 * k2, k_val, pairs$AGB_max)
    k4 <- cr_ode(AGB_proj + k3, k_val, pairs$AGB_max)
    inc <- (k1 + 2*k2 + 2*k3 + k4) / 6

    AGB_proj <- AGB_proj + ifelse(active, inc, 0)
    AGB_proj <- pmax(AGB_proj, 0.01)
  }

  err <- (AGB_proj - pairs$AGB_2)^2
  improved <- err < best_err
  best_k[improved] <- k_val
  best_err[improved] <- err[improved]
}

# Fine grid refinement around best k
cat("  Refining with fine grid...\n")
k_width <- diff(k_grid[1:2])
for (i_ref in 1:2) {
  k_lo <- pmax(best_k - k_width, 0.0001)
  k_hi <- best_k + k_width
  # Use 20 unique refinement values covering the range of all pairs
  k_fine <- sort(unique(c(
    seq(min(k_lo, na.rm=TRUE), max(k_hi, na.rm=TRUE), length.out = 50)
  )))

  for (ig in seq_along(k_fine)) {
    k_val <- k_fine[ig]
    # Only refine pairs where this k_val is in their local range
    in_range <- !is.na(best_k) & k_val >= (best_k - k_width) & k_val <= (best_k + k_width)
    if (sum(in_range) == 0) next

    AGB_proj <- pairs$AGB_1

    for (yr in 1:max_dt) {
      active <- yr <= dt_vec
      k1 <- cr_ode(AGB_proj, k_val, pairs$AGB_max)
      k2 <- cr_ode(AGB_proj + 0.5 * k1, k_val, pairs$AGB_max)
      k3 <- cr_ode(AGB_proj + 0.5 * k2, k_val, pairs$AGB_max)
      k4 <- cr_ode(AGB_proj + k3, k_val, pairs$AGB_max)
      inc <- (k1 + 2*k2 + 2*k3 + k4) / 6
      AGB_proj <- AGB_proj + ifelse(active, inc, 0)
      AGB_proj <- pmax(AGB_proj, 0.01)
    }

    err <- (AGB_proj - pairs$AGB_2)^2
    improved <- in_range & err < best_err
    best_k[improved] <- k_val
    best_err[improved] <- err[improved]
  }
  k_width <- k_width / 4
}

t_grid_end <- Sys.time()
cat("  Grid search time:", round(difftime(t_grid_end, t_grid_start, units="mins"), 1), "min\n")

pairs[, k_cr_iterative := best_k]
pairs[!is.finite(k_cr_iterative) | k_cr_iterative < -0.3 | k_cr_iterative > 1.0,
      k_cr_iterative := NA]

# Validate: compare analytical ADA vs iterative RK4
both_valid <- !is.na(pairs$k_cr_analytical) & !is.na(pairs$k_cr_iterative)
if (sum(both_valid) > 100) {
  cor_val <- cor(pairs$k_cr_analytical[both_valid], pairs$k_cr_iterative[both_valid])
  rmse_val <- sqrt(mean((pairs$k_cr_analytical[both_valid] -
                          pairs$k_cr_iterative[both_valid])^2))
  cat("  ADA vs RK4 correlation:", round(cor_val, 6), "\n")
  cat("  ADA vs RK4 RMSE:", round(rmse_val, 6), "\n")
}

cat("  Iterative k distribution:\n")
print(summary(pairs$k_cr_iterative))

# BGI from Chapman-Richards: max growth occurs at Y/Ymax = ((m-1)/m)^m
# = (2/3)^3 = 0.296 for m=3
# max dY/dt = k * m * AGB_max * ((m-1)/m)^(m-1) * (1/m) = k * AGB_max * m * (m-1)^(m-1) / m^m
# For m=3: max dY/dt = k * AGB_max * 3 * 4 / 27 = k * AGB_max * 4/9
pairs[, BGI_B := k_cr_iterative * AGB_max * m_cr * (m_cr - 1)^(m_cr - 1) / m_cr^m_cr]

cat("  BGI_B distribution:\n")
print(summary(pairs$BGI_B))

rm(best_k, best_err, k_grid, k_fine); gc()

# =============================================================================
# SECTION 7: APPROACH C -- Garcia Height-Based Site Quality
# =============================================================================
cat("\n--- 7. Approach C: Garcia Height-Based ---\n")
cat("  Core idea: site quality manifests most directly through height growth,\n")
cat("  which is less confounded by density than AGB or BA.\n")
cat("  Use Chapman-Richards ADA on TopHt to extract site-specific growth rate.\n")

m_ht <- 1.5  # shape parameter for height (lower than biomass)
cat("  Height shape parameter m_ht =", m_ht, "\n")

# Analytical ADA on TopHt
pairs[, `:=`(
  rh1 = pmin(pmax(TopHt_1 / TopHt_max, 1e-6), 1 - 1e-6),
  rh2 = pmin(pmax(TopHt_2 / TopHt_max, 1e-6), 1 - 1e-6)
)]

pairs[, k_ht := -(1/dt) * log((1 - rh2^(1/m_ht)) / (1 - rh1^(1/m_ht)))]
pairs[, c("rh1","rh2") := NULL]

pairs[!is.finite(k_ht) | k_ht < -0.3 | k_ht > 1.0, k_ht := NA]
cat("  Valid height k:", sum(!is.na(pairs$k_ht)), "of", nrow(pairs), "\n")
cat("  k_ht distribution:\n")
print(summary(pairs$k_ht))

# Also do iterative RK4 on height for validation
cat("  RK4 validation on TopHt (1000 random pairs)...\n")
set.seed(42)
val_idx <- sample(which(!is.na(pairs$k_ht)), min(1000, sum(!is.na(pairs$k_ht))))
val_sub <- pairs[val_idx]

ht_ode <- function(H, k_val, H_max, m_val) {
  r <- pmin(pmax(H / H_max, 1e-8), 1 - 1e-8)
  m_val * k_val * H_max * r^((m_val - 1)/m_val) * (1 - r^(1/m_val))
}

rk4_ht_final <- numeric(nrow(val_sub))
for (i in seq_len(nrow(val_sub))) {
  H <- val_sub$TopHt_1[i]
  k_val <- val_sub$k_ht[i]
  H_max <- val_sub$TopHt_max[i]
  n_yr <- round(val_sub$dt[i])
  for (yr in seq_len(n_yr)) {
    hk1 <- ht_ode(H, k_val, H_max, m_ht)
    hk2 <- ht_ode(H + 0.5*hk1, k_val, H_max, m_ht)
    hk3 <- ht_ode(H + 0.5*hk2, k_val, H_max, m_ht)
    hk4 <- ht_ode(H + hk3, k_val, H_max, m_ht)
    H <- H + (hk1 + 2*hk2 + 2*hk3 + hk4)/6
  }
  rk4_ht_final[i] <- H
}

cat("  RK4 vs observed TopHt_2 correlation:",
    round(cor(rk4_ht_final, val_sub$TopHt_2), 4), "\n")
cat("  RK4 vs observed TopHt_2 RMSE:",
    round(sqrt(mean((rk4_ht_final - val_sub$TopHt_2)^2)), 2), "ft\n")
# If ADA is exact, the RK4 result should match TopHt_2 nearly perfectly
analytical_ht <- val_sub$TopHt_max /
  (1 + ((val_sub$TopHt_max^(1/m_ht) / val_sub$TopHt_1^(1/m_ht) - 1))) # wrong form

# Better: direct ADA prediction
# TopHt_2_pred = TopHt_max * (1 - (1 - (TopHt_1/TopHt_max)^(1/m_ht)) * exp(-k_ht * dt))^m_ht
ht_pred_ada <- val_sub$TopHt_max *
  (1 - (1 - (val_sub$TopHt_1/val_sub$TopHt_max)^(1/m_ht)) *
        exp(-val_sub$k_ht * val_sub$dt))^m_ht

cat("  ADA predicted TopHt_2 vs observed correlation:",
    round(cor(ht_pred_ada, val_sub$TopHt_2), 4), "\n")
cat("  RK4 vs ADA TopHt_2 RMSE:",
    round(sqrt(mean((rk4_ht_final - ht_pred_ada)^2)), 4), "ft\n")

# BGI from Garcia: site quality = k_ht (dimensionless rate)
# Scale to interpretable units: k_ht * TopHt_max gives maximum possible height velocity
pairs[, BGI_C := k_ht * TopHt_max]

cat("  BGI_C distribution:\n")
print(summary(pairs$BGI_C))

# =============================================================================
# SECTION 8: Multi-state validation (Garcia full framework)
# =============================================================================
cat("\n--- 8. Multi-state Garcia validation (5000 pair subsample) ---\n")

# The full Garcia approach: project (TopHt, BA, TPA) simultaneously
# and find site_quality that minimizes state-vector discrepancy.
#
# Simplified coupled ODE system:
#   dH/dt  = sq * r_h * H_max * (H/H_max)^((m_ht-1)/m_ht) * (1-(H/H_max)^(1/m_ht))
#   dBA/dt = r_ba * BA * (dH/dt / H) * (1 - BA/BA_max)
#   dTPA/dt = -r_mort * TPA * max(0, BA/BA_max - 0.3)^2
#
# Where sq is the site quality parameter we optimize.
# Regional parameters (r_h, r_ba, r_mort) estimated from data.

# Estimate regional parameters from the bulk data
# Height growth rate (using analytical k_ht as initial estimate)
r_h_global <- median(pairs$k_ht, na.rm = TRUE)
cat("  Global r_h (median k_ht):", round(r_h_global, 4), "\n")

# BA growth rate relative to height growth
pairs[, dBA_obs := (BA_2 - BA_1) / dt]
pairs[, dH_obs  := (TopHt_2 - TopHt_1) / dt]
pairs[, BA_mid  := (BA_1 + BA_2) / 2]
pairs[, H_mid   := (TopHt_1 + TopHt_2) / 2]

# Compute BA_max by stratum
ba_strat <- pairs[!is.na(ForestClass),
                   .(BA_max_fc = quantile(pmax(BA_1, BA_2), 0.99), n_ba = .N),
                   by = .(STATECD, ForestClass)]
ba_state <- pairs[, .(BA_max_st = quantile(pmax(BA_1, BA_2), 0.99)),
                   by = STATECD]
pairs <- merge(pairs, ba_strat, by = c("STATECD","ForestClass"), all.x = TRUE)
pairs <- merge(pairs, ba_state, by = "STATECD", all.x = TRUE)
pairs[, BA_max := fifelse(!is.na(BA_max_fc) & n_ba >= 50, BA_max_fc, BA_max_st)]
pairs[, BA_max := pmax(BA_max, pmax(BA_1, BA_2) * 1.15)]
pairs[, c("BA_max_fc","BA_max_st","n_ba") := NULL]

# Subsample for multi-state optimization
set.seed(123)
ms_valid <- !is.na(pairs$k_ht) & !is.na(pairs$alpha_logistic) &
            !is.na(pairs$k_cr_iterative) &
            pairs$TopHt_1 > 5 & pairs$BA_1 > 5 & pairs$TPA_1 > 10
ms_idx <- sample(which(ms_valid), min(5000, sum(ms_valid)))
ms_sub <- pairs[ms_idx]

cat("  Multi-state subsample:", nrow(ms_sub), "pairs\n")

# For each pair, find sq that minimizes weighted state discrepancy via optimize()
ms_sub[, sq_garcia := NA_real_]

cat("  Optimizing site quality for", nrow(ms_sub), "pairs...\n")
t_ms_start <- Sys.time()

for (i in seq_len(nrow(ms_sub))) {
  H1 <- ms_sub$TopHt_1[i]; BA1 <- ms_sub$BA_1[i]; TPA1 <- ms_sub$TPA_1[i]
  H2 <- ms_sub$TopHt_2[i]; BA2 <- ms_sub$BA_2[i]; TPA2 <- ms_sub$TPA_2[i]
  H_max_i <- ms_sub$TopHt_max[i]
  BA_max_i <- ms_sub$BA_max[i]
  dt_i <- round(ms_sub$dt[i])

  obj <- function(sq) {
    H <- H1; BA <- BA1; TPA <- TPA1

    for (yr in seq_len(dt_i)) {
      # Height ODE
      rh <- min(max(H / H_max_i, 1e-8), 1 - 1e-8)
      dH <- sq * m_ht * H_max_i * rh^((m_ht-1)/m_ht) * (1 - rh^(1/m_ht))
      dH <- max(dH, -H * 0.1)  # guard

      # BA ODE
      H_safe <- max(H, 1)
      rel_h_growth <- dH / H_safe
      ba_ratio <- min(BA / BA_max_i, 1.5)
      dBA <- 1.5 * BA * rel_h_growth * max(0, 1 - ba_ratio)
      # Mortality
      dTPA <- -0.02 * TPA * max(0, ba_ratio - 0.3)^2

      # RK4 would be better but for speed we use Euler here
      H   <- max(H + dH, 1)
      BA  <- max(BA + dBA, 0.1)
      TPA <- max(TPA + dTPA, 1)
    }

    # Weighted discrepancy (normalize by observed values)
    w_H <- ((H - H2) / max(H2, 1))^2
    w_BA <- ((BA - BA2) / max(BA2, 1))^2
    w_TPA <- ((TPA - TPA2) / max(TPA2, 1))^2

    w_H + w_BA + 0.5 * w_TPA  # height and BA weighted more than TPA
  }

  res <- tryCatch(
    optimize(obj, interval = c(0.001, 1.5), tol = 0.001),
    error = function(e) list(minimum = NA)
  )
  ms_sub[i, sq_garcia := res$minimum]
}

t_ms_end <- Sys.time()
cat("  Multi-state optimization time:",
    round(difftime(t_ms_end, t_ms_start, units="mins"), 1), "min\n")

ms_sub[!is.finite(sq_garcia) | sq_garcia < 0.001 | sq_garcia > 1.5, sq_garcia := NA]
cat("  Valid sq_garcia:", sum(!is.na(ms_sub$sq_garcia)), "\n")
cat("  sq_garcia distribution:\n")
print(summary(ms_sub$sq_garcia))

# Compare Garcia sq to the height-based k_ht
if (sum(!is.na(ms_sub$sq_garcia) & !is.na(ms_sub$k_ht)) > 50) {
  cor_garcia <- cor(ms_sub$sq_garcia, ms_sub$k_ht, use = "complete.obs")
  cat("  Correlation sq_garcia vs k_ht:", round(cor_garcia, 4), "\n")
  cat("  (High correlation confirms height growth drives Garcia site quality)\n")
}

# BGI_garcia for the subsample
ms_sub[, BGI_garcia := sq_garcia * TopHt_max]

# =============================================================================
# SECTION 9: Aggregate to plot level
# =============================================================================
cat("\n--- 9. Aggregating to plot level ---\n")

plot_bgi <- pairs[, .(
  BGI_A_mean        = mean(BGI_A, na.rm = TRUE),
  BGI_B_mean        = mean(BGI_B, na.rm = TRUE),
  BGI_C_mean        = mean(BGI_C, na.rm = TRUE),
  alpha_log_mean    = mean(alpha_logistic, na.rm = TRUE),
  k_cr_mean         = mean(k_cr_iterative, na.rm = TRUE),
  k_ht_mean         = mean(k_ht, na.rm = TRUE),
  MAI_mean          = mean(MAI, na.rm = TRUE),
  AGB_mean          = mean((AGB_1 + AGB_2)/2, na.rm = TRUE),
  BA_mean           = mean((BA_1 + BA_2)/2, na.rm = TRUE),
  TopHt_mean        = mean((TopHt_1 + TopHt_2)/2, na.rm = TRUE),
  QMD_mean          = mean((QMD_1 + QMD_2)/2, na.rm = TRUE),
  TPA_mean          = mean((TPA_1 + TPA_2)/2, na.rm = TRUE),
  AGB_max_mean      = mean(AGB_max, na.rm = TRUE),
  TopHt_max_mean    = mean(TopHt_max, na.rm = TRUE),
  dt_mean           = mean(dt),
  ForestClass       = names(which.max(table(ForestClass))),
  n_subplots        = uniqueN(SUBP),
  n_pairs           = .N,
  STATECD           = STATECD[1]
), by = .(LAT, LON)]

cat("  Plot-level records:", nrow(plot_bgi), "\n")

# =============================================================================
# SECTION 10: Merge with environmental predictors
# =============================================================================
cat("\n--- 10. Merging with environment ---\n")

env <- readRDS(file.path(res_dir, "plots_with_environment_enriched_v2.rds"))

pts_bgi <- st_as_sf(plot_bgi, coords = c("LON","LAT"), crs = 4326)
pts_env <- st_as_sf(env, coords = c("LON","LAT"), crs = 4326)

nn <- st_nearest_feature(pts_bgi, pts_env)
nn_dist <- st_distance(pts_bgi, pts_env[nn, ], by_element = TRUE)
close <- as.numeric(nn_dist) < 100

cat("  Matches within 100m:", sum(close), "of", nrow(plot_bgi), "\n")

env_cols <- setdiff(names(env),
                    c("PlotID","LAT","LON","Asym_mean","Asym_lower",
                      "Asym_upper","re_a0","re_sd","shrinkage",
                      "STATECD","ELEV","SLOPE","ASPECT"))

# Force proper column selection (env may be data.table or data.frame)
env_sub <- as.data.frame(env)[nn[close], env_cols, drop = FALSE]
bgi_env <- cbind(as.data.table(plot_bgi[close, ]), as.data.table(env_sub))
bgi_env[, Asym_mean := as.data.frame(env)$Asym_mean[nn[close]]]
bgi_env[, re_a0 := as.data.frame(env)$re_a0[nn[close]]]

cat("  Final dataset for RF:", nrow(bgi_env), "plots\n")
cat("  Columns in bgi_env:", ncol(bgi_env), "\n")

# Diagnostic: check NA rates per predictor group
cat("\n  NA rates by predictor group:\n")
for (prefix in c("CNA_","SOIL_","WATER_","EMBED_","SI_PRED","VPD_TC","SRAD","WIND","NDEP")) {
  cols <- grep(paste0("^", prefix), names(bgi_env), value = TRUE)
  if (length(cols) == 0) cols <- prefix[prefix %in% names(bgi_env)]
  if (length(cols) > 0) {
    na_rate <- mean(is.na(as.matrix(bgi_env[, ..cols])))
    cat(sprintf("    %-12s: %d cols, %.1f%% NA\n", prefix, length(cols), 100*na_rate))
  }
}

# Correlations among responses
cat("\n  Correlations among response variables:\n")
resp_vars <- c("BGI_A_mean","BGI_B_mean","BGI_C_mean","MAI_mean","Asym_mean")
rv <- resp_vars[resp_vars %in% names(bgi_env)]
print(round(cor(bgi_env[, ..rv], use = "pairwise.complete.obs"), 3))

# =============================================================================
# SECTION 11: RF models -- head-to-head comparison
# =============================================================================
cat("\n--- 11. Random Forest comparison ---\n")

clim   <- grep("^CNA_", names(bgi_env), value = TRUE)
topo   <- c("ELEV_m","TPI","DEM_ELEV","TERRAIN_RUGGED","TOPO_TWI","HLI","SLOPE_pct")
soil   <- grep("^SOIL_", names(bgi_env), value = TRUE)
water  <- grep("^WATER_", names(bgi_env), value = TRUE)
energy <- c("VPD_TC","SRAD","WIND","DIST_COAST_KM")
embed  <- grep("^EMBED_", names(bgi_env), value = TRUE)
si     <- "SI_PRED"
ndep   <- "NDEP"

base_preds <- unique(c(clim, topo, soil, ndep))
base_preds <- base_preds[base_preds %in% names(bgi_env)]

full_preds <- unique(c(base_preds, water, energy, embed, si))
full_preds <- full_preds[full_preds %in% names(bgi_env)]

# Filter to predictors with < 30% NA to avoid losing all rows to complete.cases
pred_na_rate <- sapply(full_preds, function(p) mean(is.na(bgi_env[[p]])))
usable_full <- full_preds[pred_na_rate < 0.30]
usable_base <- base_preds[base_preds %in% names(bgi_env) &
                           sapply(base_preds, function(p) mean(is.na(bgi_env[[p]]))) < 0.30]

cat("  Base predictors:", length(base_preds), "->", length(usable_base), "usable\n")
cat("  Full predictors:", length(full_preds), "->", length(usable_full), "usable\n")
cat("  Dropped (>30% NA):", paste(full_preds[pred_na_rate >= 0.30], collapse=", "), "\n")

fit_rf <- function(label, preds, resp, data = bgi_env) {
  preds <- preds[preds %in% names(data)]
  if (length(preds) == 0) { cat("  [",label,"] SKIP: no predictors\n"); return(NULL) }
  md <- data[, c(resp, preds), with = FALSE]
  md <- md[complete.cases(md), ]
  cat("    complete cases:", nrow(md), "of", nrow(data), "\n")
  if (nrow(md) < 3000) { cat("  [",label,"] SKIP:",nrow(md),"rows\n"); return(NULL) }
  mt <- max(1, min(floor(sqrt(length(preds))), length(preds)))

  rf <- ranger(as.formula(paste(resp, "~", paste(preds, collapse=" + "))),
               data = md, num.trees = 500, mtry = mt,
               importance = "impurity", seed = 42)

  cat(sprintf("  [%s] N=%d p=%d mtry=%d R2=%.4f RMSE=%.2f\n",
              label, nrow(md), length(preds), mt,
              rf$r.squared, sqrt(rf$prediction.error)))

  list(label=label, response=resp, rf=rf, preds=preds,
       n_obs=nrow(md), n_preds=length(preds),
       oob_r2=rf$r.squared, oob_rmse=sqrt(rf$prediction.error))
}

results <- list()

# --- Each response x each predictor set ---
responses <- list(
  "BGI_A"  = "BGI_A_mean",
  "BGI_B"  = "BGI_B_mean",
  "BGI_C"  = "BGI_C_mean",
  "MAI"    = "MAI_mean",
  "Asym"   = "Asym_mean"
)

for (rname in names(responses)) {
  rv <- responses[[rname]]
  cat(sprintf("\n  === %s (%s) ===\n", rname, rv))
  results[[paste0(rname, "_base")]] <- fit_rf(
    paste0(rname, ": base (clim+topo+soil)"), usable_base, rv)
  results[[paste0(rname, "_full")]] <- fit_rf(
    paste0(rname, ": full"), usable_full, rv)
}

# =============================================================================
# SECTION 12: Variable importance for best models
# =============================================================================
cat("\n--- 12. Variable importance ---\n")

for (rname in names(responses)) {
  sub <- results[grep(rname, names(results))]
  sub <- sub[!sapply(sub, is.null)]
  if (length(sub) == 0) next
  best <- sub[[which.max(sapply(sub, `[[`, "oob_r2"))]]
  cat(sprintf("\n  Best %s model: %s (R2=%.4f)\n", rname, best$label, best$oob_r2))
  imp <- sort(best$rf$variable.importance, decreasing = TRUE)
  for (i in 1:min(15, length(imp))) {
    cat(sprintf("    %2d. %-25s %12.0f\n", i, names(imp)[i], imp[i]))
  }
}

# =============================================================================
# SECTION 13: Summary table
# =============================================================================
cat("\n\n============================================================\n")
cat("     THREE-APPROACH BGI COMPARISON -- SUMMARY TABLE\n")
cat("============================================================\n")

summary_list <- lapply(results, function(m) {
  if (is.null(m)) return(NULL)
  data.frame(Model = m$label, Response = m$response,
             N_preds = m$n_preds, N_obs = m$n_obs,
             OOB_R2 = round(m$oob_r2, 4),
             OOB_RMSE = round(m$oob_rmse, 2),
             stringsAsFactors = FALSE)
})
summary_df <- do.call(rbind, summary_list[!sapply(summary_list, is.null)])

if (!is.null(summary_df) && nrow(summary_df) > 0) {
  summary_df <- summary_df[order(-summary_df$OOB_R2), ]
  print(summary_df, row.names = FALSE)
} else {
  cat("  WARNING: No models completed successfully.\n")
}

cat("\n--- Key comparisons (same predictor set) ---\n")

# Extract full-model R2 for each response
for (rname in names(responses)) {
  full_key <- paste0(rname, "_full")
  if (!is.null(results[[full_key]])) {
    cat(sprintf("  %-8s full R2 = %.4f\n", rname, results[[full_key]]$oob_r2))
  }
}

cat("\nIf BGI_A/B/C >> Asym: response variable was the bottleneck.\n")
cat("If BGI_A/B/C ~ Asym: predictors or spatial structure limit us.\n")
cat("Among BGIs: B (Chapman-Richards) vs C (Garcia height) tests whether\n")
cat("  height-based site quality outperforms AGB-based growth rate.\n")

# =============================================================================
# SECTION 14: Save all results
# =============================================================================
cat("\n--- 14. Saving results ---\n")

saveRDS(list(
  results = results,
  summary = summary_df,
  plot_bgi = plot_bgi,
  bgi_env = bgi_env,
  pairs_summary = pairs[, .(PLT_CN, SUBP, LAT, LON, STATECD, ForestClass,
                             AGB_1, AGB_2, BA_1, BA_2,
                             TopHt_1, TopHt_2, TPA_1, TPA_2,
                             QMD_1, QMD_2, dt,
                             alpha_logistic, k_cr_analytical, k_cr_iterative, k_ht,
                             AGB_max, TopHt_max, BA_max,
                             BGI_A, BGI_B, BGI_C, MAI)],
  ms_validation = ms_sub[, .(PLT_CN, LAT, LON,
                              k_ht, sq_garcia, BGI_garcia,
                              TopHt_1, TopHt_2, BA_1, BA_2, TPA_1, TPA_2, dt)],
  approach_params = list(m_cr = m_cr, m_ht = m_ht),
  timestamp = Sys.time()
), file.path(res_dir, "stage6_bgi_results.rds"))

cat("\nResults saved to:", file.path(res_dir, "stage6_bgi_results.rds"), "\n")
cat("Total time:", format(Sys.time()), "\n")
cat("=== Done ===\n")
