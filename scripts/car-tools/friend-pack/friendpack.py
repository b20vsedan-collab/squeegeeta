"""What make-pack.py and test-pack.py share: the lines of the loader's list, and which of them count for a set of mods. See docs/friend-packs.md."""
import struct,itertools,hashlib
SPLIT={'levels':76155065056-119520,'packs':4798213264-7312}          # the game's archives without their own ends: a mod's data starts here
SIZE={'levels':76155065056,'packs':4798213264};END={'levels':119520,'packs':7312}
# Where an archive starts in levels.rpf or packs.rpf. A line counts from there, in 16s. find_start gets it for one that isn't here.
START={'415B9E84B59548EB':('levels',75126112256),'871DFAD02123E127':('levels',72294805504),'A9B657435D1E6DE1':('packs',145514496)}
def find_start(game,arch,name='levels'):
    want=bytes.fromhex(arch)[::-1]
    with open(game+'/'+name+'.rpf','rb') as f:
        at=0
        while b:=f.read(64<<20):
            i=b.find(want)
            while i>=0:
                if i>=16 and not (i-16)%4096 and b[i-16:i-12]==b'9FPR':return name,at+i-16
                i=b.find(want,i+1)
            at+=len(b)
    raise SystemExit('archive %s not found in %s.rpf'%(arch,name))
rec=lambda l:bytearray.fromhex(l.split(' ')[4])
key=lambda l:tuple(l.split(' ')[1:3])
def place(l):
    """Where the line's data is in the game's archive with the mods' data behind it."""
    b=rec(l);at=struct.unpack_from('<I',b,12)[0] if len(b)==20 else struct.unpack_from('<Q',b,0)[0]&0xffffffffff
    return at*16+START[l.split(' ')[1]][1]
def size(l):b=rec(l);return struct.unpack_from('<I' if len(b)==20 else '<Q',b,8)[0]*16
def put(l,to):
    w=l.split(' ');b=rec(l);at=to-START[w[1]][1];assert at>=0 and not at%16;at//=16
    if len(b)==20:assert at<1<<32;struct.pack_into('<I',b,12,at)
    else:struct.pack_into('<Q',b,0,struct.unpack_from('<Q',b,0)[0]&~0xffffffffff|at)
    w[4]=b.hex().upper();return ' '.join(w)
def subsets(ids):ids=sorted(ids);return [frozenset(c) for n in range(len(ids)+1) for c in itertools.combinations(ids,n)]
def pack_lines(folder):return [l.split('\t',2) for l in open(folder+'/data/lines.txt').read().splitlines() if l]
def choose(packs):
    """packs: {id: lines}. The same rule as Select-Lines in Mod.ps1, written a second time on purpose."""
    here=set(packs);by={}
    for i,L in packs.items():
        for n,t,l in L:by.setdefault(key(l),[]).append((i,n,t,l))
    out=[]
    for k,c in by.items():
        if len(c)==1 and c[0][2]=='*':out.append((c[0][0],c[0][1],c[0][3]));continue
        assert all(t!='*' for _,_,t,_ in c),('two mods for one entry',k)
        fit=[]
        for i,n,t,l in c:
            g,w=t[1:].split(':');g=set(g.split(','))
            if here&g==set(w.split('+')):fit.append((-len(g),i,n,l,g))
        assert fit,('no line for these mods',k,here);_,i,n,l,g=min(fit,key=lambda x:x[0]);assert {x[0] for x in c}<=g,('unknown to each other',k,here);out.append((i,n,l))
    return out
def data_hash(folder,n,l):
    o=place(l)-SPLIT[n];z=size(l)
    with open(folder+'/data/'+n+'.bin','rb') as f:f.seek(0,2);assert 0<=o and o+z<=f.tell(),('data outside its file',folder,l[:60],o,z);f.seek(o);return hashlib.sha1(f.read(z)).hexdigest().upper()
