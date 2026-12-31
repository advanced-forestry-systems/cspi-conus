H='/fs/scratch/PUOM0008/crsfaaron/hbad_20261228/'
def rep(s,a,b,n=1):
    assert s.count(a)==n,(a,s.count(a)); return s.replace(a,b)
s=open(H+'j1h.R').read()
s=rep(s,'bal_d=log(RD1),s2=0,y1,ty=1L','bal_d=log(RD1),s2=eval(parse(text=readLines("'+H+'rt_term.txt"))),y1,ty=1L')
s=rep(s,'x[["b1b"]],0,x[["lam"]]','x[["b1b"]],x[["b2b"]],x[["lam"]]')
s=rep(s,'sh=-3,sb=-3)','sh=-3,sb=-3,b2b=-2)'); s=rep(s,'sh=3,sb=3)','sh=3,sb=3,b2b=3)')
s=rep(s,'log(g$s),log(b$s)),names(lo))','log(g$s),log(b$s),0),names(lo))'); s=rep(s,'sc<-c(.2,.2,.1,.05,.05,.2,.2,.1,.05,.1,.1,.1,.1)','sc<-c(.2,.2,.1,.05,.05,.2,.2,.1,.05,.1,.1,.1,.1,.05)')
s=rep(s,'W<-c(.3,.1,.03)','W<-c(.1)')
for a,b in (('j_repeat.csv','j2_repeat.csv'),('j_w.rds','j2_w.rds'),('M_J.rds','M_J2.rds'),('P_J.rds','P_J2.rds')): s=rep(s,H+a,H+b)
open(H+'j2h.R','w').write(s)
