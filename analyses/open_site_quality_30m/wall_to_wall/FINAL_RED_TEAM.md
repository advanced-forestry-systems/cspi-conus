# Final red team of the wall-to-wall ISP map

26 December 2026. Four independent reviewers: statistics, extrapolation, release audit, and literature with open plot data. Tests and rules were written before the runs (PLAN_RT3.md). One full round; every finding below was checked before anything changed.

**Verdict.** The map holds as a regional index where there are plots. It should not be used to rank sites within a state, or in regions without plots. The release was not ready to publish as it stood; the faults below are fixed.

**Table 1.** Confirmed faults and what was done.

| Fault | Evidence | Action |
|:---:|:---:|:---:|
| GBI and GHI kept a flaw already fixed in ISP and had no Alaska plots | Slope of observed on predicted 1.52 and 1.34 in the lower 48; about 2.3 times too high in Alaska | Both refitted and remapped; slope now 1.01 and 1.02 |
| 17,358 added plots silently dropped from the interval model | Six soil averages missing | Intervals and area of applicability rebuilt with all plots; coverage 88% to 90% |
| Tundra and high alpine values have no meaning | Floor near 0.40 below 7 °C summer temperature; 5 plots that cold | Flagged as too cold for trees; values kept, because the map is meant to cover all land |
| "Well-measured plots" picks fast sites | Reliability correlates 0.85 with site value | Wording and numbers replaced by ranges |
| README said cold regions are likely too high | Alaska plots are coastal; direction not predictable over 21 regions | Corrected |
| Required attributions missing | Copernicus, WorldCover, SoilGrids, Hansen, ClimateNA, Natural Earth | Added |

**Table 2.** Headline results over the stress tests.

| Result | Quoted | Range | Whole states or provinces out |
|:---:|:---:|:---:|:---:|
| R², lower 48 | 0.65 | 0.56 to 0.67 | 0.61 |
| R², Canada | 0.38 | 0.32 to 0.48 | 0.02 |
| Biomass growth error cut, US | 12% | 10 to 12% | 10.5% |
| Height growth error cut, US | 11% | 8 to 11% | 7.1% |
| Height growth error cut, Canada | 14% | 8 to 14% | 2.0% (−0.2 to 4.4) |

**Tested and rejected.** Limits that widen with distance from the plots did no better than constant ones. Leakage, seeds, row order, soils and the reliability cutoff did not move the results.

**Stays open.** Mexico is too low and interior Alaska has no plots. Coastal Alaska (0.49) and coastal British Columbia (0.79) do not agree at the border; stand history is the likely cause. The index was built with tree weight 1 after the first rule had chosen 0.1; growth error differs by under one point, and the amendment is in the plan.
