source("sf/qr/q1a.R"); source("sf/qr/q1b.R"); S<-PP$S; FF<-list(); CT<-list()
for(k in 1:5){ tr<-S[fold!=k]$sid; R<-run(tr,paste0("fold",k)); FF[[k]]<-list(out=R$out,prm=R$prm); for(f in names(forms)){ z<-R$Z[[forms[[f]][1]]]; i<-which(z$fold==k); CT[[paste(f,k)]]<-data.table(form=f,sid=z$sid[i],cn=z$cn[i],y=z$y[i],w=z$w[i],yrs=z$yrs[i],q=R$tree[[f]]$q[i],TT=R$tree[[f]]$TT[i]) }; rm(R); gc() }
saveRDS(FF,paste0(D,"sitevals.rds")); saveRDS(rbindlist(CT),paste0(D,"treecal.rds"),compress=FALSE); rm(CT); gc(); tick("site values saved")
look<-function(f) function(tr){ k<-setdiff(1:5,unique(S[sid%in%tr]$fold)); stopifnot(length(k)==1); FF[[k]]$out[[f]][,.(sid,val,r)] }
P<-list(); for(f in c("ALLS",names(forms))){ P[[f]]<-rfcv(look(f)); tick(f) }; P$F90<-rfcv(look("ALLS"),quant=.9); P$F50<-rfcv(look("ALLS"),quant=.5); saveRDS(P,paste0(D,"maps.rds")); tick("maps")
O<-PP$O; g<-function(f) P[[f]]$p[match(O$sid,P[[f]]$sid)]; cat("harness check, my ALLS map vs PP$O$ALLS: r, mean abs diff",cor(g("ALLS"),O$ALLS,use="c"),mean(abs(g("ALLS")-O$ALLS),na.rm=TRUE),"\n")
ff<-c("Q90","Q75","Q50","QT90","F90","F50"); print(data.table(form=ff,rho_with_ALLS_map=sapply(ff,function(f) cor(g(f),O$ALLS,use="c",method="spearman"))))
score(P[ff],paste0(D,"score"),pairs=list("Q90+ALLS"=c("Q90","ALLS"),"Q50+ALLS"=c("Q50","ALLS"),"F90+ALLS"=c("F90","ALLS"))); tick("Q1_DONE")
