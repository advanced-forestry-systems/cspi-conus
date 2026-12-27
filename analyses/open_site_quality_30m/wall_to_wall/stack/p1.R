suppressMessages({library(terra);library(data.table)}); terraOptions(progress=0); R<-"/fs/scratch/PUOM0008/crsfaaron/na30/fb/rasters/"; HD<-"/fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/"
nn<-function(x,y) sprintf("dem/Copernicus_DSM_COG_10_%s%02d_00_W%03d_00_DEM.tif","N",y,-x)
T<-list(c(-106,39,"conus"),c(-72,44,"conus"),c(-114,48,"conus"),c(-114,49,"canada"),c(-117,52,"canada"),c(-117,61,"canada"))
for(t in T){ x<-as.integer(t[1]); y<-as.integer(t[2]); g<-t[3]; fs<-outer((x-1):(x+1),(y-1):(y+1),nn); fs<-fs[file.exists(fs)]; b<-ext(x-.1,x+1.1,y-.1,y+1.1); td<-tempfile(); dir.create(td)
 set.seed(1); xy<-cbind(runif(30000,x+.01,x+.99),runif(30000,y+.01,y+.99)); S<-sapply(c("elev","slope","aspect"),function(k){z<-extract(rast(paste0(R,g,"_aligned_30m/",k,".tif")),xy)[,1]; z[z< -9000]<-NA; z})
 cat("\n==",g,x,y," stack finite:",round(colMeans(is.finite(S)),3),"\n")
 for(rec in c("vrt14","native1")){ px<-if(rec=="vrt14") c(3.98791913214989859e-04,2.77777777777777778e-04) else rep(1/3600,2); v<-paste0(td,"/",rec,".vrt")
  te<-if(rec=="vrt14"){ o<--141.000277777777768; i0<-floor((x-.1-o)/px[1]); i1<-ceiling((x+1.1-o)/px[1]); j0<-floor((69.000138888888884-(y+1.1))/px[2]); j1<-ceiling((69.000138888888884-(y-.1))/px[2]); c(o+i0*px[1],69.000138888888884-j1*px[2],o+i1*px[1],69.000138888888884-j0*px[2]) } else c(x-.1-px[1]/2,y-.1+px[2]/2,x+1.1-px[1]/2,y+1.1+px[2]/2)
  system(paste("gdalbuildvrt -q -overwrite -srcnodata -32767 -vrtnodata -32767 -te",paste(sprintf("%.15f",te),collapse=" "),"-tr",sprintf("%.18f %.18f",px[1],px[2]),v,paste(fs,collapse=" ")))
  system(paste0("gdaldem slope ",v," ",td,"/s1.tif -s 111120 -compute_edges -q; gdaldem aspect ",v," ",td,"/a1.tif -zero_for_flat -compute_edges -q"))
  d<-rast(v); tr<-terrain(d,c("slope","aspect"),unit="degrees")
  C<-c(d,rast(paste0(td,"/s1.tif")),rast(paste0(td,"/a1.tif")),tr); names(C)<-c("e","s_iso","a_iso","s_true","a_true")
  tp<-rast(ext(x,x+1,y,y+1),nrow=3600,ncol=3600,crs="EPSG:4326")
  for(m in c("bilinear","near")){ Z<-extract(resample(C,tp,m),xy); st<-function(a,b){i<-is.finite(a)&is.finite(b); sprintf("med %.3f mad %.3f r %.4f",median(b[i]-a[i]),median(abs(b[i]-a[i])),cor(a[i],b[i]))}
   ca<-function(a,b){ i<-is.finite(a)&is.finite(b)&S[,"slope"]>3; round(mean(cos((a[i]-b[i])*pi/180)),4)}
   cat(rec,m,"| elev",st(S[,1],Z$e),"| s_iso",st(S[,2],Z$s_iso),"| s_true",st(S[,2],Z$s_true),"| mean cos aspect diff iso",ca(S[,3],Z$a_iso),"true",ca(S[,3],Z$a_true),"\n") } } 
 for(k in c("sand_0_5","soc_0_5","phh2o_0_5")){ a<-extract(rast(paste0(R,g,"_aligned_30m/",k,".tif")),xy)[,1]; a[a< -9000]<-NA; r<-rast(if(g=="conus") paste0(HD,"agg/conus_",sub("_0_5","",k),"_250.tif") else paste0(R,"../../canada_soils_250m/",k,".tif")); for(m in c("simple","bilinear")){ q<-extract(r,xy,method=m)[,1]; i<-is.finite(a)&is.finite(q)&q> -9000; cat(k,m,"share exact",round(mean(abs(a[i]-q[i])<1),3),"r",round(cor(a[i],q[i]),4),"; ") } }; cat("\n") }
# sea, missing DEM and coarse means
for(g in c("conus","canada")){ e<-rast(paste0(HD,"agg/",g,"_elev_90.tif")); cat(g,"elev_90 share NA",global(is.na(e),"mean")[1,1]," share exactly 0",global(e==0,"mean",na.rm=TRUE)[1,1],"\n") }
a<-rast(paste0(HD,"agg/canada_elev_90.tif")); b<-vect(paste0(R,"canada_boundary_ne10m.gpkg")); p<-spatSample(b,60000,"random"); xy<-crds(p); z<-extract(a,xy)[,1]; print(data.table(xy)[,z:=z][!is.na(z)&z==0,.N,by=.(floor(x),floor(y))][N>8][order(-N)][1:40]); print(b); print(vect(paste0(R,"us_conus_boundary_ne10m.gpkg")))
