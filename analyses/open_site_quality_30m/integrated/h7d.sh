#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J h7d
#SBATCH -N 1 -n 16
#SBATCH --mem=77G
#SBATCH -t 4:00:00
#SBATCH -o logs/%x_%j.log
module load gcc/12.3.0; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225
mkdir -p pkg4; python3 - <<'P' > blocks4.txt
import glob,re,collections
d=collections.defaultdict(list)
for f in glob.glob('tiles/*_GBI.tif'):
    c,x,y=re.match(r'tiles/(US|CA)_(-?\d+)_(\d+)_GBI\.tif',f).groups(); d[((int(x)//12)*12,(int(y)//8)*8)].append(f)
for (X,Y),v in sorted(d.items()):
    open(f'pkg4/a_{X}_{Y}.txt','w').write('\n'.join(sorted(v))+'\n'); print(X,Y)
P
one(){ X=$1; Y=$2; o=pkg4/GBI_open_NA_30m_W$((-X))_N$Y.tif; r=0.000277777777778; gdalbuildvrt -q -resolution user -tr $r $r -r nearest -te $X $Y $((X+12)) $((Y+8)) -input_file_list pkg4/a_${X}_$Y.txt pkg4/a$X$Y.vrt; gdal_translate -q -a_nodata -32768 -a_scale 0.01 -co COMPRESS=DEFLATE -co ZLEVEL=9 -co PREDICTOR=2 -co TILED=YES -co BIGTIFF=IF_SAFER -co NUM_THREADS=2 -mo BAND_1=GBI_Mg_per_ha_per_yr pkg4/a$X$Y.vrt pkg4/t$X$Y.tif && mv pkg4/t$X$Y.tif $o && echo $o $(stat -c %s $o); }
export -f one
xargs -P 8 -L 1 bash -c 'one $1 $2' _ < blocks4.txt 2>&1
ls pkg4/GBI*.tif | wc -l; du -ch pkg4/GBI*.tif | tail -1; echo H7D_DONE
