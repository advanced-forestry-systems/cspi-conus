source("sf/gada/gl.R"); set.seed(11); n<-commandArgs(TRUE)[1]; F<-FORMS[[n]]; al<-PP$al; if(!"cn"%in%names(al)) al[PP$S,on="sid",cn:=i.cn]
D<-prepz(PP[[F$d]],F$mid); A<-prepz(al); cat(n,nrow(D),uniqueN(D$sid),"\n")
M<-list(); st<-NULL; for(k in 1:5){ i<-D$fold!=k; V<-varfun(D[i]); v<-vf(V,D); m<-gfit(F,D[i],v[i],st); st<-m$par; m$V<-V; m$val<-solveX(m,F,D,v); M[[k]]<-m; cat("FOLD",k,"th",round(m$th,4),"tau",round(m$tau,4),"s",round(m$s,3),"var",signif(V$cf,3),"\n"); saveRDS(M,paste0("sf/gada/M_",n,".rds")) }
fo<-function(tr) { f<-setdiff(1:5,unique(PP$S[match(tr,sid),fold])); stopifnot(length(f)==1); f }
mk<-function(fn) rfcv(function(tr){ k<-fo(tr); m<-M[[k]]; m$val[r>0,.(sid=id,val=fn(m,F,X),r)] })
P<-list(I17=mk(function(m,F,X) inc(m,F,X)),X=mk(function(m,F,X) X)); if(n=="G1") P$H50<-mk(h50); saveRDS(P,paste0("sf/gada/P_",n,".rds")); cat("GA_DONE\n")
