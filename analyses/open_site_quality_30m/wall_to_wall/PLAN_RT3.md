# Red team of the final wall-to-wall ISP map. Written 26 Dec 2026, 8:40 pm, before any result of this round

Object: model6.rds, pkg6/ (ISP + flag, GBI), maps1km_wall/, README.md, Zenodo draft 25636210, GitHub main, Current Forestry Reports outline.

Stress set (headline: held-out R2 and growth error reduction, lower 48 and Canada)
 S1 fold blocks 1, 2, 5 degrees and leave out whole ecoregions or states/provinces.
 S2 seeds: 5 forest seeds, 3 fold draws.
 S3 training: without added plots; without Michigan older designs; without BC (fuzzed) plots; one species group left out.
 S4 predictors: climate only; without elevation; without soils.
 S5 weights: tree weight 0.1; reliability floor r > .05 against .3.
Extrapolation set
 E1 leave-region-out: every region in turn trained out and predicted (states and provinces grouped to about 15 regions plus Alaska). Bias and 90% coverage against distance from the training data in predictor space.
 E2 if coverage falls with distance, fit an interval that widens with distance, tested on regions not used to fit it.
Rules
 R1 a headline is quoted as a range if any S alternative moves it outside its present interval.
 R2 the released 1 km limits are replaced if E2 holds 85 to 95% on left-out regions and the present ones do not.
 R3 a map change (not only a text change) is made only for a confirmed defect or a test passed under these rules.
 R4 new open plots are added only under the PLAN_EXT rule.

Amendment, 9:12 pm, before the run, after the release audit. The audit confirmed that GBI and GHI were trained on shrunken site values and without Alaska plots. Both are refitted as ISP was: unshrunk site values, the added plots, Alaska. Equation unchanged.
 Rule: the new layer replaces the old one if, at the original plots, its error of later growth (biomass for GBI, height for GHI; species unknown, the use these layers are for) is not higher with an interval above 0 in either country, and its slope of observed on predicted site value is no further from 1. Otherwise the old layer stays, Alaska is masked and the fault is stated.
 HREL keeps its earlier equation; Alaska is masked.
