###############################################################################
# utils_progress.r — Progress bars, timing, and incremental checkpoints
#
# Source this at the top of any phase. All functions are lightweight with
# no dependencies beyond base R.
###############################################################################


# ============================================================================
# TIMING
# ============================================================================

timer_start <- function(label = "") {
  t <- proc.time()
  cat(sprintf("\n[%s] START: %s\n", format(Sys.time(), "%H:%M:%S"), label))
  invisible(list(label = label, t0 = t, wall0 = Sys.time()))
}

timer_stop <- function(timer) {
  elapsed <- proc.time() - timer$t0
  wall <- as.numeric(difftime(Sys.time(), timer$wall0, units = "mins"))
  cat(sprintf("[%s] DONE:  %s  (%.1f min wall, %.1f min CPU)\n",
              format(Sys.time(), "%H:%M:%S"), timer$label, wall, elapsed["elapsed"] / 60))
  invisible(wall)
}


# ============================================================================
# PROGRESS BAR (text-based, works in batch/Slurm logs)
# ============================================================================

progress_bar <- function(total, width = 50) {
  env <- new.env(parent = emptyenv())
  env$total <- total
  env$current <- 0
  env$width <- width
  env$t0 <- proc.time()["elapsed"]
  env$last_print <- 0
  env
}

progress_update <- function(pb, i = NULL, msg = "") {
  if (!is.null(i)) pb$current <- i else pb$current <- pb$current + 1

  pct <- pb$current / pb$total
  filled <- floor(pct * pb$width)
  bar <- paste0("[", strrep("=", filled), strrep(" ", pb$width - filled), "]")

  elapsed <- proc.time()["elapsed"] - pb$t0
  if (pb$current > 1) {
    eta_sec <- elapsed / pb$current * (pb$total - pb$current)
    eta_str <- sprintf("ETA: %.0fm", eta_sec / 60)
  } else {
    eta_str <- "ETA: ..."
  }

  # Only print every 2% or on last item (avoids log spam)
  if (pct - pb$last_print >= 0.02 || pb$current == pb$total) {
    cat(sprintf("\r  %s %3.0f%% (%d/%d) %s %s",
                bar, pct * 100, pb$current, pb$total, eta_str, msg))
    if (pb$current == pb$total) cat("\n")
    pb$last_print <- pct
    flush.console()
  }
}


# ============================================================================
# CHECKPOINTING
# ============================================================================

checkpoint_save <- function(obj, filepath, label = "") {
  saveRDS(obj, filepath)
  size_mb <- round(file.size(filepath) / 1e6, 1)
  cat(sprintf("  CHECKPOINT: %s saved (%.1f MB) %s\n",
              basename(filepath), size_mb, label))
}

checkpoint_exists <- function(filepath) {
  file.exists(filepath)
}

checkpoint_load <- function(filepath, label = "") {
  obj <- readRDS(filepath)
  cat(sprintf("  CHECKPOINT: %s loaded %s\n", basename(filepath), label))
  obj
}


# ============================================================================
# PHASE STATUS TRACKER
# ============================================================================

status_file <- function(work_dir) file.path(work_dir, "pipeline_status.csv")

status_update <- function(work_dir, phase, status, detail = "",
                           wall_min = NA, core_hrs = NA) {
  sf <- status_file(work_dir)
  row <- data.frame(
    timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    phase = phase,
    status = status,
    detail = detail,
    wall_min = round(wall_min, 1),
    core_hrs = round(core_hrs, 2),
    stringsAsFactors = FALSE
  )

  if (file.exists(sf)) {
    existing <- read.csv(sf, stringsAsFactors = FALSE)
    combined <- rbind(existing, row)
  } else {
    combined <- row
  }
  write.csv(combined, sf, row.names = FALSE)
  cat(sprintf("  STATUS: Phase %s -> %s %s\n", phase, status, detail))
}

