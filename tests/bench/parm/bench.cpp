// Same algorithms as bench.pas / bench.rs / bench.zig / bench.odin.  usage: bench <name> <n>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <string>
#include <unordered_map>
#include <ctime>
typedef uint32_t u32; typedef uint64_t u64; typedef int32_t i32;
struct Body { double x,y,z,vx,vy,vz,mass; };
static const double PI=3.141592653589793, SM=4*PI*PI, DP=365.24;
static double nbody(int n){
  Body b[5]={{0,0,0,0,0,0,SM},
  {4.84143144246472090e+00,-1.16032004402742839e+00,-1.03622044471123109e-01,1.66007664274403694e-03*DP,7.69901118419740425e-03*DP,-6.90460016972063023e-05*DP,9.54791938424326609e-04*SM},
  {8.34336671824457987e+00,4.12479856412430479e+00,-4.03523417114321381e-01,-2.76742510726241837e-03*DP,4.99852801234917238e-03*DP,2.30417297573763929e-05*DP,2.85885980666130812e-04*SM},
  {1.28943695621391310e+01,-1.51111514016986312e+01,-2.23307578892655734e-01,2.96460137564761618e-03*DP,2.37847173959480950e-03*DP,-2.96589568540237556e-05*DP,4.36624404335156298e-05*SM},
  {1.53796971148509165e+01,-2.59193146099879641e+01,1.79258772950371181e-01,2.68067772490389322e-03*DP,1.62824170038242295e-03*DP,-9.51592254519715870e-05*DP,5.15138902046611451e-05*SM}};
  double px=0,py=0,pz=0;
  for(int i=0;i<5;i++){px+=b[i].vx*b[i].mass;py+=b[i].vy*b[i].mass;pz+=b[i].vz*b[i].mass;}
  b[0].vx=-px/SM;b[0].vy=-py/SM;b[0].vz=-pz/SM;
  for(int s=0;s<n;s++){
    for(int i=0;i<5;i++) for(int j=i+1;j<5;j++){
      double dx=b[i].x-b[j].x,dy=b[i].y-b[j].y,dz=b[i].z-b[j].z;
      double d2=dx*dx+dy*dy+dz*dz; double mag=0.01/(d2*sqrt(d2));
      double mj=b[j].mass*mag, mi=b[i].mass*mag;
      b[i].vx-=dx*mj;b[i].vy-=dy*mj;b[i].vz-=dz*mj;
      b[j].vx+=dx*mi;b[j].vy+=dy*mi;b[j].vz+=dz*mi;
    }
    for(int i=0;i<5;i++){b[i].x+=0.01*b[i].vx;b[i].y+=0.01*b[i].vy;b[i].z+=0.01*b[i].vz;}
  }
  double e=0;
  for(int i=0;i<5;i++){
    e+=0.5*b[i].mass*(b[i].vx*b[i].vx+b[i].vy*b[i].vy+b[i].vz*b[i].vz);
    for(int j=i+1;j<5;j++){double dx=b[i].x-b[j].x,dy=b[i].y-b[j].y,dz=b[i].z-b[j].z;e-=b[i].mass*b[j].mass/sqrt(dx*dx+dy*dy+dz*dz);}
  }
  return e;
}
static double A(int i,int j){return 1.0/((i+j)*(i+j+1)/2+i+1);}
static void Au(const double*u,double*v,int n){for(int i=0;i<n;i++){double s=0;for(int j=0;j<n;j++)s+=A(i,j)*u[j];v[i]=s;}}
static void Atu(const double*u,double*v,int n){for(int i=0;i<n;i++){double s=0;for(int j=0;j<n;j++)s+=A(j,i)*u[j];v[i]=s;}}
static double spectral(int n){
  double*u=(double*)malloc(n*8),*v=(double*)malloc(n*8),*t=(double*)malloc(n*8);
  for(int i=0;i<n;i++){u[i]=1;v[i]=0;}
  for(int k=0;k<10;k++){Au(u,t,n);Atu(t,v,n);Au(v,t,n);Atu(t,u,n);}
  double a=0,b=0;for(int i=0;i<n;i++){a+=u[i]*v[i];b+=v[i]*v[i];}
  free(u);free(v);free(t);return sqrt(a/b);
}
static u64 mandel(int n){
  u64 tot=0;
  for(int y=0;y<n;y++)for(int x=0;x<n;x++){
    double cr=2.0*x/n-1.5,ci=2.0*y/n-1.0,zr=0,zi=0,tr=0,ti=0;int k=0;
    while(k<50&&tr+ti<=4.0){zi=2.0*zr*zi+ci;zr=tr-ti+cr;tr=zr*zr;ti=zi*zi;k++;}
    tot+=k;
  }
  return tot;
}
static u64 fannkuch(int n){
  i32 p[16],q[16],c[16];int maxf=0,chk=0,r=n;u64 np=0;
  for(int i=0;i<n;i++)p[i]=i;
  for(;;){
    while(r!=1){c[r-1]=r;r--;}
    for(int i=0;i<n;i++)q[i]=p[i];
    int f=0,k;
    while((k=q[0])!=0){int i=0,j=k;while(i<j){int t=q[i];q[i]=q[j];q[j]=t;i++;j--;}f++;}
    if(f>maxf)maxf=f;
    if(np&1)chk-=f;else chk+=f;
    for(;;){
      if(r==n)return (u64)chk*1000+maxf;
      int p0=p[0];for(int i=0;i<r;i++)p[i]=p[i+1];p[r]=p0;
      c[r]--;if(c[r]>0)break;r++;
    }
    np++;
  }
}
static double matmul(int n){
  double*a=(double*)malloc(n*n*8),*b=(double*)malloc(n*n*8),*c=(double*)malloc(n*n*8);
  for(int i=0;i<n*n;i++){a[i]=(i%7)+0.5;b[i]=(i%5)-1.25;c[i]=0;}
  for(int i=0;i<n;i++)for(int k=0;k<n;k++){double t=a[i*n+k];double*ci=c+i*n;const double*bk=b+k*n;for(int j=0;j<n;j++)ci[j]+=t*bk[j];}
  double s=0;for(int i=0;i<n;i++)s+=c[i*n+i];
  free(a);free(b);free(c);return s;
}
static void istep(u32*a,const u32*b,int m,u32&s){u32 t=s;for(int i=0;i<m;i++){a[i]=a[i]*3+b[i];t+=a[i];}s=t;}
static u64 intloop(int n){
  const int m=4096;u32*a=(u32*)malloc(m*4),*b=(u32*)malloc(m*4),s=0;
  for(int i=0;i<m;i++){a[i]=i;b[i]=i*7+1;}
  for(int k=0;k<n;k++)istep(a,b,m,s);
  free(a);free(b);return s;
}
static u32 rnd(u32&x){x=x*1664525u+1013904223u;return x;}
static void qs(u32*a,int lo,int hi){
  while(hi-lo>16){
    u32 p=a[lo+(hi-lo)/2];int i=lo,j=hi;
    while(i<=j){while(a[i]<p)i++;while(a[j]>p)j--;if(i<=j){u32 t=a[i];a[i]=a[j];a[j]=t;i++;j--;}}
    if(j-lo<hi-i){qs(a,lo,j);lo=i;}else{qs(a,i,hi);hi=j;}
  }
  for(int i=lo+1;i<=hi;i++){u32 t=a[i];int j=i-1;while(j>=lo&&a[j]>t){a[j+1]=a[j];j--;}a[j+1]=t;}
}
static u64 sortb(int n){
  u32*a=(u32*)malloc(n*4ull),x=42;for(int i=0;i<n;i++)a[i]=rnd(x);
  qs(a,0,n-1);u64 s=0;for(int i=0;i<n;i++)s=s*31+a[i];free(a);return s;
}
static u64 mix(u64 k){k^=k>>32;k*=0x9E3779B97F4A7C15ull;k^=k>>29;return k;}
static u64 hasht(int n){
  u32 cap=1;while(cap<(u32)n*2)cap*=2;u64 mask=cap-1;
  u64*keys=(u64*)malloc(cap*8ull),*vals=(u64*)malloc(cap*8ull);
  for(u32 i=0;i<cap;i++){keys[i]=0;vals[i]=0;}
  u32 x=7;
  for(int i=0;i<n;i++){u64 k=(u64)(rnd(x)>>8)+1;u64 h=mix(k)&mask;while(keys[h]!=0&&keys[h]!=k)h=(h+1)&mask;keys[h]=k;vals[h]+=i;}
  u64 s=0;x=7;
  for(int i=0;i<2*n;i++){u64 k=(u64)(rnd(x)>>8)+1;u64 h=mix(k)&mask;while(keys[h]!=0&&keys[h]!=k)h=(h+1)&mask;if(keys[h]==k)s+=vals[h];}
  free(keys);free(vals);return s;
}
struct Node{Node*l,*r;};
static Node*mk(int d){Node*t=(Node*)malloc(sizeof(Node));if(d>0){t->l=mk(d-1);t->r=mk(d-1);}else t->l=t->r=nullptr;return t;}
static int cnt(Node*t){return t->l?1+cnt(t->l)+cnt(t->r):1;}
static void del(Node*t){if(t->l){del(t->l);del(t->r);}free(t);}
static u64 trees(int n){u64 s=0;Node*longl=mk(n);for(int d=4;d<=n;d+=4){int it=1<<(n-d+4);for(int i=0;i<it;i++){Node*t=mk(d);s+=cnt(t);del(t);}}s+=cnt(longl);del(longl);return s;}
static const u32 K[64]={0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2};
static u32 rr(u32 x,int n){return(x>>n)|(x<<(32-n));}
static u64 sha(int n){
  u32 h[8]={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19},w[64];
  for(int b=0;b<n;b++){
    for(int i=0;i<16;i++)w[i]=(u32)b*16+i;
    for(int i=16;i<64;i++){u32 s0=rr(w[i-15],7)^rr(w[i-15],18)^(w[i-15]>>3),s1=rr(w[i-2],17)^rr(w[i-2],19)^(w[i-2]>>10);w[i]=w[i-16]+s0+w[i-7]+s1;}
    u32 a=h[0],bb=h[1],c=h[2],d=h[3],e=h[4],f=h[5],g=h[6],hh=h[7];
    for(int i=0;i<64;i++){
      u32 t1=hh+(rr(e,6)^rr(e,11)^rr(e,25))+((e&f)^(~e&g))+K[i]+w[i];
      u32 t2=(rr(a,2)^rr(a,13)^rr(a,22))+((a&bb)^(a&c)^(bb&c));
      hh=g;g=f;f=e;e=d+t1;d=c;c=bb;bb=a;a=t1+t2;
    }
    h[0]+=a;h[1]+=bb;h[2]+=c;h[3]+=d;h[4]+=e;h[5]+=f;h[6]+=g;h[7]+=hh;
  }
  return ((u64)h[0]<<32)|h[7];
}
static u64 stringsb(int n){
  std::string s;for(int i=0;i<n;i++){s+=std::to_string(i*7);s+=' ';}
  u64 t=0,v=0;for(size_t i=0;i<s.size();i++){char c=s[i];if(c==' '){t=t*31+v;v=0;}else v=v*10+(c-'0');}
  return t;
}
static u64 dict(int n){
  std::unordered_map<u32,u32> m;u32 x=7;
  for(int i=0;i<n;i++)m[rnd(x)>>12]+=1;
  u64 s=0;x=9;for(int i=0;i<2*n;i++){auto it=m.find(rnd(x)>>12);if(it!=m.end())s+=it->second;}
  return s+m.size();
}
static double now(){timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e3+t.tv_nsec/1e6;}
int main(int c,char**v){
  if(c<3)return 2;const char*s=v[1];int n=atoi(v[2]);double f=0;u64 r=0;bool isf=false;double t=now();
#define F(x) if(!strcmp(s,#x)){f=x(n);isf=true;}
#define I(nm,x) if(!strcmp(s,nm))r=x(n);
  F(nbody)F(spectral)F(matmul)I("mandel",mandel)I("fannkuch",fannkuch)I("intloop",intloop)I("sort",sortb)I("hash",hasht)I("trees",trees)I("sha",sha)I("strings",stringsb)I("dict",dict)
  t=now()-t;if(isf)printf("%.9f %.3f\n",f,t);else printf("%llu %.3f\n",(unsigned long long)r,t);
}
