# wall/ status
## 26 Dec: URGENT finding on the current Canadian stack
canada_aligned_30m/elev.tif is the first Copernicus set: whole 1 degree DEM tiles are missing and stored as elevation 0 (slope 0, tpi 0). At 1 km, 33 % of Canadian cells with tree cover >= 10 have elevation exactly 0 (p2.R; list by tile canada_zero_dem_tiles.csv). No Canadian training site lies in a missing tile (397 of 397 site tiles have a DEM), so the MODEL is not affected, but the existing maps in tiles/ (all layers, n and s of 60 N) are wrong there. The wall stack rebuilds the DEM for ALL of Canada with the same recipe.
## DEM recipe confirmed (p1.R)
Canada = Copernicus GLO-30, nearest onto a 1.4356 x 1 arcsec VRT, gdaldem slope/aspect with -s 111120 (no cos(latitude) correction), bilinear to 1 arcsec. Lower 48 = another DEM, same uncorrected slope.
## Ready 26 Dec 13:15
- stk/{elev,slope,aspect}.vrt : 1 arc-second terrain for all Canada, Alaska, Mexico (3138 one-degree tiles, Copernicus GLO-30; x runs -188..-50, Aleutians west of 180 are x < -180); stk/elev10,elev30,elev90,slope30.tif : cell means; sea = 0.
- clim/ : ClimateNA normals with coastal gaps filled (use only where the original has no value).
- region_near_001.tif, regions.gpkg : 1 US 2 CA 3 AK 4 MX 9 other.
## 26 Dec 15:20
- ak_cov.rds, ca_cov.rds delivered. mask/ (4128 tiles; codes in mask.R), tiles_wall.csv (3789 tiles, 100 chunks), map_wall.R + map_wall.slurm (4 cores), extract_sites.R ready and checked. mosaic.sh makes 15 degree blocks.
- NEXT: launch `sbatch wall/map_wall.slurm model6.rds ISP wall/tiles6 100` from HD; then `sbatch wall/map_wall_f.slurm "model4.rds:GBI:100,model3.rds:GHI:1000,model2.rds:HREL:1000" wall/tilesF`; check done files; mosaic.
ISP array job 18345715 launched Sat Dec 26 03:26:16 PM EST 2026 : model6.rds ISP x100 to wall/tiles6 (estimate about 600 core-hours)
Forest-only GBI/GHI/HREL array job 18345820 launched Sat Dec 26 03:26:45 PM EST 2026 to wall/tilesF (estimate about 260 core-hours; limit 900)
Finish: when both arrays are done run 'sbatch wall/cov.sh check.R' (completeness, rerun list). Lead's h6w/h6f/fig6/h7w jobs are chained on the arrays; if a task fails, rerun it and resubmit those. Seams at 49 N and 141 W: median step 0-1 (x100), as between neighbouring rows.
17:10 both arrays complete: ISP 3789/3789 tiles, 34,869,141,219 cells, 0 lost, 584 core-h; tilesF 2706/2706 tiles, 13,876,689,731 forest cells x 3 layers, 0 lost, 219 core-h. tiles6_summary.csv from check.R.
