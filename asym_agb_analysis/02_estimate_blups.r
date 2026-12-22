# =============================================================================
# Title: Asymptotic AGB BLUP Estimation via Linearized Mixed Model
# Author: A. Weiskittel
# Date: 2026-03-24
# Description:
#   Two-stage estimation of plot-specific maximum asymptotic AGB (Mg/ha)
#   for every FIA plot in CONUS. Uses a Chapman-Richards formulation with
#   joint (k, p) profiling, then linearized lme4 for efficient BLUP extraction.
#
#   Stage 1: Fit global Chapman-Richards NLS on a stratified subsample to
#            estimate k (rate) and p (shape). Joint profile (k, p) across a
#            2D grid to ensure identifiability.
#   Stage 2: Given (k, p), transform the model into a linear mixed model:
#            AGB / f(TopHt, k, p) = a0 + a1*RD + u_plot + epsilon
#            Fit via lme4::lmer with plot random effects on the intercept.
#   Stage 3: Extract BLUPs and compute plot-specific asymptotic AGB at
#            RD = 0.6 (full stocking).
#
#   Model:
#     AGB_ij = Asym_i * (1 - exp(-k * TopHt_ij))^p + epsilon_ij
#     Asym_i = a0 + a1 * RD_ij + u_i,   u_i ~ N(0, sigma_plot^2)
#
#   The power parameter p (typically 2-4 for forest AGB) creates a sigmoidal
#   height-biomass curve with an inflection point. Without p, the monomolecular
#   (p=1) saturates too quickly and forces biologically unrealistic asymptotes.
#
#   Runtime: ~10-30 min on a single node (no multi-node parallelism needed)
#
# Dependencies:
#   dat_prepared.rds (from data_prep_module.r / Phase 0)
#   config.r, utils_progress.r
# =============================================================================

# --- Libraries ---------------------------------------------------------------
library(dplyr)
library(lme4)
library(ggplot2)
library(patchwork)

# --- Configuration -----------------------------------------------------------
if (!exists("BASE_DIR")) {
  .this_dir <- tryCatch(dirname(sys.frame(1)$ofile), error = function(e) getwd())
  source(file.path(.this_dir, "config.r"))
}

t_total <- timer_start("Stage 2: BLUP estimation (linearized lme4)")


# =============================================================================
# LOAD PREPARED DATA
# =============================================================================

dat_file <- file.path(WORK_DIR, "dat_prepared.rds")
if (!file.exists(dat_file)) {
  stop("dat_prepared.rds not found. Run data_prep_module.r (Phase 0) first.")
}

dat <- readRDS(dat_file)
cat("Data loaded:", nrow(dat), "obs,", n_distinct(dat$PlotID), "plots,",
    nlevels(dat$ForType), "forest types,", nlevels(dat$EPA_L3), "ecoregions\n")


# =============================================================================
# STAGE 1: GLOBAL NLS FOR k AND p (CHAPMAN-RICHARDS SHAPE PARAMETERS)
#
# Fit a Chapman-Richards on a stratified subsample to get robust starting
# estimates of k and p. We use meters for TopHt (not scaled) so k has
# interpretable units (1/m). The power parameter p controls the inflection
# shape of the AGB vs height curve:
#   p = 1 : monomolecular (no inflection, steep rise from origin)
#   p = 2-4 : sigmoidal, appropriate for stand-level biomass accumulation
#   p > 5 : very slow initial rise (unusual for AGB)
# =============================================================================

cat("\n\n=== Stage 1: Estimating k and p via global NLS ===\n")
t_nls <- timer_start("Global NLS for k,p")

# Stratified subsample: proportional to ecoregion, capped at 200K obs
set.seed(42)
subsamp <- dat %>%
  group_by(EPA_L3) %>%
  slice_sample(prop = 0.3) %>%
  ungroup()

if (nrow(subsamp) > 200000) {
  subsamp <- subsamp[sample(nrow(subsamp), 200000), ]
}
cat("NLS subsample:", nrow(subsamp), "obs from", n_distinct(subsamp$EPA_L3), "ecoregions\n")

# Fit Chapman-Richards: AGB = (a0 + a1 * RD) * (1 - exp(-k * TopHt_m))^p
# Start from biologically informed values:
#   a0 ~ 100-300 Mg/ha (base asymptote), scaled by 100, so a0 ~ 1-3
#   a1 ~ 100-300 Mg/ha per unit RD, scaled, so a1 ~ 1-3
#   k  ~ 0.03-0.10 /m
#   p  ~ 2-4 (sigmoidal shape for biomass)

