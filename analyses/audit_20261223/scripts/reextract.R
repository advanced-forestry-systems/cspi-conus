#!/usr/bin/env Rscript
# Fresh extraction of the four measures at FIA plots keyed by PLT_CN. Written 2026-12-23 before any result.
# Plots: CONUS, sampled forest (PLOT_STATUS_CD 1), INVYR >= 2000, latest visit per plot, dominant forested condition.
# Coordinates are the public (fuzzed) ones; none are written. Sets: ALL, and NOTRAIN = plots carrying no site tree used to train the site index model.
# NOTRAIN removes in-sample plots but not spatial neighbours, so it is not a full out-of-fold test. Reading fixed in advance: report Spearman, linear R2,
# and 2-degree blocked RF R2 of SITECLCD on each measure, for ALL and NOTRAIN, pooled and by East/West; no measure is declared better unless it leads on all three in NOTRAIN.
set.seed(20261223)
suppressWarnings(suppressMessages({ library(data.table); library(ranger); library(terra) }))
W <- "/fs/scratch/PUOM0008/crsfaaron/rs_validation/stress_20261223"; S <- "/fs/scratch/PUOM0008/crsfaaron"
pl <- fread("/users/PUOM0008/crsfaaron/FIA/ENTIRE_PLOT.csv", select = c("CN","INVYR","STATECD","UNITCD","COUNTYCD","PLOT","PLOT_STATUS_CD","LAT","LON"), colClasses = list(character = "CN"))
pl <- pl[PLOT_STATUS_CD == 1 & INVYR >= 2000 & INVYR < 9999 & STATECD <= 56 & !STATECD %in% c(2, 15) & is.finite(LAT) & is.finite(LON)]
pl <- pl[order(STATECD, UNITCD, COUNTYCD, PLOT, -INVYR)][, .SD[1], by = .(STATECD, UNITCD, COUNTYCD, PLOT)]
cn <- fread("/users/PUOM0008/crsfaaron/FIA/ENTIRE_COND.csv", select = c("PLT_CN","CONDID","COND_STATUS_CD","CONDPROP_UNADJ","SITECLCD","SICOND","SIBASE","SISP","STDAGE","FORTYPCD","DSTRBCD1"), colClasses = list(character = "PLT_CN"))
cf <- cn[PLT_CN %in% pl$CN & COND_STATUS_CD == 1][order(PLT_CN, -CONDPROP_UNADJ, CONDID)][, .SD[1], by = PLT_CN]; rm(cn); gc()
R <- merge(pl, cf, by.x = "CN", by.y = "PLT_CN")
tr <- readRDS(file.path(S, "cspi_v7/cspi_v7_train.rds")); st <- unique(fread("/users/PUOM0008/crsfaaron/FIA/ENTIRE_SITETREE.csv", select = c("CN","PLT_CN","STATECD","UNITCD","COUNTYCD","PLOT"), colClasses = list(character = c("CN","PLT_CN"))))
trp <- unique(st[CN %in% as.character(tr$ID), .(STATECD, UNITCD, COUNTYCD, PLOT)])[, in_train := TRUE]
R <- merge(R, trp, by = c("STATECD","UNITCD","COUNTYCD","PLOT"), all.x = TRUE); R[is.na(in_train), in_train := FALSE]
ras <- c(esi = "na30/conus_recovered/ESI_v7_CONUS_30m.tif", bgi_v = "cspi_v7/cspi_v2_aligned/BGI_on_esi_grid.tif", asym_v = "cspi_v7/cspi_v2_aligned/Asym_on_esi_grid.tif", npp_v = "cspi_v7/cspi_v2_aligned/NPP_MIAMI_on_esi_grid.tif", cspi = "cspi_v7/cspi_v21_3c_raw.tif")
v <- vect(R[, .(LON, LAT)], geom = c("LON", "LAT"), crs = "EPSG:4326")
for (nm in names(ras)) { r <- rast(file.path(S, ras[[nm]])); R[[nm]] <- extract(r, project(v, crs(r)))[, 2]; cat(nm, "extracted; finite", sum(is.finite(R[[nm]])), "\n") }
meas <- c("esi", "bgi_v", "asym_v", "npp_v")
R[, b := paste(floor(LAT / 2), floor(LON / 2))]; u <- unique(R$b); f <- setNames(sample(rep(1:5, length.out = length(u))), u); R[, sb := f[b]]; R[, region := fifelse(LON < -100, "West", "East")]
fwrite(R[, !c("LAT", "LON", "b")], file.path(W, "plt_reextract_nocoords.csv"))
fwrite(R[, .(plots = .N, four_measures = sum(complete.cases(.SD)), siteclass = sum(SITECLCD %in% 1:7), sicond = sum(SICOND > 0, na.rm = TRUE), median_invyr = median(INVYR)), by = .(in_train, region), .SDcols = meas][order(in_train, region)], file.path(W, "reext_counts.csv"))
cv <- function(form, data){ pr <- rep(NA_real_, nrow(data)); for (k in 1:5){ t <- data$sb != k; if (!any(!t)) next
  m <- ranger(form, data = data[t], num.trees = 300, num.threads = 8, seed = 1); pr[!t] <- predict(m, data[!t])$predictions }
  y <- data[[all.vars(form)[1]]]; 1 - sum((y - pr)^2) / sum((y - mean(y))^2) }
