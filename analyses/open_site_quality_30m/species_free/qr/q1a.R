suppressMessages(library(quantreg)); library(splines); source("hx.R"); D<-"sf/qr/"; t0<-Sys.time(); tick<-function(...) cat(...,round(as.numeric(difftime(Sys.time(),t0,units="mins")),1),"min\n")
fm<-list(TOPS=y~s(lm,k=8),ALLS=y~s(lm,k=8)+bal_d+sba); dt<-list(TOPS=PP$tp,ALLS=PP$al); L<-readLines("r6.R"); eval(parse(text=L[grep("^fit1<-function",L):(grep("^O<-readRDS",L)-1)]))
stopifnot(all(PP$S$fold[match(PP$al$sid,PP$S$sid)]==PP$al$fold))
forms<-list(Q90=c("ALLS",.9),Q75=c("ALLS",.75),Q50=c("ALLS",.5),QT90=c("TOPS",.9))
# type 8 quantile by group; x sorted within groups, st start offset, n size
q8<-function(x,st,n,tau){ h<-n*tau+(tau+1)/3; j<-floor(h); g<-h-j; lo<-pmin(pmax(j,1),n); hi<-pmin(pmax(j+1,1),n); (1-g)*x[st+lo]+g*x[st+hi] }
gq<-function(id,x,tau){ o<-order(id,x); r<-rle(id[o]); n<-r$lengths; data.table(sid=r$values,n=n,c=q8(x[o],cumsum(n)-n,n,tau)) }
Tz<-function(P,z) exp(approx(P$z,P$t,z,rule=2)$y)
site<-function(P,sid,ra) { g<-gq(sid,ra,P$tau)[n>=5]; g[,raw:=pmax(.05,pmin(4,c/P$b[pmin(n,100)]))]; g }
qv<-function(P,z) pmax(.01,exp(unlist(lapply(split(seq_len(nrow(z)),ceiling(seq_len(nrow(z))/5e5)),function(i) as.numeric(P$X(z[i,.(y=1,lm,bal_d,sba)])%*%P$b0)),use.names=FALSE)))
lmz<-function(n,tr){ f<-fit1(n,tr); z<-dt[[n]][,.(sid,y,h1,yrs,y1,w,bal_d,sba,cn,fold)]; stopifnot(identical(z$sid,f$z$sid)); z[,p0:=f$z$p0]; z[,lm:=log(h1+pmin(p0,1.5)*yrs/2)]; list(z=z,g=f$g,k=f$k) }
