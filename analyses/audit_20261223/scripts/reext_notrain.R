#!/usr/bin/env Rscript
# Follow-up to reextract.R, 2026-12-23: the in_train flag there matched no plot (ID conversion). This rebuilds the flag and runs the NOTRAIN and TRAIN sets
# from the saved extraction with the same statistics and the same reading rule. No coordinates are read or written.
set.seed(20261223); suppressWarnings(suppressMessages({ library(data.table); library(ranger); library(bit64) }))
W <- "/fs/scratch/PUOM0008/crsfaaron/rs_validation/stress_20261223"; S <- "/fs/scratch/PUOM0008/crsfaaron"
R <- fread(file.path(W, "plt_reextract_nocoords.csv"), colClasses = list(character = "CN")); R[, in_train := NULL]
tr <- readRDS(file.path(S, "cspi_v7/cspi_v7_train.rds")); cat("train ID class", class(tr$ID), "\n")
ids <- unique(if (is.character(tr$ID)) tr$ID else if (inherits(tr$ID, "integer64")) as.character(tr$ID) else format(tr$ID, scientific = FALSE, trim = TRUE))
st <- unique(fread("/users/PUOM0008/crsfaaron/FIA/ENTIRE_SITETREE.csv", select = c("CN","STATECD","UNITCD","COUNTYCD","PLOT"), colClasses = list(character = "CN")))
trp <- unique(st[CN %in% ids, .(STATECD, UNITCD, COUNTYCD, PLOT)])[, in_train := TRUE]
cat("train ids", length(ids), "matched site trees", st[CN %in% ids, .N], "plots", nrow(trp), "\n")
R <- merge(R, trp, by = c("STATECD","UNITCD","COUNTYCD","PLOT"), all.x = TRUE); R[is.na(in_train), in_train := FALSE]
meas <- c("esi", "bgi_v", "asym_v", "npp_v"); m3 <- c("esi", "bgi_v", "asym_v")
fwrite(R[, .(plots = .N, three_measures = sum(complete.cases(.SD)), siteclass = sum(SITECLCD %in% 1:7), median_invyr = as.numeric(median(INVYR))), by = .(in_train, region), .SDcols = m3][order(in_train, region)], file.path(W, "reext2_counts.csv"))
cv <- function(form, data){ pr <- rep(NA_real_, nrow(data)); for (k in 1:5){ t <- data$sb != k
  m <- ranger(form, data = data[t], num.trees = 200, num.threads = 8, seed = 1); pr[!t] <- predict(m, data[!t])$predictions }
  y <- data[[all.vars(form)[1]]]; 1 - sum((y - pr)^2) / sum((y - mean(y))^2) }
sets <- list(ESI = "esi", BGI = "bgi_v", Asym = "asym_v", NPP = "npp_v", CSPI = "cspi", ESI_BGI_Asym = "esi + bgi_v + asym_v", SICOND = "SICOND")
out <- list(); cr <- list()
for (s in c("NOTRAIN", "TRAIN")) for (rg in c("Pooled", "East", "West")) { B <- R[in_train == (s == "TRAIN")]; if (rg != "Pooled") B <- B[region == rg]; D <- B[SITECLCD %in% 1:7]
  for (k in names(sets)) { vv <- all.vars(as.formula(paste("~", sets[[k]]))); dd <- D[complete.cases(D[, ..vv])]; if (k == "SICOND") dd <- dd[SICOND > 0]; if (nrow(dd) < 500) next
    fm <- as.formula(paste("SITECLCD ~", sets[[k]]))
    out[[length(out) + 1]] <- data.table(set = s, region = rg, measure = k, n = nrow(dd), spearman = if (length(vv) == 1) cor(dd[[vv]], dd$SITECLCD, method = "spearman") else NA_real_,
      lm_r2 = summary(lm(fm, dd))$r.squared, cv_block2deg = if (uniqueN(dd$sb) == 5 && s == "NOTRAIN") cv(fm, dd) else NA_real_) }
  C3 <- B[complete.cases(B[, ..m3])]; S2 <- C3[SICOND > 0 & SIBASE == 50]; if (nrow(C3) < 500) next
  cr[[length(cr) + 1]] <- data.table(set = s, region = rg, n = nrow(C3), r_esi_bgi = cor(C3$esi, C3$bgi_v), r_esi_asym = cor(C3$esi, C3$asym_v), r_bgi_asym = cor(C3$bgi_v, C3$asym_v),
    n_si50 = nrow(S2), r_sicond_esi = if (nrow(S2) > 50) cor(S2$SICOND, S2$esi) else NA_real_, r_sicond_bgi = if (nrow(S2) > 50) cor(S2$SICOND, S2$bgi_v) else NA_real_) 
  fwrite(rbindlist(out), file.path(W, "reext2_siteclass.csv")); fwrite(rbindlist(cr), file.path(W, "reext2_correlations.csv")) }
N <- R[in_train == FALSE & SITECLCD %in% 1:7 & is.finite(esi) & is.finite(bgi_v)]
fwrite(N[, .(n = .N, esi = mean(esi), bgi = mean(bgi_v), asym = mean(asym_v, na.rm = TRUE), cspi = mean(cspi, na.rm = TRUE)), by = SITECLCD][order(SITECLCD)], file.path(W, "reext2_NOTRAIN_classmeans.csv"))
cat("REEXT2 DONE\n")
