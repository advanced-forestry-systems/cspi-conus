# HBAD idea for site productivity: joint GADA test, red team and projection model

28 December 2026, corrected 31 December (see the last section). Open data, public coordinates, Cardinal, 192 core-hours ($2.69) in all. Rules and dated amendments: PLAN_HBAD.md, PLAN_HBAD_RED.md. ISP, its maps and the Zenodo draft were not changed.

The idea of tracking height, basal area and density together came from Bahaaeddin Alaila (University of Georgia). His model was not available for this test, so nothing here evaluates it.

## Answer

1. **Keep biomass in ISP.** With a corrected equation, basal area comes close but does not pass the rule. The remaining loss is mostly in predicting height.
2. **The site effect on mortality is a difference between regions (corrected 31 December).** It falls to 0.1% (−0.1 to 0.4) once level III ecoregion is in the model, and climate predicts mortality better than site.
3. **The projection model (HBAD-ISP) holds up over 10 to 30 years for the country as a whole, but not in every region (corrected 31 December).** It fails for height or basal area in 3 of 11 level II ecoregions. It misses the long-run rules narrowly, so it should not be used for 100-year or 200-year predictions.

## Corrections to the morning version

- **The basal area equation was misspecified.** It had no tree size term. Adding ln D_q gained 13,200 log-likelihood units on the training data (Table 4).
- **The 200-year failure came mostly from the model.** It had no tree size term and no ingrowth. Median basal area at year 200 on average sites falls from 72 to 34 m² ha⁻¹ once both are in.
- **The claim of 15% more stems at maximum density on the best sites is withdrawn.** With the ISP-stage site value it is about 6% (coefficient 0.046, 0.007 to 0.086), with no gain in held-out loss (−0.06%, −0.18 to 0.06).

## 1. Basal area against biomass, fresh hold-outs

J1 is the joint height and biomass form behind ISP. HG2 is height and basal area with the size term. Both after species, planting and young-stand effects are removed, the stage ISP uses. New random 2° cells, and 5° blocks.

**Table 1.** Squared error of HG2 relative to J1 (%, 95% interval). Positive means basal area is worse.

| Growth | Area | Species | 2° cells | 5° blocks |
|:---:|:---:|:---:|:---:|:---:|
| Height | US | unknown | 6.0 (4.2, 8.0) | 5.9 (1.9, 10.2) |
| Height | US | known | 0.9 (−0.1, 1.9) | −0.3 (−2.2, 1.7) |
| Height | Canada | unknown | 2.7 (0.8, 4.6) | 2.9 (−0.0, 5.8) |
| Height | Canada | known | 1.6 (0.1, 3.1) | 0.8 (−1.0, 2.3) |
| Biomass | US | unknown | 1.1 (0.4, 1.8) | 0.3 (−1.6, 1.9) |
| Biomass | US | known | 0.9 (0.4, 1.4) | −0.4 (−2.2, 0.9) |
| Biomass | Canada | unknown | 0.6 (−0.7, 1.9) | −4.6 (−7.3, −0.2) |
| Biomass | Canada | known | 1.2 (0.3, 2.0) | −1.3 (−2.9, 1.0) |

- The rule needed no interval above 0 on either set. On 2° cells 6 of 8 are above 0; on 5° blocks 1 of 8 is above and 1 below.
- Before species removal the picture is the same: HG2 is 0.8 to 1.7% worse for biomass on 2° cells and up to 6.0% worse for height.
- **The same size term does not help biomass.** Biomass form with ln D_q against J1, both after species removal, 2° cells: 0.5% worse for US biomass with species unknown (0.3 to 0.7), otherwise level except Canadian height with species unknown (0.6% worse). There is nothing to add to ISP.
- **Noise-corrected map R²,** from site values in periods with no shared visit, computed for the morning basal area form only: US 0.18 (0.13 to 0.23) against 0.30 (0.25 to 0.34) for J1; Canada 0.70 against 0.71.
- **Same plot, later growth** (morning form against J1): US height 1.3% worse (−0.3 to 2.9), US biomass 1.9% worse (0.6 to 3.2), US basal area 7.0% better (5.1 to 8.9); no clear difference in Canada.
- **Data check:** first-visit basal area, surviving stems and survivor growth recomputed from raw files with separate code for 300 plots (ME, GA, OR) agree to rounding.

