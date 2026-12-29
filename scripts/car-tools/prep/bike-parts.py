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
    if k.get('category',q['category'])=='paint' and k.get('layer',q['layer']) in('ID 110','ID 4','PRIMARY') and 'cut' not in k:
        # the collar under the fuel cap would share the wedge's place in the livery's sheet: as ID 108 it has a blank one, in the same paint
        c=v[t,:3]*(.9305,.9325,1)+(0,.0275,-.168);u=(np.abs(c[:,:,0]).max(1)<.0775)&(c[:,:,2].min(1)>.455)&(c[:,:,1].min(1)>.06)&(c[:,:,1].max(1)<.26)
        if u.any():print('collar',u.sum(),q['object']);emit(q,v,t[u],'fuel cap collar',**{**k,**zone(108)});emit(q,v,t[~u],note,**k);return
    if k.get('category',q['category'])=='paint' and k.get('layer',q['layer']) in BODY and not k.pop('cut',False):
        for i,(vv,tt) in enumerate(halves(v,t)):emit(q,vv,tt,note,cut=True,**{**k,'object':k.get('object',q['object'])})
        return
    k.pop('cut',None)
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
# IDs the shop's frame material (6) and engine material (15, 22, 25) paint, and the caliper's; the first model's part drawn with a paint shader
def zone(n,q=None):return dict(material='area%d [ID %d]'%(n,n),layer='ID %d'%n,shader=P['ID 126']['shader'],category='paint')
FIT=np.array([[.9305,0],[.9325,.0275],[1,-.168]])  # source -> bike, as the port places it
def grips(v,t):
    """each side's grip, switches and lever turned as one onto the place the rider's hands take (the stock grips'), the bar bending to them"""
    c=comps(v,t);w=np.zeros(len(v));p=v[:,:3]*FIT[:,0]+FIT[:,1];n=v[:,3:6].astype(float);side=np.ones(len(v))
    for r in np.unique(c):
        i=np.unique(t[c==r]);lo,hi=v[i,:3].min(0),v[i,:3].max(0);m=(lo[0]+hi[0])/2
        side[i]=np.where(v[i,0]<0,-1,1) if lo[0]*hi[0]<0 else np.sign(m)
        if min(abs(lo[0]),abs(hi[0]))>.146 and lo[0]*hi[0]>0:w[i]=1
        else:x=np.clip((abs(v[i,0])-.15)/.06,0,1);w[i]=x*x*(3-2*x)
        if .12<m<.17 and lo[2]>.6:w[i]=0  # the brake's reservoir stays on the yoke
    for s in(-1,1):
        end,inner=np.array([.318*s,.435,.352]),np.array([.210*s,.505,.425]);to,al=np.array([.373*s,.408,.352]),np.array([.955*s,-.279,-.152])
        a=end-inner;a/=np.linalg.norm(a);b=al/np.linalg.norm(al);x=np.cross(a,b);k=np.array([[0,-x[2],x[1]],[x[2],0,-x[0]],[-x[1],x[0],0]]);R=np.eye(3)+k+k@k/(1+a@b)
        i=side==s;q=(p[i]-end)@R.T+to;p[i]+=(q-p[i])*w[i,None];g=n[i]@R.T;n[i]+=(g-n[i])*w[i,None]
    v=v.copy();v[:,:3]=(p-FIT[:,1])/FIT[:,0];v[:,3:6]=n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-9);return v
