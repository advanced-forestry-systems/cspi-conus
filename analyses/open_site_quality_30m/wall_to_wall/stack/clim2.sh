#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_clim2
#SBATCH -N 1 -n 16
#SBATCH --mem=100G
#SBATCH -t 0:40:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; Rscript --vanilla clim2.R
# Hansen mosaics; the 170E tiles are moved to -190