## 2. Mortality with the ISP-stage site value

| US plots | Plots (n) | Error reduction from site (%) | Rate, 95th against 5th percentile of site | Held-out R² without, with site |
|:---:|:---:|:---:|:---:|:---:|
| All uncut | 86,788 | 5.4 (4.0, 6.8) | 2.6 | 0.015, 0.069 |
| Undisturbed | 74,742 | 5.9 (4.4, 7.6) | 2.9 | 0.017, 0.075 |
| Undisturbed, natural | 66,234 | 6.7 (5.0, 8.3) | 3.2 | 0.012, 0.077 |
| Same, RD over 0.55 | 35,162 | 7.2 (5.1, 9.3) | 2.7 | −0.015, 0.058 |

With genus also in the model the reduction is 3.4 to 4.9%, all intervals below 0. A flexible smooth model with genus reaches R² 0.107, so most plot-level mortality over one interval cannot be predicted from stand state and site.

## 3. Projection model HBAD-ISP

States: top height H, basal area G, stems N. Yearly steps, fitted together on 324,863 uncut US visit pairs 3 to 30 years apart (samples of 10,000 sites per fit). X is the held-out J1 map value minus its median. D_q in cm, G in m² ha⁻¹, N in stems ha⁻¹.

- Height: h = H − 1.3, h₂ = A[1 − (1 − (h/A)^(1/p)) exp(−k)]^p, A = exp(ah), p = exp(ph), k = exp(kh + lh X)
- Survivor growth: ΔG = exp(kb + lb X + b1 ln RD + b2 ln(1 − RD/1.5) + b3 ln(D_q/16.4) + b4 ln(G/22))
- Survival: S = exp(−exp(c0 + c1 ln RD + c2 X + c3 ln(D_q/25.4) + c4 ln(1 − RD/1.5)))
- Ingrowth: I = exp(i0 + i1 RD + i2 X + i3 ln(H/15)), each stem of diameter exp(di)
- Update: N₂ = N S + I; G₂ = (G + ΔG) S^(kl + k2 ln(D_q/16.4)) + basal area of I

Estimates and their range over five folds are in `hbad_isp_parameters.csv`.

**Table 2.** First-to-last remeasurements of 10 years or more, held-out folds, 74,219 plots, mean 14.7 years. Pass means bias and slope of observed on predicted within 25%.

| State | RMSE (%) | Bias (%) | Slope | Pass | Error change from adding site (%) |
|:---:|:---:|:---:|:---:|:---:|:---:|
| Height | 18.1 | −0.1 (−1.2, 1.1) | 0.98 (0.95, 1.02) | yes | −13.9 (−18.1, −8.9) |
| Basal area | 29.6 | 1.9 (0.4, 3.4) | 1.02 (0.98, 1.05) | yes | −8.0 (−11.3, −4.1) |
| Stems | 68.9 | −11.9 (−14.6, −8.8) | 1.10 (1.06, 1.14) | yes | −5.8 (−7.6, −4.1) |
| Biomass | 41.9 | −1.3 (−4.3, 1.7) | 0.98 (0.93, 1.02) | yes | −3.0 (−7.2, 1.5) |

Undisturbed plots and the 15,512 plots with 20 years or more also pass in all four states. At 20 years or more the gain from site is clear only for stems. Biomass comes from H and G.

**Table 3.** Long-run rules.

