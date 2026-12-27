#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_dl1
#SBATCH -N 1 -n 4
#SBATCH --mem=30G
#SBATCH -t 1:30:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
module load gcc/12.3.0 2>/dev/null; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1; module load R/4.4.0
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall; mkdir -p src/ne src/hansen
for z in cultural/ne_10m_admin_0_countries cultural/ne_10m_admin_1_states_provinces physical/ne_10m_glaciated_areas physical/ne_10m_land; do b=$(basename $z); curl -sSfL https://naciscdn.org/naturalearth/10m/$z.zip -o src/ne/$b.zip && python3 -m zipfile -e src/ne/$b.zip src/ne/; done; ls src/ne | head -40
one(){ o=src/hansen/$1_$2.tif; [ -s $o.ok ] || { curl -sSf --retry 5 https://storage.googleapis.com/earthenginepartners-hansen/GFC-2024-v1.12/Hansen_GFC-2024-v1.12_$1_$2.tif -o $o && echo 1 > $o.ok; } || echo "MISSING $1 $2"; }
export -f one
( for y in 80N 70N 60N 50N 40N 30N 20N; do for x in 170E 180W 170W 160W 150W 140W 130W 120W 110W 100W 090W 080W 070W 060W; do echo datamask ${y}_$x; case $y$x in 80N*|*170E|*180W|*170W|*160W|*150W|*140W|60N130W|60N140W|30N*|20N*|40N120W|40N110W|40N100W|40N130W) echo treecover2000 ${y}_$x;; esac; done; done ) | xargs -P 10 -L 1 bash -c 'one $0 $1'
ls src/hansen/*.tif | wc -l; du -sh src/hansen
Rscript --vanilla r1.R; echo DL1_DONE
