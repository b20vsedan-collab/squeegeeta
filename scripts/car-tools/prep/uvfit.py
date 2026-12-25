import sys,json,numpy as np
OUT={}
sys.path.insert(0,'D:/GTA6/Squeegeeta/squeegeeta-data/car-tools')
from streams import load
W='D:/GTA6/Squeegeeta/squeegeeta-data/car-tools/work/'
car=sys.argv[1]; rng=np.random.default_rng(1)
xs=[x for x in load(W+'stock/game_%s_hi.streams'%car) if x['shader']==int(sys.argv[2]) and len(x['t'])>2000]
def uv(x,s):
    k=[e[1] for e in x['el'] if e[0]==s][0]; b=x['s'][s].copy()
    return (b.view(np.float32) if k==16 else b.view(np.int16)/8192.).reshape(len(x['p']),-1)[:,:2].astype(float)
views={'left':(0,-1,(1,2)),'right':(0,1,(1,2)),'top':(2,1,(0,1)),'front':(1,1,(0,2)),'rear':(1,-1,(0,2))}
for xi,x in enumerate(xs):
    p,t=x['p'],x['t']; fn=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]); ar=np.linalg.norm(fn,axis=1); fn/=np.maximum(ar,1e-12)[:,None]
    P=p[t]
    for s in (28,29,30,31):
        if s not in [e[0] for e in x['el']]: continue
        T=uv(x,s)[t]
        # each triangle's own gradient against the view's two axes
        for n,(ax,sg,(a,b)) in views.items():
            k=np.where((fn[:,ax]*sg>.75)&(ar>2e-5))[0]
            if len(k)<20: continue
            for _ in range(2):
                best=None
                for q in rng.choice(k,min(150,len(k)),p=ar[k]/ar[k].sum()):
                    A=np.c_[P[q][:,[a,b]],np.ones(3)]
                    try: M=np.linalg.solve(A,T[q])
                    except np.linalg.LinAlgError: continue
                    if abs(M).max()>50: continue
                    e=abs(np.einsum('kvi,ij->kvj',np.dstack([P[k][:,:,[a,b]],np.ones((len(k),3))]),M)-T[k]).max((1,2)); w=ar[k][e<.004].sum()
                    if best is None or w>best[0]: best=(w,M,k[e<.004])
                if best is None or best[0]<.05*ar[(fn[:,ax]*sg>.75)].sum(): break
                w,M,h=best; c=P[h].reshape(-1,3)
                print(xi,s,n,'share %.2f'%(w/ar[(fn[:,ax]*sg>.75)].sum()),'u=%.4f*%s%+.4f*%s%+.4f v=%.4f*%s%+.4f*%s%+.4f'%(M[0,0],'xyz'[a],M[1,0],'xyz'[b],M[2,0],M[0,1],'xyz'[a],M[1,1],'xyz'[b],M[2,1]),'at',c.min(0).round(2),c.max(0).round(2),'uv',T[h].reshape(-1,2).min(0).round(2),T[h].reshape(-1,2).max(0).round(2))
                if abs(M[:2]).max()>.05:
                    A=np.c_[c,np.ones(len(c))][:,[a,b,3]]; M2,_,_,_=np.linalg.lstsq(A,T[h].reshape(-1,2),rcond=None)
                    o=OUT.setdefault(str(s),{}); 
                    if n not in o or o[n]['w']<w: o[n]={'w':float(w),'m':M2.T.round(5).tolist()}
                k=np.setdiff1d(k,h)
                if len(k)<20: break

for s in OUT:
    print(s,{n:v['m'] for n,v in OUT[s].items()})
json.dump(OUT,open(W+'livery-%s.json'%car,'w'))
