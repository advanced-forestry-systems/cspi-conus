# Site quality of North American forest at 30 m from open plot data (HGI and BGI)

Two maps for forest (Hansen 2000 tree cover of at least 10%) in the lower 48 states and Canada south of 69° N. Version 1.0.0, 25 December 2026. Provisional.

| Layer | Meaning | Unit | Stored as |
|---|---|---|---|
| HGI | Height reached 50 years after breast height, for the mix of species on the plot | m | integer x 10 (scale 0.1) |
| BGI | Biomass gain per year over 10 years of height growth, at a relative density of 0.49 and a top height of 17.3 m | Mg ha⁻¹ yr⁻¹ | integer x 100 (scale 0.01) |

Neither uses stand age. HGI comes from a joint US and Canada height growth equation (species, height, competition) and a shrunken multiplier for each site. BGI adds a biomass equation in height and relative density.

## Files

- `HGI_open_NA_30m_*.tif`, `BGI_open_NA_30m_*.tif`: blocks of 12° by 8°, EPSG:4326, 1 arcsecond. Names give the west and south edges. The files carry the scale factor.
- `*_open_NA_1km.tif`: means at 30 arcseconds, with 90% limits (p05, p95), an area of applicability flag (`inside`) and plot support (`support`: 2 = at least 10 sites in the same 2° cell, 1 = in a neighboring cell, 0 = none).
- `tables.zip`, `code.zip`: every result table and script.

## Skill on held-out 2° cells

| Layer | Country | Sites | R² | Slope | Half width of 90% interval |
|---|---|---|---|---|---|
| HGI | Canada | 18,387 | 0.51 | 1.02 | 6.4 m |
| HGI | US | 92,087 | 0.68 | 1.03 | 7.4 m |
| BGI | Canada | 18,355 | 0.51 | 0.93 | 1.2 Mg ha⁻¹ yr⁻¹ |
| BGI | US | 92,022 | 0.44 | 0.95 | 1.9 Mg ha⁻¹ yr⁻¹ |

Intervals held 90% of held-out sites in each country for both layers. They held 75% (HGI) and 77% (BGI) of the 168 New Brunswick sites, so treat them as too narrow there. Among the 50 states and provinces with at least 100 sites, 4 (HGI) and 5 (BGI) fell below 85%.

Results drop when the held-out areas are farther from the training plots:

| Layer | Country | 2° cells | 2° cells, training sites within 100 km removed | 5° cells |
|---|---|---|---|---|
| HGI | Canada | 0.52 | 0.47 | 0.47 |
| HGI | US | 0.68 | 0.64 | 0.64 |
| BGI | Canada | 0.52 | 0.45 | 0.46 |
| BGI | US | 0.44 | 0.37 | 0.41 |

(Smaller forests were used for this table, so the 2° column differs slightly from the one above.)

## What the maps can and cannot separate

- **Areas inside a state or province: usually.** For means of 0.5° cells, with state means taken out, R² is 0.76 for HGI in both countries and 0.78 (Canada) and 0.65 (US) for BGI. It is not uniform: in 18 (HGI) and 23 (BGI) of the 50 states and provinces it is below 0.05.
- **Single plots inside a state or province: often not.** R² is below 0.05 in 22 (HGI) and 29 (BGI) of the 50. It is highest in the West, British Columbia and Quebec. Do not use one 30 m cell as the site index of a stand.
- **Species zones carry most of HGI.** The dominant species alone explains 0.49 (Canada) and 0.66 (US) of the variance in HGI. Among sites with the same dominant species, the map explains 0.07. For the site multiplier, which has species removed, it explains 0.16 and 0.14.
- **The plot response is itself noisy.** At 27,997 US plots measured over two periods that share no visit, height growth relative to species correlates 0.17 between periods. Low plot R² is partly this noise, and the limits describe a plot's estimated value, noise included.

What 30 m terrain adds: at Canadian sites with original positions it lowered squared error by 1.2% for HGI (95% interval 0.5 to 1.9%) and 0.9% for BGI (0.1 to 1.6%) over the same model with 1 km inputs. The gain is real and small. Most of the skill is regional.

Growth test at 70,172 remeasured US plots, with every layer predicted without the plot's own 2° cell. HGI lowered the error of survivor biomass growth by 16.0% (11.7 to 20.7%) and BGI by 15.0% (10.9 to 19.7%), against 11.7% (7.7 to 15.9%) for CSPI v3. With the dominant species also in the growth model, HGI still lowered it by 12.8% (8.9 to 17.1%) and BGI by 11.8% (8.0 to 16.0%), against 9.8% (6.0 to 14.0%) for CSPI v3.

## Limits

- In Newfoundland and Yukon held-out R² is near or below zero for both layers. New Brunswick has only 168 remeasured sites and no measurable skill. British Columbia (R² 0.35 for HGI and 0.39 for BGI) and Quebec (0.40 and 0.34) carry the Canadian result.
- This build has no remeasured plots in Alberta, Saskatchewan, Manitoba, Ontario, Nova Scotia, Prince Edward Island or the Northwest Territories. Use the support layer there.
- US positions are the public ones, displaced by about 1 km with some swapped between plots, and British Columbia positions are fuzzed. Both blur what fine terrain can teach the model.
- The 30 m soil stack had no values along the Pacific coast and in small gaps elsewhere. These cells use SoilGrids at 250 m, or the mean of the nearest cells within about 15 km.
- The biomass equation has no asymptote. Do not read it beyond observed heights.
- The maps are fitted to all plots. Skill is quoted from held-out cells only.

## Data

US Forest Service FIA (DataMart, December 2026), public coordinates; plots reserved for another study's holdout were left out. MAGPlot open package v1.2 (National Forest Inventory of Canada), Open Government Licence – Canada. No plot supplied under a data agreement and no unperturbed FIA coordinate was used at any step. ClimateNA 1991 to 2020 normals, SoilGrids 2.0, digital elevation, Hansen tree cover. Contains information licensed under the Open Government Licence – Canada.
