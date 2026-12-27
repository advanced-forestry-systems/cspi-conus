#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_p1
#SBATCH -N 1 -n 6
#SBATCH --mem=28G
#SBATCH -t 0:40:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
module load gcc/12.3.0 2>/dev/null; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1; module load R/4.4.0
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall
curl -sSf https://copernicus-dem-30m.s3.amazonaws.com/tileList.txt -o src/tileList.txt; wc -l src/tileList.txt; head -2 src/tileList.txt
mkdir -p dem
get(){ t=$(printf "Copernicus_DSM_COG_10_%s_00_%s_00_DEM" $1 $2); [ -s dem/$t.tif ] || curl -sSf --cacert /etc/pki/tls/certs/ca-bundle.crt --retry 5 https://opentopography.s3.sdsc.edu/raster/COP30/COP30_hh/${t/COG_/}.tif -o dem/$t.tif; }
for y in 38 39 40; do for x in 105 106 107; do get N$y W$x & done; wait; done
for y in 51 52 53 60 61 62; do for x in 116 117 118; do get N$y W$x & done; wait; done
for y in 43 44 45; do for x in 071 072 073; do get N$y W$x & done; wait; done
for y in 48 49; do for x in 113 114 115; do get N$y W$x & done; wait; done
Rscript --vanilla p1.R; echo P1_DONE