nls_fit <- tryCatch({
  nls(AGB_s ~ (a0 + a1 * RD) * (1 - exp(-k * TopHt_m))^p,
      data = subsamp,
      start = list(a0 = 2.0, a1 = 1.5, k = 0.05, p = 2.5),
      control = nls.control(maxiter = 500, warnOnly = TRUE),
      algorithm = "default")
}, error = function(e) {
  cat("Default NLS failed:", e$message, "\n")
  cat("Trying port algorithm with bounds...\n")
  nls(AGB_s ~ (a0 + a1 * RD) * (1 - exp(-k * TopHt_m))^p,
      data = subsamp,
      start = list(a0 = 2.0, a1 = 1.5, k = 0.05, p = 2.5),
      lower = c(0.1, 0, 0.005, 0.5),
      upper = c(15.0, 10.0, 0.50, 8.0),
      algorithm = "port",
      control = nls.control(maxiter = 500, warnOnly = TRUE))
})

nls_coefs <- coef(nls_fit)
cat("\nGlobal NLS estimates (Chapman-Richards):\n")
cat("  a0 =", round(nls_coefs["a0"], 4),
    " ->", round(nls_coefs["a0"] * agb_scale, 1), "Mg/ha (base asymptote)\n")
cat("  a1 =", round(nls_coefs["a1"], 4),
    " ->", round(nls_coefs["a1"] * agb_scale, 1), "Mg/ha per unit RD\n")
cat("  k  =", round(nls_coefs["k"], 6), "/m\n")
cat("  p  =", round(nls_coefs["p"], 4), "\n")
cat("  Asymptote at RD=0.6:",
    round((nls_coefs["a0"] + nls_coefs["a1"] * 0.6) * agb_scale, 1), "Mg/ha\n")
# Height at 95% of asymptote: solve (1-exp(-k*H))^p = 0.95
h95 <- -log(1 - 0.95^(1/nls_coefs["p"])) / nls_coefs["k"]
cat("  Height at 95% of Asym:", round(h95, 1), "m\n")

nls_rmse <- sqrt(mean(residuals(nls_fit)^2)) * agb_scale
cat("  NLS RMSE:", round(nls_rmse, 1), "Mg/ha\n")
timer_stop(t_nls)


# =============================================================================
# STAGE 1b: JOINT PROFILE OVER (k, p) FOR ROBUSTNESS
#
# The linearization in Stage 2 conditions on both k and p. We profile the
# (k, p) surface using a 2D grid, fitting the linearized mixed model at each
# point to find the combination that maximizes the restricted log-likelihood.
#
# Biological reasoning for grid bounds:
#   k operates on ACTUAL height in meters (TopHt_m).
#   For AGB to reach ~95% of asymptote at ~30m height:
#     (1 - exp(-k * 30))^p = 0.95  =>  k ~ 0.05-0.15 for p = 2-3
#   For AGB to reach ~50% at ~15m:
#     (1 - exp(-k * 15))^p = 0.5   =>  k ~ 0.03-0.10 for p = 2-3
#
# CRITICAL: The profile AIC must include a Jacobian correction because
# the response Y = AGB/f(H;k,p) changes scale with k,p. Without correction,
# AIC always favors high k where f(H)->1 and Y->AGB (trivial transformation).
# Corrected AIC = AIC_lmer + 2*sum(log(f_ht)), which penalizes trivial
# transformations and rewards models where f(H) meaningfully varies.
#
#   k: 0.5-6.0 covers effective rates of 0.017-0.20 per actual meter.
#      This spans slow (boreal conifers) to fast (plantations) saturation.
#   p: 1.0-5.0 covers monomolecular (p=1) through steep sigmoidal (p=5).
#      For stand AGB vs dominant height, p is typically 2-4.
# =============================================================================

cat("\n\n=== Stage 1b: Joint profiling (k, p) ===\n")
t_profile <- timer_start("(k,p) joint profile")

k_nls <- nls_coefs["k"]
p_nls <- nls_coefs["p"]

# 2D grid: k x p
# k operates on actual height in meters (TopHt_m).
# For a tree at height H, f(H) = (1 - exp(-k*H))^p.
# At p=2, k=0.1 gives 95% asymptote at H = -ln(1-0.95^0.5)/0.1 = 17.3 m
# At p=2, k=0.05 gives 95% at 34.6 m; k=0.2 gives 95% at 8.7 m
# Range 0.02-0.5 covers 95% heights from ~6m to ~150m
k_vals <- sort(unique(c(
  seq(0.02, 0.10, length.out = 9),
  seq(0.10, 0.50, length.out = 9),
  k_nls
)))
p_vals <- sort(unique(c(
  seq(1.0, 5.0, length.out = 9),
  p_nls
)))

grid_kp <- expand.grid(k = k_vals, p = p_vals)
cat("Profile grid:", length(k_vals), "k values x", length(p_vals), "p values =",
    nrow(grid_kp), "combinations\n")

