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
cv<-function(f,d,oobonly=FALSE){y<-d[[all.vars(f)[1]]]; m0<-ranger(f,d,num.trees=300,num.threads=8,seed=1); if(oobonly) return(c(m0$r.squared,NA,NA)); p<-numeric(nrow(d)); for(k in 1:5){t<-d$sb!=k; p[!t]<-predict(ranger(f,d[t],num.trees=300,num.threads=8,seed=1),d[!t])$predictions}; c(m0$r.squared,1-sum((y-p)^2)/sum((y-mean(y))^2),sqrt(mean((y-p)^2)))}
t1<-rbindlist(lapply(m,function(v){f<-as.formula(paste(v,"~",paste(setdiff(m,v),collapse="+"))); q<-cv(f,C); data.table(target=v,n=nrow(C),oob=q[1],r2_block=q[2],rmse_block=q[3],sd=sd(C[[v]]),lm_r2=summary(lm(f,C))$r.squared)})); fwrite(t1,"aud_t1.csv"); print(t1)
ci<-function(d,x,y,B=500){d<-d[is.finite(get(x))&is.finite(get(y))]; if(nrow(d)<100) return(NULL); s<-d[,.(n=.N,sx=sum(get(x)),sy=sum(get(y)),xx=sum(get(x)^2),yy=sum(get(y)^2),xy=sum(get(x)*get(y))),by=b]; M<-as.matrix(s[,-1]); rr<-function(z)(z[6]-z[2]*z[3]/z[1])/sqrt((z[4]-z[2]^2/z[1])*(z[5]-z[3]^2/z[1])); bs<-replicate(B,rr(colSums(M[sample(nrow(M),replace=TRUE),,drop=FALSE]))); data.table(x=x,y=y,n=nrow(d),blocks=nrow(M),r=rr(colSums(M)),lo=quantile(bs,.025,na.rm=TRUE),hi=quantile(bs,.975,na.rm=TRUE))}
M5<-c(m,"si"); g<-CJ(i=1:5,j=1:5)[i<j]; t2<-rbindlist(lapply(seq_len(nrow(g)),function(k) ci(C,M5[g$i[k]],M5[g$j[k]]))); fwrite(t2,"aud_t2.csv"); print(t2)
k<-0.025; C[,si50:=si*(1-exp(-k*50))/(1-exp(-k*SIBASE))]
t2a<-rbindlist(c(lapply(c(50,80,100),function(s) rbind(ci(C[SIBASE==s],"si","esi"),ci(C[SIBASE==s],"si","bgi"))[,stratum:=as.character(s)]),list(rbind(ci(C[SIBASE%in%c(50,80,100)],"si50","esi"),ci(C[SIBASE%in%c(50,80,100)],"si50","bgi"))[,stratum:="projected"])),fill=TRUE); fwrite(t2a,"aud_t2a.csv"); print(t2a)
C[,region:=fifelse(LON< -100,"West","East")]; str<-function(by,mn=100){u<-C[!is.na(get(by)),.N,by=by][N>=mn][[by]]; rbindlist(lapply(u,function(z) rbind(ci(C[get(by)==z],"esi","bgi"),ci(C[get(by)==z],"asym","npp"))[,`:=`(by=by,level=as.character(z))]))}
ftg<-function(x) fifelse(x>=400&x<900,floor(x/100)*100,fifelse(x>=900,900,floor(x/20)*20)); C[,ftg:=ftg(FORTYPCD)]; C[,dst:=fifelse(is.na(DSTRBCD1),-1,floor(DSTRBCD1/10)*10)]; C[,age:=cut(STDAGE,c(-1,20,40,60,80,100,150,2000),labels=c("0-20","21-40","41-60","61-80","81-100","101-150",">150"))]
sx<-rbind(str("region"),str("SISP",400),str("ftg"),str("age"),str("dst")); fwrite(sx,"aud_strata.csv"); print(sx[y=="bgi"],nrows=200)
pc<-prcomp(C[,.(esi,bgi,asym)],scale.=TRUE); fwrite(data.table(pc=1:3,share=pc$sdev^2/sum(pc$sdev^2),t(pc$rotation)),"aud_pca.csv"); print(pc); print(pc$sdev^2/3)
D<-R[SITECLCD%in%1:7&is.finite(esi)&is.finite(bgi)&is.finite(asym)&is.finite(cspi)&is.finite(npp)]
fwrite(D[,.(n=.N,esi=mean(esi),bgi=mean(bgi),asym=mean(asym),npp=mean(npp),cspi=mean(cspi),si_ft=mean(SICOND[SICOND>0],na.rm=TRUE)),by=SITECLCD][order(SITECLCD)],"aud_t3.csv"); print(fread("aud_t3.csv"))
fwrite(D[,.(n=.N,esi=mean(esi),bgi=mean(bgi),asym=mean(asym),cspi=mean(cspi)),by=.(region=fifelse(LON< -100,"West","East"),SITECLCD)][order(region,SITECLCD)],"aud_t3_region.csv"); print(fread("aud_t3_region.csv"))
sets<-list(ESI="esi",BGI="bgi",Asym="asym",NPP="npp",CSPI="cspi",ESI_BGI="esi+bgi",ESI_BGI_Asym="esi+bgi+asym",ALL4="esi+bgi+asym+npp",FIA_SI="si"); t3a<-rbindlist(lapply(names(sets),function(z){f<-as.formula(paste("SITECLCD~",sets[[z]])); d<-if(z=="FIA_SI") D[is.finite(si)] else D; q<-cv(f,d); v<-all.vars(f)[-1]; data.table(set=z,n=nrow(d),spearman=if(length(v)==1) cor(d[[v]],d$SITECLCD,method="spearman") else NA_real_,lm_r2=summary(lm(f,d))$r.squared,r2_block=q[2],rmse_block=q[3])})); fwrite(t3a,"aud_t3a.csv"); print(t3a); cat("AUDITED DONE\n")
