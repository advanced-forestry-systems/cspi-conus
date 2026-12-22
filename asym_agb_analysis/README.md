# asym_agb_analysis: BGI and asymptotic AGB code

No data included. **To compute BGI you do not need Cardinal:** use `compute_bgi.r` below. The other scripts are the March to April 2026 Cardinal versions and keep their absolute paths.

## Compute BGI from public FIA data

Needs R with `data.table`. Download `<ST>_TREE.csv`, `<ST>_PLOT.csv` and `<ST>_COND.csv` from https://apps.fs.usda.gov/fia/datamart/CSV/ into `fia/`, then:

```
FIA_DIR=fia FIA_PREFIX=ME_ OUT_DIR=output Rscript compute_bgi.r
```

Output is `output/plot_bgi.csv`. Use `BGI_B_mean` (Mg ha⁻¹ yr⁻¹). Tested on Maine: 3,225 plot records, median 3.41.

Cautions: `AGB_max` is the 99th percentile within state and forest class, so values depend on which states are loaded. The Chapman-Richards rate is held positive, so declining subplots sit near zero. Coordinates are public (fuzzed and swapped).


| File | Role |
|---|---|
| `scripts/stage6_bgi_statespace.r` | BGI from FIA remeasurement pairs (logistic, Chapman-Richards, height based); writes `stage6_bgi_results.rds` |
| `scripts/stage7a_refine_bgi_v2.r` | Refines the Chapman-Richards BGI model |
| `refit_stage10_NEfix.r` | Refits the BGI and asymptote random forests |
| `hpc_pipeline_umaine.r`, `data_prep_module.r`, `models/*.stan` | Asymptotic AGB estimation |

Inputs: FIA `ENTIRE_PLOT`, `ENTIRE_COND`, `ENTIRE_TREE` and the environment tables built by the upstream scripts.

Contact: Aaron R. Weiskittel (ORCID 0000-0003-2534-4478), University of Maine.
