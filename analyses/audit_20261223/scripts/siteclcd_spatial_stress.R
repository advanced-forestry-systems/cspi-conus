#!/usr/bin/env Rscript
# Stress test of the CSPI manuscript, 2026-12-23 (written before any result).
# (1) SITECLCD recovery by each measure alone under random-plot folds, 2-degree spatial block folds and latitude bands.
# (2) r(ESI,BGI) by true FIA forest type group (REF_FOREST_TYPE group codes) and by FIA disturbance class, with correct labels.
# (3) Pooled versus within-region r(ESI,BGI). Public fuzzed coordinates only; outputs carry no coordinates.
set.seed(20261223)
suppressWarnings(suppressMessages({ library(data.table); library(ranger) }))
W <- "/fs/scratch/PUOM0008/crsfaaron/rs_validation/stress_20261223"
d0 <- fread("/fs/scratch/PUOM0008/crsfaaron/cspi_v7/multidim_v2/plt_ext_4c_plus_FIA.csv")
cat("rows", nrow(d0), "unique key", uniqueN(d0$key), "unique ID", uniqueN(d0$ID), "\n")
cvR2 <- function(form, data, folds){ pr <- rep(NA_real_, nrow(data))
  for (f in sort(unique(folds))){ tr <- folds != f
    m <- ranger(form, data = data[tr], num.trees = 400, num.threads = 4, seed = 1)
    pr[folds == f] <- predict(m, data[folds == f])$predictions }
  y <- data[[all.vars(form)[1]]]; 1 - sum((y - pr)^2) / sum((y - mean(y))^2) }
D <- d0[SITECLCD %in% 1:7 & is.finite(esi) & is.finite(bgi_v)]
D[, pb := sample(rep(1:5, length.out = .N))]
D[, blk := paste(floor(LAT / 2), floor(LON / 2))]; b <- unique(D$blk); bf <- setNames(sample(rep(1:5, length.out = length(b))), b); D[, sb := bf[blk]]
D[, latband := as.integer(cut(LAT, quantile(LAT, 0:5 / 5), include.lowest = TRUE))]
sets <- list(ESI = "esi", BGI = "bgi_v", Asym = "asym_v", NPP = "npp_v", CSPI = "cspi", ESI_BGI_Asym = "esi + bgi_v + asym_v")
res <- rbindlist(lapply(names(sets), function(nm){ v <- all.vars(as.formula(paste("~", sets[[nm]]))); dd <- D[complete.cases(D[, ..v])]
  f <- as.formula(paste("SITECLCD ~", sets[[nm]]))
  data.table(measure = nm, n = nrow(dd), blocks = uniqueN(dd$blk),
    oob = ranger(f, data = dd, num.trees = 400, num.threads = 4, seed = 1)$r.squared,
    cv_random_plot = cvR2(f, dd, dd$pb), cv_block2deg = cvR2(f, dd, dd$sb), cv_latband = cvR2(f, dd, dd$latband),
    spearman_with_class = if (length(v) == 1) cor(dd[[v]], dd$SITECLCD, method = "spearman") else NA_real_,
    lm_r2 = summary(lm(f, dd))$r.squared) }))
fwrite(res, file.path(W, "siteclcd_spatial_cv.csv")); print(res)
ftg <- function(x) fifelse(x >= 400 & x < 900, floor(x / 100) * 100, fifelse(x >= 370 & x < 380, 370, fifelse(x >= 380 & x < 400, 380,
        fifelse(x >= 900 & x < 910, 900, fifelse(x >= 910 & x < 920, 910, fifelse(x >= 920 & x < 940, 920, fifelse(x >= 940 & x < 960, 940,
        fifelse(x >= 960 & x < 970, 960, fifelse(x >= 970 & x < 980, 970, fifelse(x >= 980 & x < 990, 980, fifelse(x >= 990, 990, floor(x / 20) * 20)))))))))))
lab <- c(`100`="White/red/jack pine",`120`="Spruce/fir",`140`="Longleaf/slash pine",`160`="Loblolly/shortleaf pine",`170`="Other eastern softwoods",`180`="Pinyon/juniper",
 `200`="Douglas-fir",`220`="Ponderosa pine",`240`="Western white pine",`260`="Fir/spruce/mountain hemlock",`280`="Lodgepole pine",`300`="Hemlock/Sitka spruce",
 `320`="Western larch",`340`="Redwood",`360`="Other western softwoods",`370`="California mixed conifer",`380`="Exotic softwoods",`400`="Oak/pine",`500`="Oak/hickory",
 `600`="Oak/gum/cypress",`700`="Elm/ash/cottonwood",`800`="Maple/beech/birch",`900`="Aspen/birch",`910`="Alder/maple",`920`="Western oak",`940`="Tanoak/laurel",
 `960`="Other hardwoods",`970`="Woodland hardwoods",`980`="Tropical hardwoods",`990`="Exotic hardwoods")
A <- d0[is.finite(esi) & is.finite(bgi_v)]
A[, g := ftg(FORTYPCD)]; A[FORTYPCD >= 170 & FORTYPCD < 180, g := 170]
cs <- function(d, by) d[, .(n = .N, mean_esi = mean(esi), mean_bgi = mean(bgi_v), r_esi_bgi = if (.N > 2) cor(esi, bgi_v) else NA_real_), by = by][order(-n)]
ft <- cs(A[is.finite(g) & g > 0], "g"); ft[, group := lab[as.character(g)]]; ft[, hundreds := floor(g / 100) * 100]
fwrite(ft, file.path(W, "fortyp_group_correct.csv")); print(ft)
fth <- cs(A[is.finite(FORTYPCD) & FORTYPCD > 0][, h := floor(FORTYPCD / 100) * 100], "h"); fwrite(fth, file.path(W, "fortyp_hundreds.csv")); print(fth)
dl <- c(`0`="None",`10`="Insect",`20`="Disease",`30`="Fire",`40`="Animal",`50`="Weather",`60`="Vegetation",`70`="Unknown or other",`80`="Human",`90`="Geologic")
A[, dg := fifelse(is.na(DSTRBCD1), -1, floor(DSTRBCD1 / 10) * 10)]
ds <- cs(A, "dg"); ds[, class := fifelse(dg < 0, "Not recorded", dl[as.character(dg)])]; fwrite(ds, file.path(W, "disturbance_correct.csv")); print(ds)
A[, region := fifelse(LON < -100, "West", "East")]
pw <- rbind(data.table(region = "Pooled", n = nrow(A), r_esi_bgi = cor(A$esi, A$bgi_v), mean_esi = mean(A$esi), mean_bgi = mean(A$bgi_v)),
            A[, .(n = .N, r_esi_bgi = cor(esi, bgi_v), mean_esi = mean(esi), mean_bgi = mean(bgi_v)), by = region])
A4 <- A[is.finite(asym_v) & is.finite(npp_v)]
pw <- rbind(pw, data.table(region = "Pooled, four-measure set", n = nrow(A4), r_esi_bgi = cor(A4$esi, A4$bgi_v), mean_esi = mean(A4$esi), mean_bgi = mean(A4$bgi_v)),
            A4[, .(n = .N, r_esi_bgi = cor(esi, bgi_v), mean_esi = mean(esi), mean_bgi = mean(bgi_v)), by = .(region = paste(region, "four-measure set"))])
fwrite(pw, file.path(W, "pooled_vs_region.csv")); print(pw)
cat("DONE\n")
