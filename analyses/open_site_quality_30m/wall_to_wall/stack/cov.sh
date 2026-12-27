#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_cov
#SBATCH -N 1 -n 8
#SBATCH --mem=38G
#SBATCH -t 0:40:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; for s in "$@"; do Rscript --vanilla $s; done