# Use a subsample for profiling (faster; full data used for final fit)
set.seed(123)
prof_dat <- dat[sample(nrow(dat), min(300000, nrow(dat))), ]

profile_results <- data.frame(
  k = grid_kp$k,
  p = grid_kp$p,
  loglik = NA_real_,
  aic = NA_real_,
  rmse = NA_real_,
  a0 = NA_real_,
  a1 = NA_real_,
  sigma_plot = NA_real_,
  sigma_resid = NA_real_
)

pb <- progress_bar(nrow(grid_kp))
for (i in seq_len(nrow(grid_kp))) {
  k_val <- grid_kp$k[i]
  p_val <- grid_kp$p[i]

  # Transform: Y = AGB / (1 - exp(-k * TopHt))^p
  prof_dat$f_ht <- (1 - exp(-k_val * prof_dat$TopHt_m))^p_val
  prof_sub <- prof_dat %>% filter(f_ht > 0.01)
  prof_sub$Y <- prof_sub$AGB_s / prof_sub$f_ht

  # Weights = f_ht^2 correct for heteroscedasticity introduced by the
  # linearization. Dividing AGB by f(H) inflates variance when f(H) is
  # small (young/short stands). Without weights, lmer prefers high k
  # where f(H) -> 1 for all obs, trivializing the height function.
  # With weights, lmer correctly penalizes the inflated variance at
  # small f(H) and finds the k that best separates height growth from
  # site-specific asymptote variation.
  prof_sub$wt <- prof_sub$f_ht^2

  fit_kp <- tryCatch({
    lmer(Y ~ RD + (1 | PlotID), data = prof_sub,
         weights = wt,
         control = lmerControl(optimizer = "bobyqa",
                               optCtrl = list(maxfun = 20000)),
         REML = FALSE)
  }, error = function(e) NULL)

  if (!is.null(fit_kp)) {
    profile_results$loglik[i]      <- as.numeric(logLik(fit_kp))
    profile_results$a0[i]          <- fixef(fit_kp)[1]
    profile_results$a1[i]          <- fixef(fit_kp)[2]
    vc <- as.data.frame(VarCorr(fit_kp))
    profile_results$sigma_plot[i]  <- vc$sdcor[vc$grp == "PlotID"]
    profile_results$sigma_resid[i] <- vc$sdcor[vc$grp == "Residual"]

    # Jacobian correction for comparing models across different k,p.
    # The response Y_k = AGB / f(H; k,p) is a scale transformation.
    # Standard AIC from lmer is computed for Y_k, but the underlying
    # data (AGB) are the same across all k,p. To make log-likelihoods
    # comparable, we need the Jacobian: dY/dAGB = 1/f_ht, so
    #   logL_corrected = logL(Y_k) + sum(log|dY/dAGB|)
    #                  = logL(Y_k) - sum(log(f_ht))
    # Without this correction, high k is always preferred because
    # f_ht -> 1 means Y -> AGB, giving the most "natural" scale.
    # The Jacobian penalizes this by rewarding models where the
    # transformation compresses the scale (lower k, more variation in f_ht).
    jacobian_term <- sum(log(prof_sub$f_ht))
    loglik_corrected <- as.numeric(logLik(fit_kp)) - jacobian_term
    n_params <- attr(logLik(fit_kp), "df")
    profile_results$aic[i] <- -2 * loglik_corrected + 2 * n_params

    # Compute RMSE on original scale
    prof_sub$pred <- predict(fit_kp, newdata = prof_sub, re.form = NA) * prof_sub$f_ht
    profile_results$rmse[i] <- sqrt(mean((prof_sub$AGB_s - prof_sub$pred)^2)) * agb_scale
  }

  progress_update(pb, i, sprintf("k=%.3f, p=%.2f", k_val, p_val))
}

# Find best (k, p) combination (minimum Jacobian-corrected AIC)
best_idx <- which.min(profile_results$aic)
k_best <- profile_results$k[best_idx]
p_best <- profile_results$p[best_idx]

# Print results sorted by Jacobian-corrected AIC (top 20)
cat("\nTop 20 (k, p) combinations by Jacobian-corrected AIC:\n")
top20 <- profile_results %>%
  filter(!is.na(aic)) %>%
  arrange(aic) %>%
  head(20) %>%
  mutate(across(where(is.numeric), ~round(., 4))) %>%
  mutate(asym_rd06 = round((a0 + a1 * 0.6) * agb_scale, 1),
         h95 = round(-log(1 - 0.95^(1/p)) / k, 1))
print(top20)

