#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J h7w
#SBATCH -N 1 -n 24
#SBATCH --mem=112G
#SBATCH -t 6:00:00
#SBATCH -o logs/%x_%j.log
# 16 x 10 degree blocks: ISP plus flag from wall/tiles6
module load gcc/12.3.0; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225; mkdir -p pkg6
python3 - <<'P' > blocks6.txt
import glob,re,collections
d=collections.defaultdict(list)
for f in glob.glob('wall/tiles6/*_ISP.tif'):
    x,y=map(int,re.match(r'wall/tiles6/(-?\d+)_(-?\d+)_ISP\.tif',f).groups()); X=(x+180)//16*16-180; Y=y//10*10; d[X,Y].append(f)
for (X,Y),v in sorted(d.items()):
    open(f'pkg6/a_{X}_{Y}.txt','w').write('\n'.join(sorted(v))+'\n'); open(f'pkg6/b_{X}_{Y}.txt','w').write('\n'.join(sorted(v)).replace('_ISP','_flag')+'\n'); print(X,Y)
P
one(){ X=$1; Y=$2; if [ $X -lt 0 ]; then n=W$((-X)); else n=E$X; fi; o=pkg6/ISP_flag_open_NA_30m_${n}_N$Y.tif; [ -s $o ] && return; r=0.000277777777778; gdalbuildvrt -q -resolution user -tr $r $r -r nearest -input_file_list pkg6/a_${X}_$Y.txt pkg6/a$X$Y.vrt; gdalbuildvrt -q -resolution user -tr $r $r -r nearest -srcnodata 255 -vrtnodata 0 -input_file_list pkg6/b_${X}_$Y.txt pkg6/b$X$Y.vrt; gdalbuildvrt -q -separate pkg6/s$X$Y.vrt pkg6/a$X$Y.vrt pkg6/b$X$Y.vrt; gdal_translate -q -of COG -ot Int16 -a_nodata -32768 -co COMPRESS=DEFLATE -co LEVEL=9 -co PREDICTOR=YES -co BIGTIFF=YES -co OVERVIEW_RESAMPLING=NEAREST -co NUM_THREADS=3 -mo BAND_1=ISP_index_times_100 -mo BAND_2=flag pkg6/s$X$Y.vrt pkg6/t$X$Y.tif && mv pkg6/t$X$Y.tif $o && echo $o $(stat -c %s $o); }
export -f one; xargs -P 8 -L 1 bash -c 'one $1 $2' _ < blocks6.txt 2>&1
python3 - <<'P' > blocksg.txt
import glob,re,collections
d=collections.defaultdict(list); seen=set()
for f in sorted(glob.glob('wall/tilesF/*_GBI.tif')):
    x,y=map(int,re.match(r'wall/tilesF/(-?\d+)_(-?\d+)_GBI\.tif',f).groups()); d[(x+180)//16*16-180,y//10*10].append(f)
for f in sorted(glob.glob('tiles/US_*_GBI.tif')):
    x,y=map(int,re.match(r'tiles/US_(-?\d+)_(\d+)_GBI\.tif',f).groups())
    if y<49: d[(x+180)//16*16-180,y//10*10].append(f)
for (X,Y),v in sorted(d.items()):
    open(f'pkg6/g_{X}_{Y}.txt','w').write('\n'.join(v)+'\n'); print(X,Y)
P
gb(){ X=$1; Y=$2; if [ $X -lt 0 ]; then n=W$((-X)); else n=E$X; fi; o=pkg6/GBI_open_NA_30m_${n}_N$Y.tif; [ -s $o ] && return; r=0.000277777777778; gdalbuildvrt -q -resolution user -tr $r $r -r nearest -srcnodata -32768 -vrtnodata -32768 -input_file_list pkg6/g_${X}_$Y.txt pkg6/g$X$Y.vrt; gdal_translate -q -of COG -a_nodata -32768 -co COMPRESS=DEFLATE -co LEVEL=9 -co PREDICTOR=YES -co BIGTIFF=YES -co OVERVIEW_RESAMPLING=NEAREST -co NUM_THREADS=3 -mo BAND_1=GBI_Mg_per_ha_per_yr_times_100 pkg6/g$X$Y.vrt pkg6/u$X$Y.tif && mv pkg6/u$X$Y.tif $o && echo $o $(stat -c %s $o); }
export -f gb; xargs -P 8 -L 1 bash -c 'gb $1 $2' _ < blocksg.txt 2>&1
ls pkg6/GBI*.tif | wc -l; du -ch pkg6/GBI*.tif | tail -1; wc -l < blocks6.txt; ls pkg6/ISP*.tif | wc -l; du -ch pkg6/ISP*.tif | tail -1; echo H7W_DONE
