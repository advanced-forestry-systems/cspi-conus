# Site quality of North American forest at 30 m from open plot data (species-free height increment and BGI)

Maps for forest (Hansen 2000 tree cover of at least 10%) in the lower 48 states and Canada south of 69° N. Version 1.0.0, 26 December 2026. Provisional.

| Layer | Meaning | Uses species? | Unit | Resolution |
|---|---|---|---|---|
| GHI | Height increment at a height of 17.3 m, from a height equation with no species or age term | No | m yr⁻¹ | 30 m and 1 km |
| HREL | Height increment relative to the average for the species present (1 = average) | Yes | ratio | 30 m and 1 km |
| BGI | Biomass gain per year over 10 years of height growth, at a relative density of 0.49 and a top height of 17.3 m | Yes | Mg ha⁻¹ yr⁻¹ | 30 m and 1 km |
| HINC | Height increment at 17.3 m for the mix of species on the plot | Yes | m yr⁻¹ | 1 km only |
| HGI | Height reached 50 years after breast height, for the mix of species on the plot; for comparison with site index | Yes | m | 1 km only |

None uses stand age.

**Which to use.** GHI is the main layer. Add HREL when species is known: it shows whether an area is good for the species it has. BGI gives biomass.

## How GHI is made

Height above breast height, h, follows a Chapman-Richards curve in its age-free difference form, solved exactly over each remeasurement interval of 3 to 15 years:

h₂ = A(1 − (1 − (h₁/A)^(1/p)) exp(−k M Δt))^p, with k = exp(k₀ + X) and M = exp(b₁ BAL/ln(D + 5) + b₂(√BA − 5))

X is the site value, one per site, shrunk toward the mean where trees are few. A, p and the competition terms are shared by all sites, so curves have one asymptote and differ in rate. A random forest maps X (a log rate) from climate, soil and terrain. GHI is the increment that X gives a tree 17.3 m tall with no larger neighbors in a stand of 25 m² ha⁻¹. Parameters are in `ghi_equation.csv`.

HREL, HINC and HGI come from an earlier equation with species effects and a shrunken multiplier for each site. BGI adds a biomass equation in height and relative density.

## Files

- `GHI_HREL_open_NA_30m_*.tif`: two bands, GHI then HREL, stored as integer x 1000 (scale 0.001).
- `BGI_open_NA_30m_*.tif`: stored as integer x 100 (scale 0.01).
- 30 m files are blocks of 12° by 8°, EPSG:4326, 1 arcsecond. Names give the west and south edges. The files carry the scale factor.
- `*_open_NA_1km.tif`: means at 30 arcseconds, with 90% limits (p05, p95), an area of applicability flag (`inside`) and plot support (`support`: 2 = at least 10 sites in the same 2° cell, 1 = in a neighboring cell, 0 = none).
- `tables.zip`, `code.zip`: every result table and script.

## Skill on held-out 2° cells

| Layer | Country | Sites | R² | Slope | Half width of 90% interval |
|---|---|---|---|---|---|
| GHI | Canada | 18,387 | 0.43 | 1.02 | 0.19 m yr⁻¹ |
| GHI | US | 92,169 | 0.59 | 1.02 | 0.29 m yr⁻¹ |
| HREL | Canada | 18,387 | 0.16 | 0.95 | 0.56 |
| HREL | US | 92,087 | 0.15 | 0.98 | 0.62 |
| BGI | Canada | 18,355 | 0.51 | 0.93 | 1.2 Mg ha⁻¹ yr⁻¹ |
| BGI | US | 92,022 | 0.44 | 0.95 | 1.9 Mg ha⁻¹ yr⁻¹ |
| HINC | Canada | 18,387 | 0.58 | 0.99 | 0.13 m yr⁻¹ |
| HINC | US | 92,087 | 0.54 | 0.98 | 0.23 m yr⁻¹ |
| HGI | Canada | 18,387 | 0.51 | 1.02 | 6.4 m |
| HGI | US | 92,087 | 0.68 | 1.03 | 7.4 m |

R² and slope for GHI are for X, on the log scale. R² cannot be compared between layers, because each predicts a different quantity. The growth tests below compare them.

Intervals held 90 to 91% of held-out sites in each country for every layer. They held only 75 to 77% of the 168 New Brunswick sites, so treat them as too narrow there. Among the 50 states and provinces with at least 100 sites, 3 to 5 per layer fell below 85%.

Results drop when the held-out areas are farther from the training plots:

| Layer | Country | 2° cells | 2° cells, training sites within 100 km removed | 5° cells |
|---|---|---|---|---|
| GHI | Canada | 0.42 | 0.38 | 0.38 |
| GHI | US | 0.59 | 0.54 | 0.55 |
| HREL | Canada | 0.16 | 0.09 | 0.10 |
| HREL | US | 0.14 | 0.05 | 0.08 |
| BGI | Canada | 0.52 | 0.45 | 0.46 |
| BGI | US | 0.44 | 0.37 | 0.41 |

