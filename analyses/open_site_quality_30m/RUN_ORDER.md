# Run order for the ISP build

The scripts document the build. Paths are those of the cluster used, so edit them before a rerun. R 4.4.0 with data.table, mgcv, ranger, terra, RANN, ggplot2 and patchwork; GDAL 3.7.3; gcc 12.3. Compile the C files with `R CMD SHLIB`: `fp.c` (fast forest prediction), `g.c`, `g2.c`, `g3.c` (GADA likelihood; `g2.c` and `g3.c` are written by `mkg2.py` and `mkg3.py`).

**Inputs to download.** US Forest Service FIA DataMart CSV files, FIADB species reference table, MAGPlot open package v1.2, ClimateNA 1991 to 2020 normals, SoilGrids 2.0, SRTM and Copernicus GLO-30 elevation, Hansen tree cover 2000, ESA WorldCover 2021, Natural Earth boundaries. SoilGrids, SRTM and Hansen layers were first aligned to a 1 arcsecond grid.

1. **Plots and height data:** `g1.R`, `h1.R`, `h2*.R`, `lib.R`, `hx0.R`, `hx.R`.
2. **Biomass pairs:** `integrated/b1.R`. Species biomass equations are read from `eqs.rds`, made from open data only.
3. **Single equations:** `integrated/b2.R` to `b4.R`, `k2.R`, `integrated/k3.R`.
4. **Joint equation and index form:** `integrated/j1.R`, `j2.R`, `m1.R`, `s2m.R`, `s2a.R` to `s2c.R`, `c3.R`, `k4.R`.
5. **Added plots:** `wall_to_wall/x1.R`, `x2.R`, `x3.R`.
6. **Predictors for all land:** `wall_to_wall/stack/` (terrain, soil, climate, mask, tile list).
7. **Final models:** `wall_to_wall/k5.R` (ISP), `k6.R` (GBI and GHI), `k7.R` (ISP interval model with all plots).
8. **Maps:** `wall_to_wall/stack/map_wall.slurm`, `map_wall_f.slurm`, `fixm.R`.
9. **1 km grids, blocks, figure:** `cold.R` (too cold flag), `h6v.R`, `h6g.R`, `h7g.sh`, `fig7.R`.
10. **Checks:** `ver.R`, `tcchk.R`.

Plans written before each test are the `PLAN*.md` files.
