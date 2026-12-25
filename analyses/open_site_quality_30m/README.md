# Site quality of North American forest at 30 m from open plot data (height increment and BGI)

Maps for forest (Hansen 2000 tree cover of at least 10%) in the lower 48 states and Canada south of 69° N. Version 1.0.0, 25 December 2026. Provisional.

| Layer | Meaning | Unit | Resolution |
|---|---|---|---|
| HINC | Height increment at a height of 17.3 m, for the mix of species on the plot | m yr⁻¹ | 30 m and 1 km |
| HREL | Height increment relative to the average for the species present (1 = average) | ratio | 30 m and 1 km |
| BGI | Biomass gain per year over 10 years of height growth, at a relative density of 0.49 and a top height of 17.3 m | Mg ha⁻¹ yr⁻¹ | 30 m and 1 km |
| HGI | Height reached 50 years after breast height, for the mix of species on the plot; for comparison with site index | m | 1 km only |

None uses stand age. All come from one height growth equation for the US and Canada (species, height, competition) and a shrunken multiplier for each site. HREL maps the multiplier. HINC and HGI apply it to the species on the site; HGI then runs growth forward 50 years. BGI adds a biomass equation in height and relative density.

**Which to use.** HINC compares areas. HREL asks whether an area is good for the species it has. BGI expresses the same signal as biomass. Use HINC and HREL together when species is known.

## Files

- `HINC_HREL_open_NA_30m_*.tif`: two bands, HINC then HREL, stored as integer x 1000 (scale 0.001).
- `BGI_open_NA_30m_*.tif`: stored as integer x 100 (scale 0.01).
- 30 m files are blocks of 12° by 8°, EPSG:4326, 1 arcsecond. Names give the west and south edges. The files carry the scale factor.
- `*_open_NA_1km.tif`: means at 30 arcseconds, with 90% limits (p05, p95), an area of applicability flag (`inside`) and plot support (`support`: 2 = at least 10 sites in the same 2° cell, 1 = in a neighboring cell, 0 = none).
- `tables.zip`, `code.zip`: every result table and script.

## Skill on held-out 2° cells

| Layer | Country | Sites | R² | Slope | Half width of 90% interval |
|---|---|---|---|---|---|
| HINC | Canada | 18,387 | 0.58 | 0.99 | 0.13 m yr⁻¹ |
| HINC | US | 92,087 | 0.54 | 0.98 | 0.23 m yr⁻¹ |
| HREL | Canada | 18,387 | 0.16 | 0.95 | 0.56 |
| HREL | US | 92,087 | 0.15 | 0.98 | 0.62 |
| BGI | Canada | 18,355 | 0.51 | 0.93 | 1.2 Mg ha⁻¹ yr⁻¹ |
| BGI | US | 92,022 | 0.44 | 0.95 | 1.9 Mg ha⁻¹ yr⁻¹ |
| HGI | Canada | 18,387 | 0.51 | 1.02 | 6.4 m |
| HGI | US | 92,087 | 0.68 | 1.03 | 7.4 m |

R² cannot be compared between layers, because each predicts a different quantity. The growth tests below compare them.

Intervals held 90 to 91% of held-out sites in each country for every layer. They held only 75 to 77% of the 168 New Brunswick sites, so treat them as too narrow there. Among the 50 states and provinces with at least 100 sites, 4 or 5 per layer fell below 85%.

Results drop when the held-out areas are farther from the training plots:

| Layer | Country | 2° cells | 2° cells, training sites within 100 km removed | 5° cells |
|---|---|---|---|---|
| HINC | Canada | 0.59 | 0.55 | 0.54 |
| HINC | US | 0.54 | 0.48 | 0.50 |
| HREL | Canada | 0.16 | 0.09 | 0.10 |
| HREL | US | 0.14 | 0.05 | 0.08 |
| BGI | Canada | 0.52 | 0.45 | 0.46 |
| BGI | US | 0.44 | 0.37 | 0.41 |
| HGI | Canada | 0.52 | 0.47 | 0.47 |
| HGI | US | 0.68 | 0.64 | 0.64 |

(Smaller forests were used for this table, so the 2° column differs slightly from the one above.)

## Growth tests

