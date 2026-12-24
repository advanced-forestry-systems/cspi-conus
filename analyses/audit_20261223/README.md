# Plot-level audit, 23 December 2026

These files replace the plot-level comparisons among mapped site index (ESI v7), biomass growth (BGI), asymptotic biomass (Asym), net primary production (NPP), the three-component composite and FIA site class (SITECLCD).

## What was wrong

The table `plt_ext_4c_plus_FIA.csv` had 114,587 rows but 38,981 unique plot IDs, and 62,945 rows were exact duplicates (`results/join_audit.csv`). Scores from random splits and out-of-bag samples were inflated. On that table BGI and ESI scored 0.808 and 0.751 out of bag for SITECLCD, and −0.05 and −0.45 under 2° spatial blocks (`results/siteclcd_spatial_cv.csv`).

## What was done

Rasters were extracted again at US Forest Service FIA plots using the public (fuzzed and swapped) coordinates, one row per plot control number, inventory years 2000 and later. Plots with a tree used to train the site index model were removed. This left 135,272 plots with all four measures and SITECLCD; 90,079 also have FIA site index. Models are scored in 2° spatial blocks and intervals are 95% block bootstrap.

## Files

| File | Contents |
|---|---|
| `results/aud_t1.csv` | Each measure predicted from the other three |
| `results/aud_t2.csv` | Pairwise correlations with intervals |
| `results/aud_t2a.csv` | FIA site index against ESI and BGI by base age |
| `results/aud_t3.csv`, `aud_t3_region.csv` | Means by site class, pooled and by region |
| `results/aud_t3a.csv` | Site class predicted from each measure and combination |
| `results/aud_strata.csv` | Correlations by region, species, forest type and stand age |
| `results/aud_pca.csv` | Principal components |
| `results/aud_t2b.csv` | NRCS SSURGO site index against each measure, joined by map unit |
| `results/aud_t2c.csv` | Base-age-invariant (GADA) site index against each measure |
| `results/aud_npp_full.csv`, `aud_rs.csv` | Satellite productivity and Sentinel-2 indices against ESI and BGI |
| `results/aud_pm.csv` | Means and correlations by parent material |
| `results/sup_strata.csv`, `sup_strata_region.csv`, `sup_age.csv` | Correlations by state, ecoregion, disturbance, treatment, stand size, parent material and stand age, pooled and by region |
| `results/sup_species_ft_region.csv` | Species and forest type groups within East and West |
| `results/sup_composite.csv` | Composite weighting, national against ecoregion |
| `results/v9_coverage_state.csv` | Share of land and forest area with an Asym v9, parent material and composite value, by state (areas in million ha) |
| `results/join_audit.csv`, `duplication.csv`, `siteclcd_*.csv` | Audit of the retired table |
| `results/reext*.csv` | Extraction counts and checks |
| `figures/` | Site class and species figures |

`scripts/reextract.R` and `scripts/reext_notrain.R` build the plot table, `scripts/audited_tables.R` makes the main `aud_` tables, `audited_ssurgo.R`, `audited_gada_parent_material.R` and `audited_sat.R` make the comparisons with other sources, and `scripts/figs.R` makes the figures. Paths point to OSC Cardinal. The plot-level table is not included.

## Main point

The national correlation between mapped site index and biomass growth is negative (−0.31), and nearly all of its variation by species, stand age and disturbance is regional. Within the East and the West the correlation is positive in 59 of 60 species groups and in every stand age class. Seven ecoregions in the Great Plains and Texas remain negative.

## Limits

Public coordinates are displaced, which adds noise to every raster value. BGI and Asym were fitted to FIA plots, so their agreement with FIA site class is not independent. SITECLCD is itself derived in part from site index. SSURGO site index comes from many published curves with mixed base ages. The parent material layer covers 47,280 of the plots, with no data in New England. The Sentinel-2 and GPP values (`aud_rs.csv`) match 7,438 plots, nearly all in the West.
