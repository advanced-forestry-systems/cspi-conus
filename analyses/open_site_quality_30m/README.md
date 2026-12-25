# Site quality of North American forest at 30 m from open plot data (HGI and BGI)

Two maps for forest (Hansen 2000 tree cover of at least 10%) in the lower 48 states and Canada south of 69° N. Version 1.0.0, 25 December 2026. Provisional.

| Layer | Meaning | Unit | Stored as |
|---|---|---|---|
| HGI | Height reached 50 years after breast height | m | integer x 10 (scale 0.1) |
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

Intervals held 90% of held-out sites in each country for both layers.

What 30 m terrain adds: at Canadian sites with original positions it lowered squared error by 1.2% for HGI (95% interval 0.5 to 1.9%) and 0.9% for BGI (0.1 to 1.6%) over the same model with 1 km inputs. The gain is real and small. Most of the skill is regional.

Growth test at 70,172 remeasured US plots, with every layer predicted without the plot's own 2° cell. HGI lowered the error of survivor biomass growth by 16.0% (11.7 to 20.7%) and BGI by 15.0% (10.9 to 19.7%), against 11.7% (7.7 to 15.9%) for CSPI v3.

## Limits

- Within Newfoundland and Yukon the maps do not separate good sites from poor ones (held-out R² is negative there). New Brunswick has only 168 remeasured sites and no measurable skill. British Columbia (R² 0.35 for HGI and 0.39 for BGI) and Quebec (0.40 and 0.34) carry the Canadian result.
- This build has no remeasured plots in Alberta, Saskatchewan, Manitoba, Ontario, Nova Scotia, Prince Edward Island or the Northwest Territories. Use the support layer there.
- US positions are the public ones, displaced by about 1 km with some swapped between plots, and British Columbia positions are fuzzed. Both blur what fine terrain can teach the model.
- The 30 m soil stack had no values along the Pacific coast and in small gaps elsewhere. These cells use SoilGrids at 250 m, or the mean of the nearest cells within about 15 km.
- The biomass equation has no asymptote. Do not read it beyond observed heights.
- The maps are fitted to all plots. Skill is quoted from held-out cells only.

## Data

US Forest Service FIA (DataMart, December 2026), public coordinates; plots reserved for another study's holdout were left out. MAGPlot open package v1.2 (National Forest Inventory of Canada), Open Government Licence – Canada. No plot supplied under a data agreement and no unperturbed FIA coordinate was used at any step. ClimateNA 1991 to 2020 normals, SoilGrids 2.0, digital elevation, Hansen tree cover. Contains information licensed under the Open Government Licence – Canada.
