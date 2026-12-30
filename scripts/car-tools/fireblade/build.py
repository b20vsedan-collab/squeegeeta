import os,sys,json,shutil
from pathlib import Path
a=Path(os.environ['W']);w=Path('fbshop/build');w.mkdir(exist_ok=True)
import json,shutil,sys,numpy as np
from pathlib import Path
from collections import Counter
for f in a.glob('cbrrr_hi*'):
    if f.name not in('cbrrr_hi.json','cbrrr_hi.bin'):shutil.copy(f,w/f.name)
if (a/'textures').exists():shutil.copytree(a/'textures',w/'textures',dirs_exist_ok=True)
J=json.load(open(a/'cbrrr_hi.json'));B=open(a/'cbrrr_hi.bin','rb').read()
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
    ix,f=np.unique(t.ravel(),return_inverse=True);v=v[ix].copy()
    if 'uv' in k:v[:,6:]=k.pop('uv')
    if q['object']=='carenagem' and k.get('layer',q['layer'])=='ID 111':v[:,0]+=np.sign(v[:,0])*.0022*np.clip((np.abs(v[:,0])-.1)/.05,0,1)  # the belly in front of the engine cover it met at the same depth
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
def area(i):
 return dict(material=f'area{i} [ID {i}]',layer=f'ID {i}',shader='vehicle_paint1.sps',category='paint')
for i,q in enumerate(J['parts']):
 v,t=load(q);c=v[t,:3].mean(1)
 if i>=117 or i in [18,19,20,21,22,23,24,30,123]:continue
 def add(t,b=None,id=None):
  kw=area(id) if id!=None else {}
  if b:kw['bone']=b
  emit(q,v,t,**kw)
 if i==96:add(t)
 elif i in [1,2,3,5]:
  for vv,tt in halves(v,t):
   v0=v;v=vv
   if i==1:
    A=vv[tt,:3].mean(1)
    ids=np.where(A[:,2]<-.15,111,np.where(A[:,2]<.14,110,0))
    ids[(A[:,2]>.309)&(A[:,1]>.48)&(np.abs(A[:,0])<.181)]=3
    for n in np.unique(ids):add(tt[ids==n],None,int(n))
   else:add(tt,{2:'fuel_tank',3:'bodyshell',5:'spring_fender_f'}[i],{2:4,3:1,5:2}[i])
   v=v0
 elif i==0:
  k=c[:,1]<-.52;add(t[k],'seat_pside');add(t[~k],'seat_dside')
 elif i in [90,91]:
  for l,sg in [('l',-1),('r',1)]:add(t[c[:,0]*sg>0],('mirror_' if i==90 else 'mirrorglass_')+l)
 elif i in [13,85]:add(t,'windscreen')
 elif i in [92,93,94,95]:add(t,'tail_tidy')
 elif i in [83,84,124]:add(t,'exhaust_01_mtrbk_skinbone')
 elif i in [42]:add(t,'spring_fender_f')
 elif i in [43,44]:add(t,'caliper_f')
 elif i in [102,103]:add(t,'mudguard_r')
 elif i in [53,54]:add(t,'forks_u',59)
 elif i==46:add(t,'forks_l_mesh',60)
 elif i==79:add(t,None,22)
 elif i in [26,77,76,36,34]:
  g=comps(v,t);ix=np.argsort(g);groups=np.split(ix,np.flatnonzero(np.diff(g[ix]))+1)
  mask=np.zeros(len(t),bool)
  for ind in groups:
   points=v[t[ind],:3].reshape(-1,3);size=np.ptp(points,axis=0)
   if .004<size.max()<.032 and len(ind)>=6:mask[ind]=True
  add(t[mask],None,141 if i in (26,36) else 24);add(t[~mask],None,87 if i==77 else None)
  print('fasteners',i,mask.sum())
 else:add(t)
# OEM badges follow the actual tessellated fairings. Texture coords in pixels.
q=J['parts'][1];v,t=load(q);pos=v[t,:3].mean(1)
badge=J['parts'][121].copy();badge.update(bone='bodyshell',material='decal_honda')
for x,y,dx,dy,u,r,du,dr in [(417,448,185,24,64,64,1820,260),(609,198,103,23,64,430,1550,430)]:
 for sg in (-1,1):
  V=v.copy();a=450+500*V[:,1];b=300-500*V[:,2]
  V[:,6]=(u+np.clip((a-x)/dx if sg==1 else (x+dx-a)/dx,-.02,1.02)*du)/2048
  V[:,7]=(r+np.clip((b-y)/dy,-.09,1.09)*dr)/2048
  mask=(sg*pos[:,0]>.09)&(a[t].max(1)>x-4)&(a[t].min(1)<x+dx+4)&(b[t].max(1)>y-3)&(b[t].min(1)<y+dy+3)
  V[:,0]+=sg*.0009
  emit(badge,V,t[mask])
  print('badge',x,sg,mask.sum())
shutil.copy('fbshop/base.bgra',w/'cbrrr_hi_decals.bgra')
J['parts']=parts;(w/'cbrrr_hi.bin').write_bytes(out);(w/'cbrrr_hi.json').write_text(json.dumps(J))
layout={str(n):dict(left=dict(m=[[-.49,0,.5],[0,-.45,.27]]),right=dict(m=[[.49,0,.5],[0,-.45,.77]]),shift={}) for n in (29,30,31)}
Path('fbshop/layout.json').write_text(json.dumps(layout))

