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

f4<-function(x) sprintf("%.4f",x); R[,key:=paste0(f4(LAT),"_",f4(LON))]; V7<-file.path(S,"cspi_v7"); C<-R[complete.cases(R[,..m])]
kk<-function(la,lo) paste0(f4(la),"_",f4(lo))
# 2b SSURGO: soil map unit site index is a property of the location
e<-unique(fread(file.path(V7,"multidim_v4/E3c_plt_with_ssurgo_fixed.csv"),select=c("LAT","LON","ssurgo_si_m"))[is.finite(ssurgo_si_m)]); e[,key:=kk(LAT,LON)]; e<-e[,.(ssi=mean(ssurgo_si_m)),by=key]; X<-merge(C,e,by="key"); cat("ssurgo matched",nrow(X),"of keys",nrow(e),"\n"); allk<-kk(pl$LAT,pl$LON); cat("DIAG ssurgo keys in PLOT",mean(e$key%in%allk)," in R non-training",mean(e$key%in%R$key),"\n"); mo0<-unique(fread(file.path(V7,"rs_mod17_extract.csv"),select=c("LAT","LON"))); ko<-unique(kk(mo0$LAT,mo0$LON)); cat("DIAG mod17 keys",length(ko)," in PLOT",mean(ko%in%allk)," in R",mean(ko%in%R$key),"\n")
X[,region:=fifelse(LON< -100,"West","East")]; w<-function(D,l){z<-rbindlist(lapply(c("esi","bgi","asym","npp","cspi","si"),function(v) ci(D,"ssi",v))); if(nrow(z)) z[,set:=l]; z}; if(nrow(X)>200) {t2b<-rbind(w(X,"Pooled"),w(X[region=="East"],"East"),w(X[region=="West"],"West")); fwrite(t2b,"aud_t2b.csv"); print(t2b)}
# 2c GADA
g<-fread(file.path(V7,"multidim_v4/G1_si_gada_per_plot.csv")); setnames(g,"plot_key","key"); g[,c("a","o"):=tstrsplit(key,"_",type.convert=TRUE)]; g[,key:=kk(a,o)]; Y<-merge(C,g[,.(gsi=mean(SI_gada_plot)),by=key],by="key"); cat("gada matched",nrow(Y),"of",nrow(g),"\n"); Y[,region:=fifelse(LON< -100,"West","East")]
w2<-function(D,l){z<-rbindlist(lapply(c("esi","bgi","asym","npp","cspi","si"),function(v) ci(D,"gsi",v))); if(nrow(z)) z[,set:=l]; z}; if(nrow(Y)>200) {t2c<-rbind(w2(Y,"Pooled"),w2(Y[region=="East"],"East"),w2(Y[region=="West"],"West")); fwrite(t2c,"aud_t2c.csv"); print(t2c)}
# parent material, extracted from the released 30 m raster
pr<-rast(file.path(V7,"multidim_v6_geol/parent_material_30m_CONUS_4326.tif")); pt<-vect(C[,.(LON,LAT)],geom=c("LON","LAT"),crs="EPSG:4326"); C[,pm:=as.integer(as.character(extract(pr,project(pt,crs(pr)),ID=FALSE)[[1]]))]
nm<-c("Residuum","Alluvial","Marine","Glacial","Colluvium","Eolian","Other","Organic","Volcanic","Lacustrine"); C[,pmc:=nm[pm]]; print(C[,.N,by=pmc])
pmt<-rbindlist(lapply(nm,function(z){D<-C[pmc==z]; if(nrow(D)<100) return(NULL); q<-ci(D,"esi","bgi"); D[,.(pm=z,n=.N,west=mean(LON< -100),esi=mean(esi),bgi=mean(bgi),asym=mean(asym),npp=mean(npp),sitecl=mean(SITECLCD[SITECLCD%in%1:7]),r=q$r,lo=q$lo,hi=q$hi)]})); fwrite(pmt,"aud_pm.csv"); print(pmt)
# satellite comparison
mo<-unique(fread(file.path(V7,"rs_mod17_extract.csv"),select=c("LAT","LON","gpp_mean","npp_mean"))); mo[,key:=kk(LAT,LON)]; mo<-mo[,.(gpp=mean(gpp_mean),npm=mean(npp_mean)),by=key]
s2<-unique(fread(file.path(V7,"rs_s2_extract.csv"),select=c("LAT","LON","ndvi","evi","ndre","s2rep","cire"))); s2[,key:=kk(LAT,LON)]; s2<-s2[,lapply(.SD,mean),by=key,.SDcols=c("ndvi","evi","ndre","s2rep","cire")]
Z<-merge(merge(C,mo,by="key"),s2,by="key",all.x=TRUE); lf<-rast(file.path(S,"sae-aux/landfire/LF2023_CH_CONUS.tif")); C[,ch:=suppressWarnings(as.numeric(as.character(extract(lf,project(pt,crs(lf)),ID=FALSE)[[1]])))]; Z<-merge(Z,C[,.(CN,ch)],by="CN"); cat("satellite matched",nrow(Z),"\n"); Z[,region:=fifelse(LON< -100,"West","East")]
rs<-c("gpp","npm","ndvi","evi","ndre","s2rep","cire"); z1<-rbindlist(lapply(c("Pooled","East","West"),function(g0){D<-if(g0=="Pooled") Z else Z[region==g0]; rbindlist(lapply(c("esi","bgi"),function(a) rbindlist(lapply(rs,function(b0) ci(D,a,b0)))))[,set:=g0]}),fill=TRUE); fwrite(z1,"aud_rs.csv"); print(z1,nrows=100)
pc<-function(D,a,y,k){v<-complete.cases(D[,c(a,y,k),with=FALSE]); D<-D[v]; cor(resid(lm(D[[a]]~D[[k]])),resid(lm(D[[y]]~D[[k]])))}; part<-rbindlist(lapply(c("Pooled","East","West"),function(g0){D<-if(g0=="Pooled") Z else Z[region==g0]; data.table(set=g0,bgi_gpp_given_esi=pc(D,"bgi","gpp","esi"),bgi_npp_given_esi=pc(D,"bgi","npm","esi"),esi_gpp_given_bgi=pc(D,"esi","gpp","bgi"),esi_npp_given_bgi=pc(D,"esi","npm","bgi"))})); fwrite(part,"aud_rs_partial.csv"); print(part)
print(summary(C$ch)); H<-C[is.finite(ch)&ch>0]; hh<-data.table(n=nrow(H),esi=summary(lm(ch~esi,H))$adj.r.squared,bgi=summary(lm(ch~bgi,H))$adj.r.squared,three=summary(lm(ch~esi+bgi+asym,H))$adj.r.squared,max_ch=max(H$ch)); fwrite(hh,"aud_ch.csv"); print(hh); cat("REST DONE\n")
