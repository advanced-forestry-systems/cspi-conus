# why the interior West is ranked low: map error or the fitted site values themselves? exploratory, after the result
source("hx.R"); O<-"sf/ra_bench/"; S<-readRDS(paste0(O,"S.rds")); Z<-readRDS("sf/yield_pairs.rds"); P<-readRDS("sf/P_J.rds")$J1
S[P,on="sid",`:=`(val=i.val,r=i.r)]; h<-PP$tp[,.(hg=mean(y)),by=.(site,y1,yrs)]; Z[h,on=c("site","y1","yrs"),hg:=i.hg]
Z[,`:=`(lB=log(B1),lH=log(H1),lR=log(RD1),bio=log(pmax(gb,.1)))]; Z[,w:=1/.N,by=site]
for(v in c("hg","bio")){ q<-Z[is.finite(get(v))]; q[,Y:=get(v)]; m<-bam(Y~s(lB,k=8)+s(lH,k=8)+s(lR,k=8)+s(yrs,k=5),data=q,weights=w,discrete=TRUE,nthreads=NT); q[,e:=residuals(m,type="response")]; g<-q[,.(e=mean(e)),by=site]; S[,(paste0("o_",v)):=g$e[match(S$site,g$site)]] }
s<-Z[,.(B=median(B1),H=median(H1),RD=median(RD1),hg=mean(hg,na.rm=TRUE),gb=mean(gb)),by=site]
q<-merge(S[cn=="US"&!is.na(L3)&is.finite(val)&is.finite(o_hg)&is.finite(o_bio)&is.finite(J1)],s,by="site")
r<-q[,.(n=.N,J1=mean(J1),val=weighted.mean(val,r),o_hg=mean(o_hg),o_bio=mean(o_bio),B=median(B),H=median(H),RD=median(RD),hg=mean(hg),gb=mean(gb)),by=L3][n>=50]
z<-function(x)(x-mean(x))/sd(x); r[,obs:=z(o_hg)+z(o_bio)]; for(n in c("J1","val","obs","hg","gb")) set(r,j=paste0("k_",n),value=frank(-r[[n]]))
cc<-function(a,b) round(cor(r[[a]],r[[b]],method="spearman"),2)
cat("regions",nrow(r),"rank correlation: map with observed",cc("J1","obs"),"fitted site value with observed",cc("val","obs"),"map with fitted",cc("J1","val"),"\n"); fwrite(r,paste0(O,"disagree_ecoregions.csv"))
print(r[order(k_obs-k_J1)][L3%in%c(1,2,3,4,5,9,11,15,16,36,39,50,53,62,84,29,65),.(L3,n,B=round(B),H=round(H,1),RD=round(RD,2),hg=round(hg,2),gb=round(gb,2),k_hg,k_gb,k_obs,k_val,k_J1)]); cat("A4_DONE\n")
