# Joint GADA for height and basal area, with self-thinning. Written 28 Dec 2026, about 8:15 am, before any result.
Idea (Alaila, HBAD). Track height, basal area and density. Screening test, same day: basal area can stand in for biomass as the partner of height; stem count change says little about site.
HG  one site value X per plot in both equations: height k = exp(k0h + X), basal area k = exp(k0g + L X), basal area growth times RD^b. Same code, plots, folds and pairs as J1 (the joint height and biomass form behind ISP); only the second yield changes. Growth of trees alive at both visits. No species, no age.
Compared at the same stage as J1: before species removal, added plots and unshrunk training.
Tests on held-out areas, original folds: height growth (all trees), survivor biomass growth, survivor basal area growth; US and Canada; species unknown and known.
Rule 1. HG can replace J1 if none of the eight intervals for HG against J1 (height and biomass) lies above 0. It is an improvement if at least two also lie below 0.
Self-thinning (US pairs, no cutting recorded, survivors by stem count): share of first-visit stems dead = 1-exp(-dt exp(c0 + c1 ln RD + c2 X + c3 ln dq)), X the held-out map value. Maximum density: 95th percentile of ln N on ln dq and genus, with and without X.
Rule 2. X enters the mortality equation only if it lowers held-out squared error with an interval below 0.
Long run: 200 real young US stands, 200 years, X at its 5th, 50th and 95th percentile, no ingrowth. Rule 3, all must hold: RD never above 1.05; median basal area at year 200 not above the 99th percentile observed; height, basal area and biomass keep site order at years 50, 100 and 200; slope of ln N on ln dq in stands with RD > 0.6 between -1.4 and -1.9.
Nothing is reported past the longest interval as a prediction unless Rule 3 passes.
