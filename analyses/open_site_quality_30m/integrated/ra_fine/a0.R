# base table for this track: site values, held-out map, period values. FORM=J needs five folds in M_J.rds
FORM<-Sys.getenv("FORM","J"); O<-"sf/ra_fine/"; L<-readLines("j1.R"); i<-grep("^# choice of w",L); eval(parse(text=L[1:(i-1)])); W<-readRDS("sf/j_w.rds"); w1<-W$w1
if(FORM=="J"){ M<-readRDS("sf/M_J.rds"); stopifnot(length(M)==5); V<-lapply(M,function(m) m$J1[,.(sid=id,val=X,r)]); x<-M[[1]]$x } else { V<-lapply(readRDS("sf/M_BX.rds"),function(m) m$val[,.(sid=id,val=X,r)]); x<-W$J[[as.character(w1)]] }
saveRDS(V,paste0(O,"V_",FORM,".rds"))
fo<-function(tr) setdiff(1:5,unique(PP$S[match(tr,sid),fold])); P<-rfcv(function(tr) V[[fo(tr)]][r>0])
v1<-vv(1); A[,per:=match(y1,sort(unique(y1[ty==1L]))),by=sid]
sw<-function(i,flat=9){ z<-A[i]; o<-off(z$sid); it<-exp(-2*x[["lt"]])/flat; s<-if(FORM=="J") gs2(x,z,o,wgt(x,z,v1[i],w1),it) else { j<-z$ty==1L; z<-z[j]; o<-off(z$sid); m<-MB[[1]]; gs(m$th,FB,z,o,1/v1[i][j]/m$s^2,rep(0,length(o)-1),1/m$tau^2/flat,1) }; data.table(sid=z$sid[o[-1]],X=s[[1]],pv=s[[2]]) }
Q<-rbindlist(lapply(1:4,function(k) sw(A$per%in%k)[,per:=k])); st<-unique(A[ty==1L&!is.na(per),.(sid,per,lRD=bal_d,B=h*10,yrs,y1,gb=y*10)],by=c("sid","per")); Q<-merge(Q,st,by=c("sid","per")); Q[,np:=.N,by=sid]
B0<-merge(PP$S[,.(sid,site,cn,prov,src,lat,lon,fold,blk)],P,by="sid"); aw<-sw(rep(TRUE,nrow(A))); B0[aw,on="sid",`:=`(Xw=i.X,pvw=i.pv)]; dm<-unique(Z[order(-y2),.(sid,dom)],by="sid"); B0[dm,on="sid",dom:=i.dom]; B0[,acc:=src%in%c("QC_PSP","NB_CLI","NL_PSP","NFM_GP","YT_PSP")]; B0[,grp:=fifelse(acc,"CA exact",fifelse(cn=="CA","BC fuzzed","US fuzzed"))]
B0[,`:=`(c2=blk,c05=paste(floor(lat*2),floor(lon*2)),c01=paste(floor(lat*10),floor(lon*10)))]; saveRDS(list(B=B0,Q=Q,x=x,w1=w1,FORM=FORM),paste0(O,"base_",FORM,".rds"))
print(B0[is.finite(val)&r>0,.(sites=.N,cells2=uniqueN(c2),mean_r=round(mean(r),3),R2=round(1-sum(r*(val-p)^2)/sum(r*(val-weighted.mean(val,r))^2),3)),by=grp]); print(Q[B0,on="sid",nomatch=0L][,.(sites=uniqueN(sid),with3=uniqueN(sid[per==3])),by=grp]); cat("A0_DONE",FORM,"\n")
