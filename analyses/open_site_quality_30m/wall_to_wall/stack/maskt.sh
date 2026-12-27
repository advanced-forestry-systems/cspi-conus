#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_maskt
#SBATCH -N 1 -n 12
#SBATCH --mem=57G
#SBATCH -t 0:30:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; Rscript --vanilla masktest.R; export OMP_NUM_THREADS=1 GDAL_CACHEMAX=300
t=$(date +%s); for k in 1 2 3 4 5 6; do WK=$k /usr/bin/time -f "%e s %M kB" Rscript --vanilla maskt.R 6 "-98:48,-98:49,-148:64,-100:19,-64:45,-100:38,-90:75,-141:64,-142:64,-80:81,-182:51,-107:39" & done; wait; echo wall $(($(date +%s)-t)); cat maskt/st/*.csv | sort -u | head -90; echo MASKT_DONE
