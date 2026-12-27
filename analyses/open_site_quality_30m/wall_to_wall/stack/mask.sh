#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_mask
#SBATCH -N 1 -n 48
#SBATCH --mem=228G
#SBATCH -t 3:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; export OMP_NUM_THREADS=1 GDAL_CACHEMAX=300; for k in $(seq 1 28); do WK=$k Rscript --vanilla mask.R 28 $1 & done; wait
