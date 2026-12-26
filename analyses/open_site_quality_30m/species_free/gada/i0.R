source("hx.R"); for(n in c("al","tp","vt","O","S")) {cat("\n==",n,"\n"); print(dim(PP[[n]])); print(names(PP[[n]]))}
a<-PP$al; a[PP$S,on="sid",cn:=i.cn]; print(a[,.(trees=.N,sites=uniqueN(sid)),by=cn]); print(summary(a[,.(h1,y,yrs,ba,bal,dbh,nl,w)]))
a[,h2:=h1+y*yrs]; print(a[,.(neg=mean(y<0),small=mean(y<.02),sd=sd(y),m=mean(y),yr=mean(yrs)),by=cn]); print(a[,.(m=mean(y),med=median(y),sd=sd(y),sdD=sd(y*yrs),.N),keyby=.(cn,b=cut(h1,c(0,3,5,8,12,16,20,25,30,40,60,100)))])
print(a[,quantile(h1,c(.5,.9,.99,.999,1)),by=cn]); g<-a[,.(n=.N,np=uniqueN(paste(y1,yrs))),by=.(sid,cn)]; print(g[,as.list(quantile(n,c(.05,.25,.5,.75,.95))),by=cn]); print(g[,.N,keyby=.(cn,np)])
print(PP$S[,.N,keyby=.(cn,fold)]); print(uniqueN(a[,.(sid,SPCD,dbh,h1,y1)])/nrow(a)); if("tid"%in%names(a)) print(1)
