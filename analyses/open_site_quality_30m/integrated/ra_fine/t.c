#include <R.h>
#include <Rinternals.h>
#include <math.h>
#include <stdlib.h>
typedef struct{double z;int i;}N;
static void push(N*h,int*n,N x){int i=(*n)++;while(i){int p=(i-1)/2;if(h[p].z<=x.z)break;h[i]=h[p];i=p;}h[i]=x;}
static N pop(N*h,int*n){N r=h[0],x=h[--(*n)];int i=0;for(;;){int c=2*i+1;if(c>=*n)break;if(c+1<*n&&h[c+1].z<h[c].z)c++;if(h[c].z>=x.z)break;h[i]=h[c];i=c;}h[i]=x;return r;}
/* z row major, nr x nc, dx,dy metres. returns twi, hand, relpos, curv at centre */
SEXP tf(SEXP z_,SEXP nr_,SEXP nc_,SEXP dx_,SEXP dy_){int nr=asInteger(nr_),nc=asInteger(nc_),n=nr*nc;double*z=REAL(z_),dx=asReal(dx_),dy=asReal(dy_);
 double*f=malloc(n*8),*a=malloc(n*8),*ad=malloc(n*8);int*dn=malloc(n*4),*ord=malloc(n*4),no=0,hn=0;char*s=calloc(n,1);N*h=malloc(n*sizeof(N));
 int dr[8]={-1,-1,-1,0,0,1,1,1},dc[8]={-1,0,1,-1,1,-1,0,1};double ds[8];for(int k=0;k<8;k++)ds[k]=sqrt(dr[k]*dr[k]*dy*dy+dc[k]*dc[k]*dx*dx);
 for(int i=0;i<n;i++){int r=i/nc,c=i%nc;dn[i]=-1;f[i]=z[i];if(r==0||c==0||r==nr-1||c==nc-1){N x={z[i],i};push(h,&hn,x);s[i]=1;}}
 while(hn){N x=pop(h,&hn);ord[no++]=x.i;int r=x.i/nc,c=x.i%nc;for(int k=0;k<8;k++){int R=r+dr[k],C=c+dc[k];if(R<0||C<0||R>=nr||C>=nc)continue;int j=R*nc+C;if(s[j])continue;s[j]=1;if(f[j]<=f[x.i]){f[j]=f[x.i]+1e-4;}N y={f[j],j};push(h,&hn,y);}}
 double ca=dx*dy;for(int i=0;i<n;i++)a[i]=ad[i]=ca;
 for(int q=no-1;q>=0;q--){int i=ord[q],r=i/nc,c=i%nc;double w[8],W=0,b=0;int bk=-1;for(int k=0;k<8;k++){w[k]=0;int R=r+dr[k],C=c+dc[k];if(R<0||C<0||R>=nr||C>=nc)continue;double t=(f[i]-f[R*nc+C])/ds[k];if(t>0){w[k]=pow(t,1.1)*((dr[k]&&dc[k])?.354:.5);W+=w[k];if(t>b){b=t;bk=k;}}}
  if(W>0)for(int k=0;k<8;k++)if(w[k]>0)a[(r+dr[k])*nc+c+dc[k]]+=a[i]*w[k]/W; if(bk>=0){int j=(r+dr[bk])*nc+c+dc[bk];dn[i]=j;ad[j]+=ad[i];}}
 int cr=nr/2,cc=nc/2;double tw=0;for(int r=cr-1;r<=cr+1;r++)for(int c=cc-1;c<=cc+1;c++){int i=r*nc+c;double gx=(z[i+1]-z[i-1])/(2*dx),gy=(z[i+nc]-z[i-nc])/(2*dy),t=sqrt(gx*gx+gy*gy);if(t<.001)t=.001;tw+=log(a[i]/sqrt(ca)/t)/9;}
 int i=cr*nc+cc;while(ad[i]<40000&&dn[i]>=0)i=dn[i];double hand=z[cr*nc+cc]-z[i];if(hand<0)hand=0;
 int R=(int)round(500/dy),Rc=(int)round(500/dx);double lo=0,m=0,zc=z[cr*nc+cc];for(int r=-R;r<=R;r++)for(int c=-Rc;c<=Rc;c++){double v=z[(cr+r)*nc+cc+c];m++;lo+=v<zc?1:v==zc?.5:0;}
 double s3=0,s11=0;for(int r=-5;r<=5;r++)for(int c=-5;c<=5;c++){double v=z[(cr+r)*nc+cc+c];s11+=v/121;if(abs(r)<2&&abs(c)<2)s3+=v/9;}
 SEXP o=PROTECT(allocVector(REALSXP,4));REAL(o)[0]=tw;REAL(o)[1]=hand;REAL(o)[2]=lo/m;REAL(o)[3]=s3-s11;free(f);free(a);free(ad);free(dn);free(ord);free(s);free(h);UNPROTECT(1);return o;}
