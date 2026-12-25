# Open-data 30 m site quality maps (HGI, BGI): plan, written 25 Dec 2026 before any fit
Data: US Forest Service FIA (public coordinates; frozen FVS holdout plots left out) and the MAGPlot open package (QC, NB, NL, NFM, YT original positions; BC fuzzed). No plot supplied under NFI request 1037, no FIA true coordinate.
Biomass: FIA DRYBIO_AG; Canadian trees from species equations fitted to FIA DRYBIO_AG on diameter and height. Density line: 95th percentile regression on these plots, common slope, intercept by dominant genus group.
HGI and BGI as defined on 24 Dec (joint height growth equation x shrunken site multiplier; koa C1 biomass equation).
Tests, 5 folds of 2 degree blocks:
 T1 (gates as before) block R2 >= 0.20 and slope 0.8 to 1.2 in each country.
 T2 what fine data add at Canadian sites with original positions: (A) climate plus soil and terrain as 1 km means; (B) plus 250 m soil; (C) plus 30 m terrain (elevation, slope, aspect, position against 300 m, 1 km and 3 km means). Block bootstrap intervals of the change in squared error.
 T3 is it safe to read a 1 km model at 30 m: model trained on 1 km means, predicted at accurate sites from 30 m values, against the same model on 1 km values.
 Map rule: the arm with the lowest error at accurate sites whose gain over (A) has an interval below 0 sets the map predictors. If none does, the 30 m map uses arm C inputs only if it is not worse than A (interval includes 0), and is described as 1 km skill drawn at 30 m; if it is worse, the map uses A smoothed to 30 m.
 T4 growth: held-out HGI and BGI against CSPI v3 and its BGI at US plots, same scoring as g2.R and g3.R.
The final map is fitted to all plots, since every position used is public. Skill is quoted from held-out blocks only.
