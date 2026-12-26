source("hx.R"); ff<-commandArgs(TRUE); P<-list(); for(n in ff){ q<-readRDS(paste0("sf/gada/P_",n,".rds")); P[[n]]<-q$I17; if(n=="G1"){P$G1X<-q$X; P$G1H50<-q$H50} }
print(sapply(P,function(z) round(cor(z$p,P[[1]]$p[match(z$sid,P[[1]]$sid)],method="spearman",use="c"),3))); print(sapply(P,function(z) summary(z$p)))
pr<-list()
R<-score(P,"sf/gada/score2",pr); cat("GS_DONE\n")
