"""The CBR600RR's port input with every swappable piece on the bone the shop hides, and paint by what a panel is.
python bike-parts.py <work folder of the first port> <out folder>"""
import json,shutil,sys,numpy as np
from pathlib import Path
from collections import Counter
a,w=Path(sys.argv[1]),Path(sys.argv[2]);w.mkdir()
for f in a.glob('bati_hi*'):
    if f.name not in('bati_hi.json','bati_hi.bin'):shutil.copy(f,w/f.name)
if (a/'textures').exists():shutil.copytree(a/'textures',w/'textures')
J=json.load(open(a/'bati_hi.json'));B=open(a/'bati_hi.bin','rb').read()
def load(q):
    v=np.frombuffer(B,'<f4',q['vertices']*8,q['at']).reshape(-1,8);t=np.frombuffer(B,'<u4',q['indices'],q['at']+q['vertices']*32).reshape(-1,3).astype(int);return v,t
def comps(v,t):
    _,g=np.unique(v[:,:3].round(4),axis=0,return_inverse=True);g=g.ravel();par=np.arange(g.max()+1);tt=g[t]
    while True:
        m=par[tt].min(1);new=par.copy()
        for k in range(3):np.minimum.at(new,tt[:,k],m)
        new=new[new]
        if (new==par).all():return par[tt[:,0]]
        par=new
out=bytearray();parts=[];tally=Counter()
def emit(q,v,t,note='',**k):
    if not len(t):return
    if k.get('category',q['category'])=='paint' and k.get('layer',q['layer']) in BODY and not k.pop('cut',False):
        for i,(vv,tt) in enumerate(halves(v,t)):emit(q,vv,tt,note,cut=True,**{**k,'object':k.get('object',q['object'])})
        return
    k.pop('cut',None)
    ix,f=np.unique(t.ravel(),return_inverse=True);v=v[ix].copy()
    if 'uv' in k:v[:,6:]=k.pop('uv')
    q=dict(q,at=len(out),vertices=len(ix),indices=len(f),**k);parts.append(q);out.extend(v.astype('<f4').tobytes());out.extend(f.astype('<u4').tobytes())
    if note:tally[note]+=len(t)
P={q['layer']:q for q in J['parts'] if q['category']=='paint'}
def halves(v,t):
    """cut along the middle: each half's own vertices, so a design's sheet can hold the two apart"""
    s=v[t,0];e=1e-5;L=(s<=e).all(1);R=(s>=-e).all(1)&~L;X=~L&~R;V=[v];T=[t[L],t[R]];n=len(v)
    for tri in t[X]:
        for sg in(-1,1):
            q=v[tri];o=[]
            for i in range(3):
                a,b=q[i],q[(i+1)%3];da,db=a[0]*sg,b[0]*sg
                if da>=0:o.append(a)
                if da*db<0:c=a+(b-a)*(da/(da-db));c[0]=0;c[3:6]/=np.linalg.norm(c[3:6])+1e-12;o.append(c)
            if len(o)>2:V.append(np.array(o,'f4'));T.append(np.array([[n,n+i,n+i+1] for i in range(1,len(o)-1)]));n+=len(o)
    v=np.concatenate(V);t=np.concatenate(T);m=v[t,0].mean(1)<0
    return [(v,t[m]),(v,t[~m])]
BODY={'ID %d'%i for i in(0,1,2,3,4,5,8,107,108,109,110,111)}
def paint(n):q=P['ID %d'%n];return dict(material='area%d [ID %d]'%(n,n),layer='ID %d'%n,shader=q['shader'],category='paint')
silver=next(q for q in J['parts'] if q['material']=='silver');suv=load(silver)[0][0,6:].copy();SILVER=dict(material='silver',layer='',shader=silver['shader'],category='textured',uv=suv)
ref=[];rid=[]
for q in J['parts']:
    if q['object'] in('bodyshell','rabeta') and q['layer'] in('ID 0','ID 1','ID 4','ID 110'):
        v,t=load(q);ref.append(v[t,:3].mean(1));rid+= [int(q['layer'][3:])]*len(t)
ref=np.concatenate(ref);rid=np.array(rid);ref=ref*[.4,1,1]
def under(c):
    r=np.empty(len(c),int)
    for i in range(0,len(c),256):
        e=((c[i:i+256,None]*[.4,1,1]-ref[None])**2).sum(2) if len(ref)<60000 else None
        r[i:i+256]=rid[e.argmin(1)]
    return r
