# More plots and a wall-to-wall map. Written 26 Dec 2026, 12:40 pm, before any result
Why. The index uses plots that are at least 95% forest at both visits and of the standard design. That drops 6,761 remeasured US plots that are 50 to 95% forest, most often in the Central states and the West, and Michigan plots whose first visit used an older design. Alaska was not in the build.
Added plots
 P  US plots 50 to 95% forest at either visit, stem counts divided by the forested share.
 D  US plots whose earlier visit used another design, if every live tree has an expansion factor.
 A  Alaska FIA plots under the same rules.
Same height and biomass steps, equation parameters, species, planting and young-stand removal as ISP.
Test. Same folds (2 degree cells; new cells get a fold at random). Held-out plots are the original ones, so the comparison is on the same plots: ISP trained on original plots against ISP trained on original plus P and D. Biomass growth (US) and height growth, species known, by region: West, Central, East. Reported too: the added plots as held-out plots.
Rule. The added plots are used in the released map if no interval on original plots lies above 0 for the US as a whole, or if they lower error in the Central states or the West without raising it by more than 0.5% at the centre elsewhere. Alaska is used for Alaska whatever the lower 48 result; it is tested by its own held-out cells against the map without Alaska plots.
Open land. The value on land that is not forest today is the index a forest there would be expected to have, given climate, soil and terrain. No plot tests it directly. It is tested indirectly: plots under 95% forest, and plots in cells where the map around them is mostly open, are scored apart.
