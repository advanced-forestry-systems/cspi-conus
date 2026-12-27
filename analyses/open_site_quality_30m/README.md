# Site productivity of North America at 30 m from open plot data: the ISP index, wall to wall, with height and biomass layers

ISP covers all land in the lower 48 states, Alaska, Canada and Mexico, forest or not. Only permanent water and ice are blank. Version 1.0.0, 26 December 2026. Provisional.

![ISP maps](isp_maps.png)

The maps are in Zenodo draft 25636210, not yet published. Plans and scripts: first build in this folder, joint index and red team in `integrated/`, wall-to-wall build in `wall_to_wall/`.

| Layer | Meaning | Unit | Coverage | Resolution |
|---|---|---|---|---|
| **ISP** | Integrated site productivity: one growth rate index from height and biomass growth together, with species, planting and young-stand effects removed. 1 = median plot; 2 = growth twice as fast | index | all land | 30 m and 1 km |
| flag | 1 forest (tree cover of at least 10% in 2000), 2 other land, 0 water, ice or outside; add 10 where a predictor lies outside the training range | class | all land | 30 m |
| GBI | Biomass increment of surviving trees at 100 Mg ha⁻¹ and a relative density of 0.49, no species term | Mg ha⁻¹ yr⁻¹ | forest, not Mexico | 30 m and 1 km |
| GHI | Height increment at a height of 17.3 m, no species term | m yr⁻¹ | forest, not Mexico | 1 km |
| HREL | Height increment relative to the average for the species present | ratio | forest, not Mexico | 1 km |

**What ISP means on open land.** On cropland, grassland, tundra or desert, ISP is the growth rate that forest would be expected to have there, given climate, soil and terrain. It is not a statement that forest can establish. No plot tests it on open land directly. Partly forested plots, the closest test available, were predicted as well as full forest: ISP cut squared error of biomass growth by 11.7% on plots 50 to 95% forested and 13.5% on full forest plots.

## Where to trust it

| Region | Land, million km² | Within the area of applicability | At least 10 plots in the same 2° cell | No plots in or beside the cell |
|---|---|---|---|---|
| Lower 48 | 7.72 | 92% | 96% | 0% |
| Canada | 8.99 | 44% | 24% | 55% |
| Alaska | 1.39 | 7% | 11% | 74% |
| Mexico | 1.95 | 9% | 6% | 68% |
| Coast or islands | 0.00 | 0% | 0% | 100% |

- **Lower 48 and southern Quebec, British Columbia, Newfoundland and New Brunswick** have plots nearby.
- **Alaska was a direct test of extrapolation.** A map trained without Alaska plots overpredicted 1,345 Alaska plots by a factor of 2.2. With Alaska plots from other cells the bias fell to a factor of 1.15 and squared error by 57% (50 to 61%). The map still did not rank Alaska plots (rank correlation −0.03). Alaska values give a regional level only.
- **Expect errors of that size where there are no plots.** That includes the Northwest Territories, Nunavut, Alberta, Saskatchewan, Manitoba, Ontario, Nova Scotia, Prince Edward Island and Mexico, none of which has open remeasured plots in this data set. In cold regions the likely direction is too high.
- **Mexico has no plots at all.** About 74% of its forest lies outside the training range. Values rest mostly on plots in Texas, Arizona and Florida. In the central highlands they rest on dry sites in Arizona and New Mexico and are probably too low for cool, moist mountain forest. Values there come from US plots in similar climates, and tropical climates are outside the training data.
- Use `inside` and `support` (1 km) and the 30 m flag before using any value.

## How ISP is made

Tree height and stand biomass each follow an age-free Chapman-Richards difference equation (GADA), solved exactly over remeasurement intervals of 3 to 15 years:

Y₂ = A(1 − (1 − (Y₁/A)^(1/p)) exp(−k M Δt))^p, with k = exp(k₀ + L X)

X is one site value per plot, shared by both equations. Competition enters through M: basal area and basal area in larger trees for height, relative density (exponent 0.52) for biomass. No species or age enters the equations. All parameters are fitted together by marginal likelihood.

The effects of dominant species, planted origin and natural stands under 15 years are then estimated at equal climate, soil and terrain and removed from X. Age and origin are used only to clean the training values. A random forest maps X from climate, soil and terrain. ISP = exp(X − median).

Site values from height in one period and biomass in another, with no shared visit, correlate at 0.44 as observed and at about 0.90 after correction for the noise of a single period. `isp_conversion.csv` turns the index into height and biomass increment: at ISP = 1 these are 0.30 m yr⁻¹ at 17.3 m and 3.5 Mg ha⁻¹ yr⁻¹ at 100 Mg ha⁻¹.

**Plots.** The first build used plots at least 95% forested and of the standard design. This version adds 18,642 US plots that are 50 to 95% forested or whose first visit used an older design (mostly Michigan), and 1,345 Alaska plots. At the original plots the lower 48 additions changed held-out squared error of biomass growth by −0.3% (−0.4 to −0.1) overall and −0.8% (−1.5 to −0.2) in the Central states; no US interval showed a loss.

GHI and GBI come from the same equation fitted to height alone and to biomass alone, with nothing removed. They were not refitted with the added plots. HREL comes from an earlier equation with species effects.

## Independence

Held-out areas, site values with the map taken out (species is variance explained; the rest are rank correlations):

| | Canada | Lower 48 | Alaska |
|---|---|---|---|
| Dominant species | 0.02 | 0.01 | 0.17 |
| Stand age | no data | −0.09 | −0.06 |
| Relative density | 0.06 | 0.09 | 0.21 |
| Top height | 0.04 | 0.11 | 0.40 |
| Biomass | 0.09 | 0.13 | 0.40 |

