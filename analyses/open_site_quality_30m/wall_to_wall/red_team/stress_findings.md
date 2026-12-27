# Stress test of the final ISP map model (model6), 26 December 2026

Independent rerun on OSC Cardinal. 32 cross-validations (S1 to S5 of PLAN_RT3.md plus buffers, row order, strict refit and unweighted). The baseline rerun reproduced the published values exactly (0.646 and 0.383). Intervals are 95%, bootstrap over 2 degree cells. Full tables: ALL_metrics.csv, ALL_growth.csv, t_*.csv in rt3/stress/.

## R2 of held-out site value (log scale)

| Alternative | Lower 48 plots | Lower 48 0.5° cells | Canada plots | Canada 0.5° cells |
|---|---|---|---|---|
| Baseline, 2° folds | 0.65 [0.59, 0.69] | 0.95 | 0.38 [0.27, 0.48] | 0.80 |
| 1° folds | 0.66 [0.61, 0.71] | 0.96 | 0.40 [0.29, 0.49] | 0.83 |
| 5° folds | 0.59 [0.53, 0.64] | 0.88 | 0.32 [0.20, 0.43] | 0.70 |
| 20 folds, no buffer | 0.65 [0.60, 0.70] | 0.95 | 0.38 [0.28, 0.48] | 0.80 |
| 20 folds, 50 km buffer | 0.64 [0.58, 0.68] | 0.93 | 0.34 [0.22, 0.45] | 0.71 |
| 20 folds, 100 km buffer | 0.62 [0.56, 0.67] | 0.91 | 0.33 [0.21, 0.43] | 0.69 |
| Whole states or provinces out | 0.61 [0.54, 0.66] | 0.91 | 0.02 [-0.12, 0.15] | 0.09 |
| Whole level III ecoregions out (US; provinces in Canada) | 0.63 [0.57, 0.68] | 0.94 | 0.01 [-0.14, 0.14] | 0.06 |
| Five forest seeds | 0.65 | 0.95 | 0.38 | 0.80 |
| Three fold draws | 0.64 to 0.65 | 0.95 | 0.36 to 0.38 | 0.76 to 0.81 |
| Without added plots and Alaska | 0.65 | 0.95 | 0.41 | 0.82 |
| Without Michigan older designs | 0.65 | 0.95 | 0.38 | 0.80 |
| Without BC plots in training | 0.65 | 0.95 | 0.14 [-0.02, 0.28] | 0.30 |
| Without pine-dominated plots (southern and eastern pines) | 0.62 | 0.91 | 0.38 | 0.80 |
| Without oak-dominated plots | 0.64 | 0.94 | 0.39 | 0.80 |
| Climate only | 0.62 [0.56, 0.67] | 0.93 | 0.35 [0.24, 0.45] | 0.76 |
| No terrain / no elevation | 0.63 / 0.64 | 0.94 / 0.94 | 0.36 / 0.37 | 0.77 / 0.78 |
| No soils | 0.64 | 0.94 | 0.38 | 0.79 |
| Tree weight 0.1 (target changes too) | 0.56 [0.50, 0.61] | 0.93 | 0.48 [0.37, 0.57] | 0.84 |
| Reliability above .3 | 0.65 | 0.95 | 0.39 | 0.80 |
| Unweighted, training and score | 0.67 [0.61, 0.71] | 0.95 | 0.37 [0.26, 0.47] | 0.79 |
| Strict: equation refitted without the held-out fold | 0.65 | 0.95 | 0.39 | 0.80 |
| Row order shuffled | 0.65 | 0.95 | 0.38 | 0.79 |

Cell intervals are in ALL_metrics.csv. Slope of observed on predicted is 1.01 in both countries (baseline), 1.00 to 1.04 under 5° folds and 0.59 in Canada with whole provinces out. Weighted bias is -0.03 (lower 48) and -0.06 (Canada), the map being low.

## Growth error reduction, species known (percent)

| Alternative | Biomass US | Biomass Canada | Height US | Height Canada |
|---|---|---|---|---|
| Baseline | 12.2 [9.5, 15.3] | 18.6 [15.0, 22.7] | 10.7 [7.6, 14.4] | 13.6 [9.1, 18.2] |
| Baseline, state or province added to the growth model | 7.7 [5.5, 10.1] | 17.3 [13.2, 21.5] | 7.2 [4.1, 11.1] | 11.2 [7.3, 15.5] |
| 5° folds | 10.2 | 16.4 | 8.0 | 10.8 |
| 100 km buffer | 10.4 | 15.3 | 7.9 | 10.2 |
| States or provinces out | 10.5 [8.0, 13.2] | 7.2 [4.1, 10.3] | 7.1 [4.7, 9.9] | 2.0 [-0.2, 4.4] |
| Ecoregions (US) or provinces (Canada) out | 11.2 [8.5, 14.1] | 7.5 [4.6, 10.6] | 9.7 [6.9, 12.8] | 2.6 [0.4, 5.1] |
| Without BC in training | 12.4 | 14.5 | 10.6 | 8.3 |
| Climate only | 10.4 | 16.7 | 9.1 | 11.7 |
| Tree weight 0.1 | 12.4 | 19.4 | 9.8 | 12.9 |
| Strict | 12.3 | 18.8 | 10.9 | 14.1 |

## Defects

1. k5.R lines 5 and 14: added lower 48 plots lack the six 1 km style soil columns (`*_30`), and `complete.cases(z[,A1])` drops all of them without a message. All 14,669 well-measured added plots are missing from the interval model, the state table and the count "31 of 51"; h6w.R line 10 drops them again from the training reference of the released map: its log reads 133,381 training sites, 116,023 with all predictors, and the check there allows up to 15% loss. With every plot the count is 34 of 52. On the added plots, limits built the k5.R way cover 87.9% (88.5% when they are included; missing soil columns filled with the 30 m value).
2. The reliability r depends on the site value (rank correlation 0.85 lower 48, 0.79 Canada) because it is computed at the fitted value. Computed at one common site value it is nearly unrelated (0.10, 0.15). "Well-measured" (r >= .7) therefore means "faster site": six r classes alone account for 0.69 (lower 48) and 0.52 (Canada) of the variance.
3. The README gives 0.65 and 0.38 for all plots but 31 of 51 for r >= .7. On r >= .7 the overall values are 0.43 [0.38, 0.48] and 0.35 [0.22, 0.46]. On all plots, 28 of 54 areas fall below 0.05.
4. "Tree weight 1" is not what j1.R chose: its own rule picked 0.1 (j_w.rds, w1 = 0.1). A later plan amendment changed the rule. Growth error is about the same, but R2 moves outside the lower 48 interval.
5. Six 2° cells on the border have plots in two folds (178 plots). No effect on R2.

## Range effect

In the lower 48, 50% of the variance in site value lies between states and 60% between level III ecoregions. R2 within states is 0.29, within ecoregions 0.11, within 2° cells 0.08. An out-of-fold ecoregion mean alone gives 0.58. East of 100° W R2 is 0.35, west 0.72. In Canada R2 is 0.26 within provinces and -0.03 within 2° cells. Median R2 within a state or province is 0.03 where measurement error alone would allow about 0.71.

## Tenths (observed over predicted)

By predicted tenth, log scale: lower 48 0.98 (bottom) and 1.00 (top); Canada 1.03 and 1.08. For mean growth rate: lower 48 1.09 and 1.08; Canada 1.15 and 1.22. By observed tenth, log scale: lower 48 0.66 and 1.75; Canada 0.48 and 1.77.
