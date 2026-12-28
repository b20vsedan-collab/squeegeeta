# The 1991 CR-X's cabin in Forza's own colours: every cabin triangle is matched to the Forza part it came from, by place,
# and takes that part's material colour; the dials and the switches' symbols keep Forza's textures and read the right way.
# Run in the port's work folder: python forza-cabin.py <new folder>. First forza-dump.py in Blender on the source model, and the two
# textures as raw BGRX: test/int33/g.raw (dials, 512x512) and s.raw (symbols over 16,16,17, 512x256). Made for this one car's part
# numbers (INNER, DOOR, 41, 42, 130, 131); the way it works is in docs/vehicle-modding.md, "The cabin's own colours".
import json,shutil,sys,numpy as np
from pathlib import Path
from collections import Counter
src=Path('forza29');w=Path(sys.argv[1]);w.mkdir()
for f in ('crx91.json','crx91.bin','crx91_atlas.bgra','crx91_spec.bgra','crx91_decals.bgra','crx91_collision.json'):shutil.copy(src/f,w/f)
if (src/'fitted').exists():shutil.copytree(src/'fitted',w/'fitted')
d=json.load(open(src/'crx91.json'));b=open(src/'crx91.bin','rb').read()
names=json.load(open('test/int33/names.json'));z=np.load('test/int33/src.npz');T='test/int33/'
def nm(k):
    a,_,m=names[k][0].partition('_LODS0');m=names[k][0].split(' ')[-1].lower();return a,m
GROUPS=('Dash','Floor','CenterConsole','CenterStack','Gauges','Pillar','Doors','Seats','Details','Platform','Trunk','Interior')
keep=np.array([any(c.startswith(GROUPS) for c in n[1]) for n in names])[z['o']]
P=z['p'][keep]*[-1,-1,1]+[0,-.009049694,.2323];O=z['o'][keep];UV=z['uv'][keep][:,0]*[1,-1]+[0,1]   # Forza's v runs up, the atlas's down
allP=np.concatenate([P,P*[-1,1,1],P-[.7,0,0]]);allC=allP.mean(1);N=len(P)
def load(q):
    v=np.frombuffer(b,'<f4',q['vertices']*8,q['at']).reshape(-1,8);t=np.frombuffer(b,'<u4',q['indices'],q['at']+q['vertices']*32).reshape(-1,3).astype(int);return v,t
def near(c):
    out=np.empty(len(c),int);dd=np.empty(len(c))
    for i in range(0,len(c),200):
        q=((c[i:i+200,None]-allC[None])**2).sum(2);out[i:i+200]=q.argmin(1);dd[i:i+200]=np.sqrt(q.min(1))
    return out,dd
def srgb(l):return int(round(255*(12.92*l if l<.0031 else 1.055*l**(1/2.4)-.055)))
L=srgb(.007)+3;K=8
sw={'leather33':((L,L,L+1),.62),'soft33':((L,L,L),.93),'black33':((K,K,K),.5),'fabric33':((srgb(.0704),)*3,.95),'visor33':((srgb(.305),)*3,.8),
 'red33':((srgb(.716),0,0),.5),'lever33':((srgb(.578),4,4),.4),'stack33':((srgb(.0409),srgb(.0242),srgb(.0212)),.6),'button33':((srgb(.205),srgb(.0097),srgb(.0319)),.5),
 'rubber33':((srgb(.0091),srgb(.0086),srgb(.0097)),.85),'steel33':((150,151,150),.35,1.),'mirror33':((190,190,190),.05,1.),'needle33':((214,52,24),.5),'clock33':((10,26,20),.3)}
