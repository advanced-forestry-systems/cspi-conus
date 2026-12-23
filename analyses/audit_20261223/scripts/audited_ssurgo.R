# Audited manuscript tables, 2026-12-23. One row per CONUS FIA plot (latest forested visit since 2000, dominant condition), plots carrying no ESI training site tree.
# Rebuilds Tables 1, 2, 2a, 3, 3a, sections 3.2 to 3.4, 3.7 and the age, forest type and disturbance strata. MODIS NPP (the paper's stated comparator) extracted here.
# Correlation intervals: 500-draw bootstrap of 2 degree blocks. Aggregate output only.
set.seed(20261223); suppressWarnings(suppressMessages({library(data.table);library(ranger);library(terra)}))
W<-"/fs/scratch/PUOM0008/crsfaaron/rs_validation/stress_20261223"; S<-"/fs/scratch/PUOM0008/crsfaaron"; setwd(W)
R<-fread("plt_reextract_nocoords.csv",colClasses=list(character="CN")); R[,in_train:=NULL]; R[,npp_v:=NULL]
tr<-readRDS(file.path(S,"cspi_v7/cspi_v7_train.rds")); library(bit64); ids<-unique(as.character(tr$ID))
st<-unique(fread("/users/PUOM0008/crsfaaron/FIA/ENTIRE_SITETREE.csv",select=c("CN","STATECD","UNITCD","COUNTYCD","PLOT"),colClasses=list(character="CN")))
R<-merge(R,unique(st[CN%in%ids,.(STATECD,UNITCD,COUNTYCD,PLOT)])[,tn:=TRUE],by=c("STATECD","UNITCD","COUNTYCD","PLOT"),all.x=TRUE); R<-R[is.na(tn)]
pl<-fread("/users/PUOM0008/crsfaaron/FIA/ENTIRE_PLOT.csv",select=c("CN","LAT","LON"),colClasses=list(character="CN")); R<-merge(R,pl[!duplicated(CN)],by="CN")
r<-rast(file.path(S,"na30/conus_recovered/mod17a3hgf_npp_mean_2017_2023.tif")); R[,npp:=extract(r,project(vect(R[,.(LON,LAT)],geom=c("LON","LAT"),crs="EPSG:4326"),crs(r)))[,2]]; print(summary(R$npp))
R[,b:=paste(floor(LAT/2),floor(LON/2))]; setnames(R,c("bgi_v","asym_v"),c("bgi","asym")); m<-c("esi","bgi","asym","npp"); R[,si:=fifelse(SICOND>0,SICOND*0.3048,NA_real_)]
C<-R[complete.cases(R[,..m])]; cat("plots",nrow(R),"four measures",nrow(C),"\n")
ci<-function(d,x,y,B=500){d<-d[is.finite(get(x))&is.finite(get(y))]; if(nrow(d)<100) return(NULL); s<-d[,.(n=.N,sx=sum(get(x)),sy=sum(get(y)),xx=sum(get(x)^2),yy=sum(get(y)^2),xy=sum(get(x)*get(y))),by=b]; M<-as.matrix(s[,-1]); rr<-function(z)(z[6]-z[2]*z[3]/z[1])/sqrt((z[4]-z[2]^2/z[1])*(z[5]-z[3]^2/z[1])); bs<-replicate(B,rr(colSums(M[sample(nrow(M),replace=TRUE),,drop=FALSE]))); data.table(x=x,y=y,n=nrow(d),blocks=nrow(M),r=rr(colSums(M)),lo=quantile(bs,.025,na.rm=TRUE),hi=quantile(bs,.975,na.rm=TRUE))}

V7<-file.path(S,"cspi_v7"); C<-R[complete.cases(R[,..m])]; C[,region:=fifelse(LON< -100,"West","East")]
e<-fread(file.path(V7,"multidim_v4/E3c_plt_with_ssurgo_fixed.csv"),select=c("mukey","ssurgo_si_m"))[is.finite(ssurgo_si_m)&is.finite(mukey)]; e<-e[,.(ssi=mean(ssurgo_si_m),sdv=sd(ssurgo_si_m)),by=mukey]; cat("mukeys with SI",nrow(e)," max within-mukey sd",max(e$sdv,na.rm=TRUE),"\n")
mr<-rast(file.path(S,"FIA/asym_agb_analysis/environmental_data/gssurgo/mukey_raster.tif")); C[,mukey:=as.integer(as.character(extract(mr,project(vect(C[,.(LON,LAT)],geom=c("LON","LAT"),crs="EPSG:4326"),crs(mr)),ID=FALSE)[[1]]))]
cat("plots with mukey",sum(is.finite(C$mukey)),"\n"); X<-merge(C,e[,.(mukey,ssi)],by="mukey"); cat("ssurgo matched",nrow(X),"\n"); print(X[,.N,by=region])
w<-function(D,l){z<-rbindlist(lapply(c("esi","bgi","asym","npp","cspi","si"),function(v) ci(D,"ssi",v))); if(nrow(z)) z[,set:=l]; z}
t2b<-rbind(w(X,"Pooled"),w(X[region=="East"],"East"),w(X[region=="West"],"West")); fwrite(t2b,"aud_t2b.csv"); print(t2b); cat("SSURGO DONE\n")