sets <- list(ESI = "esi", BGI = "bgi_v", Asym = "asym_v", NPP = "npp_v", CSPI = "cspi", ESI_BGI_Asym = "esi + bgi_v + asym_v", SICOND = "SICOND", SICOND_species = "SICOND + SISP")
out <- list(); cr <- list(); t1 <- list()
for (s in c("ALL", "NOTRAIN")) for (rg in c("Pooled", "East", "West")) { D <- R[SITECLCD %in% 1:7]; if (s == "NOTRAIN") D <- D[in_train == FALSE]; if (rg != "Pooled") D <- D[region == rg]
  for (k in names(sets)) { vv <- all.vars(as.formula(paste("~", sets[[k]]))); dd <- D[complete.cases(D[, ..vv])]; if (k %like% "SICOND") dd <- dd[SICOND > 0]; if (nrow(dd) < 500) next
    fm <- as.formula(paste("SITECLCD ~", sets[[k]]))
    out[[length(out) + 1]] <- data.table(set = s, region = rg, measure = k, n = nrow(dd), spearman = if (length(vv) == 1) cor(dd[[vv]], dd$SITECLCD, method = "spearman") else NA_real_,
      lm_r2 = summary(lm(fm, dd))$r.squared, cv_block2deg = if (uniqueN(dd$sb) == 5) cv(fm, dd) else NA_real_) }
  C4 <- (if (s == "NOTRAIN") R[in_train == FALSE] else R); if (rg != "Pooled") C4 <- C4[region == rg]; C4 <- C4[complete.cases(C4[, ..meas])]
  S2 <- C4[SICOND > 0 & SIBASE == 50]
  cr[[length(cr) + 1]] <- data.table(set = s, region = rg, n = nrow(C4), r_esi_bgi = cor(C4$esi, C4$bgi_v), r_esi_asym = cor(C4$esi, C4$asym_v), r_bgi_asym = cor(C4$bgi_v, C4$asym_v), r_asym_npp = cor(C4$asym_v, C4$npp_v),
    n_si50 = nrow(S2), r_sicond_esi = cor(S2$SICOND, S2$esi), r_sicond_bgi = cor(S2$SICOND, S2$bgi_v), r_sicond_asym = cor(S2$SICOND, S2$asym_v)) }
fwrite(rbindlist(out), file.path(W, "reext_siteclass.csv")); fwrite(rbindlist(cr), file.path(W, "reext_correlations.csv")); print(rbindlist(out)); print(rbindlist(cr))
N <- R[in_train == FALSE & SITECLCD %in% 1:7 & is.finite(esi) & is.finite(bgi_v)]
fwrite(N[, .(n = .N, esi = mean(esi), bgi = mean(bgi_v), asym = mean(asym_v, na.rm = TRUE), npp = mean(npp_v, na.rm = TRUE), cspi = mean(cspi, na.rm = TRUE)), by = SITECLCD][order(SITECLCD)], file.path(W, "reext_NOTRAIN_classmeans.csv"))
ftg <- function(x) fifelse(x >= 400 & x < 900, floor(x / 100) * 100, fifelse(x >= 900, 900, floor(x / 20) * 20))
A <- R[in_train == FALSE & is.finite(esi) & is.finite(bgi_v) & is.finite(FORTYPCD)]; A[, g := ftg(FORTYPCD)]
fwrite(A[, .(n = .N, mean_esi = mean(esi), mean_bgi = mean(bgi_v), r_esi_bgi = if (.N > 2) cor(esi, bgi_v) else NA_real_), by = g][n >= 100][order(-n)], file.path(W, "reext_NOTRAIN_fortyp_group.csv"))
cat("REEXT DONE\n")