A=np.memmap(w/'crx91_atlas.bgra',dtype='u1',mode='r+',offset=8,shape=(1024,1024,4));S=np.memmap(w/'crx91_spec.bgra',dtype='u1',mode='r+',offset=8,shape=(512,512,4))
assert not A[256:768,:,:3].any()
cell={}
def put(name,x,y,wd,h,rough,metal=0.):S[y//2:(y+h)//2,x//2:(x+wd)//2]=[255,int(rough*255),int(metal*255),255]
for k,(name,x) in enumerate(sw.items()):
    cx,cy=512+64*(k%8),512+64*(k//8);A[cy:cy+64,cx:cx+64]=[x[0][2],x[0][1],x[0][0],255];put(name,cx,cy,64,64,x[1],x[2] if len(x)>2 else 0.);cell[name]=((cx+32)/1024,(cy+32)/1024)
A[256:768,0:512]=np.fromfile(T+'g.raw','u1').reshape(512,512,4);A[256:512,512:1024]=np.fromfile(T+'s.raw','u1').reshape(256,512,4)
A[256:768,:,3]=255;put('g',0,256,512,512,.5);put('s',512,256,512,256,.5)
tex={'gauges33':(0,.25,.5,.5),'symbols33':(.5,.25,.5,.25)}
for n,c in cell.items():
    x=sw[n];d['looks'][n]=dict(metalness=x[2] if len(x)>2 else 0.,roughness=x[1],colour=[q/255 for q in x[0]])
for n in tex:d['looks'][n]=dict(metalness=0.,roughness=.5,colour=[.05,.05,.05])
def pick(k):
    o,m=nm(k)
    if m.startswith('gls_clear'):return None
    if m.startswith('int_gauges'):return 'gauges33'
    if m.startswith(('int_symbols','int_doortags','nonemissive')):return 'symbols33'
    if m.startswith('labels_unlit'):return 'black33'
    if m.startswith('coloredplastic'):
        return 'visor33' if 'visor' in o else 'button33' if 'doorCardRF' in o else 'stack33' if 'centerStack' in o else 'red33'
    if m.startswith('seatbelt_press'):return 'red33'
    if m.startswith('metalpainted'):return 'lever33' if o.startswith('floor') else 'leather33'
    if m.startswith('gauge_needle'):return 'needle33'
    if m.startswith('mirrorcenter'):return 'mirror33'
    if m.startswith('digital_gauge'):return 'clock33'
    if m.startswith(('steel','chrome')):return 'steel33'
    if m.startswith('fabric_001'):return 'fabric33'
    if m.startswith('fabric_021'):return 'cloth'
    if m.startswith(('suede','hon_seatbelt','seat_belt')):return 'soft33'
    if m.startswith(('rubbertrim','frame')):return 'rubber33'
    if 'leather' in m or m.startswith('stitch'):return 'leather33'
    return 'black33'
out=bytearray();parts=[]
def emit(p,v,t,**k):
    if not len(t):return
    ix,f=np.unique(t.ravel(),return_inverse=True);p=dict(p,at=len(out),vertices=len(ix),indices=len(f),**k);parts.append(p)
    out.extend(v[ix].astype('<f').tobytes());out.extend(f.astype('<u4').tobytes())
def textured(p,v,t,name,uv=None):
    p={a:c for a,c in p.items() if a!='cover'};v=v.copy()
    v[:,6:]=cell[name] if uv is None else uv
    emit(p,v,t,material=name,category='textured',shader='vehicle_mesh.sps',layer='')
how_of={'centerConsoleBezels':Counter({(0,'chassis',46):1})}
DIAL=('gaugeCluster','tach_','speed_','fuel_','temp_')
TURN=('centerStack','centerConsole')
def over(v,t):
    q=v.copy();q[:,0]*=-1;q[:,3]*=-1;return q,t[:,[0,2,1]]
INNER=(38,43,44,45,46,47,48);DOOR=(53,54,59,60);tally=Counter();worst=0;labels=[];dials=[]
for i,p in enumerate(d['parts']):
    v,t=load(p)
    if i in (130,131):continue          # the drawn-on dial marks, now Forza's own dials
    if i==42:                           # the console's bright ring was painted with the car's trim
        j,dd=near(v[t,:3].mean(1));ring=np.array([dd[k]<1e-4 and nm(O[j[k]%N])==('centerConsoleBezels_a','chrome') for k in range(len(t))])
        textured(p,*over(v,t[ring]),'steel33');emit(p,v,t[~ring]);tally['steel33']+=int(ring.sum());continue
    if i==41:
        j,dd=near(v[t,:3].mean(1));ring=np.array([dd[k]<1e-4 and j[k]<N and nm(O[j[k]%N])[0].startswith(TURN) for k in range(len(t))])
        emit(p,*over(v,t[ring]));emit(p,v,t[~ring]);print('chrome turned',int(ring.sum()));continue
    if i not in INNER+DOOR:emit(p,v,t);continue
    j,dd=near(v[t,:3].mean(1));worst=max(worst,float(np.percentile(dd,99)))
    kind=np.array([str(pick(O[k%N])) for k in j])
    for k in j:how_of.setdefault(nm(O[k%N])[0].split('_a')[0],Counter())[(k//N,p['bone'],i)]+=1
    far=dd>.002
    if far.any():print('part',i,'unmatched',int(far.sum()),'of',len(t),'max %.4f'%dd.max())
    turned=np.array([k//N==1 and nm(O[k%N])[0].startswith(DIAL) and nm(O[k%N])[1]!='int_gauges' for k in j])
    if turned.any():dials+=[(p,int(k)) for k in j[turned]];kind[turned]='None'
    pedal=np.array([k//N==0 and nm(O[k%N])[0].startswith('pedal') for k in j])
    if pedal.any():
        q=v.copy();q[:,0]-=.7
        for name in np.unique(kind[pedal]):textured(p,q,t[pedal&(kind==name)],name)
        print('pedals moved',int(pedal.sum()),q[t[pedal],:3].min((0,1)).round(2),q[t[pedal],:3].max((0,1)).round(2));kind[pedal]='None'
    stack=np.array([k//N==0 and nm(O[k%N])[0].startswith(TURN) for k in j])
    if stack.any():
        for name in np.unique(kind[stack]):
            if name!='None' and name not in tex:textured(p,*over(v,t[stack&(kind==name)]),name)
        print('stack and console turned',i,int(stack.sum()));kind[stack]='None'
    for name in np.unique(kind):
        m=t[kind==name];tally[name]+=len(m)
        if name=='None':continue        # the glass over dials and radio was drawn as a solid panel
        if name=='cloth':emit(dict(p,category='paint',material='trim [ID 47]',layer='ID 47',shader='vehicle_paint1.sps'),v,m);continue
        if name in tex:labels+=[(p,int(k)) for k in j[kind==name]];continue
        textured(p,v,m,name)
# Dials and symbols: Forza's own pieces again. The dashboard was turned over for the left-hand seat, which turned its
# writing over too, so each piece goes to its place as it was, not turned.
for k in range(N):
    o,m=nm(O[k])
    if pick(O[k])!='symbols33' or 'steeringWheel' in o:continue
    base=o.split('_label')[0]
    if base not in how_of:print('no base for',names[O[k]][0]);continue
    (h,bone,i),_=how_of[base].most_common(1)[0];labels.append((d['parts'][i],h*N+k))
print({k:v.most_common(3) for k,v in how_of.items() if any(x in k for x in('dash','Stack','Column','Console','floor','doorCard','gauge'))})
seen=set();groups={}
for p,k in labels:
    if k in seen:continue
    seen.add(k);groups.setdefault((k//N,O[k%N],p['bone'],p['object']),(p,[]))[1].append(k%N)
flipped=0
for (how,o,*_),(p,ks) in groups.items():
    q=P[ks];u=UV[ks];name=pick(o);x0,y0,wd,h=tex[name]
    if name=='symbols33':u=np.clip(u,0,1)
    # connected pieces
    key={};par=list(range(len(ks)))
    def find(a):
        while par[a]!=a:a=par[a]
        return a
    for a,tri in enumerate(np.round(q,4)):
        for c in tri:
            r=key.setdefault(tuple(c),a);par[find(a)]=find(r)
    root=np.array([find(a) for a in range(len(ks))]);turn=how==1 or nm(o)[0].startswith('centerStack')
    v=np.zeros((len(ks)*3,8),'f4');ids=np.unique(root);box={r:(q[root==r].min((0,1)),q[root==r].max((0,1))) for r in ids}
    # a row of like buttons keeps its order from left to right
    place={r:r for r in ids}
    if nm(o)[0].startswith('centerStack'):
        size=lambda r:(box[r][1]-box[r][0])[[0,2]];mid=lambda r:(box[r][1]+box[r][0])/2;left=list(ids)
        while left:
            r=left[0];row=[e for e in left if np.all(abs(size(e)-size(r))<.0035) and abs(mid(e)[2]-mid(r)[2])<.004]
            left=[e for e in left if e not in row];row.sort(key=lambda e:mid(e)[0])
            for e,f in zip(row,row[::-1]):place[e]=f
            if len(row)>1:print('  row of',len(row),'at height',mid(r)[2].round(3))
    for r in ids:
        s=root==r;g=q[s].copy()
        if name=='gauges33' and how==1 or how==2:g=g-[.7,0,0]
        elif turn:
            to=q[root==place[r]].reshape(-1,3)*[-1,1,1];ch=(to.min(0)+to.max(0))/2;cg=(box[r][0]+box[r][1])/2
            M=np.c_[to[:,0]-ch[0],to[:,2]-ch[2],np.ones(len(to))];pl=np.linalg.lstsq(M,to[:,1],rcond=None)[0];res=abs(M@pl-to[:,1]).max()
            g[:,:,0]+=ch[0]-cg[0];g[:,:,2]+=ch[2]-cg[2];g[:,:,1]=(g[:,:,0]-ch[0])*pl[0]+(g[:,:,2]-ch[2])*pl[1]+pl[2]-res-.0002;flipped+=1
            if res>.002:print('  not flat',names[o][0][:40],round(float(res),4))
        n=np.cross(g[:,1]-g[:,0],g[:,2]-g[:,0]);n/=np.maximum(np.linalg.norm(n,axis=1),1e-12)[:,None]
        rows=np.repeat(s,3)
        if name=='symbols33':g=g+n[:,None]*.0006
        v[rows,:3]=g.reshape(-1,3);v[rows,3:6]=np.repeat(n,3,0)
    v[:,6]=x0+wd*u.reshape(-1,2)[:,0];v[:,7]=y0+h*u.reshape(-1,2)[:,1]
    t=np.arange(len(v)).reshape(-1,3);back=v[t,3:6].mean(1)[:,1]>.2
    print('label',names[o][0][:50],p['bone'],'how',how,len(t),'facing front',int(back.sum()),v[:,:3].min(0).round(2),v[:,:3].max(0).round(2))
    textured(p,v,t,name,v[:,6:].copy())
done=set()
nv=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]);nv/=np.maximum(np.linalg.norm(nv,axis=1),1e-12)[:,None]
bykind={}
for p,k in dials:
    if k not in done:done.add(k);bykind.setdefault(pick(O[k%N]),(p,[]))[1].append(k%N)
for name,(p,ks) in bykind.items():
    if name is None:continue
    v=np.zeros((len(ks)*3,8),'f4');v[:,:3]=(P[ks]-[.7,0,0]).reshape(-1,3);v[:,3:6]=np.repeat(nv[ks],3,0)
    textured(p,v,np.arange(len(v)).reshape(-1,3),name);print('dials moved',name,len(ks))
print(dict(tally),'99%% within %.5f'%worst,'pieces turned back',flipped)
d['parts']=parts;A.flush();S.flush();(w/'crx91.bin').write_bytes(out);(w/'crx91.json').write_text(json.dumps(d,indent=1))
