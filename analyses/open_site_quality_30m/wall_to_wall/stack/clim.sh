#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_clim
#SBATCH -N 1 -n 16
#SBATCH --mem=100G
#SBATCH -t 0:40:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; Rscript --vanilla clim.R
# Hansen mosaics; the 170E tiles are moved to -190
mkdir -p src/hs; for f in src/hansen/*_170E.tif; do b=$(basename $f .tif); y=${b#*_}; y=${y%N_*}; gdal_translate -q -of VRT -a_ullr -190 $y -180 $((y-10)) $f src/hs/$b.vrt; done
gdalbuildvrt -q -overwrite src/datamask.vrt $(ls src/hansen/datamask_*W.tif) $(ls src/hs/datamask*.vrt); gdalbuildvrt -q -overwrite src/treecover.vrt $(ls src/hansen/treecover2000_*W.tif) $(ls src/hs/tree*.vrt); gdalinfo src/datamask.vrt | grep -E "Size|Origin"; ls src/hansen/*.ok | wc -l; echo CLIMSH_DONE
