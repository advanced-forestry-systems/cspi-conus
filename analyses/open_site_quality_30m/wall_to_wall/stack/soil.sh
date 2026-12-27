#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_soil
#SBATCH -N 1 -n 16
#SBATCH --mem=120G
#SBATCH -t 4:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
# SoilGrids 0-5 cm means, bilinear to 0.0025 degree, in blocks; then mosaics and gap fill
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; mkdir -p soil/blk
python3 - <<'P' > soil/blk.txt
import csv
L=set((int(r['x']),int(r['y'])) for r in csv.DictReader(open('region_deg.csv')) if r['code'] in '1234')
for i in range(46):
  for j in range(15):
    x0=-188.4+3*i; y0=13.8+4.8*j; x1=x0+3; y1=min(y0+4.8,84)
    if any(x0-1<x+1 and x1+1>x and y0-1<y+1 and y1+1>y for x,y in L):
      for v in 'sand soc bdod cec nitrogen phh2o'.split(): print(v,round(x0,1),round(y0,1),round(x1,1),round(y1,1))
P
wc -l soil/blk.txt
one(){ v=$1; o=soil/blk/${v}_$2_$3.tif; [ -s $o.ok ] || for k in 1 2 3; do gdalwarp -q -overwrite -t_srs EPSG:4326 -te $2 $3 $4 $5 -tr 0.0025 0.0025 -r bilinear -dstnodata -32768 -ot Int16 -co COMPRESS=DEFLATE -co TILED=YES "/vsicurl/https://files.isric.org/soilgrids/latest/data/$v/${v}_0-5cm_mean.vrt" $o && echo 1 > $o.ok && return; sleep 5; done; [ -s $o.ok ] || echo FAIL $o; }
export -f one; xargs -a soil/blk.txt -P 40 -L 1 bash -c 'one $0 $1 $2 $3 $4'; echo blocks $(ls soil/blk/*.ok | wc -l) $(date +%T)
[ $(ls soil/blk/*.ok | wc -l) = $(wc -l < soil/blk.txt) ] || { echo INCOMPLETE; exit 1; }
for v in sand soc bdod cec nitrogen phh2o; do gdalbuildvrt -q -overwrite -te -188.4 13.8 -50.4 84 -tr 0.0025 0.0025 -srcnodata -32768 -vrtnodata -32768 soil/$v.vrt soil/blk/${v}_*.tif; gdal_translate -q -co COMPRESS=DEFLATE -co TILED=YES -co BIGTIFF=IF_SAFER soil/$v.vrt soil/na_${v}_250.tif & done; wait
Rscript --vanilla soil.R
# 30-cell means (1/120 degree) of the soil layers, for the *_30 predictors
for v in sand soc bdod cec nitrogen phh2o; do gdalwarp -q -overwrite -r average -tr 0.008333333333333333 0.008333333333333333 -te -188 14 -50 84 -ot Float32 -dstnodata -9999 -co COMPRESS=DEFLATE -co TILED=YES soil/na_${v}_250.tif soil/na_${v}_0_5_30.tif & done; wait; ls -la soil/*.tif; echo SOILSH_DONE
