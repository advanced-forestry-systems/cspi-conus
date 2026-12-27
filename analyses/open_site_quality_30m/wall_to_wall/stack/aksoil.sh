#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_aks
#SBATCH -N 1 -n 6
#SBATCH --mem=24G
#SBATCH -t 1:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; export GDAL_NUM_THREADS=4; mkdir -p soil/parts
one(){ v=$1; x=$2; o=soil/parts/${v}_$x.tif; [ -s $o.ok ] || { gdalwarp -q -overwrite -t_srs EPSG:4326 -te $x 50.4 $(python3 -c "print(round($x+3.6,1))") 72 -tr 0.0025 0.0025 -r bilinear -dstnodata -32768 -ot Int16 -co COMPRESS=DEFLATE -co TILED=YES "/vsicurl/https://files.isric.org/soilgrids/latest/data/$v/${v}_0-5cm_mean.vrt" $o && echo 1 > $o.ok; }; echo $v $x $(date +%T); }
export -f one; for v in sand soc bdod cec nitrogen phh2o; do for i in $(seq 0 14); do echo $v $(python3 -c "print(round(-181.2+3.6*$i,1))"); done; done | xargs -P 24 -L 1 bash -c 'one $0 $1'; echo AKS_DONE
