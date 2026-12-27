#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_r1
#SBATCH -N 1 -n 6
#SBATCH --mem=30G
#SBATCH -t 1:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall
u=https://opentopography.s3.sdsc.edu/raster/COP30/COP30_hh/Copernicus_DSM_10_N61_00_W150_00_DEM.tif
which curl; curl -s -m 20 $u -o /dev/null -w "nomod %{http_code} %{speed_download} %{errormsg}\n"
curl -s -4 --tlsv1.2 -m 20 $u -o /dev/null -w "v4 %{http_code} %{speed_download} %{errormsg}\n"
for i in 1 2 3 4 5 6; do curl -s -m 20 $u -o /dev/null -w "par %{http_code} %{speed_download} %{errormsg}\n" & done; wait
module load gcc/12.3.0 2>/dev/null; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1; module load R/4.4.0
which curl; curl -v -m 20 $u -o /dev/null -w "mod %{http_code} %{speed_download} %{errormsg}\n" 2>&1 | tail -15
Rscript --vanilla r1.R
