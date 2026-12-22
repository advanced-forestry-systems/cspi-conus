#!/bin/bash
#SBATCH --job-name=stage6_bgi
#SBATCH --account=PUOM0008
#SBATCH --time=8:00:00
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=128G
#SBATCH --output=/users/PUOM0008/crsfaaron/FIA/asym_agb_analysis/logs/stage6_%j.log

module load gcc/12.3.0
module load proj/9.2.1
module load gdal/3.7.3
module load R/4.4.0

cd /users/PUOM0008/crsfaaron/FIA/asym_agb_analysis

echo "Starting Stage 6 BGI three-approach comparison"
echo "Time: $(date)"
echo "Node: $(hostname)"

Rscript scripts/stage6_bgi_statespace.r

echo "Finished: $(date)"
