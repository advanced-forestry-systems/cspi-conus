#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_terr
#SBATCH -N 1 -n 24
#SBATCH --mem=100G
#SBATCH -t 4:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; export GDAL_CACHEMAX=300
Rscript --vanilla terr.R 24 ${1:-1,2,3}
# coarse mosaics (absent tiles are sea: 0)
for m in elev10:10 elev30:30 elev90:90 slope30:30; do n=${m%:*}; f=${m#*:}; r=$(python3 -c "print($f/3600)"); ls stk/c_$n/*.tif > stk/l_$n.txt; gdalbuildvrt -q -overwrite -te -188 13 -50 84 -tr $r $r -input_file_list stk/l_$n.txt stk/$n.vrt && gdal_translate -q -co COMPRESS=DEFLATE -co TILED=YES -co BIGTIFF=IF_SAFER stk/$n.vrt stk/${n}_part.tif && mv stk/${n}_part.tif stk/$n.tif; ls -la stk/$n.tif; done
for n in elev slope aspect; do ls stk/$n/*.tif > stk/l_$n.txt; gdalbuildvrt -q -overwrite -te -188 13 -50 84 -tr 0.000277777777777778 0.000277777777777778 -input_file_list stk/l_$n.txt stk/$n.vrt; done; du -sh stk; echo TERRSH_DONE
