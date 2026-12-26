# reference layer in the ALLS slot is G0 (I17) here, so "vsALLS" in the output means vs G0; layer G0X against G1X through ALLS2
source("hx.R"); g<-function(n,w="I17") readRDS(paste0("sf/gada/P_",n,".rds"))[[w]]; a<-PP$O$ALLS; PP$O[,ALLS:=g("G0")$p[match(sid,g("G0")$sid)]]
R<-score(list(G1=g("G1"),G2=g("G2"),G1X=g("G1","X"),G0X=g("G0","X")),"sf/gada/score_vsG0"); cat("GS_DONE\n")
