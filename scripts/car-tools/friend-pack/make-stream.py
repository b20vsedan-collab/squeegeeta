"""The friend packs as loose files for VISE: no loader, no installer, no changed game file. Made from the finished packs, all in one go.
python -I make-stream.py <folder of the finished packs> <game folder> <names.txt> <the game's own tables> <out folder>. See docs/friend-packs.md."""
import sys,os,json,struct,zlib,shutil,zipfile
H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H)
from friendpack import *
P,G,NM,ST,O=[a.replace('\\','/').rstrip('/') for a in sys.argv[1:6]];C=json.load(open(H+'/packs.json'));M=C['mods']
u=lambda b,i:struct.unpack_from('<I',b,i)[0];q=lambda b,i:struct.unpack_from('<Q',b,i)[0]
NAME={}
for l in open(NM):a,r,*x=l.rstrip('\n').split('\t');NAME[(a,int(r,16))]=x      # path, kind, the game's flags, number, archive, nested archive
REG='6C515F365F7BDF08';stock=lambda h:open(ST+'/%s.stock'%h,'rb').read()
def unpack(folder,n,l):
    """An entry's data as the game has it in memory: pieces, each stored or zlib."""
    o=place(l)-SPLIT[n];r=rec(l);f=open(folder+'/data/'+n+'.bin','rb');f.seek(o);b=f.read(size(l));f.close();out=bytearray()
    if len(r)==20:
        want=(u(r,0)&0x7FFFFFF0)+(u(r,4)&0xFFFFFFF0);at=16
        while len(out)<want:d=zlib.decompressobj();out+=d.decompress(b[at:]);at=len(b)-len(d.unused_data);at+=-at%16
    else:
        want=q(r,16);t=bytes.fromhex(l.split(' ')[6])
        for i in range(0,len(t),8):v=q(t,i);a=(v>>32&0xFFFFFFF)*16;out+=b[a:a+(-v&0xFFFF or 65536)] if not v>>60&3 else zlib.decompress(b[a:a+(-(v>>16)&0xFFFF or 65536)])
        out=out[:want]
    assert len(out)==want,('wrong size',l[:60],len(out),want);return bytes(out)
def loose(v,p):
    """The 16 bytes in front of a loose resource: its version is in the lowest four bits of both sizes."""
    return struct.pack('<4sIII',b'RSC8',((v&15)<<4|p&15)|0x1F00,v,p)
def fnv(b):
    h=0xcbf29ce484222325
    for c in b:h=(h^c)*0x100000001b3&0xFFFFFFFFFFFFFFFF
    return h
FNV={}
def diff(h,new):
    old=stock(h);assert len(old)==len(new),('another size',h);runs=[];i=0;n=len(old)
    for a in range(0,n,4096):
        if old[a:a+4096]==new[a:a+4096]:continue
        for i in range(a,min(a+4096,n)):
            if old[i]!=new[i]:
                if runs and i-runs[-1][1]<=8 and i-runs[-1][0]<1<<20:runs[-1][1]=i+1
                else:runs.append([i,i+1])
    # (Never the game's bytes between two changes of ours: another mod may have changed those. So only what differs.)
    fine=[]
    for a,b in runs:
        i=a
        while i<b:
            if old[i]==new[i]:i+=1;continue
            j=i
            while j<b and old[j]!=new[j]:j+=1
            fine.append((i,j));i=j
    FNV.setdefault(h,fnv(old));return struct.pack('<8sQQII',b'S21DIFF1',n,FNV[h],len(fine),0)+b''.join(struct.pack('<II',a,b-a)+new[a:b] for a,b in fine)
def apply(d,b):
    b=bytearray(b);at=32
    for _ in range(u(d,24)):o,l=struct.unpack_from('<II',d,at);b[o:o+l]=d[at+8:at+8+l];at+=8+l
    assert at==len(d);return bytes(b)
# ---- the checksum of a table several mods change
def psum(b):
    c=b.index(b'CHKS',len(b)-64);h=0x3FAC7125
    for i,x in enumerate(b):
        x=0 if c+8<=i<c+16 else x-256 if x>127 else x;h=(h+x)*1025&0xFFFFFFFF;h^=h>>6
    h=h*9&0xFFFFFFFF;h^=h>>11;return h*32769&0xFFFFFFFF,struct.unpack_from('>I',b,c+12)[0],c
