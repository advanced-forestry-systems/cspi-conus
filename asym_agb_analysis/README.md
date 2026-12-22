# asym_agb_analysis: BGI and asymptotic AGB code

Scripts as run on OSC Cardinal (March to April 2026). No data included. Paths are absolute Cardinal paths and need repointing.

| File | Role |
|---|---|
| `scripts/stage6_bgi_statespace.r` | BGI from FIA remeasurement pairs (logistic, Chapman-Richards, height based); writes `stage6_bgi_results.rds` |
| `scripts/stage7a_refine_bgi_v2.r` | Refines the Chapman-Richards BGI model |
| `refit_stage10_NEfix.r` | Refits the BGI and asymptote random forests |
| `hpc_pipeline_umaine.r`, `data_prep_module.r`, `models/*.stan` | Asymptotic AGB estimation |

Inputs: FIA `ENTIRE_PLOT`, `ENTIRE_COND`, `ENTIRE_TREE` and the environment tables built by the upstream scripts.

Contact: Aaron R. Weiskittel (ORCID 0000-0003-2534-4478), University of Maine.
