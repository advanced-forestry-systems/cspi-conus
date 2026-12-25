#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J h2a
#SBATCH -N 1 -n 16
#SBATCH --mem=77G
#SBATCH -t 2:00:00
#SBATCH -o logs/%x_%j.log
module load gcc/12.3.0; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225; R=../na30/fb/rasters
one(){ c=$1; v=$2; f=$3; res=$(python3 -c "print($f/3600)"); o=agg/${c}_${v}_$f.tif; [ -s $o.ok ] || { gdalwarp -q -overwrite -r average -tr $res $res -wm 2000 -ot Float32 -co COMPRESS=DEFLATE -co TILED=YES -co BIGTIFF=IF_SAFER -dstnodata -9999 ../na30/fb/rasters/${c}_aligned_30m/$v.tif $o && echo 1 > $o.ok; }; echo done $o; }
export -f one
( for c in conus canada; do for f in 10 30 90; do echo $c elev $f; done; for v in slope sand_0_5 soc_0_5 bdod_0_5 cec_0_5 nitrogen_0_5 phh2o_0_5 h_tc2000; do echo $c $v 30; done; done ) | xargs -P 14 -L 1 bash -c 'one $0 $1 $2'
echo H2A_DONE
