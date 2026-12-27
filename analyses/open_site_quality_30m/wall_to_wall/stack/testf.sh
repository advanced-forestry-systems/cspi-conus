#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_testf
#SBATCH -N 1 -n 4
#SBATCH --mem=19G
#SBATCH -t 2:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; cd ..; Rscript --vanilla wall/testA.R; Rscript --vanilla wall/map_wall_f.R 0 "model4.rds:GBI:100,model3.rds:GHI:1000,model2.rds:HREL:1000" wall/tilesF "-148:64,-67:46,-98:48,-98:49"; Rscript --vanilla wall/testf.R