# Height at 95% of asymptote: solve (1-exp(-k*H))^p = 0.95
h95_best <- -log(1 - 0.95^(1/p_best)) / k_best
asym_best <- (profile_results$a0[best_idx] + profile_results$a1[best_idx] * 0.6) * agb_scale

cat("\nBest k:", round(k_best, 4), "/m  (NLS:", round(k_nls, 4), ")\n")
cat("Best p:", round(p_best, 4), "    (NLS:", round(p_nls, 4), ")\n")
cat("Asymptote at RD=0.6:", round(asym_best, 1), "Mg/ha\n")
cat("Height at 95% of Asym:", round(h95_best, 1), "m\n")

# Sanity checks
if (h95_best < 10) {
  cat("WARNING: Height at 95% < 10 m. AGB saturates unrealistically fast.\n")
} else if (h95_best > 100) {
  cat("WARNING: Height at 95% > 100 m. Asymptote may not be identifiable.\n")
} else {
  cat("OK: Height at 95% is biologically plausible.\n")
}
if (asym_best < 50) {
  cat("WARNING: Population mean asymptote < 50 Mg/ha seems low for CONUS.\n")
} else if (asym_best > 500) {
  cat("WARNING: Population mean asymptote > 500 Mg/ha seems high for CONUS.\n")
} else {
  cat("OK: Population mean asymptote is in plausible range.\n")
}

# Check for flat profile (identifiability concern)
aic_range <- diff(range(profile_results$aic, na.rm = TRUE))
if (aic_range < 10) {
  cat("WARNING: AIC profile is very flat (range =", round(aic_range, 1), ").\n")
  cat("  (k,p) weakly identified. Using NLS estimates as safer choice.\n")
  k_final <- k_nls
  p_final <- p_nls
} else {
  k_final <- k_best
  p_final <- p_best
}

# Save profile
checkpoint_save(profile_results, file.path(RESULT_DIR, "blup_kp_profile.rds"))

# Profile figure: AIC heatmap + marginal profiles
library(tidyr)

p_heat <- ggplot(profile_results %>% filter(!is.na(aic)),
                 aes(x = k, y = p, fill = aic)) +
  geom_tile() +
  scale_fill_viridis_c(option = "C", direction = -1, name = "AIC") +
  geom_point(data = data.frame(k = k_best, p = p_best),
             aes(x = k, y = p), inherit.aes = FALSE,
             shape = 4, size = 4, color = "red", stroke = 2) +
  labs(x = "k (rate, 1/m)", y = "p (shape)",
       title = "Joint profile likelihood for (k, p)",
       subtitle = sprintf("Best: k=%.4f, p=%.2f (red cross)", k_best, p_best)) +
  theme_minimal(base_size = 12) +
  theme(panel.grid.minor = element_blank())

# Marginal profile: AIC vs k at best p
profile_at_p <- profile_results %>% filter(abs(p - p_best) < 0.01)
p_marg_k <- ggplot(profile_at_p, aes(x = k, y = aic)) +
  geom_point(size = 2) + geom_line() +
  geom_vline(xintercept = k_best, color = "red", linetype = "dashed") +
  labs(x = "k", y = "AIC", title = sprintf("AIC vs k (at p=%.2f)", p_best)) +
  theme_minimal(base_size = 12)

# Marginal profile: AIC vs p at best k
profile_at_k <- profile_results %>% filter(abs(k - k_best) < 0.001)
p_marg_p <- ggplot(profile_at_k, aes(x = p, y = aic)) +
  geom_point(size = 2) + geom_line() +
  geom_vline(xintercept = p_best, color = "red", linetype = "dashed") +
  labs(x = "p", y = "AIC", title = sprintf("AIC vs p (at k=%.4f)", k_best)) +
  theme_minimal(base_size = 12)

# Asymptote surface: how Asym at RD=0.6 varies across (k,p)
p_asym_surf <- ggplot(profile_results %>%
                        filter(!is.na(a0)) %>%
                        mutate(asym = (a0 + a1 * 0.6) * agb_scale),
                       aes(x = k, y = p, fill = asym)) +
  geom_tile() +
  scale_fill_viridis_c(option = "D", name = "Asym\n(Mg/ha)") +
  geom_point(data = data.frame(k = k_best, p = p_best),
             aes(x = k, y = p), inherit.aes = FALSE,
             shape = 4, size = 4, color = "red", stroke = 2) +
  labs(x = "k", y = "p",
       title = "Population mean asymptote at RD=0.6") +
  theme_minimal(base_size = 12)

p_profile_combined <- (p_heat + p_asym_surf) / (p_marg_k + p_marg_p) +
  plot_annotation(title = "Chapman-Richards (k, p) joint profile")