(Smaller forests were used for this table, so the 2° column can differ slightly from the one above.)

## Growth tests

Values are reductions in squared error, with 95% intervals, on a new draw of held-out 2° cells made after the GHI form was chosen.

| Layers added | Height growth, US, species unknown | Height growth, US, species known | Survivor biomass growth, US, species known |
|---|---|---|---|
| GHI | 41.7% (38.6 to 44.4) | 10.7% (7.5 to 14.4) | 13.2% (9.6 to 17.4) |
| HREL | 10.1% (6.8 to 13.5) | 11.2% (8.3 to 14.6) | 9.3% (5.9 to 12.9) |
| GHI and HREL | 41.8% (38.8 to 44.6) | 13.2% (10.0 to 17.1) | 13.3% (9.6 to 17.5) |
| HINC | 42.4% (39.3 to 45.1) | 8.2% (5.7 to 11.0) | 12.6% (9.0 to 16.8) |

(HREL was held out by the original 2° cells, not the new draw.)

GHI against HINC, the same layer idea with species: 1.3% higher error for US height growth when species is unknown (0.3 to 2.2), 2.7% lower when it is known (1.5 to 4.2), and no difference for survivor biomass growth when species is unknown. In an earlier test on the original cells, survivor biomass growth error with species known fell by 11.8% (8.0 to 16.0) for BGI and 9.8% (6.0 to 14.0) for CSPI v3.

What 30 m terrain adds, tested on HGI and BGI: at Canadian sites with original positions it lowered squared error by 1.2% for HGI (0.5 to 1.9%) and 0.9% for BGI (0.1 to 1.6%) over the same model with 1 km inputs. The gain is real and small. Most of the skill is regional.

## What the maps can and cannot separate

- **Areas inside a state or province: usually, for GHI and BGI.** For means of 0.5° cells, with state means taken out, R² is 0.71 (Canada) and 0.72 (US) for GHI, 0.78 and 0.65 for BGI, and 0.35 and 0.29 for HREL. It is not uniform: in 14 (GHI), 23 (BGI) and 31 (HREL) of the 50 states and provinces it is below 0.05.
- **Single plots inside a state or province: often not.** R² is below 0.05 in 25 (GHI), 29 (BGI) and 37 (HREL) of the 50. Do not use one 30 m cell as the site quality of a stand.
- **Species zones still show in GHI.** No species enters the equation, but fast species grow in some regions and slow ones in others. The dominant species alone explains 0.38 (Canada) and 0.56 (US) of the variance in X, against 0.57 and 0.60 for HINC.
- **The plot response is itself noisy.** Site values from two periods at the same US plot, sharing no visit, have a rank correlation of 0.37 for GHI. Low plot R² is partly this noise, and the limits describe a plot's estimated value, noise included.

## Limits

- In Newfoundland and Yukon held-out R² is near or below zero for every layer. New Brunswick has only 168 remeasured sites and no measurable skill. British Columbia and Quebec carry the Canadian result.
- This build has no remeasured plots in Alberta, Saskatchewan, Manitoba, Ontario, Nova Scotia, Prince Edward Island or the Northwest Territories. Use the support layer there.
- GHI rises somewhat with the current height of the plot's trees (rank correlation 0.40 at US sites). Error in measured height enters both the start and the growth of each interval, so the curve at small heights is uncertain.
- Increments are given at 17.3 m. Short species such as pinyon and juniper rarely reach it, so values there are extrapolated.
- Where forest crosses 49° N, 5° strips differ by up to 0.06 m yr⁻¹ (GHI) and 0.14 (HREL) in median. Part of this is real and part comes from the change of plot program and soil data.
- US positions are the public ones, displaced by about 1 km with some swapped between plots, and British Columbia positions are fuzzed. Both blur what fine terrain can teach the model.
- The 30 m soil stack had no values along the Pacific coast and in small gaps elsewhere. These cells use SoilGrids at 250 m, or the mean of the nearest cells within about 15 km.
- The biomass equation has no asymptote. Do not read it beyond observed heights.
- The maps are fitted to all plots. Skill is quoted from held-out cells only.

## Data

US Forest Service FIA (DataMart, December 2026), public coordinates; plots reserved for another study's holdout were left out. MAGPlot open package v1.2 (National Forest Inventory of Canada), Open Government Licence – Canada. No plot supplied under a data agreement and no unperturbed FIA coordinate was used at any step. ClimateNA 1991 to 2020 normals, SoilGrids 2.0, digital elevation, Hansen tree cover. Contains information licensed under the Open Government Licence – Canada.