CAPR=.0765;ce0=(-.002,.142)
for q in J['parts']:
    v,t=load(q);o,L=q['object'],q['layer'];c=comps(v,t);u,inv=np.unique(c,return_inverse=True)
    lo=np.full((len(u),3),9.);hi=-lo;np.minimum.at(lo,inv,v[t,:3].min(1).astype(float));np.maximum.at(hi,inv,v[t,:3].max(1).astype(float));lo,hi=lo[inv],hi[inv];mid=(lo+hi)/2
    if o=='banco':
        f=mid[:,1]>-.57;emit(q,v,t[f],'seat front',bone='seat_dside');emit(q,v,t[~f],'seat rear',bone='seat_pside')
    elif o=='retrovisor':
        n='mirrorglass_' if q['material'].startswith('chrome') else 'mirror_'
        for s,m in(('l',mid[:,0]<0),('r',mid[:,0]>=0)):emit(q,v,t[m],n+s,bone=n+s)
    elif o=='glass' and q['category']=='glass':
        ws=(hi[:,2]>.78);lens=(hi[:,1]>.85)&(abs(mid[:,0])>.1)&~ws
        emit(q,v,t[ws],'windscreen',bone='windscreen')
        for s,m in(('l',mid[:,0]<0),('r',mid[:,0]>=0)):emit(q,v,t[lens&m],'lens '+s,bone='headlight_'+s,object='headlight_'+s)
        emit(q,v,t[~ws&~lens])
    elif o=='escape':
        f=hi[:,1]<0;emit(q,v,t[f],'exhaust',bone='exhaust_01_mtrbk_skinbone');emit(q,v,t[~f])
    elif o=='paralama traseiro':emit(q,v,t,'rear mudguard',bone='mudguard_r')
    elif o=='forks_rear':
        f=(lo[:,1]<-.36)&(hi[:,2]<.21);emit(q,v,t[f],'swingarm',bone='swingarm_mesh');emit(q,v,t[~f])
    elif o=='rabeta' and q['category']!='paint':
        f=((lo[:,1]<-1.02)&(hi[:,2]<.56))|((abs(mid[:,0])>.09)&(lo[:,1]<-.985)&(lo[:,2]>.48)&(hi[:,2]<.56)&(hi[:,0]-lo[:,0]<.09));emit(q,v,t[f],'plate bracket',bone='fairing_01_mtrbk_skinbone');emit(q,v,t[~f])
    elif o=='vidro rab':
        f=abs(mid[:,0])<.12;f&=lo[:,2]>.48;emit(q,v,t[f],'lens on the bracket',bone='fairing_01_mtrbk_skinbone');emit(q,v,t[~f])
    elif o=='headlight_l.001':tally['lamp twice, left out']+=len(t)
    elif o in('extralight_1','extralight_2','headlight_l'):
        b={'extralight_1':'headlight_l','extralight_2':'headlight_hi_l','headlight_l':'headlight_hi_r'}[o];emit(q,v,t,b,bone=b,object=b)
    elif o=='forks_l' and L=='ID 2':emit(q,v,t,'front mudguard',bone='spring_fender_f')
    elif L=='ID 6':emit(q,v,t,'frame',**paint(126))
    elif o=='bodyshell' and L=='ID 126' and q['material'].startswith('matte'):emit(q,v,t,'front panel',**paint(111))
    elif L=='ID 112' or (o=='bodyshell' and L=='ID 4'):
        ce=v[t,:3];cap=(np.hypot(ce[...,0]-ce0[0],ce[...,1]-ce0[1]).max(1)<CAPR)&(ce[...,2].min(1)>.61);emit(q,v,t[cap],'fuel cap',bone='fuel_cap_mesh',**SILVER)
        if L=='ID 4':emit(q,v,t[~cap]);continue
        r=~cap;n=under(v[t[r],:3].mean(1).astype(float))
        for k in np.unique(n):emit(q,v,t[r][n==k],'design back to ID %d'%k,**paint(int(k)))
    else:emit(q,v,t)
J['parts']=parts;(w/'bati_hi.bin').write_bytes(out);(w/'bati_hi.json').write_text(json.dumps(J));print(dict(tally));print(sum(q['indices']//3 for q in parts))