ggsave(file.path(RESULT_DIR, "blup_kp_profile.png"), p_profile_combined,
       width = 28, height = 25, units = "cm", dpi = 300, bg = "white")

timer_stop(t_profile)


# =============================================================================
# STAGE 2: LINEARIZED MIXED MODEL (FULL DATA)
#
# Given (k_final, p_final), transform:
#   AGB / (1 - exp(-k * TopHt))^p = a0 + a1*RD + u_plot + epsilon
#
# This is a standard linear mixed model that lme4 handles efficiently
# even with 135K+ groups. REML estimation gives proper variance components
# and BLUPs that are shrunk toward the population mean.
# =============================================================================

cat("\n\n=== Stage 2: Linearized mixed model (full data) ===\n")
t_lme <- timer_start("lme4 fit (REML)")

# Transform with Chapman-Richards f(H, k, p) = (1 - exp(-k*H))^p
dat$f_ht <- (1 - exp(-k_final * dat$TopHt_m))^p_final

# Filter observations where the transformation is unstable
# (very short trees where f_ht is near zero cause Y to blow up)
min_f_ht <- 0.01
n_before <- nrow(dat)
dat_lme <- dat %>% filter(f_ht > min_f_ht)
# Height threshold for exclusion:
h_thresh <- -log(1 - min_f_ht^(1/p_final)) / k_final
cat("Excluded", n_before - nrow(dat_lme), "obs with f(TopHt) <", min_f_ht,
    "(TopHt <", round(h_thresh, 1), "m)\n")
cat("Fitting data:", nrow(dat_lme), "obs,", n_distinct(dat_lme$PlotID), "plots\n")

# Dependent variable
dat_lme$Y <- dat_lme$AGB_s / dat_lme$f_ht

# Check for extreme Y values (can destabilize lmer)
y_upper <- quantile(dat_lme$Y, 0.999, na.rm = TRUE)
y_lower <- quantile(dat_lme$Y, 0.001, na.rm = TRUE)
n_extreme <- sum(dat_lme$Y > y_upper | dat_lme$Y < y_lower, na.rm = TRUE)
cat("Trimming", n_extreme, "extreme Y values (0.1% tails)\n")
dat_lme <- dat_lme %>% filter(Y <= y_upper & Y >= y_lower)

# Weights correct heteroscedasticity from dividing by f(H):
# Var(Y) = Var(AGB/f_ht) ∝ 1/f_ht^2, so weight by f_ht^2
dat_lme$wt <- dat_lme$f_ht^2

# Fit with REML (default) for unbiased variance component estimates
fit <- lmer(Y ~ RD + (1 | PlotID), data = dat_lme,
            weights = wt,
            control = lmerControl(optimizer = "bobyqa",
                                  optCtrl = list(maxfun = 100000)))

timer_stop(t_lme)

# Report
fe <- fixef(fit)
vc <- as.data.frame(VarCorr(fit))
sigma_plot  <- vc$sdcor[vc$grp == "PlotID"]
sigma_resid <- vc$sdcor[vc$grp == "Residual"]
icc <- sigma_plot^2 / (sigma_plot^2 + sigma_resid^2)

h95_final <- -log(1 - 0.95^(1/p_final)) / k_final

cat("\n--- Model Summary ---\n")
cat("Fixed effects (scaled units):\n")
cat("  Intercept (a0) =", round(fe[1], 4),
    " ->", round(fe[1] * agb_scale, 1), "Mg/ha\n")
cat("  RD slope  (a1) =", round(fe[2], 4),
    " ->", round(fe[2] * agb_scale, 1), "Mg/ha per unit RD\n")
cat("  k (from profile)  =", round(k_final, 6), "/m\n")
cat("  p (from profile)  =", round(p_final, 4), "\n")
cat("\nDerived quantities:\n")
cat("  Asymptote at RD=0.6 (population mean):",
    round((fe[1] + fe[2] * 0.6) * agb_scale, 1), "Mg/ha\n")
cat("  Height at 95% of Asym:", round(h95_final, 1), "m\n")
cat("\nVariance components (Mg/ha):\n")
cat("  sigma_plot   =", round(sigma_plot * agb_scale, 1), "Mg/ha\n")
cat("  sigma_resid  =", round(sigma_resid * agb_scale, 1), "Mg/ha\n")
cat("  ICC (plot)   =", round(icc, 3), "\n")

# Fit statistics on original AGB scale
dat_lme$pred_fixed <- (fe[1] + fe[2] * dat_lme$RD) * dat_lme$f_ht
dat_lme$pred_blup  <- predict(fit) * dat_lme$f_ht
dat_lme$resid_fixed <- dat_lme$AGB_s - dat_lme$pred_fixed
dat_lme$resid_blup  <- dat_lme$AGB_s - dat_lme$pred_blup

