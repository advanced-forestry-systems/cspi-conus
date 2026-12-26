library(data.table); Z<-readRDS("sf/yield_pairs.rds"); V<-readRDS("h1.rds")$V; Z[V,on=c("site",y1="yr"),`:=`(Hs=i.H,As=i.AGB,RDs=i.RD)]
print(Z[is.finite(Hs),.(n=.N,H1=mean(H1),Hsorted=mean(Hs),cor=cor(H1,Hs),within5pct=mean(abs(H1/Hs-1)<.05),q05=quantile(H1/Hs,.05),q50=median(H1/Hs),q95=quantile(H1/Hs,.95),RDcor=cor(RD1,RDs),Bcor=cor(B1,As)),by=cn])
Q<-readRDS("nbk/eqs.rds"); print(names(Q)); print(summary(Q$EQ$c)); print(readRDS("model4.rds")$v)
