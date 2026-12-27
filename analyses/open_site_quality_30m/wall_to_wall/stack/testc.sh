#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_test
#SBATCH -N 1 -n 4
#SBATCH --mem=19G
#SBATCH -t 2:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; cd ..; rm -f wall/tiles6/178_51*; Rscript --vanilla wall/map_wall.R 0 model6.rds ISP wall/tiles6 100 "-182:51,-188:52"