rmse_fixed <- sqrt(mean(dat_lme$resid_fixed^2)) * agb_scale
rmse_blup  <- sqrt(mean(dat_lme$resid_blup^2))  * agb_scale
bias_fixed <- mean(dat_lme$resid_fixed) * agb_scale
bias_blup  <- mean(dat_lme$resid_blup)  * agb_scale
r2_fixed   <- 1 - sum(dat_lme$resid_fixed^2) / sum((dat_lme$AGB_s - mean(dat_lme$AGB_s))^2)
r2_blup    <- 1 - sum(dat_lme$resid_blup^2)  / sum((dat_lme$AGB_s - mean(dat_lme$AGB_s))^2)

cat("\nFit statistics (Mg/ha scale):\n")
cat("  Fixed effects only: RMSE =", round(rmse_fixed, 1),
    ", Bias =", round(bias_fixed, 2), ", R2 =", round(r2_fixed, 4), "\n")
cat("  With BLUPs:         RMSE =", round(rmse_blup, 1),
    ", Bias =", round(bias_blup, 2),  ", R2 =", round(r2_blup, 4), "\n")

# Save model summary
model_summary <- list(
  method   = "linearized_lme4_chapman_richards",
  k        = k_final,
  p        = p_final,
  k_nls    = k_nls,
  p_nls    = p_nls,
  fixed    = fe,
  sigma_plot  = sigma_plot,
  sigma_resid = sigma_resid,
  icc      = icc,
  rmse_fixed = rmse_fixed,
  rmse_blup  = rmse_blup,
  r2_fixed = r2_fixed,
  r2_blup  = r2_blup,
  h95      = h95_final,
  n_obs    = nrow(dat_lme),
  n_plots  = n_distinct(dat_lme$PlotID),
  agb_scale = agb_scale,
  ht_scale  = ht_scale,
  rd_ref    = RD_FULL_STOCKING
)
checkpoint_save(model_summary, file.path(RESULT_DIR, "blup_model_summary.rds"))


# =============================================================================
# STAGE 3: EXTRACT PLOT SPECIFIC ASYMPTOTIC AGB (BLUPs)
#
# The BLUP for plot i is:
#   Asym_i = (a0 + u_hat_i + a1 * RD_ref) * agb_scale
#
# where u_hat_i is the conditional mode of the random effect.
# Plots with more observations get BLUPs closer to their sample mean;
# plots with fewer observations are shrunk toward the population mean.
# =============================================================================

cat("\n\n=== Stage 3: Extracting plot-specific asymptotes ===\n")
t_blup <- timer_start("BLUP extraction")

# Extract random effects
re <- ranef(fit)$PlotID
re_a0 <- re[, 1]
names(re_a0) <- rownames(re)

# Compute conditional variances for uncertainty quantification
# condVar gives the posterior variance of each BLUP
re_cv <- ranef(fit, condVar = TRUE)
cond_var <- attr(re_cv$PlotID, "postVar")[1, 1, ]
names(cond_var) <- rownames(re_cv$PlotID)

# Build plot-level summary
# Identify which optional columns exist in the data
# ELEV/SLOPE/ASPECT come from the PLOT table join and may not be present
# FORTYPCD comes from the COND table join and may also be missing
optional_num  <- c("ELEV", "SLOPE", "ASPECT")
optional_char <- c("FORTYPCD")
for (mc in setdiff(optional_num, names(dat))) {
  cat("Note:", mc, "not in data (will be NA)\n")
  dat[[mc]] <- NA_real_
}
for (mc in setdiff(optional_char, names(dat))) {
  cat("Note:", mc, "not in data (will be NA)\n")
  dat[[mc]] <- NA_integer_
}

plot_info <- dat %>%
  group_by(PlotID) %>%
  summarize(
    mean_AGB    = mean(AGB, na.rm = TRUE),
    max_AGB     = max(AGB, na.rm = TRUE),
    mean_TopHt  = mean(TOPHT, na.rm = TRUE),
    max_TopHt   = max(TOPHT, na.rm = TRUE),
    mean_RD     = mean(RD, na.rm = TRUE),
    n_obs       = n(),
    n_years     = n_distinct(INVYR),
    LAT         = first(LAT),
    LON         = first(LON),
    ELEV        = first(ELEV),
    SLOPE       = first(SLOPE),
    ASPECT      = first(ASPECT),
    STATECD     = first(STATECD),
    ForType_code = as.character(ForType[1]),
    EPA_L3_CODE  = as.character(EPA_L3[1]),
    FORTYPCD     = first(FORTYPCD),
    .groups = "drop"
  )

# Match random effects to plots
plot_info$re_a0 <- re_a0[as.character(plot_info$PlotID)]
plot_info$re_a0[is.na(plot_info$re_a0)] <- 0