Every layer was predicted without the plot's own 2° cell. Values are reductions in squared error, with 95% intervals.

| Layers added | Height growth, US, species known | Survivor biomass growth, US | Survivor biomass growth, US, species known |
|---|---|---|---|
| HINC | 8.0% (5.6 to 10.8) | 15.8% (11.7 to 20.4) | 12.6% (8.9 to 16.9) |
| HREL | 11.7% (8.7 to 15.4) | 9.3% (5.7 to 13.3) | 9.4% (6.0 to 13.1) |
| HINC and HREL | 12.8% (9.7 to 16.8) | 15.7% (11.6 to 20.3) | 12.9% (9.1 to 17.2) |
| BGI | not tested | 15.0% (10.9 to 19.7) | 11.8% (8.0 to 16.0) |
| HGI | 9.7% (6.6 to 13.5) | 16.0% (11.9 to 20.6) | 12.8% (9.1 to 17.1) |
| CSPI v3, held out | not tested | 11.7% (7.7 to 15.9) | 9.8% (6.0 to 14.0) |

Biomass growth used 70,172 remeasured plots. In Canada HREL lowered height growth error by 12.3% (8.4 to 15.8%) with species known, but adding it to HINC did not clearly beat HGI alone.

What 30 m terrain adds, tested on HGI and BGI: at Canadian sites with original positions it lowered squared error by 1.2% for HGI (0.5 to 1.9%) and 0.9% for BGI (0.1 to 1.6%) over the same model with 1 km inputs. The gain is real and small. Most of the skill is regional.

## What the maps can and cannot separate

- **Areas inside a state or province: usually, for HINC and BGI.** For means of 0.5° cells, with state means taken out, R² is 0.78 (Canada) and 0.66 (US) for HINC, 0.78 and 0.65 for BGI, and 0.35 and 0.29 for HREL. It is not uniform: in 20 (HINC), 23 (BGI) and 31 (HREL) of the 50 states and provinces it is below 0.05.
- **Single plots inside a state or province: often not.** R² is below 0.05 in 24 (HINC), 29 (BGI) and 37 (HREL) of the 50. Do not use one 30 m cell as the site quality of a stand.
- **Species zones carry most of HINC and HGI.** The dominant species alone explains 0.57 (Canada) and 0.60 (US) of the variance in HINC, and 0.49 and 0.66 for HGI. For HREL it explains 0.10 and 0.04.
- **The plot response is itself noisy.** At 27,997 US plots measured over two periods that share no visit, height growth relative to species correlates 0.17 between periods. Low plot R² is partly this noise, and the limits describe a plot's estimated value, noise included.

## Limits

- In Newfoundland and Yukon held-out R² is near or below zero for every layer. New Brunswick has only 168 remeasured sites and no measurable skill. British Columbia and Quebec carry the Canadian result.
- This build has no remeasured plots in Alberta, Saskatchewan, Manitoba, Ontario, Nova Scotia, Prince Edward Island or the Northwest Territories. Use the support layer there.
- HINC is set at a height of 17.3 m. Short species such as pinyon and juniper rarely reach it, so their values are extrapolated and close to zero.
- Where forest crosses 49° N, 5° strips differ by up to about 0.05 m yr⁻¹ (HINC) and 0.14 (HREL) in median, largest at the Pacific coast. Part of this is real and part comes from the change of plot program and soil data.
- US positions are the public ones, displaced by about 1 km with some swapped between plots, and British Columbia positions are fuzzed. Both blur what fine terrain can teach the model.
- The 30 m soil stack had no values along the Pacific coast and in small gaps elsewhere. These cells use SoilGrids at 250 m, or the mean of the nearest cells within about 15 km.
- The biomass equation has no asymptote. Do not read it beyond observed heights.
- The maps are fitted to all plots. Skill is quoted from held-out cells only.

## Data

US Forest Service FIA (DataMart, December 2026), public coordinates; plots reserved for another study's holdout were left out. MAGPlot open package v1.2 (National Forest Inventory of Canada), Open Government Licence – Canada. No plot supplied under a data agreement and no unperturbed FIA coordinate was used at any step. ClimateNA 1991 to 2020 normals, SoilGrids 2.0, digital elevation, Hansen tree cover. Contains information licensed under the Open Government Licence – Canada.
