# GADA track: species-free site quality from remeasured heights, no age. Written 25 Dec 2026 before any fit.
Seen before writing: only the summary of the input table (counts, growth by height class). No model result.

Base. h = H-1.3 (m above breast height). t = g(h/A;p) is the age-free "development time"; h2 = A*ginv( g(h1/A;p) + k*M*(t2-t1) ; p ), M = exp(b1*bal_d + b2*(sba-5)) (competition slows the clock, constant within a period), k = exp(k0+X).
 X ~ N(0,tau^2) is the site variable, one per site, solved inside; global parameters and tau outside, by Laplace marginal likelihood on training sites only. X is therefore shrunk to 0 for sites with few or uninformative trees.
Response y=(h2-h1)/dt; residual variance by country = c0/dt^2 + c1*m, m the pooled mean prediction (two-step), so intervals of 3 to 15 years are weighted properly. No species term anywhere.
Trees with h1 above .999 A get a predicted increment near 0 and are counted.
Forms (all trees with the competition modifier unless said)
 G0 Chapman-Richards, A and p global, site in rate only (anamorphic in rate: the control)
 G1 Chapman-Richards, A = exp(a0+a1*X) and k = exp(k0+X)   PRIMARY
 G2 as G1 with p = exp(p0+p1*X) too (koa style, site in three parameters)
 G3 Hossfeld / King-Prodan, site in A and k
 G4 Korf (log), site in A and k
 G1T G1 on top trees (100 largest per ha) only
 G1M G1 with both visits treated alike: increment is computed forward and backward from the mean of the two heights. Error in H1 then cannot appear both as start and in growth. Sensitivity for regression to the mean.
Index. Primary: annual increment at 17.3 m for a tree with no larger neighbours in 25 m2/ha (I17). For G1 also H50 (height 50 years after breast height) and X.
Map: harness rfcv, weight r = 1 - posterior variance/tau^2.
Checks. (1) path invariance; (2) A by decile of X, crossings, parameters at bounds, share of trees above A; (3) held-out height at the second visit, sites in held-out folds with mapped X, and later period at the same site from X of the first period with no shared visit, both against ALLS doing the same; (4) repeatability of X between those periods; (5) correlation of X with first height and basal area.
Scores: harness score() with HINC, ALLS; pairs with ALLS.
Decision rule. A form replaces ALLS if (a) US survivor growth error vs ALLS has an interval that includes 0 or is below it, species unknown and known; and (b) US height growth error with species unknown vs ALLS is below 0 with its interval below 0 for all trees AND for top trees; and (c) no Canadian height test (4 cells) is worse than ALLS with an interval above 0. G1 is the confirmatory test; the others are secondary and a pass by one of them alone is called exploratory. G1 vs G0 is the gain from polymorphism.
Note 25 Dec, before any score was seen: globals are fitted on a random 25,000 training sites per fold (speed); X is solved for every site.
Exploratory, added after seeing the height scores: X mapped directly (log scale) did better than I17, so (i) ALLS mapped as log multiplier (ALLSL) and G0X, G4X, G2X, to see if that is the log scale or GADA; (ii) direct test with G0 in the place of ALLS as the reference, for the gain from polymorphism.
