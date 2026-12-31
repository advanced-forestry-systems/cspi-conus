D='/fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/'; H='/fs/scratch/PUOM0008/crsfaaron/hbad_20261228/'
def rep(s,a,b,n=1):
    assert s.count(a)==n,(a,s.count(a)); return s.replace(a,b)
s=open(D+'b1.R').read()
s=rep(s,'kg=DRYBIO_AG*.45359237','kg=(DIA*2.54)^2*pi/40'); s=rep(s,'Bs=sum(n1*k1)/1000,','Bs=sum(n1*k1)/1000,Ns=sum(n1),',2)
s=rep(s,'C<-g[,.(Bs=mean(Bs),','C<-g[,.(Bs=mean(Bs),Ns=mean(Ns),'); s=rep(s,'t[is.na(kg),kg:=kk]; ','t[is.na(kg),kg:=kk]; t[,kg:=d^2*pi/40]; ')
s=rep(s,'"sf/yield_us_tmp.rds"',f'"{H}us_tmp.rds"'); i=s.index('Z<-Z[Bs>=.5*B1'); s=s[:i]
s+=f'''o<-readRDS("sf/yield_pairs.rds"); z<-Z[,.(site,y1,y2,G1=B1,Gs=Bs,gG=GB/yrs,N1b=N1,Ns)]; cat("duplicates",anyDuplicated(z,by=c("site","y1","y2")),"\\n"); m<-merge(o,unique(z,by=c("site","y1","y2")),by=c("site","y1","y2")); cat("pairs",nrow(o),"matched",nrow(m),"max N difference",max(abs(m$N1-m$N1b)),"\\n"); m<-m[G1>.5&is.finite(gG)&gG> -.5&gG<8]
K<-readRDS("h1.rds"); s0<-K$si[cn=="US"]; s0[,id:=.I]; u<-fread("{H}us_hbad.csv"); u[s0,on="id",site:=i.site]; m[u,on=c("site",y2="yr"),`:=`(cut=i.cut,dist=i.dist)]
print(m[,.(pairs=.N,sites=uniqueN(site),G1=median(G1),gG=median(gG),neg=mean(gG<=0),surv=mean(Ns/N1),cutknown=mean(!is.na(cut)),cut=mean(cut,na.rm=TRUE)),by=cn]); saveRDS(m,"{H}pairs.rds"); cat("H_B1_DONE\\n")
'''
s=rep(s,'x','x',s.count('x')); open(H+'b1h.R','w').write(s)
s=open(D+'b2.R').read(); s=rep(s,'n<-commandArgs(TRUE)[1];','n<-"BX";'); s=rep(s,'"sf/yield_pairs.rds"',f'"{H}pairs.rds"')
a=s.index('sc<-if('); b=s.index('D<-Z[,.(sid'); s=s[:a]+'sc<-1; Y<-c("G1","gG"); '+s[b:]
s=rep(s,'paste0("sf/M_",n,".rds")',f'"{H}M_BG.rds"'); s=rep(s,'paste0("sf/P_",n,".rds")',f'"{H}P_BG.rds"'); open(H+'b2h.R','w').write(s)
s=open(D+'j1.R').read(); s=rep(s,'"sf/yield_pairs.rds"',f'"{H}pairs.rds"'); s=rep(s,'h=B1/10','h=G1'); s=rep(s,'y=gb/10','y=gG'); s=rep(s,'"sf/M_BX.rds"',f'"{H}M_BG.rds"'); s=rep(s,'W<-c(1,.3,.1,.03)','W<-c(.3,.1,.03)')
for x in ('j_repeat.csv','j_w.rds','M_J.rds'): s=rep(s,f'"sf/{x}"',f'"{H}{x}"')
a=s.index(',JH=rfcv('); b=s.index('saveRDS(P,"sf/P_J.rds")'); s=s[:a]+'); '+s[b:]; s=rep(s,'"sf/P_J.rds"',f'"{H}P_J.rds"'); open(H+'j1h.R','w').write(s)
for f in ('b1h.R','b2h.R','j1h.R'):
    import re; t=open(H+f).read(); print(f,[w for w in re.findall(r'(?:saveRDS|fwrite|file\.rename)\([^;]*?"([^"]*)"',t)])
