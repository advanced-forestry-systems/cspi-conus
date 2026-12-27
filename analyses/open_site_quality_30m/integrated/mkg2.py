s=open('sf/gada/g.c').read()
s=s.replace('SEXP gs(SEXP th_,','SEXP gs2(SEXP ty_,SEXP th_,',1).replace('double*th=REAL(th_)','int*ty=INTEGER(ty_);double*T0=REAL(th_)',1)
s=s.replace('double la=th[0]+th[1]*X;','X*=th[7]; double la=th[0]+th[1]*X;',1)
# parameters for both record types are prepared together
for v,x in (('q','x'),('q','xx'),('q','bx')): s=s.replace(f'P {v}=par(th,{x});',f'P {v}[2];for(int a=0;a<2;a++){v}[a]=par(T0+8*a,{x});')
s=s.replace('P q=par(th,x),qp=par(th,x+d),qm=par(th,x-d);','P q[2],qp[2],qm[2];for(int a=0;a<2;a++){q[a]=par(T0+8*a,x);qp[a]=par(T0+8*a,x+d);qm[a]=par(T0+8*a,x-d);}')
for v in ('q','qp','qm'): s=s.replace(f',&{v})',f',&{v}[ty[i]])')
s=s.replace('exp(th[5]*c1[i]+th[6]*c2[i])','exp(T0[8*ty[i]+5]*c1[i]+T0[8*ty[i]+6]*c2[i])')
b=s.split('SEXP gs2')[1]; assert 'par(th' not in b and 'th[' not in b,b
open('sf/g2.c','w').write(s)