In Alaska the index is not independent of stand conditions. Elsewhere the relations are weak, not zero. Within plots, one standard deviation of change in density moved the plot value by 0.00 (Canada) and −0.01 (US) standard deviations. With height change also in the model the figures are 0.09 and 0.20, a version that is biased because height change shares the first growth period with the index. Species still explains most of the variance of the map, because species follow climate.

## Growth tests

Tests in this section and the next used the version before the plots were added; the map changed little (correlation of held-out predictions 0.98 or higher by region).

Reduction in squared error of growth on fresh held-out areas, dominant species already in the growth model (95% interval):

| Growth | Country | ISP, new 2° cells | ISP, 5° blocks | ISP against the single layer, 2° cells | 5° blocks |
|---|---|---|---|---|---|
| Biomass | US | 12.5% (9.8 to 15.7) | 11.3% (6.3 to 16.6) | −1.5% (−2.2 to −0.9) | −2.0% (−3.0 to −1.2) |
| Biomass | Canada | 18.9% (15.3 to 22.9) | 15.7% (9.8 to 24.2) | −0.7% (−2.6 to 1.0) | 1.9% (−3.0 to 5.2) |
| Height | US | 9.4% (6.6 to 12.7) | 7.3% (3.1 to 12.6) | 0.1% (−0.5 to 0.7) | 0.5% (−0.4 to 1.5) |
| Height | Canada | 14.7% (10.5 to 18.7) | 7.2% (1.8 to 14.3) | 0.8% (−0.3 to 1.9) | 0.1% (−4.3 to 3.3) |

The single layer is GBI for biomass and GHI for height; negative favors ISP. When species is not known, ISP gives higher error than the single layers in most tests, by up to 4.5%, because GHI and GBI still carry species. Use GHI or GBI for that purpose. The rule written beforehand asked for no loss with species known or unknown, so ISP met it only for species known.

Against other measures at the same US plots, species known, ISP cut squared error of later biomass growth by 13% at plots and 50% for 2° cells. CSPI v3 cut 5% and 7%, ESI v7 9% and 21%, and FIA site index with its base age, measured on the plot, 15% and 47%. Across the 48 states the rank correlation with observed growth was 0.83 (0.68 to 0.92).

## Scale and local use

| Support | 90% half width (log rate), Canada / US | Coverage |
|---|---|---|
| Plot | 0.49 / 0.41 | 91% / 91% |
| 10 km | 0.34 / 0.28 | 92% / 91% |
| 50 km | 0.26 / 0.22 | 87% / 88% |

**Held out by 2° cell**, ISP explains 0.38 of the variance in plot site values in Canada (0.27 to 0.48), 0.65 in the lower 48 (0.59 to 0.70) and none in Alaska (log scale, 95% intervals).

**Within states and provinces** the map separates sites poorly. For well-measured plots, R² is below 0.05 in 31 of 51 states and provinces, Maine, New Brunswick, Newfoundland and Yukon among them. For a stand, add local growth data. One remeasured plot combined with the map cut squared error of later biomass growth by 7.6% in the US (6.7 to 8.5) and 30% in Canada (22 to 35), with a tree weight of 0.1 in the plot value; with the weight of 1 used for the map the gains are 4.5% and 14%.

## Limits

- **Intervals** hold 90% of held-out plots in Canada and the lower 48 but 75% in New Brunswick. They do not cover error from extrapolation.
- **Fast sites in Canada are underpredicted:** observed growth is 1.4 times predicted in the top tenth of the map (earlier version).
- Where the map crosses 49° N, 5° strips differ in median ISP by up to 0.13. Part of this is real and part comes from the change of elevation and soil data.
- At 107,542 random land cells the 30 m files were recomputed by separate extraction. Median differences were about 1% and the 99th percentile about 5%, from the climate resampling step.
- Soils outside the lower 48 come from the 250 m SoilGrids layers, terrain from the Copernicus 30 m model. The lower 48 uses another elevation model.
- Age and planted origin are known only for US plots. Canadian values keep any planting effect.
- ISP and GBI describe growth of trees alive at both visits. Mortality and ingrowth are left out. Do not use the equations for long projections or as a maximum biomass.
- Forest means Hansen tree cover in 2000, so later clearing or planting is not shown.
- US positions are the public ones, displaced by about 1 km with some swapped, and British Columbia positions are fuzzed.

**Correction.** Draft maps of 25 and 26 December had elevation stored as zero in whole 1° tiles over about a third of Canadian forest. Every Canadian value here was remade with complete elevation. No training plot lay in a missing tile.

## Files

- `ISP_flag_open_NA_30m_*.tif`: two bands, ISP as integer x 100 and the flag.
- `GBI_open_NA_30m_*.tif`: GBI as integer x 100, forest only.
- 30 m files are blocks in EPSG:4326 at 1 arcsecond. Names give the west and south edges.
- `*_open_NA_1km.tif`: means at 30 arcseconds, with 90% limits (p05, p95) for ISP, area of applicability (`inside`), plot support (`support`: 2 = at least 10 sites in the same 2° cell, 1 = in a neighboring cell, 0 = none) and `forest_percent`. Longitudes west of 180° run below −180.
- `tables.zip`, `code.zip`: result tables, plans written before each test, and scripts.

## Data

US Forest Service FIA (DataMart, December 2026), public coordinates; plots reserved for another study's holdout were left out. MAGPlot open package v1.2 (National Forest Inventory of Canada), Open Government Licence – Canada. No plot supplied under a data agreement and no unperturbed FIA coordinate was used at any step. ClimateNA 1991 to 2020 normals, SoilGrids 2.0, Copernicus GLO-30 and US elevation, Hansen tree cover. Contains information licensed under the Open Government Licence – Canada.
