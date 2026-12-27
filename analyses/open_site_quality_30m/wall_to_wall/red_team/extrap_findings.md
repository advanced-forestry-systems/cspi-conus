# Extrapolation and realism review of the ISP map. 26 Dec 2026

Scripts, logs' tables and figures: `HD/rt3/extrap/` (e0, e1, e2, e3, w1, r1 to r4, n1, g1). Coordinates were used only inside jobs. The 17,358 sites without 1 km soil means were filled from their point soils and the 90-cell elevation grid; all 133,381 sites were used.

## 1. E1, leave a region out (21 regions, `e1_regions.csv`, `e3_bias_all.csv`)
Bias and coverage use plots with reliability r >= .7 (111,777), as in the release, unless noted.

| | Held-out 2 degree cells | Left-out region | Left-out 10 degree blocks |
|---|---|---|---|
| Predicted / observed | 0.92 | 0.88 | 0.87 |
| RMSE (log) | 0.425 | 0.469 | 0.473 |
| R2 | 0.45 | 0.32 | 0.31 |
| Rank correlation | 0.67 | 0.61 | 0.59 |
| Coverage of 90% limits, refitted without the region | 90.0% | 90.3% | 90.3% |
| Coverage of the released limits | 92.5% (in sample) | 87.4% | 87.6% |

- Within left-out regions R2 is below zero in 11 of 21 regions. Rank correlation runs from 0.08 (Yukon) to 0.70 (Texas and Oklahoma).
- Largest biases (predicted/observed): Alaska 1.43 (2.21 on all plots), British Columbia 0.61, New Brunswick 0.68 (132 plots), Southwest 0.69, Lake States 0.75.
- Released limits cover under 85% in British Columbia (67%), New Brunswick (82%), Lake States (82%) and Florida (83%).
- Distance: rank correlation across regions of absolute bias with distance is 0.43 (nearest plot, as in h6w.R) and 0.40 (mean of the 50 nearest, importance weighted); of coverage with distance -0.07 and 0.01. At plots beyond twice the threshold the released limits still cover 84%.
- **Direction is not predictable.** Rank correlation of regional bias with mean temperature is -0.11 (-0.59 to 0.38) and with precipitation -0.14. The coldest region (Yukon) is predicted too low (0.86), Quebec slightly high (1.07), Newfoundland right (1.01). The README line "in cold regions the likely direction is too high" is not supported.
- **Alaska is not a test of the cold.** 85% of the 1,345 Alaska plots receive more than 1,000 mm a year; their median mean annual temperature is 5.2 C. They are coastal rainforest. Interior and arctic Alaska rest on Yukon, Quebec and BC plots.

## 2. E2 and rule R2 (`e2_rule_R2.csv`, `e2_by_region.csv`): NOT PASSED
Half width^2 = (q s)^2 + (c d)^2, fitted without the tested region. Coverage on left-out regions:

| Limits | Pooled | Mean of regions | Regions in 85 to 95% | Below 85% | Upper/lower ratio |
|---|---|---|---|---|---|
| Released | 87.4% | 88.4% | 17 of 21 | 4 | 4.4 |
| Present method, refitted | 90.3% | 89.5% | 16 | 3 | 5.3 |
| Constant widening | 90.1% | 89.3% | 17 | 3 | 5.3 |
| Widened with distance (primary) | 90.2% | 89.3% | 17 | 3 | 5.3 |
| Same, separate up and down | 90.6% | 89.3% | 19 | 2 | 5.2 |

The new limits hold 85 to 95%, but so do the released ones, so R2 does not call for replacement. Read region by region, both fail. Distance adds nothing over constant widening (interval score ratio 1.001, 0.999 to 1.004). The error forest already widens where data are thin. No new grids or limits.R were made. Misses are one-sided: 6.9% of plots lie above and 2.7% below; separate limits did not improve the score clearly (1.017, 0.995 to 1.041).

Released upper/lower ratio, median: lower 48 4.9 (forest 3.7), Alaska 9.5, Canada 10.3 (forest 5.8, open 16.3), Mexico 12.7.

Limit of this test: 63% of Mexican, 41% of Canadian and 48% of Alaskan land lies beyond twice the distance threshold; only 2% of the left-out test plots do. No plot tests the Arctic or the tropics.

