# scores: hx.R score() unchanged except that the errors are kept
source("hx.R"); D<-"sf/traits/"; lib<-new.env(); eval(parse(text=grep("^sk<-",readLines("lib.R"),value=TRUE)))
L<-grep("^source|^suppress",readLines("hx.R"),invert=TRUE,value=TRUE); L<-L[grep("^score<-",L):length(L)]; n0<-sum(lengths(regmatches(L,gregexpr("E<-lapply(L1,ft);",L,fixed=TRUE)))); stopifnot(n0==2); a<-grep("E<-lapply(L1,ft);",L,fixed=TRUE)
L[a[1]]<-sub("E<-lapply(L1,ft);","E<-lapply(L1,ft); KE[[paste(tt,b,sep='|')]]<<-list(E=c(E,list(base=eb)),g=O$blk,cn=O$cn,sid=O$sid);",L[a[1]],fixed=TRUE); L[a[2]]<-sub("E<-lapply(L1,ft);","E<-lapply(L1,ft); KE[[paste('growth',PV,b,sep='|')]]<<-list(E=c(E,list(base=eb)),g=C$blk,cn=rep('US',nrow(C)));",L[a[2]],fixed=TRUE); KE<-list(); eval(parse(text=L))
Y<-readRDS(paste0(D,"layers.rds")); ar<-c("T1","T2","T4","T4D","T6"); P<-lapply(setNames(ar,ar),function(n) Y[arm==n,.(sid,p)])
score(P,paste0(D,"score"),list("ALLS+T2"=c("ALLS","T2"),"HINC+HREL"=c("HINC","HREL"),"ALLS+HREL"=c("ALLS","HREL"),"ALLS+T6"=c("ALLS","T6"),"T4D+T2"=c("T4D","T2"))); cat("SCORED\n"); saveRDS(KE,paste0(D,"errors.rds"))
Q<-list(c("ALLS+T2","HINC+HREL"),c("T2","HREL"),c("T6","HREL"),c("T4D","HINC"),c("T4","HINC"),c("ALLS+T2","ALLS+HREL"),c("ALLS+T2","ALLS"),c("ALLS+T6","HINC+HREL"),c("T4D+T2","HINC+HREL"),c("T6","ALLS"),c("T4D","T4")); R<-list(); for(t in names(KE)) for(cc in c("US","CA")){ K<-KE[[t]]; i<-K$cn==cc; if(!any(i)) next; for(q in Q){ x<-bb(K$E[[q[1]]][i],K$E[[q[2]]][i],K$g[i]); R[[length(R)+1]]<-data.table(test=t,area=cc,form=q[1],against=q[2],change=x[1],lo=x[2],hi=x[3]) } }
R<-rbindlist(R); fwrite(R,paste0(D,"direct.csv")); print(R[test!="top trees|species unknown"&test!="top trees|species known"],digits=3)
# species share and mapping skill
al<-PP$al; dm<-al[,.N,by=.(sid,SPCD)][order(sid,-N)][!duplicated(sid)]; y4<-readRDS("rt/r4.rds"); O<-PP$O; Y<-rbind(Y[,.(sid,p,val,r,arm)],rbindlist(lapply(c("HGI","INC17","MULT"),function(n) y4[,.(sid,p=get(n),val=get(paste0("y_",n)),r,arm=c(HGI="HGI",INC17="HINC",MULT="HREL")[[n]])]))); r6<-NULL
Y[PP$S,on="sid",cn:=i.cn]; Y[dm,on="sid",sp:=i.SPCD]; Y<-Y[is.finite(val)&is.finite(p)&!is.na(sp)]; ss<-function(v,r,s){ m<-ave(r*v,s,FUN=sum)/ave(r,s,FUN=sum); n<-sum(r)^2/sum(r^2); k<-uniqueN(s); R2<-1-sum(r*(v-m)^2)/sum(r*(v-weighted.mean(v,r))^2); 1-(1-R2)*(n-1)/(n-k) }
z<-Y[,c(sk(val,p,r),.(share_plot=ss(val,r,sp),share_map=ss(p,rep(1,.N),sp),share_plot_minus_map=ss(val-p,r,sp))),by=.(arm,cn)]; print(z,digits=3); fwrite(z,paste0(D,"skill_species_share.csv"))
# top species: mean of plot minus map, relative
cat("C_DONE\n")