# BLUP conditional standard deviation (back to Mg/ha)
plot_info$re_sd <- sqrt(cond_var[as.character(plot_info$PlotID)]) * agb_scale
plot_info$re_sd[is.na(plot_info$re_sd)] <- sigma_plot * agb_scale

# Compute asymptote at full stocking (RD = 0.6)
plot_info$Asym_mean <- (fe[1] + plot_info$re_a0 + fe[2] * RD_FULL_STOCKING) * agb_scale

# Approximate 95% CI using conditional variance
plot_info$Asym_lower <- plot_info$Asym_mean - 1.96 * plot_info$re_sd
plot_info$Asym_upper <- plot_info$Asym_mean + 1.96 * plot_info$re_sd

# Shrinkage: how much each plot is pulled toward the mean
pop_asym <- (fe[1] + fe[2] * RD_FULL_STOCKING) * agb_scale
plot_info$shrinkage <- 1 - abs(plot_info$re_a0) / (abs(plot_info$re_a0) + sigma_resid / sqrt(plot_info$n_obs))

# Metadata
plot_info$k <- k_final
plot_info$p <- p_final
plot_info$model <- "linearized_lme4_chapman_richards"

timer_stop(t_blup)

# Report
cat("\nAsymptotic AGB at RD=0.6 (Mg/ha):\n")
print(summary(plot_info$Asym_mean))
cat("Negative asymptotes:", sum(plot_info$Asym_mean < 0), "\n")
cat("Asymptotes > 500 Mg/ha:", sum(plot_info$Asym_mean > 500), "\n")
cat("Asymptotes > 1000 Mg/ha:", sum(plot_info$Asym_mean > 1000), "\n")
cat("Population mean asymptote:", round(pop_asym, 1), "Mg/ha\n")
cat("Median conditional SE:", round(median(plot_info$re_sd, na.rm = TRUE), 1), "Mg/ha\n")
cat("Height at 95% of asymptote:", round(h95_final, 1), "m\n")

# Save
plot_asymptotes <- plot_info %>%
  select(PlotID, Asym_mean, Asym_lower, Asym_upper, re_a0, re_sd, shrinkage,
         mean_AGB, max_AGB, mean_TopHt, max_TopHt, mean_RD,
         n_obs, n_years, LAT, LON, ELEV, SLOPE, ASPECT, STATECD,
         ForType_code, EPA_L3_CODE, FORTYPCD, k, p, model)

checkpoint_save(plot_asymptotes, file.path(RESULT_DIR, "blup_plot_asymptotes.rds"))
write.csv(plot_asymptotes, file.path(RESULT_DIR, "blup_plot_asymptotes.csv"),
          row.names = FALSE)


# =============================================================================
# DIAGNOSTIC FIGURES
# =============================================================================

cat("\n\n=== Diagnostic Figures ===\n")
t_diag <- timer_start("Diagnostics")

# Publication-ready base theme
theme_pub <- theme_minimal(base_size = 12) +
  theme(
    panel.grid.minor = element_blank(),
    axis.title = element_text(size = 12),
    axis.text = element_text(size = 10),
    legend.position = "bottom",
    strip.text = element_text(size = 11, face = "bold"),
    plot.title = element_text(size = 14, face = "bold"),
    plot.margin = margin(10, 10, 10, 10)
  )

samp <- plot_asymptotes[sample(nrow(plot_asymptotes),
                                min(nrow(plot_asymptotes), 50000)), ]

# Panel A: Observed mean AGB vs BLUP asymptote
p1 <- ggplot(samp, aes(x = mean_AGB, y = Asym_mean)) +
  geom_point(alpha = 0.05, size = 0.3, color = "steelblue") +
  geom_abline(slope = 1, intercept = 0, color = "red", linetype = "dashed") +
  labs(x = "Observed mean AGB (Mg/ha)",
       y = "Asymptotic AGB at RD = 0.6 (Mg/ha)",
       title = "A) Observed vs asymptotic AGB") +
  coord_cartesian(xlim = c(0, 600), ylim = c(0, 800)) +
  theme_pub

# Panel B: Asymptote distribution by ecoregion (top 15)
top_eco <- samp %>%
  count(EPA_L3_CODE) %>%
  arrange(desc(n)) %>%
  slice_head(n = 15) %>%
  pull(EPA_L3_CODE)

p2 <- ggplot(samp %>% filter(EPA_L3_CODE %in% top_eco),
             aes(x = reorder(EPA_L3_CODE, Asym_mean, FUN = median), y = Asym_mean)) +
  geom_boxplot(fill = "steelblue", alpha = 0.5, outlier.size = 0.3) +
  coord_flip(ylim = c(0, 800)) +
  labs(x = "EPA Level III Ecoregion", y = "Asymptotic AGB (Mg/ha)",
       title = "B) Asymptote by ecoregion") +
  theme_pub