## 3. Realism
1. **Tundra (confirmed defect).** Below 7 C mean summer temperature (1.76 million km2; 19% of Canadian and 5% of Alaskan land) ISP is a constant, 0.40 (5th to 95th percentile 0.37 to 0.44). A forest model cannot fall below its coldest plots. Five of 133,381 plots lie there. Values are carried by plots with a 12 C summer (half in Yukon, a quarter in Quebec) for land with 4 C. Only 0.25% of Canadian and 0.8% of Alaskan 1 km cells there have 10% tree cover (WorldCover 2021). Published tree limit: 6.4 C mean over a season of at least 94 days (Paulsen and Koerner 2014, doi 10.1007/s00035-014-0124-0). Satellite NPP is 68 g C m-2 yr-1 in tundra and 154 in the deserts, yet ISP is 0.41 and 0.17: the order is reversed. The desert values are measured (0.15 to 0.19 at about 6,000 plots with 200 to 400 mm); the tundra value is not. It is not defensible as growth expected of forest.
2. **Alpine.** In the Colorado Rockies ISP is 0.31 at 3,900 m, where tree cover is 0.7%, against 0.19 to 0.23 at 1,500 to 2,700 m. Same pattern in the Sierra Nevada, Alberta Rockies and Alaska Range. Tree cover is 5% of cells at 7 to 8 C, 13% at 8 to 9 C and 33% at 9 to 10 C, so 7 C is a cautious line and 7 to 9 C is a doubtful belt.
3. **Desert.** Below 200 mm with a warm summer (0.45 million km2) 1.9% of US cells have 10% tree cover. ISP 0.18 is low and agrees with the 54 plots there (0.16), but those are places where trees persist. Flag, do not blank.
4. **Southeast Alaska (confirmed inconsistency).** Forest at 54 N is 0.49 in Alaska and 0.79 in BC, although NPP is higher on the Alaska side (635 against 448). Cleaned plot values in like climate: 0.48 to 0.51 in Alaska, 1.26 to 1.75 in coastal BC. The map puts coastal rainforest level with boreal interior forest (0.52 against 0.51). The README reports that Alaska site values follow height and biomass (0.40). Stand history or inventory differences are the likely cause; I did not separate them.
5. **Mexico and the tropics (confirmed too low).** Temperate sierras: ISP 0.20 with NPP 774; tropical dry forest 0.19 with 640; eastern US forest 1.29 with 669. Tropical dry forest values are carried by Texas (66%) and Arizona (14%).
6. **Soil blocks under cities (confirmed, small).** Gap-filled soils leave rectangles up to several km wide in Fresno and Phoenix (`f_windows30m.png`). Built cells differ from neighbors by -3% in the median (lower 48, 5th to 95th percentile 0.66 to 1.11). Fill covers about 0.21 million km2 of the lower 48.
7. **Not found.** Whole-degree seams (step ratio 0.99 and 1.01), 5 degree seams (0.96, 1.03), shore effects including the Great Lakes (ratio 0.99 to 1.00), crop effects (1.00 to 1.02). At 49 N the mean step over one cell is 0.5% and the prairie change is a gradient (0.33 to 0.35 in 10 km). Speckle: 0.5 to 1.4% between neighboring 30 m cells.
8. Mountain profiles are otherwise sensible: falling with elevation in the Cascades, southern Appalachians and White Mountains; peaking at mid elevation on the west slope of the Sierra.

## 4. Independent layers (rank correlation with ISP, 1 km, forest)
MODIS NPP, MOD17A3HGF v6.1, mean of 2017, 2019, 2021. The copy on Cardinal (`../na30/conus_recovered/mod17a3hgf_npp_mean_2017_2023.tif`) stops at 50 N, so public tiles were fetched to `rt3/extrap/npp/`; the two agree at 0.97.

| | ISP and NPP | Best single climate variable and NPP | ISP and ESI v9 (`../na30/fb/rasters/*_esi_v9na_30m*`) |
|---|---|---|---|
| Lower 48 forest | 0.41 | 0.40 (precipitation) | 0.66* |
| Canada forest | 0.62 | 0.78 (degree days) | 0.59 |
| Alaska forest | 0.16 | 0.37 (degree days) | none |
| Mexico forest | 0.43 | 0.44 (moisture) | none |
| Lower 48 open land | 0.83 | 0.90 (precipitation) | not reported |

By plot support the ISP to NPP correlation in forest is 0.62 with plots in the cell, 0.60 beside it and 0.20 with none. That last figure is the clearest independent evidence against using the map where no plots are near. Positive in 82% of ecoregion parts. NPP is itself modeled from climate and leaf area and is not wood growth. ESI shares FIA plots and climate. *West and northern edge only, where a cover layer was present.

## Recommended changes, in order
1. Blank ISP and its limits where mean summer temperature is below 7 C, with a flag class "too cold for trees"; add a warning class for 7 to 9 C.
2. Set the maps to show ISP only where support is 1 or 2 by default, or gray out support 0.
3. Correct the README: the Alaska test is coastal; direction of bias is not predictable; expect a factor of 0.6 to 1.4 (well-measured plots) for a new region.
4. Mark coastal Alaska as not comparable with BC until stand history is resolved; mark Mexico as too low.
5. Keep the present limits. Say they held 87% on left-out regions (67% in BC) and are untested in the Arctic and tropics.
6. Flag, not blank, land under 200 mm.
7. State the urban soil fill; smooth it at the next build.
