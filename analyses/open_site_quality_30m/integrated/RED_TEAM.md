# Integrated site productivity index (ISP): stress test and red team

Results are for the build before the added plots unless stated. The final map is described in `../README.md`.

26 December 2026. Open data, public coordinates, Cardinal. Rules and amendments were written before the runs they judge (PLAN_JOINT.md, PLAN_RED.md). Four independent agents worked on age, fine scale, code audit and outside benchmarks.

## Answer

A joint GADA for height and biomass works, and one site value per plot is enough. After the effects of species, planting and young stands are removed, the index (ISP) meets the species target and comes very close on age and density. With species known it showed no detectable loss against the separate indices on fresh hold-outs. It works from about 10 km up. It does not separate stands within a state on its own; local plot growth fills part of that gap.

**Table 1.** The goal, tested.

| Goal | Test | Result |
|:---:|:---:|:---:|
| Species | Variance of index minus map explained by dominant species, target below 0.05 | 0.02 in both countries: met |
| Age | Rank correlation with FIA stand age, target below 0.10 | −0.10 pooled (at the limit), −0.09 natural, −0.08 planted |
| Density | Across plots, rank correlation with relative density | 0.04 Canada, 0.07 US |
| Density | Within plots, SD of index per SD of density change, target below 0.10 | 0.00 Canada (−0.03 to 0.02), −0.01 US (−0.03 to 0.00): met. With height change also in the model it is 0.09 and 0.20, but that test is biased because height change and the index share the first period of growth |
| Integrated | One layer against GHI for height and GBI for biomass, species known | No detectable loss in 8 comparisons on fresh hold-outs, all trees; for the 100 largest trees in Canada ISP was worse than GHI by about 1% |
| Integrated | The same, species unknown | Up to 4.5% worse: rule not met |
| Coarse scale | Averages of the 30 m map against models fitted at that scale | As good or better at 10 and 50 km |
| Fine scale | Share of real variance within 0.1° cells caught by the map | 6% or less: not met |

## What the theory predicted

The starting idea was that height works because it depends little on density. The joint fit agrees: biomass growth rate scales with relative density to the power 0.52, and the competition terms for height are small. Height and biomass site values correlate at 0.44 between periods with no shared visit, or about 0.90 after correction for single-period noise. An earlier estimate of 0.97 was inflated by shared error and by height being part of the biomass equation.

## Errors found and fixed

- **Top height was wrong in the biomass test tables.** The tree lists were not sorted by diameter, so mean US top height was 13.7 m instead of 19.2 m. It did not touch the biomass index or its map. All tests were rerun; the corrected Table 1 is in the biomass and volume review. The conclusion holds in the US. In Canada the gain over BGI is no longer clear of zero.
- **Maps were too flat.** Forests trained on shrunken site values overpredicted slow sites. Training on unshrunk values cut held-out error by 2 to 4% and removed most of the bias.
- **Age dependence came from planting and very young stands.** Natural stands show no ageing within plots. Planted plots run 17 to 46% faster at equal environment. Both effects are now removed before mapping.
- **Forms rejected:** a prior tied to density and height (better on age, worse on size), extra size terms, kriging, two-stage maps, regional forests and five more terrain predictors.

## Outside benchmark, US

Rerun on the final index, held out. Reduction in squared error of height growth.

| Measure | Species unknown: plot | 0.5° cells | 2° cells | Species known: plot | 0.5° cells | 2° cells |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| ISP (final) | 21% | 64% | 73% | 9% | 31% | 40% |
| CSPI v3 | 5% | 7% | 7% | 3% | 5% | 3% |
| ESI v7 | 17% | 31% | 30% | 5% | 6% | −1% |
| FIA site index | 18% | 50% | 53% | 8% | 25% | 21% |
| FIA site index with base age | 22% | 65% | 68% | 10% | 32% | 32% |
| Climate-only forest | 20% | 60% | 71% | 8% | 27% | 35% |

ISP beat CSPI v3 and ESI in all 16 comparisons, with species known and unknown, and the climate-only forest in 16 of 16 with species known. FIA site index with its base age, measured on the plot, beat ISP in 8 of 16 and never lost clearly. Across the 48 states ISP ranks observed growth at 0.83 (0.68 to 0.92), against 0.21 for CSPI v3. An earlier figure of 0.89 belongs to the form before species removal.

## Scale and local use, final index

| Support | 90% half width (log rate), Canada / US | Coverage |
|:---:|:---:|:---:|
| Plot | 0.49 / 0.41 | 91% / 91% |
| 10 km | 0.34 / 0.28 | 92% / 91% |
| 50 km | 0.26 / 0.22 | 87% / 88% |

**Correction.** The local gain of 17% (US) and 29% (Canada) in an earlier draft came from an earlier form. With the final map, one remeasured plot cuts the error of later biomass growth by 7.6% in the US (6.7 to 8.5) and 30% in Canada (21.9 to 34.5) when the plot value is fitted with tree weight 0.1. With tree weight 1 the gains are 4.5% and 14%, so 0.1 is recommended for local use. Three plots give 8.5% and 40%.

## Coverage of plots and map

- **The blank center of the US and Canada was a mask.** The map covered only cells with at least 10% tree cover.
- **A plot list gap found in a related analysis is not in this index.** It used 30,806 of 33,160 usable remeasured, fully forested western plots (93%). Wyoming is thin because only 571 of its 3,616 forested plots have been remeasured; 373 are used.
- **Two other groups were left out:** plots 50 to 95% forested, and plots whose first visit used an older design (mostly Michigan). Adding 18,642 of them lowered biomass growth error at the original plots by 0.3% in the US (0.1 to 0.4) and 0.8% in the Central states (0.2 to 1.5), with no US interval showing a loss. They are now in the model. Alaska adds 1,345 more.
- **No open remeasured plots** exist in MAGPlot for Alberta, Saskatchewan, Manitoba, Ontario, Nova Scotia, Prince Edward Island or the Northwest Territories.

## Error found in the Canadian maps

The Canadian elevation layer lacked whole 1° tiles, stored as elevation 0. About 33% of Canadian 1 km cells with at least 10% tree cover were mapped as flat land at sea level, in every layer. No training plot lies in a missing tile. All Canadian maps were remade with complete elevation before release.

## Limits that remain

- Maine, New Brunswick, Newfoundland and Yukon: no measurable skill within the state or province. More local growth data are needed.
- The top tenth of Canadian sites is underpredicted (observed 1.4 times predicted).
- Mortality and ingrowth are left out, and the equations do not give a maximum biomass.
- Species still explains most of the map's variance (0.60 and 0.80), because species follow climate.
- The joint fit treats height and biomass errors as independent; they correlate at 0.44 in the same period.
