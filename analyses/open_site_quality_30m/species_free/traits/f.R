# shared functions: forms, fit, trait values
source("hx.R"); D<-"sf/traits/"; al<-PP$al; S<-PP$S; vv<-PP$vv
al[,sp:=as.character(SPCD)]
X<-scale(as.matrix(S[,..vv])); X<-X[,apply(X,2,function(v) all(is.finite(v)))]; pc<-prcomp(X)$x[,1:10]; pc<-sweep(pc,2,apply(pc,2,sd),"/"); pn<-paste0("PC",1:10); j<-match(al$sid,S$sid); for(i in 1:10) al[,(pn[i]):=pc[j,i]]
t0<-"y~s(lm,k=8)+bal_d+sba"; t1<-paste0(t0,"+s(WD,k=5)+s(ST,k=5)+SW+ti(lm,WD,k=c(5,4))+ti(lm,ST,k=c(5,4))+SW:lm+ST:bal_d"); t2<-paste0(t1,"+s(HX,k=5)+ti(lm,HX,k=c(5,4))"); t6<-paste0(t2,paste0("+s(",pn,",k=6)",collapse=""))
FM<-list(ALLS=t0,T1=t1,T2=t2,T6=t6)
hxs<-function(tr){ q<-al[sid%in%tr,.(HX=log(quantile(h1,.99)),n=.N,SW=SW[1]),by=SPCD]; g<-q[n>=100,.(m=median(HX)),by=SW]; u<-unique(al[,.(SPCD,SW)]); u[q,on="SPCD",`:=`(HX=i.HX,n=i.n)]; u[g,on="SW",m:=i.m]; u[is.na(n)|n<100,HX:=m]; u[,.(SPCD,HX)] }
fitT<-function(n,tr,h=hxs(tr)){ z<-copy(al); z[h,on="SPCD",HX:=i.HX]; i<-z$sid%in%tr; z[,lm:=lh]; ref<-copy(z); 
 for(it in 1:2){ m<-bam(as.formula(FM[[n]]),family=fam,data=z[i],weights=w/mean(w),method="fREML",discrete=TRUE,nthreads=NT); q<-if(n=="T6"){q<-copy(z); for(v in pn) set(q,j=v,value=mean(pc[S$sid%in%tr,v])); q} else z; z[,p0:=pmax(as.numeric(predict(m,newdata=q,type="response",discrete=TRUE)),.01)]; if(it==1) z[,lm:=log(h1+pmin(p0,1.5)*yrs/2)] }
 z[,e:=pmax(-3,pmin(6,(y-p0)/p0))]; g<-z[,.(n=.N,rel=pmax(.05,pmin(4,sum(y)/sum(p0))),v=var(e)),by=sid]; q<-g[sid%in%tr]; sw<-q[n>1&is.finite(v),weighted.mean(v,n-1)]; b<-q[n>=min(5,quantile(n,.75))]; sb<-max(var(b$rel)-sw*mean(1/b$n),1e-3); k<-sw/sb; mu<-q[,weighted.mean(rel,n/(n+k))]; g[,`:=`(r=n/(n+k),val=mu+n/(n+k)*(rel-mu))]; list(g=g,z=z[,.(sid,SPCD,y1,yrs,y,p0)],m=m,k=k,h=h,dev=summary(m,re.test=FALSE)$dev.expl) }
cur<-function(m,TT){ nd<-data.frame(lm=log(17.3),bal_d=0,sba=5,WD=TT$WD,ST=TT$ST,SW=TT$SW,HX=TT$HX); pmax(as.numeric(predict(m,nd,type="response",discrete=FALSE)),.01) }
tmean<-function(h){ z<-al[,.(sid,SPCD,dbh,WD,ST,SW)]; z[h,on="SPCD",HX:=i.HX]; z[,.(WD=weighted.mean(WD,dbh^2),ST=weighted.mean(ST,dbh^2),SW=weighted.mean(SW,dbh^2),HX=weighted.mean(HX,dbh^2)),by=sid] }
