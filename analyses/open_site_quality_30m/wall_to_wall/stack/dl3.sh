#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_dl3
#SBATCH -N 1 -n 3
#SBATCH --mem=12G
#SBATCH -t 4:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
# ESA WorldCover 2021 v200, resampled (nearest) to 1 arc-second: used for permanent snow/ice (70) and water north of 80 N
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; mkdir -p src/wc; sleep 30
one(){ o=src/wc/$1.tif; [ -s $o.ok ] && return; u=https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/ESA_WorldCover_10m_2021_v200_$1_Map.tif; c=$(curl -sI --retry 5 -o /dev/null -w '%{http_code}' $u); if [ "$c" != 200 ]; then echo "NONE $1 $c"; return; fi; gdal_translate -q -r nearest -tr 0.000277777777777778 0.000277777777777778 -co COMPRESS=DEFLATE -co TILED=YES /vsicurl/$u $o && echo 1 > $o.ok || echo "FAIL $1"; }
export -f one; xargs -a wc_get.txt -P 40 -I{} bash -c 'one {}'; ls src/wc/*.ok | wc -l; du -sh src/wc; echo DL3_DONE
