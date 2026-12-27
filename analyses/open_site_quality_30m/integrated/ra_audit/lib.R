suppressMessages({library(data.table);library(parallel)}); NC<-as.integer(Sys.getenv("SLURM_CPUS_ON_NODE","24")); setDTthreads(NC); options(width=180); HD<-"/fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/"; OUT<-paste0(HD,"sf/ra_audit/")
# independent Chapman-Richards difference growth rate
cr<-function(h,dt,lM,A,k,p){ z<-pmin(pmax(h/A,1e-4),.999); A*((1-(1-z^(1/p))*exp(-k*exp(lM)*dt))^p-z)/dt }
gsum<-function(x,o){ cs<-c(0,cumsum(x)); cs[o[-1]+1]-cs[o[-length(o)]+1] }
offs<-function(id) c(0L,cumsum(rle(id)$lengths))
# residual variance: pooled curve and coefficients stored in V
vres<-function(V,h,dt,lR,s2,cn) { th<-V$th; m<-cr(h,dt,th["b1"]*lR+th["b2"]*s2,exp(th["a0"]),exp(th["k0"]),exp(th["p0"])); pmax(V$cf[1,cn]/dt^2+V$cf[2,cn]*pmax(m,.01),.002) }
# posterior mode by grid then golden refinement, single index model; returns mode, curvature variance (numeric), and quadrature mean
post<-function(id,mufun,y,w,tau,gx=seq(-3.5,3.5,.05)){ o<-offs(id); u<-id[o[-1]]; n<-length(u); Q<-sapply(gx,function(x) gsum(w*(y-mufun(rep(x,length(y))))^2,o)+x^2/tau^2); if(n==1) Q<-matrix(Q,1); i<-max.col(-Q,"first"); W<-exp(-.5*(Q-Q[cbind(1:n,i)])); W<-W/rowSums(W); mn<-as.numeric(W%*%gx); sdv<-sqrt(pmax(0,as.numeric(W%*%gx^2)-mn^2)); lo<-gx[pmax(1,i-1)]; hi<-gx[pmin(length(gx),i+1)]; g<-(sqrt(5)-1)/2; f<-function(x) gsum(w*(y-mufun(rep(x,diff(o))))^2,o)+x^2/tau^2; for(it in 1:30){ a<-hi-g*(hi-lo); b<-lo+g*(hi-lo); s<-f(a)<f(b); hi<-ifelse(s,b,hi); lo<-ifelse(s,lo,a) }; data.table(id=u,X=(lo+hi)/2,mean=mn,sd=sdv) }
wcor<-function(a,b,m="spearman") cor(a,b,method=m,use="p")
