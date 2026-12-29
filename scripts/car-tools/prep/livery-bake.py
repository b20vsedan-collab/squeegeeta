"""Bakes the design onto the bike's own skin: every body triangle drawn in slot 30's sheet, coloured by what the design has at its place.
art.bin / plain.bin = 4096x4096 RGBA; alpha 0 = the bike's own paint."""
import sys
s=open('test/bike/uv.py').read().split('Tt,U,I,info')[0];exec(s)
src=open('test/bike/b2.py').read();ns={};exec(src.split('\nfor nm')[0],ns);A=ns['load']('cbr4b/cbr600rr.o6veh');K=sys.argv[1];S=4096;PM=4096;W,H=int(2.0*PM),int(1.1*PM)
ART={(p,q):np.memmap('cbrlivery4/%s_%s_%s.raw'%(K,p,q),'u1','r',shape=(H,W,4)) for p in('tank','fair','tail','nose','panel','belly') for q in'RL'}
TU,U,I,info=tuv(*A['double_hi'],(29,30,31));print(len(TU),info)
def look_up(k,ax,ay):
    # a smooth (cubic) reading, its edge made firm again: on the tank's flat top a pixel of the side view is ten long
    a=ART[k];x,y=ax-.5,ay-.5;x0,y0=np.floor(x).astype(int),np.floor(y).astype(int);w=lambda f:((1-f)**3/6,(3*f**3-6*f*f+4)/6,(-3*f**3+3*f*f+3*f+1)/6,f**3/6);wx,wy=w(x-x0),w(y-y0);c=np.zeros((len(ax),4))
    for m in range(4):
        for n in range(4):c+=np.asarray(a[(y0+m-1).clip(0,H-1),(x0+n-1).clip(0,W-1)]).astype(float)*(wy[m]*wx[n])[:,None]
    c[:,3]=((c[:,3]-127.5)*1.7+127.5).clip(0,255);return c
def bake():
    im=np.zeros((S,S,4));im[...,:3]=(9,9,10);dep=np.full((S,S),-9.);k_=np.isin(I,[0,1,4,108,110,111]);t=TU[k_];uv=U[30][k_];ids=I[k_]
    print('sheet',uv.reshape(-1,2).min(0),uv.reshape(-1,2).max(0));q=uv*S;lo=np.floor(q.min(1)).astype(int);hi=np.ceil(q.max(1)).astype(int)
    for n in range(len(t)):
        a,b,c=q[n];d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d)<1e-9:continue
        X,Y=np.meshgrid(np.arange(lo[n,0]-1,hi[n,0]+2)+.5,np.arange(lo[n,1]-1,hi[n,1]+2)+.5)
        u=((b[1]-c[1])*(X-c[0])+(c[0]-b[0])*(Y-c[1]))/d;v=((c[1]-a[1])*(X-c[0])+(a[0]-c[0])*(Y-c[1]))/d;w_=1-u-v
        m=np.minimum(np.minimum(u,v),w_)>=-1e-6
        if not m.any():continue
        P=u[m][:,None]*t[n,0]+v[m][:,None]*t[n,1]+w_[m][:,None]*t[n,2];x=X[m].astype(int);y=Y[m].astype(int);g=(x>=0)&(x<S)&(y>=0)&(y<S);x,y,P=x[g],y[g],P[g];D=abs(P[:,0]);f=D>dep[y,x]
        if not f.any():continue
        x,y,P,D=x[f],y[f],P[f],D[f];dep[y,x]=D;side='R' if t[n,:,0].mean()>=0 else 'L';i=ids[n]
        fz=np.interp(P[:,1],SEAM[0],SEAM[1])+.0025;ax=((P[:,1]+1) if side=='R' else (1-P[:,1]))*PM;ay=(.65-P[:,2])*PM;L=lambda p:look_up((p,side),ax,ay)
        if i==111:
            C=L('panel');z=C[:,3]<128;C[z]=L('belly')[z];q_=z&(P[:,2]>-.027)&(P[:,2]<.05)&(P[:,1]<.31);C[q_]=(24,24,26,255)
        elif i in(4,110):
            tk=((P[:,2]>fz)&(P[:,1]<.42))|((i==4)&(P[:,1]<.2));C=np.where(tk[:,None],L('tank'),L('fair'));lim=np.interp(P[:,1],[-.1,.1,.24,.33,.40],LIM);C[tk&(D<lim),3]=0
        elif i==1:C=L('tail')
        elif i==0:C=L('nose')
        elif i==108:
            # the front mudguard's black flash: a tip to the front, wide at the fork
            yy=P[:,1];C=np.zeros((len(P),4));C[:,:3]=9;up=np.interp(yy,[.52,.60,.66,.715],[.066,.074,.0755,.0745]);dn=np.interp(yy,[.52,.60,.66,.715],[.02,.034,.055,.0745]);C[:,3]=(np.clip(np.minimum(up-P[:,2],P[:,2]-dn)/.0006+.5,0,1)*(yy>.50)*(D>.045)*255)
        else:C=np.zeros((len(P),4));C[:,:3]=9
        im[y,x]=C
    # the mudguard's crown folds onto the same places: those stay paint
    for n in np.flatnonzero((ids==108)&((t[:,:,2].mean(1)>.078)|(t[:,:,1].mean(1)<.45))):
        a,b,c=q[n];w0=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(w0)<1e-9:continue
        X,Y=np.meshgrid(np.arange(lo[n,0]-1,hi[n,0]+2).clip(0,S-1),np.arange(lo[n,1]-1,hi[n,1]+2).clip(0,S-1));u=((b[1]-c[1])*(X+.5-c[0])+(c[0]-b[0])*(Y+.5-c[1]))/w0;v=((c[1]-a[1])*(X+.5-c[0])+(a[0]-c[0])*(Y+.5-c[1]))/w0
        m=np.minimum(np.minimum(u,v),1-u-v)>=-.05;im[Y[m],X[m],3]=0
    e=dep<-1
    for _ in range(24):
        for dx,dy in((1,0),(-1,0),(0,1),(0,-1)):
            r=np.roll(e,(dy,dx),(0,1));g=e&~r;im[g]=np.roll(im,(dy,dx),(0,1))[g];e=e&~g
    # the flat round the fuel cap is only ten rows of the sheet and folds back over the wedge's tip: no design on those rows, so the
    # wedge ends in one clean line short of the cap (the bike's own paint round it)
    for v0 in(0,2048):im[v0+392:v0+415,370:800,3]=0
    return im
SEAM=np.array([(.10,.214),(.21,.257),(.225,.267),(.25,.281),(.275,.2925),(.30,.3015),(.325,.312),(.35,.3215),(.385,.333),(.42,.345)]).T  # where the tank's skin meets the fairing's lip, seen from the side
LIM=[.07,.075,.07,.07,.06]
im=bake();im.clip(0,255).round().astype('u1').tofile('cbrlivery4/%s.bin'%K)
if K=='art':
    exec(open('test/bike/ruv.py').read());base=np.full((len(TU),3),110.);body=np.isin(I,[0,1,2,3,4,5,8,107,108,109,110,111]);base[I==126]=22;base[I==46]=30;base[body]=np.nan
    TX,KX=tris(*A['double_hi']);np.savez('cbrlivery4/scene.npz',TU=TU,U=U[30],base=base,TX=TX,KX=KX)
