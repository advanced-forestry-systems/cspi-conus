#!/bin/bash
#SBATCH --job-name=s7a_v2_npp
#SBATCH --account=PUOM0008
#SBATCH --partition=cpu
#SBATCH --time=8:00:00
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=192G
#SBATCH --output=/users/PUOM0008/crsfaaron/FIA/asym_agb_analysis/logs/stage7a_v2_%j.log

module load gcc/12.3.0
module load proj/9.2.1
module load gdal/3.7.3
module load R/4.4.0

cd /users/PUOM0008/crsfaaron/FIA/asym_agb_analysis

echo "Starting Stage 7a v2: NPP Improvements + No Soils"
echo "Time: $(date)"
echo "Node: $(hostname)"
echo "Memory: $(free -h | grep Mem)"

Rscript scripts/stage7a_refine_bgi_v2.r

echo "Finished: $(date)"
