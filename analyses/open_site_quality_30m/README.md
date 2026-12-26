# Site productivity of North American forest at 30 m from open plot data: the ISP index and its height and biomass layers

> **Being replaced, 26 December 2026.** The Canadian draft maps described here had elevation stored as zero in whole 1° tiles over about a third of Canadian forest. A wall-to-wall version with complete elevation, more plots and all land in North America is being built in [`wall_to_wall/`](wall_to_wall/). The within-plot density, local-plot and 0.90 correlation figures below are corrected in [`integrated/RED_TEAM.md`](integrated/RED_TEAM.md).

Maps for forest (Hansen 2000 tree cover of at least 10%) in the lower 48 states and Canada south of 69° N. Version 1.0.0, 26 December 2026. Provisional.

| Layer | Meaning | Unit | Resolution |
|---|---|---|---|
| **ISP** | Integrated site productivity: one growth rate index from height and biomass growth together, with species, planting and young-stand effects removed. 1 = median plot; 2 = growth rate twice as fast | index | 30 m and 1 km |
| GHI | Height increment at a height of 17.3 m, no species term | m yr⁻¹ | 30 m and 1 km |
| HREL | Height increment relative to the average for the species present | ratio | 30 m and 1 km |
| GBI | Biomass increment of surviving trees at 100 Mg ha⁻¹ and a relative density of 0.49, no species term | Mg ha⁻¹ yr⁻¹ | 30 m and 1 km |
| BGI | Earlier biomass layer, from height increment and an allometric step; for comparison | Mg ha⁻¹ yr⁻¹ | 1 km |
| HINC, HGI | Height increment, and height 50 years after breast height, for the species present; for comparison | m yr⁻¹, m | 1 km |

**Which to use.** ISP is the main layer. Use it where species, age and density differ or are unknown, and multiply by the species effect (`isp_species_effects.csv`) when species is known. Average it to the scale of the question. For a stand, combine it with local plot growth.

## How ISP is made

Tree height and stand biomass each follow an age-free Chapman-Richards difference equation (GADA), solved exactly over remeasurement intervals of 3 to 15 years:

Y₂ = A(1 − (1 − (Y₁/A)^(1/p)) exp(−k M Δt))^p, with k = exp(k₀ + L X)

X is one site value per plot, shared by both equations. Competition enters through M: basal area and basal area in larger trees for height, relative density (exponent 0.55) for biomass. No species or age enters the equations. All parameters are fitted together by marginal likelihood.

The effects of dominant species, planted origin and natural stands under 15 years are then estimated at equal climate, soil and terrain and removed from X. Age and origin are used only to clean the training values. A random forest maps X from climate, soil and terrain. ISP = exp(X − median).

Why one index: site values from height and from biomass agree closely. The correlation is about 0.90 between periods that share no measurement. The fit itself gives 0.97 or higher, which is inflated by shared error.

`isp_conversion.csv` turns the index into height increment and biomass increment. At ISP = 1 these are 0.30 m yr⁻¹ at 17.3 m and 3.5 Mg ha⁻¹ yr⁻¹ at 100 Mg ha⁻¹.

GHI and GBI come from the same equation fitted to height alone and to biomass alone, with nothing removed. HREL, HINC, HGI and BGI come from an earlier equation with species effects.

## Independence

Correlation of ISP site values with stand conditions after the map is taken out, held-out areas (Spearman; species is variance explained):

| | Canada | US |
|---|---|---|
| Dominant species | 0.02 | 0.02 |
| Stand age, all plots | no data | −0.10 |
| Stand age, natural stands | no data | −0.09 |
| Stand age, planted stands | no data | −0.08 |
| Planted or not | no data | 0.05 |
| Relative density | 0.04 | 0.07 |
| Top height | 0.03 | 0.10 |
| Biomass | 0.07 | 0.11 |

Before the removal step, species explained 0.08 and 0.15 and the planted flag 0.25. Species zones still show in the map, because species follow climate: dominant species explains 0.60 (Canada) and 0.80 (US) of its variance. A map trained without a genus still ranked that genus's plots almost as well (0.96 to 0.99 of the full correlation for six genera, tested on a version with a lower tree weight).

Within plots, an earlier version of the index moved by 0.14 (Canada) and 0.10 (US) of its between-plot standard deviation for each standard deviation of change in relative density, at or just over the 0.10 limit set beforehand. Independence of density is close, not exact.

## Growth tests

Reduction in squared error of growth on fresh held-out areas, with dominant species already in the growth model (95% interval). ISP carries no species information, so this is the fair test for it.

| Growth | Country | ISP, new 2° cells | ISP, 5° blocks | ISP against the single layer, 2° cells | 5° blocks |
|---|---|---|---|---|---|
| Biomass | US | 12.5% (9.8 to 15.7) | 11.3% (6.3 to 16.6) | −1.5% (−2.2 to −0.9) | −2.0% (−3.0 to −1.2) |
| Biomass | Canada | 18.9% (15.3 to 22.9) | 15.7% (9.8 to 24.2) | −0.7% (−2.6 to 1.0) | 1.9% (−3.0 to 5.2) |
| Height | US | 9.4% (6.6 to 12.7) | 7.3% (3.1 to 12.6) | 0.1% (−0.5 to 0.7) | 0.5% (−0.4 to 1.5) |
| Height | Canada | 14.7% (10.5 to 18.7) | 7.2% (1.8 to 14.3) | 0.8% (−0.3 to 1.9) | 0.1% (−4.3 to 3.3) |

