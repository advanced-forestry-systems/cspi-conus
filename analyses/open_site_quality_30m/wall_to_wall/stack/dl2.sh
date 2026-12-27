#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_dl2
#SBATCH -N 1 -n 4
#SBATCH --mem=16G
#SBATCH -t 3:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; Rscript --vanilla demlist.R
one(){ o=dem/$1.tif; [ -s $o.ok ] || { curl -sSf --retry 6 --retry-all-errors https://opentopography.s3.sdsc.edu/raster/COP30/COP30_hh/${1/COG_/}.tif -o $o && echo 1 > $o.ok; } || echo "MISSING $1"; }
export -f one; xargs -a dem_get.txt -P 8 -I{} bash -c 'one {}'; ls dem/*.ok | wc -l; du -sh dem; echo DL2_DONE
