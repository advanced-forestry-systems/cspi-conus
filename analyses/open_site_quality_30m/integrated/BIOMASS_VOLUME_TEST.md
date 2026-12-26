# GADA fitted directly to biomass and volume growth: test against BGI and GHI

26 December 2026. Cardinal, open data, public FIA coordinates. Rules were written before each run (PLAN_VB.md, PLAN_VB2.md).

**Corrected 26 December, 10:45 am.** The first version used a wrong top height in the growth model (unsorted tree lists). Table 1 and the figures that follow it are from the rerun. Map R² values, species shares and first-visit correlations do not use top height and are unchanged. See the joint index review for what replaced this layer as lead.

## Answer

A GADA fitted to stand biomass growth beats the present BGI and passes the rule on fresh hold-outs, by a small margin. The volume version adds nothing that GHI and the biomass version do not already give. The biomass index is close to GHI in the US and better than GHI in Canada for biomass growth with species unknown.

## What was fitted

The data are growth of trees alive at both visits, for every consecutive pair of visits 3 to 15 years apart: 184,287 pairs at 88,578 US sites and 44,393 pairs at 18,107 Canadian sites. FIA supplies tree biomass (DRYBIO_AG) and total stem volume (VOLTSGRS). MAGPlot has neither, so Canadian trees carry species equations fitted to the FIA values on diameter and height.

The form is the one behind GHI with stand yield in place of height: Y₂ = A(1 − (1 − (Y₁/A)^(1/p))·exp(−k·RD^b·t))^p, with the site value in k. There is no species term and no age. BX is the biomass index, VX the volume index. Versions with the asymptote also depending on site (BA, VA) did no better.

## Results

**Table 1.** Change in held-out squared error of survivor biomass growth when BX is used in place of BGI, or of GHI (%, 95% block bootstrap interval; negative favours BX).

| Area | Growth model | BX vs BGI, new 2° cells | BX vs BGI, 5° blocks | BX vs GHI, new 2° cells | BX vs GHI, 5° blocks |
|:---:|:---:|:---:|:---:|:---:|:---:|
| US | species unknown | −2.0 (−3.1 to −1.0) | −2.0 (−3.8 to −0.3) | −0.1 (−0.9 to 0.6) | 0.3 (−0.6 to 1.1) |
| US | species known | −1.6 (−2.2 to −1.0) | −1.7 (−3.2 to −0.4) | 0.6 (0.1 to 1.1) | 1.0 (0.4 to 1.6) |
| Canada | species unknown | −2.5 (−6.3 to 1.0) | −1.8 (−5.3 to 3.9) | −3.2 (−6.2 to −0.1) | −4.5 (−9.0 to 1.5) |
| Canada | species known | −2.2 (−4.9 to 0.3) | −2.7 (−6.6 to 1.3) | −0.6 (−2.6 to 1.3) | −1.3 (−4.8 to 3.2) |

- BX meets the replacement rule: no interval lies above 0, and at least one lies below 0 in both hold-outs.
- BX cuts the error of US biomass growth by 28.0% (24.9 to 31.4) with species unknown and 11.6% (8.8 to 14.8) with species known, against a model of standing biomass, top height, relative density and interval. In Canada the cuts are 31.8% and 18.3%.
- For volume growth on the original folds, VX beats GHI in the US only while species is unknown (−1.1%, −1.9 to −0.3). With species known it is worse than GHI (+1.2%, 0.7 to 1.7). BX and VX rank sites almost alike (Spearman 0.97 in Canada, 0.96 in the US).
- The biomass site value repeats between periods that share no visit (Spearman 0.53, 37,361 sites). It is weakly related to standing biomass at first visit (0.21 in Canada, 0.19 in the US).
- The map explains 54% (Canada) and 41% (US) of the site values on new 2° cells, and 51% and 38% on 5° blocks.

## Limits

- The gain over BGI is 1 to 4% of squared error. It changes the map little: BX and BGI rank sites with a Spearman correlation of 0.93 in Canada and 0.97 in the US. The stronger case for BX is that it drops the height to biomass step.
- The fitted asymptote is not realistic (3,634 Mg ha⁻¹), because survivor growth between two visits does not identify it. BX is usable as a growth rate at a stated biomass and density, not as a curve for long projections or a maximum biomass.
- Growth is of survivors only. Mortality and ingrowth are left out.
- Dominant species still explains 70% (Canada) and 74% (US) of the BX map, against 76% and 70% for BGI. The index has no species term but follows species zones.
- Relative density uses a density line that differs by genus. A version without the genus term lost 2.0% on 2° cells in the US with species unknown, so it was not adopted. Species also enter through the biomass equations.
- Canadian volume and biomass rest on equations fitted to US trees.
- BX parameters come from one fit in the confirmation runs, so only the mapping is held out there. The first test held out both.
- Growth below 0.1 Mg ha⁻¹ yr⁻¹ was set to 0.1 before taking logs (3% of US pairs, 2% of Canadian).