The single layer is GBI for biomass and GHI for height; negative favors ISP. When species is not known, ISP gives higher error than the single layers in most tests, by up to 4.5%, because GHI and GBI still carry species. Use GHI or GBI for that purpose. The rule written beforehand asked for no loss with species known or unknown, so ISP met it only for species known.

Against other measures at the same US plots, a version of the index before species removal cut squared error of height growth by 22% at plots and 75% for 2° cells. The same figures were 5% and 6% for CSPI v3 and 17% and 30% for ESI. FIA site index with its base age, measured on the plot itself, did as well or better. Across the 48 states the rank correlation with observed growth was 0.89 (0.77 to 0.95).

## Scale

| Support | 90% half width (log rate), Canada / US | Coverage |
|---|---|---|
| Plot | 0.43 / 0.51 | 91% / 91% |
| 10 km | 0.31 / 0.32 | 92% / 90% |
| 50 km | 0.24 / 0.26 | 84% / 88% |

(Measured on the index before species removal, after recalibration by country.) Averages of the 30 m map did as well as or better than models fitted directly at 10 and 50 km (and at 1 km, tested in Canada), so one map serves these scales. The intervals at 50 km are too narrow.

**Fine scale.** Real differences exist between plots within 0.1° cells, but the map captures almost none of them (6% or less). For a stand, add local growth data: one remeasured plot combined with the map cut the error of later biomass growth by 17% (US) and 29% (Canada) against the map alone.

## Skill of each layer

| Layer | Country | R², held-out 2° cells | Note |
|---|---|---|---|
| ISP | Canada | 0.40 | 0.36 on 5° blocks |
| ISP | US | 0.66 | 0.63 on 5° blocks |
| GBI | Canada | 0.57 | half width 1.8 Mg ha⁻¹ yr⁻¹ |
| GBI | US | 0.43 | half width 2.8 Mg ha⁻¹ yr⁻¹ |
| GHI | Canada | 0.43 | half width 0.19 m yr⁻¹ |
| GHI | US | 0.59 | half width 0.29 m yr⁻¹ |
| HREL | Canada, US | 0.16, 0.15 | |
| BGI | Canada, US | 0.51, 0.44 | |

R² is on the log scale for ISP, GHI and GBI. It cannot be compared between layers, because each predicts a different quantity.

## Limits

- **Within states and provinces.** For well-measured plots, ISP has R² below 0.05 in 30 of 49 states and provinces, and in 28 of 49 for means of 0.5° cells. Maine, New Brunswick, Newfoundland and Yukon are among them. There the map gives the regional level, and local differences should come from plots.
- **Intervals** hold 90% of held-out plots in each country but only 76% in New Brunswick.
- **Fast sites in Canada are underpredicted**: observed growth is 1.4 times predicted in the top tenth of the map. In the slowest tenth observed growth is 0.8 to 0.9 of predicted.
- No remeasured plots in Alberta, Saskatchewan, Manitoba, Ontario, Nova Scotia, Prince Edward Island or the Northwest Territories. Use the support layer.
- Age and planted origin are known only for US plots. Canadian values keep any planting effect.
- GBI and ISP describe growth of trees alive at both visits. Mortality and ingrowth are left out. The fitted biomass maximum is not identified: do not use the equations for long projections or as a maximum biomass.
- GBI overpredicts slow sites: observed growth is 0.4 to 0.6 of predicted where the map gives less than 2 Mg ha⁻¹ yr⁻¹ in the US. ISP does not have this fault.
- Relative density uses a density line that differs by genus, and biomass comes from species equations, so species enters the data although not the growth equations. Canadian biomass uses equations fitted to US trees.
- Where forest crosses 49° N, 5° strips differ in median by up to 0.16 (ISP), 0.65 Mg ha⁻¹ yr⁻¹ (GBI), 0.06 m yr⁻¹ (GHI) and 0.14 (HREL). Part of this is real and part comes from the change of plot program and soil data.
- US positions are the public ones, displaced by about 1 km with some swapped, and British Columbia positions are fuzzed.

## Files

- `ISP_GBI_open_NA_30m_*.tif`: two bands. ISP stored as integer x 1000, GBI as integer x 100.
- `GHI_HREL_open_NA_30m_*.tif`: two bands, both stored as integer x 1000.
- 30 m files are blocks of 12° by 8°, EPSG:4326, 1 arcsecond. Names give the west and south edges.
- `*_open_NA_1km.tif`: means at 30 arcseconds with 90% limits (p05, p95), an area of applicability flag (`inside`) and plot support (`support`: 2 = at least 10 sites in the same 2° cell, 1 = in a neighboring cell, 0 = none). HINC and HGI are in `comparison_layers_1km.zip`.
- `tables.zip`, `code.zip`: result tables, plans written before each test, and scripts.

## Data

US Forest Service FIA (DataMart, December 2026), public coordinates; plots reserved for another study's holdout were left out. MAGPlot open package v1.2 (National Forest Inventory of Canada), Open Government Licence – Canada. No plot supplied under a data agreement and no unperturbed FIA coordinate was used at any step. ClimateNA 1991 to 2020 normals, SoilGrids 2.0, digital elevation, Hansen tree cover. Contains information licensed under the Open Government Licence – Canada.
