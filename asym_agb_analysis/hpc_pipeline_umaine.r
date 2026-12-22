###############################################################################
# Asymptotic AGB Pipeline (v5) — reduce_sum + crossed random effects
#
# Model structure:
#   AGB = Asym * f(TopHt, k, p) + error
#   Asym = a0 + b_fortype[fortype] + b_eco[eco] + b_plot[plot] + a1*RD
#
# Three crossed random effects on the asymptote:
#   - Forest type (FORTYPCD): species composition effect (~40-60 groups)
#   - EPA Level III ecoregion: broad geographic/climatic effect (~70-85 groups)
#   - Plot (STATECD_UNITCD_COUNTYCD_PLOT): local site quality (~135K)
#
# Uses Stan reduce_sum for within-chain parallelism across 96 threads.
# Pathfinder first (no Hessian), Laplace fallback for small problems.
#
# Phase 0: Data prep (interactive, ~5-10 min, includes EPA L3 extraction)
# Phase 1: MAP + Pathfinder on full CONUS (~3-6 hr, 96 cores)
# Phase 2: Profile p for Chapman-Richards (~12-20 hr, 96 cores, 0.15 spacing)
#           Incremental checkpoints: auto-resumes if resubmitted after timeout
# Phase 1b: Refit with best p if p != 1 (~3-6 hr, 96 cores)
# Phase 5: Environmental covariate extraction + RF (~30-60 min, separate script)
###############################################################################

# ============================================================================
# GLOBAL SETTINGS (all paths and constants from config.r)
# ============================================================================

# Locate config.r relative to this script
if (!exists("BASE_DIR")) {
  .this_dir <- tryCatch(dirname(sys.frame(1)$ofile), error = function(e) getwd())
  source(file.path(.this_dir, "config.r"))
}


# ============================================================================
# UTILITY: Run pathfinder with threading (handles cmdstanr version differences)
#
# cmdstanr versions vary in how they accept thread counts for pathfinder:
#   - threads_per_chain (cmdstanr >= 0.8, matches $sample())
#   - threads (some versions)
#   - num_threads (CmdStan CLI convention)
#   - no argument (relies on STAN_NUM_THREADS env var)
# This helper tries each in order until one works.
# ============================================================================

run_pathfinder_threaded <- function(model, sdata, n_thr,
                                     num_paths = 8, draws = 4000, init_val = 0.1) {
  # Try 1: threads_per_chain
  res <- tryCatch({
    cat("  Trying pathfinder with threads_per_chain =", n_thr, "...\n")
    model$pathfinder(data = sdata, num_paths = num_paths, draws = draws,
                     init = init_val, threads_per_chain = n_thr)
  }, error = function(e) e)
  if (!inherits(res, "error")) return(res)
  cat("    ->", conditionMessage(res), "\n")

  # Try 2: threads
  res <- tryCatch({
    cat("  Trying pathfinder with threads =", n_thr, "...\n")
    model$pathfinder(data = sdata, num_paths = num_paths, draws = draws,
                     init = init_val, threads = n_thr)
  }, error = function(e) e)
  if (!inherits(res, "error")) return(res)
  cat("    ->", conditionMessage(res), "\n")

  # Try 3: num_threads
  res <- tryCatch({
    cat("  Trying pathfinder with num_threads =", n_thr, "...\n")
    model$pathfinder(data = sdata, num_paths = num_paths, draws = draws,
                     init = init_val, num_threads = n_thr)
  }, error = function(e) e)
  if (!inherits(res, "error")) return(res)
  cat("    ->", conditionMessage(res), "\n")

  # Try 4: no explicit threading (env var only)
  res <- tryCatch({
    cat("  Trying pathfinder without explicit threading arg...\n")
    model$pathfinder(data = sdata, num_paths = num_paths, draws = draws,
                     init = init_val)
  }, error = function(e) e)
  if (!inherits(res, "error")) return(res)

  stop("All pathfinder threading strategies failed. Last error: ", conditionMessage(res))
}


# ============================================================================
# PHASE 0: DATA PREPARATION
# ============================================================================

phase0_prepare <- function() {
  cat("=== Phase 0: Sourcing data_prep_module.r ===\n")
  source(file.path(BASE_DIR, "data_prep_module.r"))
}


# ============================================================================
# STAN MODELS
# ============================================================================

