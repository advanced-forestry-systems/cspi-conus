source("hx.R"); Y<-readRDS("sf/traits/layers.rds"); O<-PP$O; al<-PP$al
print(Y[,.(N=.N,u=uniqueN(sid),nap=sum(!is.finite(p)),sdp=sd(p),p01=quantile(p,.01),p50=median(p),p99=quantile(p,.99),max=max(p),sdv=sd(val,na.rm=T),v01=quantile(val,.01,na.rm=T),v50=median(val,na.rm=T),v99=quantile(val,.99,na.rm=T)),by=arm])
w<-dcast(Y,sid~arm,value.var="p"); w<-merge(w,O[,.(sid,HINC,HREL,TOPT,TOPR,A0=ALLS)],by="sid"); print(round(cor(w[,-1],use="pair",method="spearman"),2))
v<-dcast(Y,sid~arm,value.var="val"); ob<-al[,.(yo=mean(y)),by=sid]; v<-merge(v,ob,by="sid"); print(round(cor(v[,-1],use="pair",method="spearman"),2)); f2<-PP$S$fold[match(Y$sid,PP$S$sid)]; print(table(Y$fold==f2))
print(Y[arm%in%c("ALLS","T1","T2","T6"),.(cor=cor(p,val,use="pair")),by=.(arm,fold)])
