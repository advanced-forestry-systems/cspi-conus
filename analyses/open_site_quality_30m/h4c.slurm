#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J h4c
#SBATCH -N 1 -n 8
#SBATCH --mem=38G
#SBATCH -t 6:00:00
#SBATCH -o logs/%x_%A_%a.log
module load gcc/12.3.0; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1; module load R/4.4.0
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225; Rscript --vanilla h4c.R $SLURM_ARRAY_TASK_ID
