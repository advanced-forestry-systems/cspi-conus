#include <R.h>
#include <Rinternals.h>
#include <omp.h>
typedef struct {double s; int v,l,r;} N;
/* X: list of numeric columns; off: tree offsets; V,L,Rr ints; S doubles */
SEXP fp(SEXP X,SEXP off,SEXP V,SEXP L,SEXP Rr,SEXP S,SEXP nt){int p=length(X),T=length(off)-1;R_xlen_t n=xlength(VECTOR_ELT(X,0)),m=xlength(S);double**x=(double**)R_alloc(p,sizeof(double*));for(int j=0;j<p;j++)x[j]=REAL(VECTOR_ELT(X,j));N*a=(N*)malloc(m*sizeof(N));for(R_xlen_t i=0;i<m;i++){a[i].s=REAL(S)[i];a[i].v=INTEGER(V)[i];a[i].l=INTEGER(L)[i];a[i].r=INTEGER(Rr)[i];}
int*o=INTEGER(off);SEXP out=PROTECT(allocVector(REALSXP,n));double*y=REAL(out);
#pragma omp parallel num_threads(asInteger(nt))
{double*b=(double*)malloc(4096*p*sizeof(double));
#pragma omp for schedule(dynamic,4)
for(R_xlen_t c=0;c<(n+4095)/4096;c++){R_xlen_t s=c*4096,e=s+4096<n?s+4096:n;int k=e-s;for(int j=0;j<p;j++)for(int i=0;i<k;i++)b[i*p+j]=x[j][s+i];for(int i=0;i<k;i++)y[s+i]=0;for(int t=0;t<T;t++){N*q=a+o[t];for(int i=0;i<k;i++){double*r=b+i*p;N*z=q;while(z->l|z->r)z=q+(r[z->v]<=z->s?z->l:z->r);y[s+i]+=z->s;}}for(int i=0;i<k;i++)y[s+i]/=T;}
free(b);}
free(a);UNPROTECT(1);return out;}
