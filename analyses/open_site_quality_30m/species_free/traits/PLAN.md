# Traits in place of species. Written before any result of this track, 25 Dec 2026.
Data, folds, predictors, forest: hx.R. Only training folds (tr) set equations, trait values taken from plot data, shrinkage and its mean. Mid height = h1 + predicted increment*yrs/2 (one update).
Traits: WD wood specific gravity, ST shade tolerance, SW softwood (tables); HX = log 99th percentile of first-visit height of the species in training sites (species with <100 trees: median of its softwood/hardwood group).
Site multiplier for each form: M = sum(y)/sum(p0), limited to .05-4, shrunk to the training mean by n/(n+k), k from training sites.
Forms (6)
 T1  all trees, log link: s(lm,8)+bal_d+sba+s(WD,5)+s(ST,5)+SW+ti(lm,WD)+ti(lm,ST)+SW:lm+ST:bal_d. Index = M (growth relative to trait expectation)
 T2  T1 + s(HX,5)+ti(lm,HX). Index = M. PRIMARY, in the pair ALLS+T2
 T3  T2 as increment (m/yr) at 17.3 m of a standard tree with fixed traits, bal 0, sba 5. This is T2 times a constant, so its tests equal those of T2; only units change
 T4  T2 curve at 17.3 m evaluated at the MAPPED plot mean traits x mapped M (all mapped with the fold held out)
 T4D same, computed at each plot from its own mean traits and then mapped directly (HINC with traits for species)
 T6  T2 with smooths of 10 principal components of the map predictors in the equation, set to the training mean when p0 is predicted. Trait effects are then net of climate and soil, so the site effect is not charged to traits
Pairs: ALLS+T2 (primary), HINC+HREL, ALLS+HREL, ALLS+T6, T4D+T2.
Scores: score() of hx.R, plus the same errors compared with HINC+HREL and with HREL (same block bootstrap, 2 degree blocks).
Decision rules
 (a) ALLS+T2 replaces HINC+HREL if US survivor growth error (species known and unknown) and US all-tree height growth error with species known are not higher than HINC+HREL. "Not higher": interval includes 0 or lies below. Strict reading also given: upper bound below +1 percent.
 (b) T2 replaces HREL if US all-tree height growth error with species known is not higher than HREL, same reading.
 T6 and T4D are secondary; a win there is exploratory.
Also: R2 of species effects on traits (in sample, leave one species out, leave one genus out); share of each index explained by dominant species, for plot values, mapped values, and plot minus mapped (what species adds at a given place); held-out skill of trait means; US repeatability between periods with no shared visit.
Checks: refit ALLS here must match the stored ALLS layer; one headline number recomputed another way.