status_report <- function(work_dir) {
  sf <- status_file(work_dir)
  if (!file.exists(sf)) {
    cat("No pipeline status file found.\n")
    return(invisible(NULL))
  }
  st <- read.csv(sf, stringsAsFactors = FALSE)
  cat("\n=== Pipeline Status ===\n")
  print(st, row.names = FALSE)

  total_wall <- sum(st$wall_min, na.rm = TRUE)
  total_core <- sum(st$core_hrs, na.rm = TRUE)
  cat(sprintf("\nTotal: %.1f wall-hours, %.1f core-hours\n",
              total_wall / 60, total_core))
}


# ============================================================================
# EXPECTED RUNTIME ESTIMATES (96-core reduce_sum configuration)
# ============================================================================

print_runtime_estimates <- function(n_obs, n_plots, n_cores = 96,
                                    n_fortype = 50, n_eco = 80) {

  cat("\n=== Expected Runtime Estimates ===\n")
  cat(sprintf("Data: %s obs, %s plots, %d forest types, %d ecoregions, %d cores\n\n",
              format(n_obs, big.mark = ","),
              format(n_plots, big.mark = ","),
              n_fortype, n_eco, n_cores))

  # Phase 0: Data prep (interactive)
  # read.csv is slow (~2 min per 500K rows), spatial overlay ~3 min
  p0 <- 2 + n_obs / 500000 * 2 + n_plots / 50000 * 1.5
  cat(sprintf("Phase 0  Data prep + EPA L3 overlay  ~%4.0f min   (interactive)\n", p0))

  # Phase 1: MAP (L-BFGS over ~135K params, reduce_sum across 96 threads)
  # ~0.3 sec per L-BFGS eval, ~2000-5000 iterations typical
  total_params <- n_plots + n_fortype + n_eco + 7
  p1_map <- total_params / 135000 * 30  # ~30 min for 135K params
  # Pathfinder: 8 sequential paths, ~20-40 min each
  p1_pf <- 8 * 30  # ~240 min for 8 paths
  # RE extraction: matrix ops on 4000 draws x 135K plots
  p1_ext <- n_plots / 50000 * 3
  p1 <- 5 + p1_map + p1_pf + p1_ext  # +5 for compilation
  cat(sprintf("Phase 1  MAP + Pathfinder (%d cores) ~%4.0f min   %.1f core-hrs\n",
              n_cores, p1, p1 * n_cores / 60))

  # Phase 2: Coarse (7 x MAP) + Fine (9 x MAP+Pathfinder, 0.15 spacing)
  # Each MAP ~30 min, each MAP+PF ~120 min
  n_coarse <- 7
  n_fine <- 9  # typical at 0.15 spacing
  p2_coarse <- n_coarse * p1_map
  p2_fine <- n_fine * (p1_map + p1_pf)
  p2 <- 5 + p2_coarse + p2_fine
  cat(sprintf("Phase 2  Profile p (%d cores)        ~%4.0f min   %.1f core-hrs\n",
              n_cores, p2, p2 * n_cores / 60))

  # Phase 1b: Same as Phase 1 (only if p != 1)
  p1b <- p1
  cat(sprintf("Phase 1b Refit CR (%d cores)         ~%4.0f min   %.1f core-hrs  (if p != 1)\n",
              n_cores, p1b, p1b * n_cores / 60))

  # Phase 5: Environmental raster extraction + ranger RF
  p5 <- 15 + n_plots / 50000 * 5
  cat(sprintf("Phase 5  Environmental RF (%d cores) ~%4.0f min   %.1f core-hrs\n",
              n_cores, p5, p5 * n_cores / 60))

  total_wall <- p0 + p1 + p2 + p1b + p5
  total_core <- (p1 + p2 + p1b + p5) * n_cores / 60
  cat(sprintf("\nTOTAL (estimated)                   ~%4.0f min (%.1f hrs wall), %.0f core-hrs\n",
              total_wall, total_wall / 60, total_core))
  cat("Note: Phase 2 is the bottleneck. If it times out, resubmit;\n")
  cat("      incremental checkpoints allow it to resume where it left off.\n")
}
