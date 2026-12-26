#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J h7c
#SBATCH -N 1 -n 16
#SBATCH --mem=77G
#SBATCH -t 4:00:00
#SBATCH -o logs/%x_%j.log
module load gcc/12.3.0; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225
mkdir -p pkg3; python3 - <<'P' > blocks3.txt
import glob,re,collections
d=collections.defaultdict(list)
for f in glob.glob('tiles/*_GHI.tif'):
    c,x,y=re.match(r'tiles/(US|CA)_(-?\d+)_(\d+)_GHI\.tif',f).groups(); d[((int(x)//12)*12,(int(y)//8)*8)].append(f)
for (X,Y),v in sorted(d.items()):
    open(f'pkg3/a_{X}_{Y}.txt','w').write('\n'.join(sorted(v))+'\n'); open(f'pkg3/b_{X}_{Y}.txt','w').write('\n'.join(sorted(v)).replace('_GHI','_HREL')+'\n'); print(X,Y)
P
one(){ X=$1; Y=$2; o=pkg3/GHI_HREL_open_NA_30m_W$((-X))_N$Y.tif; r=0.000277777777778; for b in a b; do gdalbuildvrt -q -resolution user -tr $r $r -r nearest -te $X $Y $((X+12)) $((Y+8)) -input_file_list pkg3/${b}_${X}_$Y.txt pkg3/$b$X$Y.vrt; done; gdalbuildvrt -q -separate pkg3/s$X$Y.vrt pkg3/a$X$Y.vrt pkg3/b$X$Y.vrt; gdal_translate -q -a_nodata -32768 -a_scale 0.001 -co COMPRESS=DEFLATE -co ZLEVEL=9 -co PREDICTOR=2 -co TILED=YES -co INTERLEAVE=BAND -co BIGTIFF=IF_SAFER -co NUM_THREADS=2 -mo BAND_1=GHI_m_per_yr -mo BAND_2=HREL_ratio_to_species_average pkg3/s$X$Y.vrt pkg3/t$X$Y.tif && mv pkg3/t$X$Y.tif $o && echo $o $(stat -c %s $o); }
export -f one
xargs -P 8 -L 1 bash -c 'one $1 $2' _ < blocks3.txt 2>&1
ls pkg3/GHI*.tif | wc -l; du -ch pkg3/GHI*.tif | tail -1; echo H7C_DONE
