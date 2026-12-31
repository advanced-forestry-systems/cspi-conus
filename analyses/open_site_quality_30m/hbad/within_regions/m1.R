source("hx.R"); H<-"/fs/scratch/PUOM0008/crsfaaron/hbad_20261228/"; O<-"/fs/scratch/PUOM0008/crsfaaron/rt_mort_20261231/"; P<-readRDS("sf/P_J.rds")$J1; rs<-fread("/fs/scratch/PUOM0008/crsfaaron/nsbe_g2d/REF_SPECIES_FIADB.csv",select=c("SPCD","GENUS")); set.seed(3)
S<-as.data.table(readRDS("isp_sites6b.rds"))[,.(sid,MAT,MAP,CMD)]; ec<-readRDS("rt3/stress/eco.rds")
D<-merge(readRDS(paste0(H,"pairs.rds"))[,!"cn"],PP$S[,.(sid,site,fold,blk,cn)],by="site"); D[P,on="sid",X:=i.p]; ag<-readRDS("sf/age.rds"); cat("age columns",names(ag),"\n"); D[ag,on="site",pl:=i.planted]; if("age"%in%names(ag)) D[ag,on="site",age:=i.age]
D[S,on="sid",`:=`(MAT=i.MAT,MAP=i.MAP,CMD=i.CMD)]; D[ec,on="sid",eco:=i.eco]; D[,st:=sub("^US ([0-9]+) .*","\\1",site)]
D<-D[cn=="US"&cut%in%0&dist%in%0&is.finite(X)&RD1>.02&dq>2.5&Ns<=N1*1.0001&is.finite(MAT)&!is.na(eco)&is.finite(H1)]; D[,`:=`(dead=pmin(pmax(1-Ns/N1,0),1),deadG=pmin(pmax(1-Gs/G1,0),1),lR=log(RD1),ld=log(dq/25.4),lt=log(yrs),lH=log(H1),lM=log(MAP),gen=rs$GENUS[match(dom,rs$SPCD)])]; D[,g:=if(.N<1000)"other" else gen,by=gen]; D[,g:=factor(g)]; D[,w:=1/.N,by=site]
D[,eco:=factor(eco)]; D[,st:=factor(st)]; D[,L1:=sub("\\..*","",eco)]; cat("rows",nrow(D),"plots",uniqueN(D$sid),"\n"); print(D[,.(n=uniqueN(sid),dead=weighted.mean(dead/yrs,w)),by=L1][order(-n)])
D[,Xs:=X[sample(.N)],by=eco]; s2<-unique(D$st); D[,fs:=match(st,sample(s2))%%8+1]
R<-list(); one<-function(nm,q,y,a,b,fv="fold"){ q<-copy(q); q[,Y:=q[[y]]]; q[,fk:=q[[fv]]]; e<-function(f){ v<-numeric(nrow(q)); for(k in unique(q$fk)){ i<-q$fk!=k; m<-bam(as.formula(paste("Y~offset(lt)+",f)),family=quasibinomial("cloglog"),data=q[i],weights=w,discrete=TRUE,nthreads=NT,drop.unused.levels=FALSE); v[!i]<-q$w[!i]*(q$Y[!i]-as.numeric(predict(m,q[!i],type="response",discrete=FALSE)))^2 }; v }
 ea<-e(a); eb<-e(b); i<-is.finite(ea)&is.finite(eb); z<-bb(eb[i],ea[i],q$blk[i]); mm<-weighted.mean(q$Y,q$w); tot<-q[i,sum(w*(Y-mm)^2)]; m<-bam(as.formula(paste("Y~offset(lt)+",b)),family=quasibinomial("cloglog"),data=q,weights=w,discrete=TRUE,nthreads=NT); cx<-coef(m)[grep("^X",names(coef(m)))][1]; r<-data.table(test=nm,plots=uniqueN(q$sid),change=100*z[1],lo=100*z[2],hi=100*z[3],r2_without=1-sum(ea[i])/tot,r2_with=1-sum(eb[i])/tot,coefX=cx,rate95_5=exp(cx*diff(quantile(q$X,c(.05,.95))))); print(r); R[[length(R)+1]]<<-r }
b0<-"lR+ld"; cl<-"s(MAT,k=6)+s(lM,k=6)+s(CMD,k=6)"
one("base",D,"dead",b0,paste(b0,"+X"))
one("ecoregion effects",D,"dead",paste(b0,"+s(eco,bs='re')"),paste(b0,"+s(eco,bs='re')+X"))
one("state effects",D,"dead",paste(b0,"+s(st,bs='re')"),paste(b0,"+s(st,bs='re')+X"))
one("whole states held out",D,"dead",b0,paste(b0,"+X"),"fs")
one("climate instead of site",D,"dead",b0,paste(b0,"+",cl))
one("site added to climate",D,"dead",paste(b0,"+",cl),paste(b0,"+",cl,"+X"))
one("top height added",D,"dead",paste(b0,"+s(lH,k=6)"),paste(b0,"+s(lH,k=6)+X"))
if("age"%in%names(D)){ q<-D[is.finite(age)&age>0&age<400]; q[,la:=log(age)]; one("stand age added",q,"dead",paste(b0,"+s(la,k=6)"),paste(b0,"+s(la,k=6)+X")) }
one("East (level I 5, 8, 15)",D[L1%in%c("5","8","15")],"dead",b0,paste(b0,"+X")); one("West and plains (other)",D[!L1%in%c("5","8","15")],"dead",b0,paste(b0,"+X"))
one("basal area loss",D[is.finite(deadG)],"deadG",b0,paste(b0,"+X"))
f<-paste(b0,"+",cl,"+s(lH,k=6)+s(g,bs='re')+s(eco,bs='re')"); one("genus, ecoregion, height, climate",D,"dead",f,paste(f,"+X"))
one("placebo, shuffled in ecoregion",D,"dead",paste(b0,"+s(eco,bs='re')"),paste(b0,"+s(eco,bs='re')+Xs"))
R<-rbindlist(R); fwrite(R,paste0(O,"mortality_stress.csv")); print(R,digits=3)
# raw check without a model: yearly stem loss by site third inside RD class, and inside ecoregion
D[,xe:=X-median(X),by=eco]; D[,`:=`(t3=cut(X,quantile(X,0:3/3),1:3,include.lowest=TRUE),e3=cut(xe,quantile(xe,0:3/3),1:3,include.lowest=TRUE),rc=cut(RD1,c(0,.25,.5,.75,3)))]; an<-function(q) q[,1-(1-weighted.mean(dead,w))^(1/weighted.mean(yrs,w))]
a<-D[,.(plots=uniqueN(sid),loss=100*an(.SD)),by=.(rc,t3)]; b<-D[,.(plots=uniqueN(sid),loss=100*an(.SD)),by=.(rc,e3)]; A<-dcast(a,rc~t3,value.var="loss"); B<-dcast(b,rc~e3,value.var="loss"); print(A); print(B); fwrite(rbind(cbind(kind="national thirds",A),cbind(kind="thirds within ecoregion",B)),paste0(O,"mortality_raw.csv")); cat("M1_DONE\n")