CAPR=.0765;ce0=(-.002,.142)
for q in J['parts']:
    v,t=load(q);o,L=q['object'],q['layer'];c=comps(v,t);u,inv=np.unique(c,return_inverse=True)
    lo=np.full((len(u),3),9.);hi=-lo;np.minimum.at(lo,inv,v[t,:3].min(1).astype(float));np.maximum.at(hi,inv,v[t,:3].max(1).astype(float));lo,hi=lo[inv],hi[inv];mid=(lo+hi)/2
    if o=='banco':
        f=mid[:,1]>-.57;emit(q,v,t[f],'seat front',bone='seat_dside');emit(q,v,t[~f],'seat rear',bone='seat_pside')
    elif o=='retrovisor':
        n='mirrorglass_'  # (housing too: the indicators hang from mirror_l and _r, which the shop's mirrors would hide with it)
        for s,m in(('l',mid[:,0]<0),('r',mid[:,0]>=0)):emit(q,v,t[m],n+s,bone=n+s)
    elif o=='glass' and q['category']=='glass':
        ws=(hi[:,2]>.78);lens=(hi[:,1]>.85)&(abs(mid[:,0])>.1)&~ws
        emit(q,v,t[ws],'windscreen',bone='windscreen')
        for s,m in(('l',mid[:,0]<0),('r',mid[:,0]>=0)):emit(q,v,t[lens&m],'lens '+s,bone='headlight_'+s,object='headlight_'+s)
        emit(q,v,t[~ws&~lens])
    elif o=='escape':
        f=hi[:,1]<0
        if q['material']=='metal' and hi[:,2].max()<.2:emit(q,v,t,'headers',**zone(15))
        else:
            f=v[t,1].mean(1)<-.45;emit(q,v,t[f],'exhaust',bone='exhaust_01_mtrbk_skinbone');emit(q,v,t[~f],'mid pipe, stays under every exhaust',bone='bodyshell',object='mid pipe')
    elif o=='handlebars':emit(q,grips(v,t),t,'handlebars')
    elif o=='painel' and q['material']=='vehicle_generic_black_plastic':  # painted digits and bars of both small screens: the live one stands there
        bl,bh=lo*FIT[:,0]+FIT[:,1],hi*FIT[:,0]+FIT[:,1];n=np.bincount(inv)[inv]
        f=(n<60)&(bl[:,1]>.622)&(bh[:,1]<.664)&(((bl[:,0]>.022)&(bh[:,0]<.112))|((bl[:,0]>-.0835)&(bh[:,0]<-.05)))&(bh[:,0]-bl[:,0]<.03);tally['painted digits, left out']+=int(f.sum());emit(q,v,t[~f])
    elif o=='painel' and 'smallspecmap' in q['material']:tally['painted dials, left out']+=len(t)
    elif o=='partes' and L=='ID 7':emit(q,v,t,'subframe and pegs',**zone(6))
    elif o=='partes' and q['material']=='metal':emit(q,v,t,'bolts and rearsets',**zone(25))
    elif o=='partes' and q['material']=='preto fosco':
        f=(lo[:,1]<-.25)&(hi[:,2]<-.12);tally['side stand, the stock one takes its place']+=int(f.sum());emit(q,v,t[~f])
    elif o=='carenagem' and L in('ID 6','ID 126') and len(t)>9000:emit(q,v,t,'engine covers',**zone(22))
    elif o=='forks_l' and q['material']=='preto fosco':
        f=(hi[:,1]<.665)&(lo[:,1]>.575)&(lo[:,2]>-.14)&(hi[:,2]<.035);emit(q,v,t[f],'calipers',bone='caliper_f',**zone(32));emit(q,v,t[~f])
    elif o=='paralama traseiro':emit(q,v,t,'rear mudguard',bone='mudguard_r')
    elif o=='forks_rear':
        f=(lo[:,1]<-.36)&(hi[:,2]<.21);emit(q,v,t[f],'swingarm',bone='swingarm_mesh',**(zone(6) if L=='ID 61' else zone(25) if q['material']=='metal' else {}));emit(q,v,t[~f],**(zone(6) if L=='ID 61' else zone(25) if q['material']=='metal' else {}))
    elif o=='brakelight_m':emit(q,v,t,'plate light',bone='fairing_01_mtrbk_skinbone',object='plate light',shader=silver['shader'])
    elif o=='rabeta' and q['category']!='paint':
        f=((lo[:,1]<-1.02)&(hi[:,2]<.56))|((abs(mid[:,0])>.09)&(lo[:,1]<-.985)&(lo[:,2]>.48)&(hi[:,2]<.56)&(hi[:,0]-lo[:,0]<.09));lamp=f&(lo[:,2]>.38)&(hi[:,2]>.545)&(hi[:,0]-lo[:,0]>.19)&(v[t,2].mean(1)>.478)  # the tail lamp's box stays when the bracket goes
        emit(q,v,t[f&~lamp],'plate bracket',bone='fairing_01_mtrbk_skinbone');emit(q,v,t[lamp],'tail lamp box',bone='bodyshell');emit(q,v,t[~f])
    elif o=='vidro rab':
        f=abs(mid[:,0])<.12;hi_=f&(lo[:,2]>.48);emit(q,v,t[hi_],'tail lamp lens',bone='bodyshell');emit(q,v,t[f&~hi_],'plate light lens',bone='fairing_01_mtrbk_skinbone');emit(q,v,t[~f])
    elif o=='headlight_l.001':tally['lamp twice, left out']+=len(t)
    elif o in('extralight_1','extralight_2','headlight_l'):
        b={'extralight_1':'headlight_l','extralight_2':'headlight_hi_l','headlight_l':'headlight_hi_r'}[o];emit(q,v,t,b,bone=b,object=b)
    elif o=='forks_l' and L=='ID 2':emit(q,v,t,'front mudguard',**{**zone(108),'bone':'spring_fender_f'})  # with the body's colour, like the real one (ID 2 stays black in every spray)
    elif L=='ID 6' and len(t)==37710:emit(q,v,t,'frame',**zone(6))
    elif L=='ID 6':emit(q,v,t,'covers',**paint(126))
    elif o=='bodyshell' and L=='ID 126' and q['material'].startswith('matte'):emit(q,v,t,'front panel',**paint(111))
    elif L=='ID 112' or (o=='bodyshell' and L=='ID 4'):
        ce=v[t,:3];cap=(np.hypot(ce[...,0]-ce0[0],ce[...,1]-ce0[1]).max(1)<CAPR)&(ce[...,2].min(1)>.61);tally['fuel cap, the stock one takes its place']+=int(cap.sum())
        if L=='ID 4':emit(q,v,t[~cap]);continue
        r=~cap;n=under(v[t[r],:3].mean(1).astype(float))
        for k in np.unique(n):emit(q,v,t[r][n==k],'design back to ID %d'%k,**paint(int(k)))
    else:emit(q,v,t)
J['bones']['exhaust'][0]=0.;J['parts']=parts;(w/'bati_hi.bin').write_bytes(out);(w/'bati_hi.json').write_text(json.dumps(J));print(dict(tally));print(sum(q['indices']//3 for q in parts))
