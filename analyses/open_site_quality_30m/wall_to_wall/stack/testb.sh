#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J wt_test
#SBATCH -N 1 -n 4
#SBATCH --mem=19G
#SBATCH -t 2:00:00
#SBATCH -o /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/logs/%x_%j.log
source /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall/hdr.sh; [ "$1" = A ] && Rscript --vanilla list_wall.R; cd ..
if [ "$1" = A ]; then /usr/bin/time -f "%e s %U user %M kB" Rscript --vanilla wall/map_wall.R 0 model5.rds ISP wall/test1000 1000 "-107:39,-72:44,-122:45" ; /usr/bin/time -f "%e s %M kB" Rscript --vanilla wall/map_wall.R 0 model5.rds ISP wall/test1000old 1000 "-114:49,-67:46" old; Rscript --vanilla wall/map_wall.R 0 model5.rds ISP wall/test1000 1000 "-114:49,-67:46"
else /usr/bin/time -f "%e s %U user %M kB" Rscript --vanilla wall/map_wall.R 0 model6.rds ISP wall/tiles6 100 "-148:64,-100:51,-64:45,-100:19,-100:38,-98:48,-98:49,-114:48,-114:49,-90:75,-142:64,-141:64,-182:51,-80:81"; Rscript --vanilla wall/test.R; fi
echo TEST_DONE $1
