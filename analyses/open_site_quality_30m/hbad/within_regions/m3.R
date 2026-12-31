x<-readLines("/fs/scratch/PUOM0008/crsfaaron/rt_mort_20261231/m2.R"); eval(parse(text=x[1:4])); 
for(k in 1:5) for(s in c(FALSE,TRUE)){ j<-which(z$job$k==k&z$job$noX==s); r<-sim(z$J[[j]]$p,D[fold==k]); v<-if(s)c("h0","g0","n0") else c("h","g","n"); D[fold==k,(v):=.(r$h,r$g,r$n)] }
ec<-readRDS("rt3/stress/eco.rds"); D[ec,on="sid",eco:=i.eco]; D[,L2:=sub("^([0-9]+\\.[0-9]+)\\..*","\\1",eco)]; D<-D[!is.na(eco)]
# errors after the mean ratio error of each level III ecoregion is taken out of both models
g<-function(o,p){ d<-D[[o]]-D[[p]]; d-ave(d,D$eco) }
L<-list(height=c("H2","h","h0"),`basal area`=c("G2","g","g0"),stems=c("N2","n","n0")); R<-rbindlist(lapply(names(L),function(n){ v<-L[[n]]; a<-100*bb((D[[v[1]]]-D[[v[2]]])^2,(D[[v[1]]]-D[[v[3]]])^2,D$blk); b<-100*bb(g(v[1],v[2])^2,g(v[1],v[3])^2,D$blk); u<-D[,.(ch=100*(sum((get(v[1])-get(v[2]))^2)/sum((get(v[1])-get(v[3]))^2)-1),n=.N),by=L2][n>=1000]; data.table(state=n,overall=a[1],lo=a[2],hi=a[3],within_eco=b[1],wlo=b[2],whi=b[3],regions_better=sum(u$ch<0),regions=nrow(u)) })); fwrite(R,paste0(O,"projection_site_gain.csv")); print(R,digits=3); cat("M3_DONE\n")