| Check | Limit | Result | Verdict |
|:---:|:---:|:---:|:---:|
| Maximum relative density | 1.05 | 1.09 | fail |
| Median basal area, year 200 (m² ha⁻¹) | 69.0 (observed 99th percentile) | 24, 34 and 43 at low, median and high site | pass |
| Site order of H, G and biomass | kept | kept | pass |
| Slope of ln N on ln D_q, RD above 0.6 | −1.4 to −1.9 | −1.38 | fail |
| Stand age, middle third of site, ages 50, 75, 100, 150: height | within 25% | −8, −9, −7, −2% | pass |
| Same, basal area | within 25% | 25.3, 19, 11, −4% | fail at age 50 |

- Outside the rule, the top third of sites overshoots observed basal area by 39% at age 50 and 21% at age 100, and the bottom third by 46% at age 50. The model builds basal area too fast in young stands.
- The one allowed revision, a density limit in mortality, did not help: the data gave it the opposite sign (c4 = 0.37). A stronger limit would have to be imposed, not estimated.
- The slope includes ingrowth, so it is not a pure self-thinning slope. Stand age comparisons use different plots at each age.

**Table 4.** Second term in the basal area equation, training data of fold 1.

| Term | Log-likelihood gain |
|:---:|:---:|
| ln(1 − RD/1.5) | 262 |
| ln H | 2,162 |
| ln D_q | 13,200 |

## Use

- ISP stays on height and biomass.
- HBAD-ISP can be used for US stands over 10 to 30 years outside the Southeast and the Pacific coast. Stem counts run about 12% low.
- Not for predictions past 30 years. The likely fix is the young-stand build-up of basal area, using plots with known age.

## Correction of 31 December: tests within regions

Rules were written before the runs (`PLAN_MORT.md`, `PLAN_AMEND.md`). Change in held-out squared error, 95% interval; negative means site helps.

**Table 5.** Site value and stem mortality, undisturbed US plots.

| Also in the model | Change (%) |
|:---:|:---:|
| Nothing | −5.9 (−7.6, −4.4) |
| Top height | −3.2 (−4.4, −2.1) |
| Stand age | −3.7 (−4.8, −2.7) |
| State | −0.5 (−0.9, −0.2) |
| Climate (three variables) | −0.3 (−0.66, −0.03) |
| Level III ecoregion | −0.1 (−0.4, 0.1) |
| Ecoregion, climate, genus, height | 0.0 (−0.0, 0.0) |

Climate in place of site lowers error by 8.8% (7.3 to 10.4). Without a model, yearly stem loss rises by 1.4 to 2.3 percentage points from the lowest to the highest third of site across the country, and by 0.2 to 0.3 within ecoregions.

**Table 6.** ISP and later growth, dominant species known.

| Also in the model | Biomass (%) | Height (%) |
|:---:|:---:|:---:|
| Nothing | −12.6 (−16.5, −9.1) | −9.0 (−12.3, −6.0) |
| State | −9.3 (−12.3, −6.4) | −5.7 (−9.1, −2.9) |
| Climate | −6.3 (−7.9, −4.9) | −8.1 (−10.7, −5.8) |
| Level III ecoregion | −6.5 (−9.1, −4.3) | −3.0 (−4.7, −1.4) |
| Climate and ecoregion | −2.3 (−3.1, −1.4) | −2.3 (−3.5, −1.1) |

In Canada (province in place of ecoregion, simpler biomass model) the biomass gain is 12.9% with nothing else, 11.7% with province, 2.1% with climate (−0.1 to 5.1) and 0.3% with both (−2.0 to 2.8). For height the figures are 13.2, 9.9, 5.3 (2.5 to 8.4) and 2.1% (−0.1 to 3.9).

**Projection by region.** Slopes of observed on predicted are 0.75 and 0.72 for height and basal area in the Southeastern Plains and 0.71 for height on the southeastern coastal plains. Both states fail on the Pacific coast, where stems are also 38% too high. Stems run 25 to 27% low in the northern hardwood regions. After ecoregion means are removed, site still lowers error of height by 13.5%, stems by 4.2% and basal area by 2.0%.
