#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J h2s
#SBATCH -N 1 -n 12
#SBATCH --mem=57G
#SBATCH -t 2:00:00
#SBATCH -o logs/%x_%j.log
# SoilGrids at 250 m for the whole US grid (the 30 m stack has none along the Pacific coast), then short gaps filled in both countries
module load gcc/12.3.0; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1; module load R/4.4.0
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225
export GDAL_HTTP_MAX_RETRY=8 GDAL_HTTP_RETRY_DELAY=5 GDAL_DISABLE_READDIR_ON_OPEN=EMPTY_DIR CPL_VSIL_CURL_ALLOWED_EXTENSIONS=.vrt,.tif
one(){ v=$1; o=agg/conus_${v}_250.tif; [ -s $o.ok ] || { gdalwarp -q -overwrite -t_srs EPSG:4326 -te -125 24 -66 49 -tr 0.0025 0.0025 -r bilinear -wm 1000 -dstnodata -32768 -ot Int16 -co COMPRESS=DEFLATE "/vsicurl/https://files.isric.org/soilgrids/latest/data/$v/${v}_0-5cm_mean.vrt" $o && echo 1 > $o.ok; }; echo $v done $(stat -c %s $o); }
export -f one; printf "sand\nsoc\nbdod\ncec\nnitrogen\nphh2o\n" | xargs -P 6 -L 1 bash -c 'one $0'
Rscript --vanilla - <<'R'
library(terra); terraOptions(progress=0); r<-parallel::mclapply(c("sand","soc","bdod","cec","nitrogen","phh2o"),function(v){ for(g in c("conus","canada")){ x<-rast(if(g=="conus") paste0("agg/conus_",v,"_250.tif") else paste0("../na30/canada_soils_250m/",v,"_0_5.tif")); x<-ifel(x< -9000,NA,x); if(g=="conus"){a<-rast(paste0("../na30/fb/rasters/conus_aligned_30m/",v,"_0_5.tif")); s<-spatSample(x,20000,"regular",xy=TRUE,na.rm=TRUE); k<-extract(a,as.matrix(s[,1:2]))[,1]; i<-is.finite(k)&k> -9000; cat(v,"new vs stack: median ratio",round(median(s[i,3]/k[i],na.rm=TRUE),3),"r",round(cor(s[i,3],k[i]),3),"\n")}
 for(w in c(5,21,61)) x<-focal(x,w,"mean",na.policy="only",na.rm=TRUE); writeRaster(x,paste0("agg/",g,"_",v,"_0_5_fill.tif"),overwrite=TRUE,gdal="COMPRESS=DEFLATE") }; 1},mc.cores=6); print(unlist(r)); cat("H2S_DONE\n")
R
