#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wallF
#SBATCH -N 1 -n 4
#SBATCH --mem=19G
#SBATCH -t 12:00:00
#SBATCH -a 1-100
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%A_%a.log
# sbatch wall/map_wall_f.slurm "model:LAYER:multiplier,..." outdir
module load gcc/12.3.0; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1; module load R/4.4.0
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225; Rscript --vanilla wall/map_wall_f.R $SLURM_ARRAY_TASK_ID "$@"