# Every block of changes leaves the running sum as it found it, by the lowest bits of its own last six sizes (about a millionth of each). So the game's own
# checksum stays right with any set of the mods, in whatever number.
QUIET={'113A37D950E3BEC5'}
def quiet(h,me,b):
    import numpy as np
    U=np.uint32;inv=U(pow(1025,-1,1<<32));sx=lambda v:v.astype(np.int8).astype(np.int32).astype(U)
    def fw(x,v):x=(x+sx(v))*U(1025);return x^x>>U(6)
    def bw(x,v):
        z=x
        for _ in range(5):z=x^z>>U(6)
        return z*inv-sx(v)
    s=stock(h);b=bytearray(b);c=s.index(b'CHKS',len(s)-64);b[c:]=s[c:];runs=[]
    for k in range(c):
        if b[k]!=s[k]:
            if runs and k-runs[-1][1]<=64:runs[-1][1]=k+1
            else:runs.append([k,k+1])
    def walk(x,d,back=False):
        for v in (reversed(d) if back else d):x=(bw if back else fw)(x,np.array([v],np.uint8))
        return x
    here=np.array([0x3FAC7125],U);at=0
    for a,e in runs:
        a&=~3;e=e+3&~3;own=[k for k in range(a,e,4) if b[k:k+4]!=s[k:k+4] and 1e-3<abs(struct.unpack_from('<f',b,k)[0])<1e3];assert len(own)>5,('too few sizes to change',me,a);k=own[-6:]
        here=walk(here,s[at:a]);want=walk(here,s[a:e]);n=np.arange(1<<24,dtype=U);x=np.broadcast_to(walk(here,b[a:k[0]]),n.shape)
        for t in range(3):x=fw(x,n>>U(8*t)&U(255));x=walk(x,b[k[t]+1:k[t+1]])
        y=np.broadcast_to(walk(want,b[k[5]+1:e],True),n.shape)
        for t in(5,4,3):
            y=bw(y,n>>U(8*(t-3))&U(255))
            if t>3:y=walk(y,b[k[t-1]+1:k[t]],True)
        o=np.argsort(y);z=y[o];f=np.searchsorted(z,x);f[f==len(z)]=0;hit=np.flatnonzero(z[f]==x);assert len(hit),('no such bytes',me,a);i=hit[0];w=int(n[i])|int(n[o[f[i]]])<<24
        for t in range(6):b[k[t]]=w>>8*t&255
        assert walk(here,bytes(b[a:e]))[0]==want[0];here=want;at=e
    got,want,_=psum(b);assert got==want,('the checksum',h,me);return bytes(b)
# ---- the vehicles' information: ours is longer (lists of hidden bones at its end). Here it keeps its size: the lists go where the game has the
# same one already, or in the room of the lists they replace.
def blocks(b):t=q(b,0x38)-0x50000000;return [(u(b,t+16*k+4),q(b,t+16*k+8)-0x50000000) for k in range(struct.unpack_from('<H',b,0x4c)[0])],t
def lists(b):
    s=stock(REG);B0,t=blocks(s);B1,_=blocks(b);A=memoryview(b[:len(s)]).cast('I');S=memoryview(s).cast('I');edit=[];new=[]
    ch=[i*4 for i in range(len(S)) if A[i]!=S[i] and i*4>=0x60 and not t<=i*4<t+16*len(B0)];ptr=set()
    for x in ch:
        for r in(x,x-4):
            v=q(b,r);k=v&0xFFFFF
            if r not in ptr and 0<k<=len(B0) and B1[k-1]!=B0[k-1] and (v>>20&0x7FFFFFFFFFF)>=B0[k-1][0] and (v>>20&0x7FFFFFFFFFF)<B1[k-1][0]:
                ptr|={r};n=u(b,r-8);a=B1[k-1][1]+(v>>20&0x7FFFFFFFFFF);w=struct.unpack_from('<%dI'%n,b,a);v0=q(s,r);old=struct.unpack_from('<%dI'%u(s,r-8),s,B0[k-1][1]+(v0>>20&0x7FFFFFFFFFF)) if v0&0xFFFFF==k else ()
                # (Only the default sticker more than the game's list: that one stays the game's. It shows nothing, and there is no room for a longer one.)
                if old and set(w)-set(old)=={0x0C5CF9A9} and set(old)<=set(w):continue
                new.append((r,k,v>>63<<63,w))
    skip={r+d for r in ptr for d in(-8,-4,0,4)};return [(x,b[x:x+4]) for x in ch if x not in skip],new
def joined(v):
    out=[]
    for a,n in sorted(map(tuple,v)):
        if out and a<=out[-1][0]+out[-1][1]:out[-1][1]=max(out[-1][1],a+n-out[-1][0])
        else:out.append([a,n])
    return out