write_stan_models <- function() {

  dir.create(MODEL_DIR, showWarnings = FALSE, recursive = TRUE)

  # Helper: only write if content changed (preserves CmdStan compiled cache)
  write_if_changed <- function(code, path) {
    if (file.exists(path) && identical(readLines(path), strsplit(code, "\n")[[1]])) {
      cat("  Stan model unchanged:", basename(path), "(cached)\n")
    } else {
      writeLines(code, path)
      cat("  Stan model written:", basename(path), "\n")
    }
  }

  # --------------------------------------------------------------------------
  # Monomolecular with reduce_sum + crossed random effects
  #
  # Three crossed random effects on the asymptote:
  #   b_fortype[K] : forest type (species composition)
  #   b_eco[E]     : EPA L3 ecoregion (geographic/climatic)
  #   b_plot[J]    : plot (local site quality)
  #
  # reduce_sum partitions the N observations across threads for
  # parallel gradient evaluation. Each shard gets a contiguous slice
  # of the data arrays.
  # --------------------------------------------------------------------------
  # --------------------------------------------------------------------------
  # PRIORS rationale (AGB scaled by 100, TopHt in METERS, RD raw 0-1):
  #
  # a0: base asymptote intercept. Typical AGB max 200-600 Mg/ha -> 2-6 scaled.
  # a1: RD effect on asymptote. At full stocking (RD=0.6), a1*0.6 adds to a0.
  #     Expect 50-200 Mg/ha -> a1 ~ 1-3 scaled.
  # k:  rate parameter. TopHt in METERS (range ~3-35m).
  #     For 80% of asymptote at TopHt=30m: k = -ln(0.2)/30 ~ 0.054
  #     For 50% at 15m: k ~ 0.046
  #     Reasonable range: 0.01-0.30. Lower bound 0.005 prevents near-linear.
  # sigma_*: random effect SDs. Upper bounds prevent runaway.
  #     max 3.0 scaled = 300 Mg/ha, far above any real variation.
  # --------------------------------------------------------------------------
  write_if_changed('
functions {
  real partial_sum_lpmf(array[] int slice_obs,
                        int start, int end,
                        vector AGB, vector TopHt, vector RD,
                        array[] int plot_id, array[] int fortype_id, array[] int eco_id,
                        real a0, real a1, real k, real sigma,
                        vector b_fortype, vector b_eco, vector b_plot) {
    real lp = 0;
    for (n in start:end) {
      real Asym = a0 + b_fortype[fortype_id[n]] + b_eco[eco_id[n]]
                  + b_plot[plot_id[n]] + a1 * RD[n];
      real mu = Asym * (1 - exp(-k * TopHt[n]));
      lp += normal_lpdf(AGB[n] | mu, sigma);
    }
    return lp;
  }
}
data {
  int<lower=0> N;
  int<lower=0> J;           // number of plots
  int<lower=0> K;           // number of forest types
  int<lower=0> E;           // number of ecoregions
  array[N] int<lower=1,upper=J> plot_id;
  array[N] int<lower=1,upper=K> fortype_id;
  array[N] int<lower=1,upper=E> eco_id;
  vector[N] AGB;            // AGB/100 (scaled Mg/ha)
  vector[N] TopHt;          // height in METERS (not scaled)
  vector[N] RD;
  int<lower=1> grainsize;
}
parameters {
  real<lower=0.5, upper=10.0> a0;         // 50-1000 Mg/ha
  real<lower=0, upper=5.0> a1;            // 0-500 Mg/ha per unit RD (positive)
  real<lower=0.005, upper=0.50> k;        // meter-scale rate; prevents near-linear
  real<lower=0> sigma;
  real<lower=0, upper=3.0> sigma_fortype; // max 300 Mg/ha among forest types
  real<lower=0, upper=3.0> sigma_eco;     // max 300 Mg/ha among ecoregions
  real<lower=0, upper=3.0> sigma_plot;    // max 300 Mg/ha among plots
  vector[K] z_fortype;
  vector[E] z_eco;
  vector[J] z_plot;
}
transformed parameters {
  vector[K] b_fortype = sigma_fortype * z_fortype;
  vector[E] b_eco = sigma_eco * z_eco;
  vector[J] b_plot = sigma_plot * z_plot;
}
model {
  // Priors (AGB/100, TopHt in meters)
  a0 ~ normal(3.0, 1.5);           // ~300 Mg/ha, most mass 50-600
  a1 ~ normal(1.5, 1.0);           // ~150 Mg/ha per unit RD
  k  ~ normal(0.06, 0.04);         // meter-scale; 80% at 30m ~ 0.054
  sigma ~ exponential(3.0);         // mean 0.33 -> 33 Mg/ha residual
  sigma_fortype ~ exponential(3.0);
  sigma_eco ~ exponential(3.0);
  sigma_plot ~ exponential(3.0);

  z_fortype ~ std_normal();
  z_eco ~ std_normal();
  z_plot ~ std_normal();

  // Likelihood via reduce_sum (auto partitions across threads)
  array[N] int seq_obs;
  for (n in 1:N) seq_obs[n] = n;

  target += reduce_sum(partial_sum_lpmf, seq_obs, grainsize,
                       AGB, TopHt, RD, plot_id, fortype_id, eco_id,
                       a0, a1, k, sigma, b_fortype, b_eco, b_plot);
}
generated quantities {
  // Plot asymptote at full stocking (RD = 0.6) for every plot
  vector[J] Asym_plot;
  for (j in 1:J) {
    Asym_plot[j] = a0 + b_plot[j];
  }

  // Forest type effects (mean across eco and plot)
  vector[K] Asym_fortype;
  for (kk in 1:K) {
    Asym_fortype[kk] = a0 + b_fortype[kk] + a1 * 0.6;
  }

  // Ecoregion effects
  vector[E] Asym_eco;
  for (e in 1:E) {
    Asym_eco[e] = a0 + b_eco[e] + a1 * 0.6;
  }
}
', file.path(MODEL_DIR, "asym_agb_mono.stan"))


  # --------------------------------------------------------------------------
  # Chapman-Richards with fixed p, reduce_sum + crossed random effects
  # Same bounds and priors as monomolecular (TopHt in meters)
  # --------------------------------------------------------------------------
  write_if_changed('
functions {
  real partial_sum_lpmf(array[] int slice_obs,
                        int start, int end,
                        vector AGB, vector TopHt, vector RD,
                        array[] int plot_id, array[] int fortype_id, array[] int eco_id,
                        real a0, real a1, real k, real p_fixed, real sigma,
                        vector b_fortype, vector b_eco, vector b_plot) {
    real lp = 0;
    for (n in start:end) {
      real Asym = a0 + b_fortype[fortype_id[n]] + b_eco[eco_id[n]]
                  + b_plot[plot_id[n]] + a1 * RD[n];
      real mu = Asym * pow(1 - exp(-k * TopHt[n]), p_fixed);
      lp += normal_lpdf(AGB[n] | mu, sigma);
    }
    return lp;
  }
}
data {
  int<lower=0> N;
  int<lower=0> J;
  int<lower=0> K;
  int<lower=0> E;
  array[N] int<lower=1,upper=J> plot_id;
  array[N] int<lower=1,upper=K> fortype_id;
  array[N] int<lower=1,upper=E> eco_id;
  vector[N] AGB;            // AGB/100
  vector[N] TopHt;          // height in METERS
  vector[N] RD;
  real<lower=0> p_fixed;
  int<lower=1> grainsize;
}
parameters {
  real<lower=0.5, upper=10.0> a0;
  real<lower=0, upper=5.0> a1;
  real<lower=0.005, upper=0.50> k;        // meter-scale rate
  real<lower=0> sigma;
  real<lower=0, upper=3.0> sigma_fortype;
  real<lower=0, upper=3.0> sigma_eco;
  real<lower=0, upper=3.0> sigma_plot;
  vector[K] z_fortype;
  vector[E] z_eco;
  vector[J] z_plot;
}
transformed parameters {
  vector[K] b_fortype = sigma_fortype * z_fortype;
  vector[E] b_eco = sigma_eco * z_eco;
  vector[J] b_plot = sigma_plot * z_plot;
}
model {
  a0 ~ normal(3.0, 1.5);
  a1 ~ normal(1.5, 1.0);
  k  ~ normal(0.06, 0.04);     // meter-scale
  sigma ~ exponential(3.0);
  sigma_fortype ~ exponential(3.0);
  sigma_eco ~ exponential(3.0);
  sigma_plot ~ exponential(3.0);

  z_fortype ~ std_normal();
  z_eco ~ std_normal();
  z_plot ~ std_normal();

  array[N] int seq_obs;
  for (n in 1:N) seq_obs[n] = n;

  target += reduce_sum(partial_sum_lpmf, seq_obs, grainsize,
                       AGB, TopHt, RD, plot_id, fortype_id, eco_id,
                       a0, a1, k, p_fixed, sigma, b_fortype, b_eco, b_plot);
}
generated quantities {
  vector[J] Asym_plot;
  for (j in 1:J) {
    Asym_plot[j] = a0 + b_plot[j];
  }

  vector[K] Asym_fortype;
  for (kk in 1:K) {
    Asym_fortype[kk] = a0 + b_fortype[kk] + a1 * 0.6;
  }

  vector[E] Asym_eco;
  for (e in 1:E) {
    Asym_eco[e] = a0 + b_eco[e] + a1 * 0.6;
  }
}
', file.path(MODEL_DIR, "asym_agb_cr_profile.stan"))

  cat("Stan models ready in", MODEL_DIR, "\n")
}


# ============================================================================
# PHASE 1: MAP + PATHFINDER ON FULL CONUS (96 threads, reduce_sum)
#
# Crossed random effects: ForType + EcoL3 + Plot
# reduce_sum parallelizes likelihood across STAN_NUM_THREADS
# Expected: ~5-15 min MAP (96 threads), ~10-30 min Pathfinder
# ============================================================================

phase1_map_laplace <- function() {

  library(cmdstanr)
  library(dplyr)
  library(ggplot2)

  n_threads <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", "4"))
  Sys.setenv(STAN_NUM_THREADS = n_threads)
  cat("Phase 1 using", n_threads, "threads for reduce_sum\n")
  cat("STAN_NUM_THREADS =", Sys.getenv("STAN_NUM_THREADS"), "\n\n")

  t_phase1 <- timer_start("Phase 1: MAP + Pathfinder (full CONUS)")

  # ---- Load data ----
  dat <- readRDS(file.path(WORK_DIR, "dat_prepared.rds"))
  cat("Data:", nrow(dat), "obs,", n_distinct(dat$PlotID), "plots,",
      nlevels(dat$ForType), "forest types,", nlevels(dat$EPA_L3), "ecoregions\n")
  cat("R memory after data load:\n"); print(gc())
  cat("\n")

  # ---- Compile Stan model ----
  write_stan_models()
  t_compile <- timer_start("Stan compilation")
  mod <- cmdstan_model(file.path(MODEL_DIR, "asym_agb_mono.stan"),
                       cpp_options = list(stan_threads = TRUE))
  timer_stop(t_compile)

  # ---- Prepare Stan data ----
  plot_levels    <- levels(dat$PlotID)
  fortype_levels <- levels(dat$ForType)
  eco_levels     <- levels(dat$EPA_L3)

  # Optimal grainsize: N / (2 * threads) gives each thread ~2 chunks
  grainsize <- max(1, as.integer(nrow(dat) / (2 * n_threads)))

  stan_data <- list(
    N = nrow(dat),
    J = length(plot_levels),
    K = length(fortype_levels),
    E = length(eco_levels),
    plot_id    = as.integer(dat$PlotID),
    fortype_id = as.integer(dat$ForType),
    eco_id     = as.integer(dat$EPA_L3),
    AGB   = dat$AGB_s,
    TopHt = dat$TopHt_m,
    RD    = dat$RD,
    grainsize = grainsize
  )
  cat("Stan data: N =", format(stan_data$N, big.mark = ","),
      ", J =", format(stan_data$J, big.mark = ","),
      ", K =", stan_data$K, ", E =", stan_data$E,
      ", grainsize =", grainsize, "\n")

  # Sanity checks
  stopifnot("NAs in AGB_s" = !any(is.na(stan_data$AGB)))
  stopifnot("NAs in TopHt_m" = !any(is.na(stan_data$TopHt)))
  stopifnot("NAs in RD" = !any(is.na(stan_data$RD)))
  stopifnot("Infs in data" = !any(is.infinite(stan_data$AGB)) &
            !any(is.infinite(stan_data$TopHt)) & !any(is.infinite(stan_data$RD)))
  stopifnot("plot_id range" = all(stan_data$plot_id >= 1) &
            all(stan_data$plot_id <= stan_data$J))
  stopifnot("fortype_id range" = all(stan_data$fortype_id >= 1) &
            all(stan_data$fortype_id <= stan_data$K))
  stopifnot("eco_id range" = all(stan_data$eco_id >= 1) &
            all(stan_data$eco_id <= stan_data$E))
  cat("Stan data sanity checks: PASS\n\n")

  # ---- MAP optimization ----
  # Biologically informed starting values to avoid pathological local optima
  # where k -> 0 and random effect SDs explode
  init_fun <- function() {
    list(
      a0 = 3.0,                # 300 Mg/ha
      a1 = 1.5,                # 150 Mg/ha per unit RD
      k  = 0.06,               # meter-scale: 80% at ~27m
      sigma = 0.3,             # 30 Mg/ha residual
      sigma_fortype = 0.3,     # 30 Mg/ha
      sigma_eco = 0.3,         # 30 Mg/ha
      sigma_plot = 0.5,        # 50 Mg/ha
      z_fortype = rep(0, stan_data$K),
      z_eco = rep(0, stan_data$E),
      z_plot = rep(0, stan_data$J)
    )
  }

  t_map <- timer_start("MAP optimization (L-BFGS)")
  fit_map <- mod$optimize(
    data       = stan_data,
    algorithm  = "lbfgs",
    iter       = 50000,
    tol_rel_grad = 1e-10,
    history_size = 10,
    init       = init_fun,
    threads    = n_threads,
    jacobian   = FALSE
  )
  timer_stop(t_map)

  fixed_pars <- c("a0", "a1", "k", "sigma",
                   "sigma_fortype", "sigma_eco", "sigma_plot")
  map_summary <- fit_map$summary(fixed_pars)
  cat("\nMAP estimates (scaled):\n")
  print(map_summary)

  cat("\nBack-transformed:\n")
  a0_hat <- map_summary$estimate[map_summary$variable == "a0"]
  a1_hat <- map_summary$estimate[map_summary$variable == "a1"]
  sig_ft <- map_summary$estimate[map_summary$variable == "sigma_fortype"]
  sig_ec <- map_summary$estimate[map_summary$variable == "sigma_eco"]
  sig_pl <- map_summary$estimate[map_summary$variable == "sigma_plot"]
  cat("  a0 (intercept):", round(a0_hat * agb_scale, 1), agb_units, "\n")
  cat("  a1 (RD effect):", round(a1_hat * agb_scale, 1), agb_units, "per unit RD\n")
  cat("  Asymptote at RD=0.6:",
      round((a0_hat + a1_hat * 0.6) * agb_scale, 1), agb_units, "\n")
  cat("  sigma_fortype:", round(sig_ft * agb_scale, 1), agb_units, "\n")
  cat("  sigma_eco:    ", round(sig_ec * agb_scale, 1), agb_units, "\n")
  cat("  sigma_plot:   ", round(sig_pl * agb_scale, 1), agb_units, "\n")

  checkpoint_save(map_summary, file.path(RESULT_DIR, "phase1_map_summary.rds"))
  status_update(WORK_DIR, "Phase1_MAP", "COMPLETE",
                sprintf("a0=%.3f, k=%.4f, sig_ft=%.3f, sig_eco=%.3f, sig_plot=%.3f",
                        a0_hat, map_summary$estimate[map_summary$variable == "k"],
                        sig_ft, sig_ec, sig_pl))

  # ---- Posterior approximation: Pathfinder (no Hessian needed) ----
  cat("\nFreeing memory before Pathfinder...\n")
  gc(verbose = FALSE)

  # Ensure STAN_NUM_THREADS is visible inside R (not just the shell)
  if (Sys.getenv("STAN_NUM_THREADS") == "") {
    Sys.setenv(STAN_NUM_THREADS = n_threads)
    cat("  Set STAN_NUM_THREADS =", n_threads, "from R\n")
  } else {
    cat("  STAN_NUM_THREADS =", Sys.getenv("STAN_NUM_THREADS"), "(from shell)\n")
  }

  t_pf <- timer_start("Pathfinder (8 paths, 4000 draws)")
  fit_pathfinder <- tryCatch({
    run_pathfinder_threaded(mod, stan_data, n_threads)
  }, error = function(e) {
    cat("  Pathfinder failed:", e$message, "\n")
    NULL
  })
  timer_stop(t_pf)

  pathfinder_ok <- FALSE
  if (!is.null(fit_pathfinder)) {
    pathfinder_ok <- tryCatch({
      test_draws <- fit_pathfinder$draws("lp__", format = "matrix")
      cat("  Pathfinder draws verified OK (", nrow(test_draws), "draws)\n")
      TRUE
    }, error = function(e) {
      cat("  Pathfinder draws NOT retrievable:", e$message, "\n")
      FALSE
    })
  }

  # Laplace fallback only for small problems (Hessian is intractable for J > 50K)
  laplace_ok <- FALSE
  LAPLACE_J_LIMIT <- 50000
  total_re <- stan_data$J + stan_data$K + stan_data$E
  if (!pathfinder_ok && total_re <= LAPLACE_J_LIMIT) {
    cat("  Pathfinder unavailable; trying Laplace (total RE =", total_re, ")...\n")
    gc(verbose = FALSE)
    t_lap <- timer_start("Laplace approximation (4000 draws)")
    fit_laplace <- tryCatch({
      mod$laplace(
        data     = stan_data,
        mode     = fit_map,
        draws    = 4000,
        threads  = n_threads,
        jacobian = FALSE
      )
    }, error = function(e) {
      cat("  Laplace failed:", e$message, "\n")
      NULL
    })
    timer_stop(t_lap)

    if (!is.null(fit_laplace)) {
      laplace_ok <- tryCatch({
        fit_laplace$draws("lp__", format = "matrix")
        TRUE
      }, error = function(e) {
        cat("  Laplace draws not retrievable:", e$message, "\n")
        FALSE
      })
    }
  } else if (!pathfinder_ok) {
    cat("  Skipping Laplace: total RE =", total_re, "> limit of", LAPLACE_J_LIMIT, "\n")
  }

  # Select best available method
  if (pathfinder_ok && laplace_ok) {
    pf_lp  <- median(fit_pathfinder$draws("lp__", format = "matrix"))
    lap_lp <- median(fit_laplace$draws("lp__", format = "matrix"))
    cat("  Pathfinder median lp__:", round(pf_lp, 1), "\n")
    cat("  Laplace median lp__:   ", round(lap_lp, 1), "\n")
    if (pf_lp >= lap_lp) {
      fit_posterior <- fit_pathfinder; method_used <- "pathfinder"
    } else {
      fit_posterior <- fit_laplace; method_used <- "laplace"
    }
  } else if (pathfinder_ok) {
    fit_posterior <- fit_pathfinder; method_used <- "pathfinder"
  } else if (laplace_ok) {
    fit_posterior <- fit_laplace; method_used <- "laplace"
  } else {
    stop("FATAL: Both Pathfinder and Laplace failed. Check stderr log.")
  }
  cat("  Using:", method_used, "\n")
  status_update(WORK_DIR, "Phase1_posterior", "COMPLETE",
                sprintf("method=%s", method_used))

  # ---- Extract results from draws ----
  t_blup <- timer_start("Random effect extraction")

  # Helper for fast column summaries
  fast_col_summary <- function(draws_mat) {
    if (requireNamespace("matrixStats", quietly = TRUE)) {
      list(
        mean  = colMeans(draws_mat),
        sd    = matrixStats::colSds(draws_mat),
        q025  = matrixStats::colQuantiles(draws_mat, probs = 0.025),
        q975  = matrixStats::colQuantiles(draws_mat, probs = 0.975)
      )
    } else {
      list(
        mean  = colMeans(draws_mat),
        sd    = apply(draws_mat, 2, sd),
        q025  = apply(draws_mat, 2, quantile, 0.025),
        q975  = apply(draws_mat, 2, quantile, 0.975)
      )
    }
  }

  # Plot level asymptotes (site specific, the primary deliverable)
  # Asym_plot = a0 + b_plot[j] (does not include ForType, Eco, or RD)
  # Full asymptote at RD=0.6 for plot j = Asym_plot[j] + b_fortype[k] + b_eco[e] + a1*0.6
  # We compute the COMPLETE plot specific asymptote by adding the draws
  cat("Computing full plot specific asymptotes...\n")

  # Get draws for fixed effects and random effects
  a0_draws  <- as.vector(fit_posterior$draws("a0", format = "matrix"))
  a1_draws  <- as.vector(fit_posterior$draws("a1", format = "matrix"))
  b_plot_draws    <- fit_posterior$draws("b_plot", format = "matrix")
  b_fortype_draws <- fit_posterior$draws("b_fortype", format = "matrix")
  b_eco_draws     <- fit_posterior$draws("b_eco", format = "matrix")

  n_draws <- length(a0_draws)
  cat("  Working with", n_draws, "posterior draws\n")

  # For each plot, compute the full asymptote at RD = 0.6
  # Asym_full[j] = a0 + b_fortype[fortype_of_plot_j] + b_eco[eco_of_plot_j]
  #                + b_plot[j] + a1 * 0.6
  # Get modal (most common) fortype and eco for each plot
  plot_info <- dat %>%
    group_by(PlotID) %>%
    summarize(
      fortype_idx = as.integer(ForType[1]),
      eco_idx     = as.integer(EPA_L3[1]),
      mean_AGB    = mean(AGB, na.rm = TRUE),
      mean_TopHt  = mean(TOPHT, na.rm = TRUE),
      mean_RD     = mean(RD, na.rm = TRUE),
      n_obs       = n(),
      LAT = first(LAT), LON = first(LON),
      ELEV = first(ELEV),
      ForType_code = as.character(ForType[1]),
      EPA_L3_code  = as.character(EPA_L3[1]),
      .groups = "drop"
    )

  J <- length(plot_levels)
  asym_full <- matrix(NA_real_, nrow = n_draws, ncol = J)

  cat("  Computing", J, "plot asymptotes across", n_draws, "draws...\n")
  for (j in seq_len(J)) {
    ft_j  <- plot_info$fortype_idx[j]
    eco_j <- plot_info$eco_idx[j]
    asym_full[, j] <- a0_draws +
      b_fortype_draws[, ft_j] +
      b_eco_draws[, eco_j] +
      b_plot_draws[, j] +
      a1_draws * RD_FULL_STOCKING
  }

  # Summarize
  asym_summ <- fast_col_summary(asym_full)

  plot_asymptotes <- data.frame(
    PlotID     = plot_levels,
    Asym_mean  = asym_summ$mean * agb_scale,
    Asym_sd    = asym_summ$sd * agb_scale,
    Asym_q025  = asym_summ$q025 * agb_scale,
    Asym_q975  = asym_summ$q975 * agb_scale
  ) %>%
    left_join(plot_info %>% select(PlotID, mean_AGB, mean_TopHt, mean_RD,
                                    n_obs, LAT, LON, ELEV,
                                    ForType_code, EPA_L3_code),
              by = "PlotID")

  cat("\nAsymptote at RD=0.6 (", agb_units, "):\n", sep = "")
  print(summary(plot_asymptotes$Asym_mean))

  # Forest type effects
  ft_summ <- fast_col_summary(b_fortype_draws)
  fortype_effects <- data.frame(
    ForType = fortype_levels,
    effect_mean = ft_summ$mean * agb_scale,
    effect_sd   = ft_summ$sd * agb_scale
  )
  cat("\nForest type effects (", agb_units, "):\n", sep = "")
  print(fortype_effects %>% arrange(desc(abs(effect_mean))) %>% head(10))

  # Ecoregion effects
  eco_summ <- fast_col_summary(b_eco_draws)
  eco_effects <- data.frame(
    EPA_L3 = eco_levels,
    effect_mean = eco_summ$mean * agb_scale,
    effect_sd   = eco_summ$sd * agb_scale
  )
  cat("\nEcoregion effects (", agb_units, "):\n", sep = "")
  print(eco_effects %>% arrange(desc(abs(effect_mean))) %>% head(10))

  timer_stop(t_blup)

  # ---- Save results ----
  checkpoint_save(plot_asymptotes,
                  file.path(RESULT_DIR, "phase1_plot_asymptotes.rds"),
                  sprintf("(%d plots)", nrow(plot_asymptotes)))
  write.csv(plot_asymptotes,
            file.path(RESULT_DIR, "phase1_plot_asymptotes.csv"),
            row.names = FALSE)
  saveRDS(fortype_effects, file.path(RESULT_DIR, "phase1_fortype_effects.rds"))
  saveRDS(eco_effects, file.path(RESULT_DIR, "phase1_eco_effects.rds"))

  # ---- Diagnostic plots ----
  p1 <- ggplot(plot_asymptotes, aes(x = mean_AGB, y = Asym_mean)) +
    geom_point(alpha = 0.05, size = 0.3) +
    geom_abline(slope = 1, intercept = 0, color = "red", linetype = "dashed") +
    labs(x = paste0("Observed mean AGB (", agb_units, ")"),
         y = paste0("Asymptote at RD=0.6 (", agb_units, ")"),
         title = "Phase 1: Plot asymptotes vs observed AGB") +
    theme_minimal()
  ggsave(file.path(RESULT_DIR, "phase1_obs_vs_pred.png"), p1,
         width = 8, height = 7, dpi = 150)

  p2 <- ggplot(plot_asymptotes, aes(x = Asym_mean)) +
    geom_histogram(bins = 100, fill = "steelblue", alpha = 0.7) +
    labs(x = paste0("Asymptotic AGB at RD=0.6 (", agb_units, ")"),
         title = "Phase 1: Distribution of biomass carrying capacity") +
    theme_minimal()
  ggsave(file.path(RESULT_DIR, "phase1_asym_dist.png"), p2,
         width = 10, height = 6, dpi = 150)

  if (!all(is.na(plot_asymptotes$LON))) {
    samp <- plot_asymptotes[sample(nrow(plot_asymptotes),
                                    min(nrow(plot_asymptotes), 50000)), ]
    p3 <- ggplot(samp, aes(x = LON, y = LAT, color = Asym_mean)) +
      geom_point(size = 0.2, alpha = 0.5) +
      scale_color_viridis_c(option = "C", name = paste0("Asym\n(", agb_units, ")")) +
      labs(title = "Spatial distribution of biomass carrying capacity") +
      coord_quickmap() +
      theme_minimal()
    ggsave(file.path(RESULT_DIR, "phase1_spatial.png"), p3,
           width = 14, height = 8, dpi = 150)
  }

  wall_min <- timer_stop(t_phase1)
  status_update(WORK_DIR, "Phase1", "COMPLETE",
                sprintf("%d plots, %d fortypes, %d ecoregions, median=%.0f %s, method=%s",
                        nrow(plot_asymptotes), stan_data$K, stan_data$E,
                        median(plot_asymptotes$Asym_mean, na.rm = TRUE),
                        agb_units, method_used),
                wall_min = wall_min,
                core_hrs = wall_min * n_threads / 60)
}


# ============================================================================
# PHASE 2: PROFILE OVER p (Two-stage, with incremental checkpointing)
#
# Stage 1: Coarse grid (7 values), MAP only, sequential (each uses 96 threads)
# Stage 2: Fine grid (0.15 spacing) around best, MAP + Pathfinder
#
# With reduce_sum: each individual fit already uses all 96 threads,
# so we run p values sequentially (not forked).
#
# RESUME SUPPORT: If a previous run was interrupted, already-completed p
# values are loaded from the incremental checkpoint and skipped.
# Expected: ~15-30 min per p value, ~12-20 hr total
# ============================================================================

phase2_profile_p <- function() {

  library(cmdstanr)
  library(dplyr)
  library(ggplot2)

  n_threads <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", "4"))
  Sys.setenv(STAN_NUM_THREADS = n_threads)

  t_phase2 <- timer_start("Phase 2: Profile p")
  cat("Phase 2 using", n_threads, "threads per fit (sequential across p)\n")
  cat("STAN_NUM_THREADS =", Sys.getenv("STAN_NUM_THREADS"), "\n")

  dat <- readRDS(file.path(WORK_DIR, "dat_prepared.rds"))

  write_stan_models()
  stan_exe <- file.path(MODEL_DIR, "asym_agb_cr_profile.stan")

  plot_levels    <- levels(dat$PlotID)
  fortype_levels <- levels(dat$ForType)
  eco_levels     <- levels(dat$EPA_L3)
  grainsize      <- max(1, as.integer(nrow(dat) / (2 * n_threads)))

  stan_data_base <- list(
    N = nrow(dat), J = length(plot_levels),
    K = length(fortype_levels), E = length(eco_levels),
    plot_id    = as.integer(dat$PlotID),
    fortype_id = as.integer(dat$ForType),
    eco_id     = as.integer(dat$EPA_L3),
    AGB = dat$AGB_s, TopHt = dat$TopHt_m, RD = dat$RD,
    grainsize = grainsize
  )

  # Compile once
  t_compile <- timer_start("Stan compilation (CR profile)")
  mod_cr <- cmdstan_model(stan_exe,
                          cpp_options = list(stan_threads = TRUE))
  timer_stop(t_compile)

  # ---- Incremental checkpoint file (accumulates results across restarts) ----
  incr_file <- file.path(RESULT_DIR, "phase2_incremental.rds")

  load_completed <- function() {
    if (file.exists(incr_file)) {
      prev <- readRDS(incr_file)
      cat("  RESUME: Loaded", nrow(prev), "previously completed p values:",
          paste(round(prev$p, 2), collapse = ", "), "\n")
      prev
    } else {
      data.frame()
    }
  }

  save_incremental <- function(result_row, completed_df) {
    updated <- bind_rows(completed_df, as.data.frame(result_row))
    saveRDS(updated, incr_file)
    cat(sprintf("  SAVED: p=%.2f (lp=%.1f) -> %s (%d total completed)\n",
                result_row$p, result_row$lp, basename(incr_file), nrow(updated)))
    updated
  }

  # ---- Helper: fit one p value ----
  init_fun_cr <- function() {
    list(
      a0 = 3.0, a1 = 1.5, k = 0.06, sigma = 0.3,
      sigma_fortype = 0.3, sigma_eco = 0.3, sigma_plot = 0.5,
      z_fortype = rep(0, stan_data_base$K),
      z_eco = rep(0, stan_data_base$E),
      z_plot = rep(0, stan_data_base$J)
    )
  }

  fit_one_p <- function(p_val, use_pathfinder = FALSE) {
    stan_data_cr <- c(stan_data_base, list(p_fixed = p_val))

    tryCatch({
      t_fit <- timer_start(sprintf("  p = %.2f (%s)",
                                    p_val, ifelse(use_pathfinder, "MAP+PF", "MAP")))

      map <- mod_cr$optimize(
        data         = stan_data_cr,
        algorithm    = "lbfgs",
        iter         = 50000,
        tol_rel_grad = 1e-10,
        history_size = 10,
        init         = init_fun_cr,
        threads      = n_threads,
        jacobian     = FALSE
      )

      if (use_pathfinder) {
        pf <- run_pathfinder_threaded(mod_cr, stan_data_cr, n_threads)
        lp_val <- median(pf$draws("lp__", format = "matrix"))
        fixed_pars <- c("a0", "a1", "k", "sigma_fortype", "sigma_eco", "sigma_plot")
        par_medians <- sapply(fixed_pars, function(p)
          median(pf$draws(p, format = "matrix")))
        timer_stop(t_fit)
        list(p = p_val, lp = lp_val,
             a0 = par_medians["a0"], a1 = par_medians["a1"],
             k = par_medians["k"],
             sigma_fortype = par_medians["sigma_fortype"],
             sigma_eco = par_medians["sigma_eco"],
             sigma_plot = par_medians["sigma_plot"],
             method = "pathfinder", success = TRUE)
      } else {
        lp_val <- map$lp()
        pars <- map$summary(c("a0", "a1", "k", "sigma_fortype", "sigma_eco", "sigma_plot"))
        timer_stop(t_fit)
        list(p = p_val, lp = lp_val,
             a0 = pars$estimate[1], a1 = pars$estimate[2],
             k = pars$estimate[3],
             sigma_fortype = pars$estimate[4],
             sigma_eco = pars$estimate[5],
             sigma_plot = pars$estimate[6],
             method = "map", success = TRUE)
      }
    }, error = function(e) {
      cat("  p =", p_val, "FAILED:", e$message, "\n")
      list(p = p_val, lp = -Inf, success = FALSE,
           method = ifelse(use_pathfinder, "pathfinder", "map"))
    })
  }

  # ---- Load any previously completed results ----
  completed <- load_completed()
  done_p <- if (nrow(completed) > 0) round(completed$p, 4) else numeric(0)

  # ---- Stage 1: Coarse grid, MAP only ----
  t_s1 <- timer_start("Stage 1: Coarse grid (MAP only)")
  coarse_grid <- c(0.6, 1.0, 1.5, 2.0, 3.0, 4.0, 5.0)
  cat("Coarse grid:", paste(coarse_grid, collapse = ", "), "\n")

  for (p_val in coarse_grid) {
    if (round(p_val, 4) %in% done_p) {
      cat("  Skipping p =", p_val, "(already completed)\n")
      next
    }
    cat("\n--- Fitting p =", p_val, "(MAP only) ---\n")
    result <- fit_one_p(p_val, use_pathfinder = FALSE)
    completed <- save_incremental(result, completed)
    done_p <- round(completed$p, 4)
    gc(verbose = FALSE)
  }

  coarse_df <- completed %>% filter(round(p, 4) %in% round(coarse_grid, 4))
  cat("\nCoarse results:\n")
  print(coarse_df[, c("p", "lp", "success")])
  timer_stop(t_s1)

  best_coarse_p <- coarse_df$p[which.max(coarse_df$lp)]
  cat("Best coarse p:", best_coarse_p, "\n")
  checkpoint_save(coarse_df, file.path(RESULT_DIR, "phase2_profile_coarse.rds"))
  status_update(WORK_DIR, "Phase2_coarse", "COMPLETE",
                sprintf("best_coarse_p=%.1f", best_coarse_p))

  # ---- Stage 2: Fine grid around best, MAP + Pathfinder ----
  t_s2 <- timer_start("Stage 2: Fine grid (MAP + Pathfinder, 0.15 spacing)")

  fine_lo <- max(0.5, best_coarse_p - 0.6)
  fine_hi <- min(5.5, best_coarse_p + 0.6)
  fine_grid <- seq(fine_lo, fine_hi, by = 0.15)
  cat("Fine grid:", paste(round(fine_grid, 2), collapse = ", "), "\n")

  for (p_val in fine_grid) {
    if (round(p_val, 4) %in% done_p) {
      cat("  Skipping p =", round(p_val, 2), "(already completed)\n")
      next
    }
    cat("\n--- Fitting p =", round(p_val, 2), "(MAP + Pathfinder) ---\n")
    result <- fit_one_p(p_val, use_pathfinder = TRUE)
    completed <- save_incremental(result, completed)
    done_p <- round(completed$p, 4)
    gc(verbose = FALSE)
  }

  fine_df <- completed %>% filter(round(p, 4) %in% round(fine_grid, 4))
  timer_stop(t_s2)

  # ---- Combine and report ----
  profile_df <- completed %>%
    arrange(p) %>%
    distinct(p, .keep_all = TRUE)

  saveRDS(profile_df, file.path(RESULT_DIR, "phase2_profile_p.rds"))

  best_p <- profile_df$p[which.max(profile_df$lp)]
  cat("\nBest p by log-posterior:", best_p, "\n")

  cat("\nProfile around peak:\n")
  print(profile_df %>% filter(abs(p - best_p) <= 0.5) %>%
        select(p, lp, a0, k, sigma_fortype, sigma_eco, sigma_plot))

  if (abs(best_p - 1.0) < 0.3) {
    cat("\nMonomolecular is adequate (best p near 1.0).\n")
    cat("Phase 1b can be skipped.\n")
  } else {
    cat("\nChapman-Richards with p =", best_p, "improves over monomolecular.\n")
    cat("Phase 1b will refit at this p for final BLUPs.\n")
  }

  # Profile plot
  valid <- profile_df %>% filter(is.finite(lp))
  p_plot <- ggplot(valid, aes(x = p, y = lp)) +
    geom_point(aes(shape = method), size = 2) +
    geom_line(data = valid %>% filter(method != "map")) +
    geom_vline(xintercept = best_p, color = "red", linetype = "dashed") +
    geom_vline(xintercept = 1.0, color = "blue", linetype = "dotted") +
    annotate("text", x = 1.05, y = min(valid$lp), label = "Monomolecular",
             color = "blue", hjust = 0, vjust = 0, size = 3) +
    labs(x = "Shape parameter p", y = "Log-posterior",
         title = sprintf("Profile: best p = %.2f", best_p)) +
    theme_minimal()
  ggsave(file.path(RESULT_DIR, "phase2_profile.png"), p_plot,
         width = 8, height = 6, dpi = 150)

  wall_min <- timer_stop(t_phase2)
  status_update(WORK_DIR, "Phase2", "COMPLETE",
                sprintf("best_p=%.2f, %d coarse + %d fine, %d total fits",
                        best_p, length(coarse_grid), length(fine_grid),
                        nrow(profile_df)),
                wall_min = wall_min,
                core_hrs = wall_min * n_threads / 60)
}


# ============================================================================
# PHASE 1b: REFIT WITH BEST p (optional, only if p != 1)
#
# Same structure as Phase 1 but using CR model with profiled p.
# Uses reduce_sum + crossed random effects on 96 threads.
# ============================================================================

phase1b_refit_cr <- function(p_fixed = NULL) {

  library(cmdstanr)
  library(dplyr)
  library(ggplot2)

  n_threads <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", "4"))
  Sys.setenv(STAN_NUM_THREADS = n_threads)

  if (is.null(p_fixed)) {
    profile <- readRDS(file.path(RESULT_DIR, "phase2_profile_p.rds"))
    p_fixed <- profile$p[which.max(profile$lp)]
  }
  cat("Refitting with Chapman-Richards, p =", p_fixed,
      "using", n_threads, "threads\n")

  t_refit <- timer_start(sprintf("Phase 1b: CR refit (p=%.1f)", p_fixed))

  dat <- readRDS(file.path(WORK_DIR, "dat_prepared.rds"))
  mod_cr <- cmdstan_model(file.path(MODEL_DIR, "asym_agb_cr_profile.stan"),
                          cpp_options = list(stan_threads = TRUE))

  plot_levels    <- levels(dat$PlotID)
  fortype_levels <- levels(dat$ForType)
  eco_levels     <- levels(dat$EPA_L3)
  grainsize      <- max(1, as.integer(nrow(dat) / (2 * n_threads)))

  stan_data <- list(
    N = nrow(dat), J = length(plot_levels),
    K = length(fortype_levels), E = length(eco_levels),
    plot_id    = as.integer(dat$PlotID),
    fortype_id = as.integer(dat$ForType),
    eco_id     = as.integer(dat$EPA_L3),
    AGB = dat$AGB_s, TopHt = dat$TopHt_m, RD = dat$RD,
    p_fixed = p_fixed,
    grainsize = grainsize
  )

  # Biologically informed starting values
  init_fun_1b <- function() {
    list(
      a0 = 3.0, a1 = 1.5, k = 0.06, sigma = 0.3,
      sigma_fortype = 0.3, sigma_eco = 0.3, sigma_plot = 0.5,
      z_fortype = rep(0, stan_data$K),
      z_eco = rep(0, stan_data$E),
      z_plot = rep(0, stan_data$J)
    )
  }

  # MAP with generous iterations
  t_map <- timer_start("MAP optimization (CR)")
  fit_map <- mod_cr$optimize(
    data         = stan_data,
    algorithm    = "lbfgs",
    iter         = 50000,
    tol_rel_grad = 1e-10,
    history_size = 10,
    init         = init_fun_1b,
    threads      = n_threads,
    jacobian     = FALSE
  )
  timer_stop(t_map)

  fixed_pars <- c("a0", "a1", "k", "sigma", "sigma_fortype", "sigma_eco", "sigma_plot")
  map_summ_cr <- fit_map$summary(fixed_pars)
  cat("\nMAP estimates (scaled):\n")
  print(map_summ_cr)
  checkpoint_save(map_summ_cr, file.path(RESULT_DIR, "phase1b_map_summary.rds"))
  status_update(WORK_DIR, "Phase1b_MAP", "COMPLETE",
                sprintf("p=%.2f, a0=%.3f, k=%.4f", p_fixed,
                        map_summ_cr$estimate[1], map_summ_cr$estimate[3]))

  # Pathfinder for posterior draws
  # Ensure STAN_NUM_THREADS is set inside R
  if (Sys.getenv("STAN_NUM_THREADS") == "") {
    Sys.setenv(STAN_NUM_THREADS = n_threads)
  }

  t_pf <- timer_start("Pathfinder (CR)")
  fit_pathfinder <- tryCatch({
    run_pathfinder_threaded(mod_cr, stan_data, n_threads)
  }, error = function(e) { cat("  Pathfinder failed:", e$message, "\n"); NULL })
  timer_stop(t_pf)

  pathfinder_ok <- FALSE
  if (!is.null(fit_pathfinder)) {
    pathfinder_ok <- tryCatch({
      fit_pathfinder$draws("lp__", format = "matrix"); TRUE
    }, error = function(e) {
      cat("  Pathfinder draws not retrievable:", e$message, "\n"); FALSE
    })
  }

  if (!pathfinder_ok) {
    stop("FATAL: Pathfinder failed in Phase 1b. ",
         "Laplace is infeasible with 135K+ random effects.")
  }
  fit_posterior <- fit_pathfinder

  # ---- Extract full plot specific asymptotes (same logic as Phase 1) ----
  t_blup <- timer_start("Random effect extraction (CR)")

  a0_draws  <- as.vector(fit_posterior$draws("a0", format = "matrix"))
  a1_draws  <- as.vector(fit_posterior$draws("a1", format = "matrix"))
  b_plot_draws    <- fit_posterior$draws("b_plot", format = "matrix")
  b_fortype_draws <- fit_posterior$draws("b_fortype", format = "matrix")
  b_eco_draws     <- fit_posterior$draws("b_eco", format = "matrix")
  n_draws <- length(a0_draws)

  plot_info <- dat %>%
    group_by(PlotID) %>%
    summarize(
      fortype_idx = as.integer(ForType[1]),
      eco_idx     = as.integer(EPA_L3[1]),
      mean_AGB = mean(AGB, na.rm = TRUE), mean_TopHt = mean(TOPHT, na.rm = TRUE),
      mean_RD = mean(RD, na.rm = TRUE), n_obs = n(),
      LAT = first(LAT), LON = first(LON), ELEV = first(ELEV),
      ForType_code = as.character(ForType[1]),
      EPA_L3_code  = as.character(EPA_L3[1]),
      .groups = "drop"
    )

  J <- length(plot_levels)
  asym_full <- matrix(NA_real_, nrow = n_draws, ncol = J)
  for (j in seq_len(J)) {
    ft_j  <- plot_info$fortype_idx[j]
    eco_j <- plot_info$eco_idx[j]
    asym_full[, j] <- a0_draws +
      b_fortype_draws[, ft_j] +
      b_eco_draws[, eco_j] +
      b_plot_draws[, j] +
      a1_draws * RD_FULL_STOCKING
  }

  fast_col_summary <- function(draws_mat) {
    if (requireNamespace("matrixStats", quietly = TRUE)) {
      list(mean = colMeans(draws_mat), sd = matrixStats::colSds(draws_mat),
           q025 = matrixStats::colQuantiles(draws_mat, probs = 0.025),
           q975 = matrixStats::colQuantiles(draws_mat, probs = 0.975))
    } else {
      list(mean = colMeans(draws_mat), sd = apply(draws_mat, 2, sd),
           q025 = apply(draws_mat, 2, quantile, 0.025),
           q975 = apply(draws_mat, 2, quantile, 0.975))
    }
  }

  asym_summ <- fast_col_summary(asym_full)

  plot_asymptotes <- data.frame(
    PlotID    = plot_levels,
    Asym_mean = asym_summ$mean * agb_scale,
    Asym_sd   = asym_summ$sd * agb_scale,
    Asym_q025 = asym_summ$q025 * agb_scale,
    Asym_q975 = asym_summ$q975 * agb_scale,
    p_used    = p_fixed
  ) %>%
    left_join(plot_info %>% select(PlotID, mean_AGB, mean_TopHt, mean_RD,
                                    n_obs, LAT, LON, ELEV,
                                    ForType_code, EPA_L3_code),
              by = "PlotID")

  timer_stop(t_blup)

  cat("\nAsymptote at RD=0.6 (", agb_units, "):\n", sep = "")
  print(summary(plot_asymptotes$Asym_mean))

  checkpoint_save(plot_asymptotes,
                  file.path(RESULT_DIR, "phase1b_plot_asymptotes_cr.rds"),
                  sprintf("(%d plots, p=%.1f)", nrow(plot_asymptotes), p_fixed))
  write.csv(plot_asymptotes,
            file.path(RESULT_DIR, "phase1b_plot_asymptotes_cr.csv"),
            row.names = FALSE)

  wall_min <- timer_stop(t_refit)
  status_update(WORK_DIR, "Phase1b", "COMPLETE",
                sprintf("p=%.1f, %d plots, %d fortypes, %d ecoregions",
                        p_fixed, nrow(plot_asymptotes),
                        stan_data$K, stan_data$E),
                wall_min = wall_min, core_hrs = wall_min * n_threads / 60)
}
