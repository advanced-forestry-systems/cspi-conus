# US FIA visits with HBAD states, 2-degree fold, cutting and disturbance flags; no coordinates written
suppressMessages(library(data.table)); setDTthreads(2)
D<-"../na_site_open30_20261225/"; F<-"../fia_datamart_20261221/"
K<-readRDS(paste0(D,"h1.rds")); V<-K$V[cn=="US"]; s<-K$si[cn=="US"]; rm(K)
s[,b:=paste(floor(lat/2),floor(lon/2))]; s[,blk:=as.integer(factor(b))]; s[,id:=.I]
st<-sub("_PLOT.csv","",list.files(F,"^[A-Z]{2}_PLOT.csv$")); st<-setdiff(st,c("AK","HI","PR","VI","GU"))
X<-rbindlist(lapply(st,function(k){p<-fread(paste0(F,k,"_PLOT.csv"),select=c("CN","STATECD","UNITCD","COUNTYCD","PLOT","MEASYEAR"),colClasses=list(character="CN"),showProgress=FALSE)
 c<-fread(paste0(F,k,"_COND.csv"),select=c("PLT_CN","TRTCD1","TRTCD2","TRTCD3","DSTRBCD1","STDORGCD","STDAGE","SITECLCD","CONDPROP_UNADJ","COND_STATUS_CD"),colClasses=list(character="PLT_CN"),showProgress=FALSE)[COND_STATUS_CD==1]
 c<-c[,.(cut=as.integer(any(c(TRTCD1,TRTCD2,TRTCD3)%in%c(10,20))),dist=as.integer(any(DSTRBCD1>0,na.rm=TRUE)),pl=as.integer(any(STDORGCD==1,na.rm=TRUE)),age=as.numeric(STDAGE[which.max(CONDPROP_UNADJ)]),scl=as.numeric(SITECLCD[which.max(CONDPROP_UNADJ)])),by=PLT_CN]
 p[c,on=c(CN="PLT_CN"),nomatch=0L][,.(site=paste("US",STATECD,UNITCD,COUNTYCD,PLOT),yr=MEASYEAR,cut,dist,pl,age,scl)]}))
X<-unique(X,by=c("site","yr")); V<-X[V,on=.(site,yr)]; V[s,on="site",`:=`(id=i.id,blk=i.blk)]
V<-V[order(id,yr)]; V[,nv:=.N,by=id]; V<-V[nv>1]
fwrite(V[,.(id,blk,yr,AGB=signif(AGB,6),H=signif(H,6),N=signif(N,6),dq=signif(dq,6),RD=signif(RD,5),cut,dist,pl,age,scl)],"us_hbad.csv.gz"); cat("DONE",nrow(V),uniqueN(V$id),"\n")