def register(all_,more={}):
    """all_: {mod: its register}. The same for each mod whatever the others are. more: {mod: lists of the game to move aside as well}."""
    s=stock(REG);B0,_=blocks(s);L={m:lists(b) for m,b in all_.items()}
    for m,x in more.items():L[m][1].extend(x)
    mine={r for _,n in L.values() for r,*_ in n};W=memoryview(s).cast('I')
    rooms={}
    for m,(_,n) in L.items():
        for r,k,_,w in n:
            v=q(s,r)
            if v and u(s,r-8):rooms.setdefault(v&0xFFFFF,set()).add((v>>20&0x7FFFFFFFFFF,u(s,r-4)*4,m))
    # A room counts only if no other record reads any of it.
    for k in rooms:
        used=[]
        for i in range(0,len(W)-1):
            if W[i]&0xFFFFF==k and i*4 not in mine:
                v=q(s,i*4);o=v>>20&0x7FFFFFFFFFF
                if o<B0[k-1][0] and i>1 and 0<W[i-2]<=W[i-1]<4096 and not o%4 and o+W[i-1]*4<=B0[k-1][0]:used.append((o,o+W[i-1]*4))
        rooms[k]=sorted(x for x in rooms[k] if not any(a<x[0]+x[1] and x[0]<b for a,b in used));print('block',k,'rooms',len(rooms[k]),'other lists',len(used))
    out={}
    for m,(edit,new) in L.items():
        b=bytearray(s);free={k:[[a,n] for a,n,o in v if o==m and not any(a==a2 and o2!=m for a2,_,o2 in v)] for k,v in rooms.items()};free={k:joined(v) for k,v in free.items()};done={};how=[0,0]
        for x,w in edit:b[x:x+4]=w
        for r,k,hi,w in sorted(new,key=lambda x:-len(x[3])):
            at=done.get((k,w))
            if at is None:
                blk=W[B0[k-1][1]//4:(B0[k-1][1]+B0[k-1][0])//4];n=len(w);ws=set(w);busy=[(a,a+c) for a,c,_ in rooms.get(k,())]
                old=[x for x in [(q(s,rr)>>20&0x7FFFFFFFFFF,u(s,rr-4)*4) for _,nn in L.values() for rr,kk,*_ in nn if q(s,rr)&0xFFFFF==k]]
                for j in range(len(blk)-n+1):
                    if blk[j] in ws and set(blk[j:j+n])==ws and not any(a<j*4+n*4 and j*4<a+c for a,c in old):at=j*4;how[0]+=1;break
                else:
                    f=min((x for x in free.get(k,[]) if x[1]>=n*4),key=lambda x:x[1],default=None)
                    if not f:
                        # Two rooms with a little list of somebody else's between them, which the game has a second time: that one is read there, and the rooms are one.
                        v=sorted((a,a+c) for a,c,o in rooms.get(k,()) if o==m);aside=[]
                        for (_,e),(a,_) in zip(v,v[1:]):
                            if not 0<a-e<=16:continue
                            for i in range(2,len(W)-1):
                                o=W[i]>>20|W[i+1]<<12
                                if W[i]&0xFFFFF==k and i*4 not in mine and 0<W[i-2]<=W[i-1]<=4 and e<=(o&0x7FFFFFFFFFF)<a and (o&0x7FFFFFFFFFF)+4*W[i-1]<=a:
                                    z=B0[k-1][1]+(o&0x7FFFFFFFFFF);aside.append((i*4,k,q(s,i*4)>>63<<63,struct.unpack_from('<%dI'%W[i-2],s,z)))
                        assert aside and m not in more,('no room for a list',m,k,n,free.get(k));print(m,'moves aside',[(r,['%08X'%z for z in w]) for r,_,_,w in aside]);return register(all_,{**more,m:aside})
                    at=f[0];f[0]+=n*4;f[1]-=n*4;a=B0[k-1][1]+at;b[a:a+n*4]=struct.pack('<%dI'%n,*w);how[1]+=1
                done[(k,w)]=at
            struct.pack_into('<IIQ',b,r-8,len(w),len(w),hi|at<<20|k)
        out[m]=bytes(b);print(m,'register:',len(edit),'values,',len(new),'lists,',how[0],'of them the game has,',how[1],'in replaced ones')
    return out,L
def read_lists(b,L):B,_=blocks(b);return {r:set(struct.unpack_from('<%dI'%u(b,r-8),b,B[k-1][1]+(q(b,r)>>20&0x7FFFFFFFFFF))) for r,k,*_ in L}
# ---- the painted designs: pictures added to the game's texture pool by VISE. A new one has to come after the pool's last name.
def pool(f):
    f.seek(0);h=f.read(16);n=u(h,4);rows=struct.unpack('<%dQ'%n,f.read(n*8));e=(24+(n-1)*8+255)//256*256;f.seek(e);x=f.read(16);assert x[:4]==b'ETPF';c=u(x,8);r=f.read(c*24)
    ch=[((a>>30&0x3FFFFF)*4096,(b>>30&0x3FFFFF)*4096,(a&0x3FFFFFF)*256,(b&0x3FFFFFF)*256,a>>26&15) for a,b in zip(rows,rows[1:])]
    return {q(r,c*16+i*8):r[i*16:i*16+16] for i in range(c)},ch
def designs(tmp):
    """{old name: (new name, .dgtex)} of every picture our packs add."""
    last=max(M,key=lambda m:len(m.get('stickers',[])));f=open(P+'/'+last['folder']+'/data/stickers.bin','rb');h=f.read(88);leaf=h[8:72].rstrip(b'\0').decode();rel='data\\ttdb\\vehicles\\'+leaf;src=G+'/data/ttdb/vehicles/'+leaf
    shutil.copyfile(src,tmp);os.chmod(tmp,0o600)
    with open(tmp,'r+b') as t:
        for _ in range(q(h,80)):
            a,n=struct.unpack('<qq',f.read(16))
            if n>=0:t.seek(a);t.write(f.read(n));continue
            t.seek(0,2);end=t.tell()
            while end>a:k=min(8<<20,end-a);t.seek(end-k);b=t.read(k);t.seek(end-k-n);t.write(b);end-=k
    old,_=pool(open(src,'rb'));t=open(tmp,'rb');now,ch=pool(t);out={};nxt=max(old)|0xFFFF;shard,count=[int(x) for x in leaf[:-5].split('_')[-2:]]
    va=lambda r:(u(r,8)&0x1FFFFF)*4096
    new=sorted(k for k in now if k not in old);base=sorted({va(now[k]) for k in now if u(now[k],8)&0x1FFFFF not in(0,0x1FFFFF)}|{ch[-1][1]})
    for i,k in enumerate(new):
        r=now[k];a=va(r);e=next(x for x in base if x>a);c=[x for x in ch if a<=x[0]<e];assert c[0][0]==a and c[-1][1]<=e and len(c)<=32,('pieces',k);d=b''
        for v0,v1,o0,o1,codec in c:
            t.seek(o0);x=t.read(o1-o0);y=x[:v1-v0] if o1-o0==v1-v0 and x[:1]!=b'\x78' else zlib.decompress(x) if x[:1]==b'\x78' else None
            assert y is not None and len(y)==v1-v0,('piece',codec,len(x),v1-v0);d+=y
        nk=(nxt+1+i*2)&~count|shard;assert nk<1<<64 and nk not in now and nk>max(old)
        mode=u(r,4)>>23;align=65536 if not mode>>1&15 else 4096;rr=bytearray(r);struct.pack_into('<I',rr,8,u(r,8)&~0x1FFFFF)
        hd=bytearray(512);struct.pack_into('<4sIIIQ16sII%dI'%len(c),hd,0,b'DGTX',2,2,align,nk,bytes(rr),len(d),len(c),*[v1-v0 for v0,v1,*_ in c]);struct.pack_into('<H%ds'%len(rel),hd,176,len(rel),rel.encode())
        assert len(d)%4096==0;out[k]=(nk,bytes(hd)+d)
    t.close();os.remove(tmp);print(len(out),'pictures, new names from %016X'%(nxt+1));return out
if __name__=='__main__':
    os.makedirs(O,exist_ok=True);T={};R={};work={}
    D=designs(O+'/pool.tmp')
    for m in M:
        F=P+'/'+m['folder'];work[m['id']]=[]
        for n,t,l in pack_lines(F):
            w=l.split(' ');name=NAME[(w[1],int(w[2],16))]
            if '+' in t:
                if set(t.split(':')[1].split('+'))=={x['id'] for x in M}:R['all']=unpack(F,n,l)
                continue
            b=unpack(F,n,l)
            if name[3]==REG:R[m['id']]=b
            else:work[m['id']].append((name,rec(l),b))
    reg,L=register({k:v for k,v in R.items() if k!='all'});allreg=stock(REG);tables={}
    for m in M:
        i=m['id'];p=O+'/'+m['folder'].replace('-Mod','-Stream');shutil.rmtree(p,ignore_errors=True);k=p+'/packages/'+m['stream'];os.makedirs(k+'/stream');os.makedirs(k+'/tables');J=[];used=set()
        def table(name,b):
            h=name[3];d=diff(h,b);assert apply(d,stock(h))==b;f=(name[0].split('.')[0]+'.s21diff');open(k+'/tables/'+f,'wb').write(d);tables.setdefault(h,[]).append((i,d))
            known={REG:'register','92769C3150AB96C9':'models'}.get(h);J.append({'entry':known,'data':f} if known else {'entry':'0x'+h.lower(),'file':name[4],'archive':'0x'+name[5].lower(),'data':f});print('  table',name[0],u(d,24),'changes',len(d),'bytes')
        print(m['title'])
        for name,r,b in work[i]:
            if name[1]=='11':
                b=bytearray(b)
                for old,(nk,dg) in D.items():
                    x=struct.pack('<Q',old);a=b.find(x)
                    while a>=0:
                        if not a%8:b[a:a+8]=struct.pack('<Q',nk);used.add(old)
                        a=b.find(x,a+1)
                table(name,quiet(name[3],i,b) if name[3] in QUIET else bytes(b));continue
            v,g=u(r,0),u(r,4);gs=int(name[2],16)
            assert (v&15,g&15)==(gs&15,gs>>32&15),('another version than the game\'s',name);assert '/' not in name[0]
            open(k+'/stream/'+name[0],'wb').write(loose(v,g)+b)
        table([n for n in NAME.values() if n[3]==REG][0],reg[i])
        json.dump({'schema':'vise.table_merge.v1','description':m['title'],'diffs':J},open(k+'/tables/tables.json','w'),indent=2)
        if used:
            os.makedirs(k+'/textures')
            for o in used:open(k+'/textures/%s_%04x.dgtex'%(i,D[o][0]&0xFFFF),'wb').write(D[o][1])
        json.dump({'schema':'vise.mod.v1','id':m['stream'],'name':m['title'],'version':'1.0.0'},open(k+'/vise.mod.json','w'),indent=2)
        open(p+'/README.txt','w',newline='').write(open(H+'/readme/stream-%s.txt'%i).read().replace('\n','\r\n'))
        print('  ',len(os.listdir(k+'/stream')),'models,',len(used),'pictures,',len(J),'tables')
    # Any set of the mods, as VISE puts the changes together: the tables hold what the launcher's own pack has.
    for s in subsets(tables and [m['id'] for m in M]):
        for h,ds in tables.items():
            b=stock(h)
            for i,d in ds:
                if i in s:b=apply(d,b)
            if b.find(b'CHKS',len(b)-64)>0:g,w,_=psum(b);assert g==w,('checksum',h,set(s))
            if h==REG:
                for i in s:
                    assert read_lists(b,L[i][1])=={r:set(w) for r,_,_,w in L[i][1]},('lists',i,set(s))
                    assert all(b[x:x+4]==w for x,w in L[i][0]),('values',i,set(s))
                # Nobody else's list changed: every record not ours reads the same as in the game.
                S=stock(REG);W=memoryview(S).cast('I');B,_=blocks(S);ours={r for i in s for r,*_ in L[i][1]};ks={k for i in s for _,k,*_ in L[i][1]}
                chg=[(a,a+4) for a in range(0,len(S),4096) if S[a:a+4096]!=b[a:a+4096] for a in range(a,min(a+4096,len(S)),4) if S[a:a+4]!=b[a:a+4]];ed={x for i in s for x,_ in L[i][0]}
                for k in ks:
                    c=[(a-B[k-1][1],a-B[k-1][1]+4) for a,_ in chg if B[k-1][1]<=a<B[k-1][1]+B[k-1][0] and a not in ed]
                    if not c:continue
                    for x in range(2,len(W)-1):
                        if W[x]&0xFFFFF==k and x*4 not in ours and 0<W[x-2]<=W[x-1]<4096:
                            v=q(S,x*4);o=v>>20&0x7FFFFFFFFFF
                            assert o%4 or o+4*W[x-1]>B[k-1][0] or not(any(o<e and a<o+4*W[x-2] for a,e in c)),('somebody else\'s list',x*4)
    print('every set of the mods: tables, lists and checksums right')
    for m in M:
        p=O+'/'+m['folder'].replace('-Mod','-Stream');z=p+'.zip'
        with zipfile.ZipFile(z,'w',zipfile.ZIP_DEFLATED) as f:
            for r,_,fs in os.walk(p):
                for x in sorted(fs):f.write(r+'/'+x,os.path.relpath(r+'/'+x,p))
        print(z,os.path.getsize(z)>>20,'MB')
