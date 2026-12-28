"""Paint areas of a Forza car by Forza's own materials, on the port's input: python forza-areas.py <in folder> <out folder>
Seats: the ridged centre is ID 48, cloth ID 47, the leather back ID 46 (the shop's seat colours); made-up piping goes.
Trim (ID 12) only on what is seen as trim: backing, frames, liners and grille bars take ID 66, the game's own black plastic, in no shop colour.
Side markers: every face of the lens is the lamp's amber, on the wing's bone."""
import json,shutil,sys,numpy as np
from pathlib import Path
from collections import Counter
a,w=Path(sys.argv[1]),Path(sys.argv[2]);w.mkdir()
for f in('crx91_atlas.bgra','crx91_spec.bgra','crx91_decals.bgra','crx91_collision.json','crx91.parts'):shutil.copy(a/f,w/f)
if(a/'fitted').exists():shutil.copytree(a/'fitted',w/'fitted')
d=json.load(open(a/'crx91.json'));b=open(a/'crx91.bin','rb').read()
names=[n[0].lower() for n in json.load(open('test/int33/names.json'))];z=np.load('test/int33/src.npz')
P=z['p']*[-1,-1,1]+[0,-.009049694,.2323];C=P.mean(1);C=np.concatenate([C,C*[-1,1,1]]);O=np.concatenate([z['o'],z['o']])
order=np.argsort(C[:,1]);C,O=C[order],O[order]
def match(c):
    k=np.empty(len(c),int);dd=np.empty(len(c))
    for i,q in enumerate(c):
        lo,hi=np.searchsorted(C[:,1],[q[1]-.004,q[1]+.004]);e=((C[lo:hi]-q)**2).sum(1)
        if len(e):j=e.argmin();k[i]=O[lo+j];dd[i]=e[j]**.5
        else:k[i]=-1;dd[i]=9
    return k,dd
def load(q):
    v=np.frombuffer(b,'<f4',q['vertices']*8,q['at']).reshape(-1,8);t=np.frombuffer(b,'<u4',q['indices'],q['at']+q['vertices']*32).reshape(-1,3).astype(int);return v,t
def pieces(v,t):
    _,g=np.unique(v[:,:3].round(4),axis=0,return_inverse=True);g=g.ravel();par=list(range(g.max()+1))
    def find(i):
        while par[i]!=i:par[i]=par[par[i]];i=par[i]
        return i
    for x,y,s in g[t]:par[find(x)]=find(y);par[find(y)]=find(s)
    return np.array([find(g[x]) for x in t[:,0]])
out=bytearray();parts=[];tally=Counter()
def emit(p,v,t,**k):
    if not len(t):return
    ix,f=np.unique(t.ravel(),return_inverse=True);v=v[ix].copy()
    if 'uv' in k:v[:,6:]=k.pop('uv')
    parts.append(dict(p,at=len(out),vertices=len(ix),indices=len(f),**k));out.extend(v.astype('<f').tobytes());out.extend(f.astype('<u4').tobytes())
def paint(n):return dict(material='trim [ID %d]'%n,layer='ID %d'%n,uv=(.078,.047))
honey=load(next(p for p in d['parts'] if p['material']=='honey' and p['vertices']<400 and p['bone']=='chassis'))[0][0,6:].copy()
for i,p in enumerate(d['parts']):
    v,t=load(p);c=v[t,:3].mean(1).astype(float)
    if p['bone'].startswith('seat_base'):
        k,dd=match(c);on=dd<.003;m=np.array([names[q].split(' ',1)[-1] for q in k])
        for n,s in((48,'hon_ridges'),(46,'blkleather'),(47,'')):
            sel=on&np.array([x.startswith(s) for x in m]);on&=~sel;emit(p,v,t[sel],**paint(n));tally['seat %d'%n]+=int(sel.sum())
        tally['piping gone']+=int((dd>=.003).sum());continue
    side=(abs(c[:,0])>.8)&(c[:,1]>.7)&(c[:,1]<.81)&(c[:,2]>.63)&(c[:,2]<.67)
    if p['material']=='honey' and side.all():emit(dict(p,bone='wing_lf' if c[0,0]<0 else 'wing_rf',object='wing_lf' if c[0,0]<0 else 'wing_rf'),v,t);tally['lens moved']+=len(t);continue
    if p['layer']!='ID 12':emit(p,v,t);continue
    k,dd=match(c);m=np.array([names[q] if e<.004 else '?' for q,e in zip(k,dd)])
    lens=side&np.array(['sidemarker' in x for x in m])
    if lens.any():
        q={x:y for x,y in p.items() if x!='cover'};emit(q,v,t[lens],material='honey',category='textured',shader='vehicle_mesh.sps',layer='',uv=honey);tally['lens']+=int(lens.sum())
    show=np.array(['blkplastic_mgl' in x or x=='?' for x in m])
    if p['bone']=='bumper_f':                      # loose bars between the lamps are the grille
        r=pieces(v,t)
        for g in np.unique(r):
            s=r==g
            if abs(v[t[s],0]).max()<.62:show[s]=False;tally['grille']+=int(s.sum())
    hide=~show&~lens;emit(p,v,t[show&~lens]);emit(p,v,t[hide],**paint(66));tally['trim']+=int((show&~lens).sum());tally['black']+=int(hide.sum());tally['unknown']+=int((m=='?').sum())
d['parts']=parts;(w/'crx91.bin').write_bytes(out);(w/'crx91.json').write_text(json.dumps(d,indent=1));print(dict(tally),len(parts),'parts')
