source("hx.R"); ff<-commandArgs(TRUE); P<-list(); for(n in ff){ q<-readRDS(paste0("sf/gada/P_",n,".rds")); P[[n]]<-q$I17; if(n=="G1"){P$G1X<-q$X; P$G1H50<-q$H50} }
print(sapply(P,function(z) round(cor(z$p,P$G1$p[match(z$sid,P$G1$sid)],method="spearman",use="c"),3))); print(sapply(P,function(z) summary(z$p)))
pr<-list("ALLS+G1"=c("ALLS","G1"),"ALLS+G4"=c("ALLS","G4"),"ALLS+G1T"=c("ALLS","G1T"),"G1+HREL"=c("G1","HREL"),"ALLS+HREL"=c("ALLS","HREL")); pr<-pr[sapply(pr,function(v) all(setdiff(v,c("ALLS","HREL"))%in%names(P)))]
R<-score(P,"sf/gada/score",pr); cat("GS_DONE\n")
