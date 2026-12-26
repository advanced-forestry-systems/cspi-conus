# Integrated site productivity index (ISP): stress test and red team

26 December 2026. Open data, public coordinates, Cardinal. Rules and amendments were written before the runs they judge (PLAN_JOINT.md, PLAN_RED.md). Four independent agents worked on age, fine scale, code audit and outside benchmarks.

## Answer

A joint GADA for height and biomass works, and one site value per plot is enough. After the effects of species, planting and young stands are removed, the index (ISP) meets the species target and comes very close on age and density. With species known it predicts height and biomass growth as well as or better than the separate indices on fresh hold-outs. It works from about 10 km up. It does not separate stands within a state on its own; local plot growth fills that gap.

**Table 1.** The goal, tested.

| Goal | Test | Result |
|:---:|:---:|:---:|
| Species | Variance of index minus map explained by dominant species, target below 0.05 | 0.02 in both countries: met |
| Age | Rank correlation with FIA stand age, target below 0.10 | −0.10 pooled (at the limit), −0.09 natural, −0.08 planted |
| Density | Across plots, rank correlation with relative density | 0.04 Canada, 0.07 US |
| Density | Within plots, SD of index per SD of density change, target below 0.10 | 0.14 Canada, 0.10 US: narrowly missed (earlier version of the index) |
| Integrated | One layer against GHI for height and GBI for biomass, species known | No loss in 8 of 8 comparisons on fresh hold-outs |
| Integrated | The same, species unknown | Up to 4.5% worse: rule not met |
| Coarse scale | Averages of the 30 m map against models fitted at that scale | As good or better at 10 and 50 km |
| Fine scale | Share of real variance within 0.1° cells caught by the map | 6% or less: not met |

## What the theory predicted

The working theory was that height works because it depends little on density. The joint fit agrees: biomass growth rate scales with relative density to the power 0.55, and the competition terms for height are small. Height and biomass site values correlate at about 0.90 between periods with no shared visit. The 0.97 or more given by the fit itself is inflated by shared error and by height being part of the biomass equation.

## Errors found and fixed

- **Top height was wrong in the biomass test tables.** The tree lists were not sorted by diameter, so mean US top height was 13.7 m instead of 19.2 m. It did not touch the biomass index or its map. All tests were rerun; the corrected Table 1 is in the biomass and volume review. The conclusion holds in the US. In Canada the gain over BGI is no longer clear of zero.
- **Maps were too flat.** Forests trained on shrunken site values overpredicted slow sites. Training on unshrunk values cut held-out error by 2 to 4% and removed most of the bias.
- **Age dependence came from planting and very young stands.** Natural stands show no ageing within plots. Planted plots run 17 to 46% faster at equal environment. Both effects are now removed before mapping.
- **Forms rejected:** a prior tied to density and height (better on age, worse on size), extra size terms, kriging, two-stage maps, regional forests and five more terrain predictors.

## Outside benchmark, US

Reduction in squared error, height growth, species unknown, for the index before species removal.

| Measure | Plot | 0.5° cells | 2° cells |
|:---:|:---:|:---:|:---:|
| Joint index | 22% | 68% | 75% |
| CSPI v3 | 5% | 7% | 6% |
| ESI v7 | 17% | 31% | 30% |
| FIA site index | 18% | 50% | 53% |
| FIA site index with base age | 21% | 65% | 68% |
| Climate-only forest | 19% | 60% | 70% |

FIA site index with base age is measured on the plot and beat the joint index in 9 of 16 comparisons with species known. Across 48 states the index ranks observed growth at 0.89 (0.77 to 0.95), against 0.21 for CSPI v3. The biggest misses are the Blue Mountains, Northern Rockies and Eastern Cascades, which rank higher in observed growth at equal stand state than in the index.

## Limits that remain

- Maine, New Brunswick, Newfoundland and Yukon: no measurable skill within the state or province.
- The top tenth of Canadian sites is underpredicted (observed 1.4 times predicted).
- Mortality and ingrowth are left out, and the equations do not give a maximum biomass.
- Species still explains most of the map's variance (0.60 and 0.80), because species follow climate.
- The joint fit treats height and biomass errors as independent; they correlate at 0.44 in the same period.
