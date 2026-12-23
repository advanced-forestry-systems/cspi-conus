#!/usr/bin/env Rscript
# Join audit, 2026-12-23 (Aaron: audit the join first). Describes the duplication in plt_ext_4c_plus_FIA.csv. No coordinates in outputs.
suppressWarnings(suppressMessages(library(data.table)))
W <- "/fs/scratch/PUOM0008/crsfaaron/rs_validation/stress_20261223"
d <- fread("/fs/scratch/PUOM0008/crsfaaron/cspi_v7/multidim_v2/plt_ext_4c_plus_FIA.csv")
out <- list()
add <- function(k, v) out[[length(out) + 1]] <<- data.table(item = k, value = as.character(v))
add("rows", nrow(d)); add("fully identical duplicate rows", nrow(d) - nrow(unique(d)))
meas <- c("esi", "bgi_v", "asym_v", "npp_v"); fia <- c("SPCD","SICOND","SIBASE","SISP","STDAGE","FORTYPCD","STDSZCD","SITECLCD","DSTRBCD1","DSTRBYR1","TRTCD1")
add("unique key", uniqueN(d$key)); add("unique ID", uniqueN(d$ID)); add("unique key-ID pairs", uniqueN(d[, .(key, ID)]))
add("keys with more than one ID", d[, uniqueN(ID), by = key][V1 > 1, .N]); add("IDs with more than one key", d[, uniqueN(key), by = ID][V1 > 1, .N])
add("unique rows on key + measures", uniqueN(d[, c("key", meas), with = FALSE])); add("unique rows on key + FIA fields", uniqueN(d[, c("key", fia), with = FALSE]))
add("unique rows on key + measures + FIA fields", uniqueN(d[, c("key", meas, fia), with = FALSE]))
pk <- d[, .(rows = .N, n_meas = uniqueN(.SD[, ..meas]), n_fia = uniqueN(.SD[, ..fia]), n_site = uniqueN(SITECLCD), n_ft = uniqueN(FORTYPCD), n_age = uniqueN(STDAGE), n_spcd = uniqueN(SPCD)), by = key]
add("keys with 1 row", pk[rows == 1, .N]); add("keys with 2 to 5 rows", pk[rows %between% c(2, 5), .N]); add("keys with 6 to 50 rows", pk[rows %between% c(6, 50), .N]); add("keys with more than 50 rows", pk[rows > 50, .N])
add("rows held by keys with more than 50 rows", pk[rows > 50, sum(rows)]); add("max rows per key", max(pk$rows))
add("keys where rows = n_meas x n_fia (cross join signature)", pk[rows > 1 & rows == n_meas * n_fia, .N]); add("keys with rows > 1", pk[rows > 1, .N])
add("keys with more than one measure tuple", pk[n_meas > 1, .N]); add("keys with more than one FIA tuple", pk[n_fia > 1, .N])
add("keys with more than one SITECLCD", pk[n_site > 1, .N]); add("keys with more than one FORTYPCD", pk[n_ft > 1, .N]); add("keys with more than one SPCD", pk[n_spcd > 1, .N])
add("median measure tuples per key", median(pk$n_meas)); add("median FIA tuples per key", median(pk$n_fia))
top <- pk[order(-rows)][1:10, .(rows, n_meas, n_fia, n_site, n_ft, n_age, n_spcd)]
fwrite(rbindlist(out), file.path(W, "join_audit.csv")); fwrite(top, file.path(W, "join_audit_top10_keys.csv"))
fwrite(pk[, .(keys = .N, rows = sum(rows)), by = .(n_meas = pmin(n_meas, 10), n_fia = pmin(n_fia, 10))][order(n_meas, n_fia)], file.path(W, "join_audit_meas_by_fia.csv"))
print(rbindlist(out)); print(top); cat("DONE\n")
