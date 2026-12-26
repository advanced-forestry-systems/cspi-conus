# GADA indices from stand biomass and volume growth. Written 26 Dec 2026 before any result.
Question. BGI turns height increment into biomass with an allometric step. Does an index fitted directly to stand biomass or volume growth do better, for biomass, volume and height growth, than BGI and GHI?
Data. Consecutive visits 3 to 15 years apart, US and Canada, open data. Growth is that of trees alive at both visits (survivor growth) at first-visit expansion. Pairs whose survivors held less than half of first-visit biomass are left out. Volume is total stem volume: FIA VOLTSGRS; other trees from species equations fitted to it on diameter and height.
Form. Same age-free Chapman-Richards difference equation as GHI, with stand yield Y (biomass or volume) as the state: Y2 = A(1-(1-(Y1/A)^(1/p))exp(-k M dt))^p, k = exp(k0+X), M = RD^b1. RD is relative density at the first visit. X is the site value, no species, no age. Integrated exactly over the interval.
 BX  biomass, site in rate (primary for biomass)     VX  volume, site in rate (primary for volume)
 BA, VA  the same with the asymptote also depending on X
Map. X mapped by the same forest and the original 2 degree folds, weight 1 - posterior variance / tau^2.
Tests on held-out areas, US and Canada apart: survivor biomass growth, survivor volume growth (log scale; baseline first-visit biomass or volume, top height, RD, interval), and the all-tree height growth test of score(); each with species unknown and known.
Rule. BX replaces BGI if its error for biomass growth is lower with an interval below 0 in the US with species unknown and known, and not above 0 in Canada. VX is worth releasing if it beats GHI and BGI for volume growth the same way. If either only ties GHI, no new layer is needed.
Checks. Rank correlation of X with first-visit yield, height and RD; repeatability between periods; fitted asymptotes; agreement of BX and VX.