# Panel C: Shrinkage vs sample size
p3 <- ggplot(samp, aes(x = n_obs, y = shrinkage)) +
  geom_point(alpha = 0.05, size = 0.3, color = "darkgreen") +
  labs(x = "Number of observations per plot",
       y = "Shrinkage toward population mean",
       title = "C) BLUP shrinkage") +
  theme_pub

# Panel D: Spatial map
p4 <- ggplot(samp %>% filter(!is.na(LON), !is.na(LAT)),
             aes(x = LON, y = LAT, color = Asym_mean)) +
  geom_point(size = 0.15, alpha = 0.5) +
  scale_color_viridis_c(option = "D", name = "Asym\n(Mg/ha)",
                         limits = c(0, 600),
                         oob = scales::squish) +
  labs(title = "D) Spatial distribution of asymptotic AGB") +
  coord_quickmap(xlim = c(-125, -66), ylim = c(24, 50)) +
  theme_pub +
  theme(axis.title = element_blank())

# Combine
p_diag <- (p1 + p2) / (p3 + p4) +
  plot_annotation(
    title = sprintf("BLUP Asymptotic AGB (k=%.4f, p=%.2f, n=%s plots, RMSE=%.1f Mg/ha)",
                    k_final, p_final,
                    format(nrow(plot_asymptotes), big.mark = ","), rmse_blup),
    theme = theme(plot.title = element_text(size = 14, face = "bold"))
  )

ggsave(file.path(RESULT_DIR, "blup_diagnostic_panel.png"), p_diag,
       width = 30, height = 22, units = "cm", dpi = 300, bg = "white")


# Residual diagnostics (observation level)
samp_obs <- dat_lme[sample(nrow(dat_lme), min(100000, nrow(dat_lme))), ]
samp_obs$pred_agb <- predict(fit, newdata = samp_obs) * samp_obs$f_ht * agb_scale
samp_obs$obs_agb  <- samp_obs$AGB
samp_obs$resid_agb <- samp_obs$obs_agb - samp_obs$pred_agb

pr1 <- ggplot(samp_obs, aes(x = pred_agb, y = obs_agb)) +
  geom_point(alpha = 0.02, size = 0.3) +
  geom_abline(color = "red") +
  labs(x = "Predicted AGB (Mg/ha)", y = "Observed AGB (Mg/ha)",
       title = "A) Observed vs Predicted") +
  theme_pub

pr2 <- ggplot(samp_obs, aes(x = pred_agb, y = resid_agb)) +
  geom_point(alpha = 0.02, size = 0.3) +
  geom_hline(yintercept = 0, color = "red") +
  geom_smooth(se = FALSE, color = "blue", linewidth = 0.5) +
  labs(x = "Predicted AGB (Mg/ha)", y = "Residual (Mg/ha)",
       title = "B) Residuals vs Predicted") +
  theme_pub

pr3 <- ggplot(samp_obs, aes(sample = resid_agb)) +
  stat_qq(alpha = 0.02, size = 0.3) +
  stat_qq_line(color = "red") +
  labs(title = "C) Normal Q-Q") +
  theme_pub

pr4 <- ggplot(samp_obs, aes(x = resid_agb)) +
  geom_histogram(bins = 50, fill = "steelblue", color = "white") +
  geom_vline(xintercept = 0, color = "red") +
  labs(x = "Residual (Mg/ha)", y = "Count",
       title = "D) Residual Distribution") +
  theme_pub

p_resid <- (pr1 + pr2) / (pr3 + pr4) +
  plot_annotation(title = "Observation-level residual diagnostics")

ggsave(file.path(RESULT_DIR, "blup_residual_diagnostics.png"), p_resid,
       width = 30, height = 22, units = "cm", dpi = 300, bg = "white")

timer_stop(t_diag)


# =============================================================================
# FINALIZE
# =============================================================================

wall_total <- timer_stop(t_total)
status_update(WORK_DIR, "Stage2_BLUP", "COMPLETE",
              sprintf("%d plots, median=%.0f, RMSE=%.1f, k=%.4f, p=%.2f, R2=%.4f",
                      nrow(plot_asymptotes),
                      median(plot_asymptotes$Asym_mean),
                      rmse_blup, k_final, p_final, r2_blup),
              wall_min = wall_total)

cat("\n=== Stage 2 complete. Output: blup_plot_asymptotes.rds ===\n")
cat("Ready for Stage 3 (environmental extraction) and Stage 4 (RF mapping).\n")
