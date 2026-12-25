#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J h7
#SBATCH -N 1 -n 16
#SBATCH --mem=77G
#SBATCH -t 4:00:00
#SBATCH -o logs/%x_%j.log
module load gcc/12.3.0; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225
python3 - <<'P' > blocks.txt
import glob,re,collections
d=collections.defaultdict(list)
for f in glob.glob('tiles/*.tif'):
    c,x,y,n=re.match(r'tiles/(US|CA)_(-?\d+)_(\d+)_(\w+)\.tif',f).groups(); X=(int(x)//12)*12; Y=(int(y)//8)*8; d[(n,X,Y)].append(f)
for (n,X,Y),v in sorted(d.items()):
    p=f'pkg/lst_{n}_{X}_{Y}.txt'; open(p,'w').write('\n'.join(sorted(v))+'\n'); print(n,X,Y)
P
one(){ n=$1; X=$2; Y=$3; o=pkg/${n}_open_NA_30m_W$((-X))_N$Y.tif; r=0.000277777777778; gdalbuildvrt -q -resolution user -tr $r $r -r nearest -te $X $Y $((X+12)) $((Y+8)) -input_file_list pkg/lst_${n}_${X}_$Y.txt pkg/$n$X$Y.vrt; gdal_translate -q -a_nodata -32768 -a_scale $4 -co COMPRESS=DEFLATE -co ZLEVEL=9 -co PREDICTOR=2 -co TILED=YES -co BIGTIFF=IF_SAFER -co NUM_THREADS=2 pkg/$n$X$Y.vrt $o && echo $o $(stat -c %s $o); }
export -f one
awk '{print $0, ($1=="HGI"?0.1:0.01)}' blocks.txt | xargs -P 8 -L 1 bash -c 'one $0 $1 $2 $3'
ls pkg/*.tif | wc -l; du -ch pkg/*.tif | tail -1; echo H7_DONE
