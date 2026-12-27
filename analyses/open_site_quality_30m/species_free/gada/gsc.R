source("hx.R"); MA<-readRDS("sf/gada/M_ALLS.rds"); P<-list(); P$ALLSL<-rfcv(function(tr){ k<-setdiff(1:5,unique(PP$S[match(tr,sid),fold])); stopifnot(length(k)==1); MA[[k]]$g[,.(sid,val=log(pmax(val,.02)),r)] }); saveRDS(P$ALLSL,"sf/gada/P_ALLSL.rds"); for(n in c("G0","G2","G4")) P[[paste0(n,"X")]]<-readRDS(paste0("sf/gada/P_",n,".rds"))$X
R<-score(P,"sf/gada/score3"); cat("GS_DONE\n")
