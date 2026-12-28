# Needs the bike's drawing helpers (matview.py) and the design drawn as side views, as noted in docs/motorcycle-modding.md; kept as the method.
"""Bakes the design onto the bike's own skin: every body triangle drawn in slot 30's sheet, coloured by what the design has at its place. bake.bin = 2048x2048 RGB."""
import sys;s=open('test/bike/uv.py').read().split('Tt,U,I,info')[0];exec(s)
exec(open('test/bike/b2.py').read().split('\nif __name__')[0]) if 0 else None
A={n:(lambda b:b)(None) for n in()}
src=open('test/bike/b2.py').read();ns={};exec(src,ns);A=ns['A']
def bmp(p):
    b=open(p,'rb').read();o=struct.unpack_from('<I',b,10)[0];W,H=struct.unpack_from('<ii',b,18);r=(W*3+3)&~3
    return np.frombuffer(b,'u1',r*H,o).reshape(H,r)[::-1,:W*3].reshape(H,W,3)[:,:,::-1]
ART={(p,s):bmp('cbrlivery/art_%s_%s.bmp'%(p,s)) for p in('tank','fair','tail','panel','belly') for s in'RL'}
RED=np.array((178,14,24),float);BLK=np.array((9,9,10),float)
TU,U,I,info=tuv(*A['double_hi'],(29,30,31));print(len(TU),info)
def bake(S=2048):
    im=np.tile(RED,(S,S,1));dep=np.full((S,S),-9.);k_=np.isin(I,[0,1,2,3,4,5,8,107,108,109,110,111])
    t=TU[k_];uv=U[30][k_];ids=I[k_];span=(uv.max(1)-uv.min(1)).max(1);print('widest triangle',span.max(),(span>.2).sum())
    q=uv*S;lo=np.floor(q.min(1)).astype(int);hi=np.ceil(q.max(1)).astype(int)
    for n in range(len(t)):
        a,b,c=q[n];d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d)<1e-9:continue
        X,Y=np.meshgrid(np.arange(lo[n,0]-1,hi[n,0]+2)+.5,np.arange(lo[n,1]-1,hi[n,1]+2)+.5)
        u=((b[1]-c[1])*(X-c[0])+(c[0]-b[0])*(Y-c[1]))/d;v=((c[1]-a[1])*(X-c[0])+(a[0]-c[0])*(Y-c[1]))/d;w_=1-u-v
        m=np.minimum(np.minimum(u,v),w_)>=-1e-6
        if not m.any():continue
        P=u[m][:,None]*t[n,0]+v[m][:,None]*t[n,1]+w_[m][:,None]*t[n,2]
        x=X[m].astype(int)%S;y=Y[m].astype(int)%S;D=abs(P[:,0]);f=D>dep[y,x]
        if not f.any():continue
        x,y,P,D=x[f],y[f],P[f],D[f];dep[y,x]=D;side='R' if t[n,:,0].mean()>=0 else 'L'
        i=ids[n];part={4:'tank',110:'fair',1:'tail'}.get(i);lim=np.interp(P[:,1],[0,.24,.33,.40],[.135,.135,.10,.075]);fz=.262+(P[:,1]-.215)*.38
        ax=((P[:,1]+1) if side=='R' else (1-P[:,1]))*1250;ay=(.65-P[:,2])*1250;ax=ax.astype(int).clip(0,2499);ay=ay.astype(int).clip(0,1374)
        if i==111:
            dk=ART['panel',side][ay,ax].astype(float);C=ART['belly',side][ay,ax].astype(float);z=abs(dk-RED).sum(1)>30;C[z]=dk[z]
        elif i in(4,110):
            tk=((P[:,2]>fz)&(P[:,1]<.42))|((i==4)&(P[:,1]<.2));C=np.where(tk[:,None],ART['tank',side][ay,ax],ART['fair',side][ay,ax]).astype(float);C[tk&(D<lim)]=RED
        elif part:C=ART[part,side][ay,ax].astype(float)
        elif i==0:C=nose(P)
        else:C=np.tile(RED,(len(P),1))
        im[y,x]=C
    e=dep<-1
    for _ in range(12):
        for dx,dy in((1,0),(-1,0),(0,1),(0,-1)):
            r=np.roll(e,(dy,dx),(0,1));g=e&~r;im[g]=np.roll(im,(dy,dx),(0,1))[g];e=e&~g
    return im
def inside(p,y,z):
    r=np.zeros(len(y),bool);p=np.array(p)
    for (a,b),(c,d) in zip(p,np.roll(p,-1,0)):
        k=((b>z)!=(d>z));r^=k&(y<(c-a)*(z-b)/((d-b) if d!=b else 1e-9)+a)
    return r
exec(open('cbrlivery/nose.py').read())
im=bake();im.clip(0,255).astype('u1').tofile('cbrlivery/bake.bin');save(im[::2,::2],'cbrlivery/sheet.bmp')
exec(open('test/bike/ruv.py').read())
base=np.full((len(TU),3),110.);body=np.isin(I,[0,1,2,3,4,5,8,107,108,109,110,111]);base[I==126]=22;base[(I==46)]=30;base[I==61]=40;base[I==59]=60;base[I==7]=120;base[body]=np.nan
TX,KX=tris(*A['double_hi']);
np.savez('cbrlivery/scene.npz',TU=TU,U=U[30],base=base,TX=TX,KX=KX)
