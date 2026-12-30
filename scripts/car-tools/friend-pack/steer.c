// Filler bytes y1[4] x[8] y2[8] so that a table's checksum stays the game's own with mod A, mod B or both. steer s0 sA sB sAB (hex)
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef uint32_t u;static inline u f(u h,int8_t v){h+=(u)(int32_t)v;h*=1025;return h^h>>6;}
static u inv;static inline u bk(u h,int8_t v){u z=h;z=h^z>>6;z=h^z>>6;z=h^z>>6;z=h^z>>6;z=h^z>>6;return z*inv-(u)(int32_t)v;}
static u r4(u h,u w){for(int i=0;i<4;i++)h=f(h,(int8_t)(w>>8*i));return h;}static u b4(u h,u w){for(int i=3;i>=0;i--)h=bk(h,(int8_t)(w>>8*i));return h;}
#define BB 0xBBBBBBBBu
#define TB 26
static u*K,*W;static void fill(u to,u n){memset(W,0,4ul<<TB);for(u w=1;w<=n;w++){u h=b4(to,w*2654435761u),i=(h*2654435761u)>>(32-TB);while(W[i])i=(i+1)&((1u<<TB)-1);K[i]=h;W[i]=w;}}
static u find(u h){u i=(h*2654435761u)>>(32-TB);while(W[i]){if(K[i]==h)return W[i]*2654435761u;i=(i+1)&((1u<<TB)-1);}return 0;}
int main(int c,char**v){u s[4];for(int i=0;i<4;i++)s[i]=strtoul(v[i+1],0,16);inv=1;for(int i=0;i<6;i++)inv*=2-1025*inv;
 if(bk(f(12345,-7),-7)!=12345)return puts("bad inverse"),1;K=malloc(4ul<<TB);W=malloc(4ul<<TB);
 u M=r4(r4(r4(s[0],BB),BB),BB),E=r4(r4(M,BB),BB),a0=r4(s[1],BB);fill(M,1u<<25);
 u NX=1u<<20,n=0;uint64_t*X=malloc(8ul*NX);for(u i=1;n<NX&&i;i++){u w=i*2246822519u,t=find(r4(a0,w));if(t)X[n++]=w|(uint64_t)t<<32;}
 fprintf(stderr,"%u x\n",n);int done=0;
 #pragma omp parallel for schedule(dynamic,16)
 for(u k=1;k<1u<<15;k++){if(done)continue;u y1=k*3266489917u,Y=r4(r4(r4(s[2],y1),BB),BB),c1=r4(s[3],y1);
  for(u i=0;i<n;i++)if(r4(r4(c1,(u)X[i]),X[i]>>32)==Y){
   #pragma omp critical
   if(!done){done=1;fill(E,1u<<25);for(u q=1;q;q++){u w=q*2246822519u,t=find(r4(Y,w));if(!t)continue;
    unsigned char o[20];memcpy(o,&y1,4);memcpy(o+4,&X[i],8);memcpy(o+12,&w,4);memcpy(o+16,&t,4);for(int j=0;j<20;j++)printf("%02x",o[j]);puts("");break;}}
   break;}}
 return !done;}
