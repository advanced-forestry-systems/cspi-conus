# Site productivity of North America at 30 m from open plot data: the ISP index, wall to wall, with height and biomass layers

![ISP maps](isp_maps.png)

The maps are published on Zenodo: [10.5281/zenodo.25636210](https://doi.org/10.5281/zenodo.25636210) (version 1.0.0), or [10.5281/zenodo.25636209](https://doi.org/10.5281/zenodo.25636209) for the latest version. Plans and scripts: first build in this folder, joint index and red team in `integrated/`, wall-to-wall build and final red team in `wall_to_wall/`, step order in `RUN_ORDER.md`.

ISP covers all land in the lower 48 states, Alaska, Canada and Mexico, forest or not. Only permanent water and ice are blank. Land too cold for trees has values but is flagged, and they should not be used. Version 1.0.0, 31 December 2026. Provisional.

| Layer | Meaning | Unit | Coverage | Resolution |
|---|---|---|---|---|
| **ISP** | Integrated site productivity: one growth rate index from height and biomass growth together, with species, planting and young-stand effects removed. 1 = median plot; 2 = growth twice as fast | index | all land | 30 m and 1 km |
| flag | 1 forest (tree cover of at least 10% in 2000), 2 other land, 3 other land too cold for trees (mean summer temperature below 7 °C), 0 water, ice or outside; add 10 where a predictor lies outside the training range | class | all land | 30 m |
| GBI | Biomass increment of surviving trees at 100 Mg ha⁻¹ and a relative density of 0.49, no species term | Mg ha⁻¹ yr⁻¹ | forest, not Mexico | 30 m and 1 km |
| GHI | Height increment at a height of 17.3 m, no species term | m yr⁻¹ | forest, not Mexico | 1 km |
| HREL | Height increment relative to the average for the species present | ratio | forest, not Mexico | 1 km |

**What ISP means on open land.** On cropland, grassland, tundra or desert, ISP is the growth rate that forest would be expected to have there, given climate, soil and terrain. It is not a statement that forest can establish. Where mean summer temperature is below 7 °C (flag 3, about 1.7 million km² of tundra and high alpine land) ISP sits at a floor near 0.40, because only 5 training plots are that cold. Those values have no meaning. No plot tests it on open land directly. Partly forested plots, the closest test available, were predicted nearly as well as full forest: ISP cut squared error of biomass growth by 11.7% on plots 50 to 95% forested and 13.5% on full forest plots.

## Where to trust it

| Region | Land, million km² | Within the area of applicability | At least 10 plots in the same 2° cell | No plots in or beside the cell |
|---|---|---|---|---|
| Lower 48 | 7.72 | 92% | 96% | 0% |
| Canada | 8.99 | 44% | 24% | 55% |
| Alaska | 1.39 | 7% | 11% | 74% |
| Mexico | 1.95 | 9% | 6% | 68% |
| Coast or islands | 0.00 | 0% | 0% | 100% |

- **Lower 48 and southern Quebec, British Columbia, Newfoundland and New Brunswick** have plots nearby.
- **A region without plots.** Leaving out 21 regions in turn, predicted ISP was 0.6 (British Columbia) to 1.4 (coastal Alaska) times observed, and the direction could not be predicted from climate. R² was below zero within 11 of the 21. Provinces without plots have no skill for ranking sites (R² 0.02 with whole provinces left out).
- **Alaska.** The 1,345 plots are coastal: 85% get more than 1,000 mm a year. A map trained without them overpredicted them by a factor of 2.2, or 1.4 for plots with high reliability. With plots from other Alaska cells the bias fell to 1.15 and squared error by 57% (50 to 61%), but the map still did not rank them (rank correlation −0.03). Interior and arctic Alaska have no plots. Coastal forest at 54° N is 0.49 on the Alaska side and 0.79 on the British Columbia side although satellite productivity is higher in Alaska, so do not compare the two.
- **No open remeasured plots** in the Northwest Territories, Nunavut, Alberta, Saskatchewan, Manitoba, Ontario, Nova Scotia, Prince Edward Island or Mexico. Against satellite net primary production (MODIS), a measure not used in the map, forest cells rank at 0.62 where the 2° cell has plots and 0.20 where neither it nor its neighbors do.
- **Mexico has no plots and is too low.** Temperate mountain forest there has ISP near 0.20 with satellite productivity above that of eastern US forest at 1.29. About 74% of its forest has a predictor outside the training range, and values rest mostly on plots in Texas, Arizona and Florida. Values there come from US plots in similar climates, and tropical climates are outside the training data.
- By the area of applicability, 99% of Mexican, 87% of Alaskan and 34% of Canadian 1 km cells at least half forest are outside, against 2% in the lower 48.
- Use `inside` and `support` (1 km) and the 30 m flag before using any value. The two differ: the flag marks a single predictor outside its training range, `inside` marks an unusual combination.

## How ISP is made

Tree height and stand biomass each follow an age-free Chapman-Richards difference equation (GADA), solved exactly over remeasurement intervals of 3 to 15 years:

Y₂ = A(1 − (1 − (Y₁/A)^(1/p)) exp(−k M Δt))^p, with k = exp(k₀ + L X)

X is one site value per plot, shared by both equations. Competition enters through M: basal area and basal area in larger trees for height, relative density (exponent 0.52) for biomass. No species or age term enters the equations, but relative density uses a density line that differs by genus, and tree biomass comes from species equations. All parameters are fitted together by marginal likelihood.

The effects of dominant species, planted origin and natural stands under 15 years are then estimated at equal climate, soil and terrain and removed from X. Age and origin are used only to clean the training values. A random forest maps X from climate, soil and terrain. ISP = exp(X − median).

Site values from height in one period and biomass in another, with no shared visit, correlate at 0.44 as observed and at about 0.90 after correction for the noise of a single period. `isp_conversion.csv` turns the index into height and biomass increment: at ISP = 1 these are 0.30 m yr⁻¹ at 17.3 m and 3.5 Mg ha⁻¹ yr⁻¹ at 100 Mg ha⁻¹.

**Plots.** The first build used plots at least 95% forested and of the standard design. This version adds 18,642 US plots that are 50 to 95% forested or whose first visit used an older design (mostly Michigan), and 1,345 Alaska plots. At the original plots the lower 48 additions changed held-out squared error of biomass growth by −0.3% (−0.4 to −0.1) overall and −0.8% (−1.5 to −0.2) in the Central states; no US interval showed a loss.

GHI and GBI come from the same equation fitted to height alone and to biomass alone, with nothing removed. Both were refitted on 26 December with the added plots, Alaska and unshrunk site values. Before that, slow sites were too high and fast ones too low (slope of observed on predicted site value 1.52 for GBI and 1.34 for GHI in the lower 48, now 1.01 and 1.02). Error of later US growth changed by −2.1% for GBI (−2.6 to −1.7) and −0.7% for GHI (−1.1 to −0.2). HREL comes from an earlier equation with species effects, had no Alaska plots and is blank there.

## Independence

Held-out areas, site values with the map taken out (species is variance explained; the rest are rank correlations):

| | Canada | Lower 48 | Alaska |
|---|---|---|---|
| Dominant species | 0.02 | 0.01 | 0.17 |
| Stand age | no data | −0.09 | −0.06 |
| Relative density | 0.06 | 0.09 | 0.21 |
| Top height | 0.03 | 0.10 | 0.40 |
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

The single layer is GBI for biomass and GHI for height; negative favors ISP. When species is not known, ISP gives higher error than the single layers in most tests, by up to 4.5%, because GHI and GBI still carry species. Use GHI or GBI for that purpose. The rule written beforehand asked for no loss with species known or unknown, so ISP met it only for species known. These height tests use all trees. For the 100 largest trees in Canada ISP was worse than GHI by 0.9% (0.1 to 1.7) on 2° cells and 1.1% (0.1 to 2.0) on 5° blocks, species known.

**How much of this is between regions.** With level III ecoregion also in the growth model, ISP cut US squared error by 6.5% for biomass (4.3 to 9.1) and 3.0% for height (1.4 to 4.7), against 12.6% and 9.0% without it (a rerun on 2° cells, all trees). With climate in the model as well, both are 2.3%. In Canada, with climate in the model, the gain is 5.3% for height (2.5 to 8.4) and not clear for biomass (2.1%, −0.1 to 5.1). ISP does not predict tree mortality within ecoregions.

Against other measures at the same US plots, species known, ISP cut squared error of later biomass growth by 13% at plots and 50% for 2° cells. CSPI v3 cut 5% and 7%, ESI v7 9% and 21%, and FIA site index with its base age, measured on the plot, 15% and 47%. Across the 48 states the rank correlation with observed growth was 0.83 (0.68 to 0.92).

## Scale and local use

| Support | 90% half width (log rate), Canada / US | Coverage |
|---|---|---|
| Plot | 0.49 / 0.41 | 91% / 91% |
| 10 km | 0.34 / 0.28 | 92% / 91% |
| 50 km | 0.26 / 0.22 | 87% / 88% |

**Held out by 2° cell**, ISP explains 0.38 of the variance in plot site values in Canada (0.27 to 0.48), 0.65 in the lower 48 (0.59 to 0.70) and none in Alaska (log scale, 95% intervals). Over 32 alternative tests the range is 0.56 to 0.67 in the lower 48 and 0.32 to 0.48 in Canada for new cells near existing plots. Whole states left out give 0.61, whole provinces 0.02. Much of the skill is the contrast between regions: R² is 0.29 within states, 0.11 within ecoregions and 0.08 within 2° cells in the lower 48, and 0.26 within provinces in Canada. Climate alone reaches 0.62 and 0.35.

**Within states and provinces** the map separates sites poorly. R² is below 0.05 in 28 of 54 states and provinces with at least 100 plots, Maine, New Brunswick and Newfoundland among them (34 of 52 when only high-reliability plots, mostly on faster sites, are scored). For a stand, add local growth data. One remeasured plot combined with the map cut squared error of later biomass growth by 7.6% in the US (6.7 to 8.5) and 30% in Canada (22 to 35), with a tree weight of 0.1 in the plot value; with the weight of 1 used for the map the gains are 4.5% and 14%.

## Limits

- **Intervals** hold 90% of held-out plots in Canada, 90% in the lower 48 and 88% in Alaska, and about 75% in New Brunswick. In a region left out whole they held 87 to 90% on average but only 67% in British Columbia. No plot tests them in the Arctic or the tropics.
- **Fast sites are underpredicted:** in the top tenth of the map observed growth is 1.22 times predicted in Canada and 1.08 in the lower 48.
- Where the map crosses 49° N, 5° strips differ in median ISP by up to 0.13. Part of this is real and part comes from the change of elevation and soil data.
- At 107,542 random land cells the 30 m files were recomputed by separate extraction. Median differences were about 1% and the 99th percentile about 5%, partly from the climate resampling step.
- Soil gaps under cities are filled in blocks, which shows as rectangles in some western cities (median effect −3%).
- Soils outside the lower 48 come from the 250 m SoilGrids layers, terrain from the Copernicus 30 m model. The lower 48 uses SRTM at 30 m.
- Age and planted origin are known only for US plots. Canadian values keep any planting effect.
- ISP and GBI describe growth of trees alive at both visits. Mortality and ingrowth are left out. Do not use the equations for long projections or as a maximum biomass.
- Forest means Hansen tree cover in 2000, so later clearing or planting is not shown.
- US positions are the public ones, displaced by about 1 km with some swapped, and British Columbia positions are fuzzed.

**Correction.** Draft maps of 25 and 26 December had elevation stored as zero in whole 1° tiles over about a third of Canadian forest. Every Canadian value here was remade with complete elevation. No training plot lay in a missing tile.

## Files

- `ISP_flag_open_NA_30m_*.tif`: two bands, ISP as integer x 100 and the flag.
- `GBI_open_NA_30m_*.tif`: GBI as integer x 100, forest only.
- 30 m files are blocks in EPSG:4326 at 1 arcsecond, on a grid of 16 by 10 degrees. Names give the west and south edges of the grid cell, and files are trimmed to the tiles with data. No scale factor is stored, so divide ISP and GBI by 100.
- `*_open_NA_1km.tif`: means at 30 arcseconds with 90% limits (p05, p95) for ISP, GBI, GHI and HREL. ISP, `inside`, `support` and `forest_percent` need at least half the cell to be land. GBI, GHI and HREL are means of the forest cells only, however few, and about 4% of their cells, on shores, have no limits. Upper limits of GBI and GHI are statistical and can exceed what a stand can grow.
- `inside` is the area of applicability of ISP. `support` is 2 with at least 10 plots in the same 2° cell, 1 with such a cell next to it and 0 with none. For 17,358 of the 133,381 training plots the soil averages were filled with the value at the plot. Longitudes west of 180° run below −180.
- `tables.zip`, `code.zip`: result tables, plans written before each test, and scripts. `RUN_ORDER.md` in `code.zip` lists the steps and inputs. The scripts document the build; paths are those of the cluster used, so they are not a turnkey build.

## Data

**Plots, 133,381 in training.** US Forest Service FIA (DataMart, December 2026) at public coordinates: 113,934 in the lower 48 and 1,345 in Alaska. Plots reserved for another study's holdout were left out. MAGPlot open package v1.2: 18,102 plots from Quebec, British Columbia, Newfoundland and Labrador, Yukon and New Brunswick. Contains information licensed under the Open Government Licence – Canada. No plot supplied under a data agreement and no unperturbed FIA coordinate was used at any step.

**Maps used as inputs, all modified.**

- ClimateNA 1991 to 2020 normals (Wang and others 2016, PLoS ONE 11:e0156720).
- SoilGrids 2.0, ISRIC, CC BY 4.0 (Poggio and others 2021, SOIL 7:217–240).
- Hansen Global Forest Change, CC BY 4.0. Source: Hansen/UMD/Google/USGS/NASA (Hansen and others 2013, Science 342:850–853).
- © ESA WorldCover project / Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium, CC BY 4.0. Used for ice and Arctic water.
- Elevation outside the lower 48: produced using Copernicus WorldDEM-30 © DLR e.V. 2010–2014 and © Airbus Defence and Space GmbH 2014–2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.
- Elevation in the lower 48: SRTM 1 arcsecond, NASA/USGS.
- Boundaries: Natural Earth.
