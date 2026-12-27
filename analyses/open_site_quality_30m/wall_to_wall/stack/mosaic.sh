#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wall_mos
#SBATCH -N 1 -n 16
#SBATCH --mem=77G
#SBATCH -t 4:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
# mosaic.sh tiledir LAYER outdir : 15 degree blocks (cloud optimized GeoTIFF) of the map layer and of the flag. Run after every chunk is done.
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; cd ..; T=$1; L=$2; O=$3; mkdir -p $O/lists
python3 - "$T" "$L" "$O" <<'P'
import sys,os,re,collections
T,L,O=sys.argv[1:]
for k in (L,'flag'):
  B=collections.defaultdict(list)
  for f in sorted(os.listdir(T)):
    m=re.fullmatch(r'(-?\d+)_(\d+)_%s\.tif'%k,f)
    if m: x,y=int(m[1]),int(m[2]); B[(x//15*15,y//15*15)].append(os.path.join(T,f))
  for (x,y),v in B.items(): open(f'{O}/lists/{k}_{"E" if x>=0 else "W"}{abs(x):03d}_N{y:02d}.txt','w').write('\n'.join(v)+'\n')
P
one(){ b=$(basename $1 .txt); o=$2/$b.tif; [ -s $o ] && return; nd=$([[ $b == flag* ]] && echo 0 || echo -32768); pr=$([[ $b == flag* ]] && echo NO || echo YES); rs=$([[ $b == flag* ]] && echo NEAREST || echo AVERAGE); gdalbuildvrt -q -overwrite -srcnodata $nd -vrtnodata $nd -input_file_list $1 $2/lists/$b.vrt && gdal_translate -q -of COG -co COMPRESS=DEFLATE -co PREDICTOR=$pr -co BIGTIFF=YES -co OVERVIEW_RESAMPLING=$rs -co NUM_THREADS=4 $2/lists/$b.vrt $o.part && mv $o.part $o; }
export -f one; ls $O/lists/*.txt | xargs -P 6 -I{} bash -c "one {} $O"; ls $O/*.tif | wc -l; du -sh $O; echo MOSAIC_DONE
