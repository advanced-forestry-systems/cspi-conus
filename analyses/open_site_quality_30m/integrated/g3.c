#include <R.h>
#include <Rinternals.h>
#include <math.h>
#include <omp.h>
/* th: a0,a1,k0,p0,p1,b1,b2 ; base 0 CR 1 Hossfeld 2 Korf ; mid 1 = symmetric about mean height (h is then mean height) */
typedef struct {double A,k,p,ip;} P;
static inline P par(const double*th,double X){P q;X*=th[7]; double la=th[0]+th[1]*X; if(la>7)la=7; if(la<0)la=0; double lk=th[2]+X,lp=th[3]+th[4]*X; if(lp>2.5)lp=2.5; if(lp<-1.5)lp=-1.5; q.A=exp(la);q.k=exp(lk);q.p=exp(lp);q.ip=1/q.p;return q;}
static inline double g(int b,double z,const P*q){ if(b==0) return -log1p(-pow(z,q->ip)); if(b==1) return pow(z/(1-z),q->ip); return pow(-log(z),-q->ip);}
static inline double gi(int b,double t,const P*q){ if(t<=0) return 0; if(b==0) return pow(-expm1(-t),q->p); if(b==1){double u=pow(t,q->p);return u/(1+u);} return exp(-pow(t,-q->p));}
static inline double mu(int b,int mid,double h,double dt,double M,const P*q){ double z=h/q->A; if(z>.999)z=.999; if(z<1e-4)z=1e-4; double t=g(b,z,q),K=q->k*M*dt; if(mid) return q->A*(gi(b,t+K/2,q)-gi(b,t-K/2,q))/dt; return q->A*(gi(b,t+K,q)-z)/dt;}
/* sites: off (n groups+1). returns list(X, V=posterior variance, Q=sum r2/v, fit) ; obj computed in R */
SEXP gs3(SEXP ty_,SEXP th_,SEXP base_,SEXP mid_,SEXP h_,SEXP dt_,SEXP c1_,SEXP c2_,SEXP y_,SEXP iv_,SEXP off_,SEXP X0_,SEXP mo_,SEXP itau2_,SEXP solve_,SEXP nt_){
 int*ty=INTEGER(ty_);double*T0=REAL(th_),*h=REAL(h_),*dt=REAL(dt_),*c1=REAL(c1_),*c2=REAL(c2_),*y=REAL(y_),*iv=REAL(iv_),*X0=REAL(X0_),*mo=REAL(mo_),it2=asReal(itau2_);int b=asInteger(base_),mid=asInteger(mid_),*off=INTEGER(off_),n=length(off_)-1,sv=asInteger(solve_);
 SEXP R=PROTECT(allocVector(VECSXP,5)),Xo=PROTECT(allocVector(REALSXP,n)),Vo=PROTECT(allocVector(REALSXP,n)),Qo=PROTECT(allocVector(REALSXP,n)),Fo=PROTECT(allocVector(REALSXP,length(h_))),It=PROTECT(allocVector(INTSXP,n));
 double*xo=REAL(Xo),*vo=REAL(Vo),*qo=REAL(Qo),*fo=REAL(Fo);int*io=INTEGER(It);
#pragma omp parallel for schedule(dynamic,64) num_threads(asInteger(nt_))
 for(int j=0;j<n;j++){ int s=off[j],e=off[j+1];double x=X0[j],best=1e300,bx=x,step=0;double H=1;int k=0;const double d=1e-4;
  if(!sv){P q[2];for(int a=0;a<2;a++)q[a]=par(T0+8*a,x+mo[j]);double Q=0;for(int i=s;i<e;i++){double m=mu(b,mid,h[i],dt[i],exp(T0[8*ty[i]+5]*c1[i]+T0[8*ty[i]+6]*c2[i]),&q[ty[i]]);fo[i]=m;Q+=(y[i]-m)*(y[i]-m)*iv[i];}xo[j]=x;qo[j]=Q;vo[j]=NA_REAL;io[j]=0;continue;}
  double gq[33],st[8],hb=1e300,hx=0,hH=1,hQ=0;int ns=0,kk=0; for(int c=0;c<33;c++){ double xx=(c-16)*.2; P q[2];for(int a=0;a<2;a++)q[a]=par(T0+8*a,xx+mo[j]);double Q=xx*xx*it2;for(int i=s;i<e;i++){double m=mu(b,mid,h[i],dt[i],exp(T0[8*ty[i]+5]*c1[i]+T0[8*ty[i]+6]*c2[i]),&q[ty[i]]);Q+=(y[i]-m)*(y[i]-m)*iv[i];} gq[c]=Q; }
  for(int c=0;c<33&&ns<8;c++) if((c==0||gq[c]<=gq[c-1])&&(c==32||gq[c]<gq[c+1])) st[ns++]=(c-16)*.2;
  if(!ns) st[ns++]=0;
  for(int u=0;u<ns;u++){ x=bx=st[u]; double Qb=0;
  for(k=0;k<100;k++){ P q[2],qp[2],qm[2];for(int a=0;a<2;a++){q[a]=par(T0+8*a,x+mo[j]);qp[a]=par(T0+8*a,x+mo[j]+d);qm[a]=par(T0+8*a,x+mo[j]-d);}double Q=0,G=0,W=it2;for(int i=s;i<e;i++){double M=exp(T0[8*ty[i]+5]*c1[i]+T0[8*ty[i]+6]*c2[i]),m=mu(b,mid,h[i],dt[i],M,&q[ty[i]]),D=(mu(b,mid,h[i],dt[i],M,&qp[ty[i]])-mu(b,mid,h[i],dt[i],M,&qm[ty[i]]))/(2*d),r=y[i]-m;Q+=r*r*iv[i];G+=D*r*iv[i];W+=D*D*iv[i];}
   double f=Q+x*x*it2; if(k==0||f<=best+1e-10*fabs(best)){best=f;bx=x;H=W;Qb=Q;step=(G-x*it2)/W;if(step>.3)step=.3;if(step<-.3)step=-.3;if(fabs(step)<1e-7)break;x=bx+step;} else {step*=.5;if(fabs(step)<1e-7)break;x=bx+step;} }
  if(best<hb){hb=best;hx=bx;hH=H;hQ=Qb;kk=k;} }
  bx=hx;H=hH;qo[j]=hQ;k=kk; {P q[2];for(int a=0;a<2;a++)q[a]=par(T0+8*a,bx+mo[j]);for(int i=s;i<e;i++)fo[i]=mu(b,mid,h[i],dt[i],exp(T0[8*ty[i]+5]*c1[i]+T0[8*ty[i]+6]*c2[i]),&q[ty[i]]);}
  xo[j]=bx;vo[j]=1/H;io[j]=k; }
 SET_VECTOR_ELT(R,0,Xo);SET_VECTOR_ELT(R,1,Vo);SET_VECTOR_ELT(R,2,Qo);SET_VECTOR_ELT(R,3,Fo);SET_VECTOR_ELT(R,4,It);UNPROTECT(6);return R;}
