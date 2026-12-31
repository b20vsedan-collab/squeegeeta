"""Makes the friend packs named in packs.json from the launcher's own pack folder, all of them in one go, so each knows the others.
python -I make-pack.py <work folder> <game folder> <out folder>. The work folder also has friend-pack/template (loader and .o6meta files). See docs/friend-packs.md."""
import sys,os,json,hashlib,shutil,zipfile
H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H)
from friendpack import *
W,G,O=[a.replace('\\','/').rstrip('/') for a in sys.argv[1:4]];C=json.load(open(H+'/packs.json'));M=C['mods'];S=W+'/'+C['source'];BACK=C['front']
of={m['key']:m['id'] for m in M};allids=sorted(of.values())
rows=[l.rstrip('\r\n').split('\t') for l in open(S+'/own-cars.txt',encoding='utf-8') if l.strip()]
prow=[l.rstrip('\r\n').split('\t') for l in open(S+'/own-packs.txt',encoding='utf-8') if l.strip()]
src={'levels':open(S+'/own.bin','rb'),'packs':open(S+'/own-packs.bin','rb')};end={n:f.seek(0,2) for n,f in src.items()}
def mix(k):
    """The friend ids of a mix's name, or None if another vehicle is in it."""
    k=k.split('+');return frozenset(of[x] for x in k) if all(x in of for x in k) else None
used={l.split(' ')[1] for r in rows for l in r[-1:] if (mix(r[1]) is not None)}|{r[1].split(' ')[1] for r in prow}
for a in used-set(START):START[a]=find_start(G,a);print('new archive, put it in friendpack.py:',a,START[a])
for a,(n,at) in START.items():
    with open(G+'/%s.rpf'%n,'rb') as f:f.seek(at);h=f.read(24);assert h[:4]==b'9FPR' and h[16:24][::-1].hex().upper()==a,('the archive does not start there',a)
def bytes_of(n,l):
    o=place(l)-SPLIT[n]-BACK[n];z=size(l);assert 0<=o and o+z<=end[n],('the launcher line points outside own data: is "front" right?',l[:60],o,z);src[n].seek(o);return src[n].read(z)
# tables: entries of which the launcher has a version for every mix: {file: {entry: {mix: line}}}
T={'levels':{},'packs':{}}
for i,k,_,l in rows:
    if i[0]=='*' and mix(k) is not None:T['levels'].setdefault(key(l),{})[mix(k)]=l
for k,l in prow:
    if mix(k) is not None:T['packs'].setdefault(key(l),{})[mix(k)]=l
def lines_for(m):
    me=m['id'];L=[('levels','*',l) for i,k,_,l in rows if k==m['key'] and i[0]!='*'];assert L,('no lines for',m['key'])
    for n in T:
        for e,v in T[n].items():
            alone={i for i in allids if frozenset([i]) in v}
            if me not in alone:continue
            if alone=={me}:
                assert len({bytes_of(n,x) for s,x in v.items() if me in s})==1,('changes with the mix, yet only one mod has it',e);L.append((n,'*',v[frozenset([me])]));continue
            for s in subsets(alone):
                if me in s:assert s in v,('the launcher pack has no version of',e,'for',set(s));L.append((n,'@%s:%s'%(','.join(sorted(alone)),'+'.join(sorted(s))),v[s]))
    return L
files=lambda d:sorted(os.path.relpath(os.path.join(r,f),d).replace('\\','/') for r,_,F in os.walk(d) for f in F)
sha=lambda f:hashlib.sha256(open(f,'rb').read()).hexdigest().upper()
for m in M:
    p=O+'/'+m['folder'];d=p+'/data';shutil.rmtree(d,ignore_errors=True);os.makedirs(d);out=[]
    bins={n:open(d+'/'+n+'.bin','wb') for n in T}
    for n,t,l in lines_for(m):
        b=bytes_of(n,l);f=bins[n];f.write(b'\0'*(-f.tell()%16));out.append('\t'.join((n,t,put(l,SPLIT[n]+f.tell()))));f.write(b)
    for f in bins.values():f.write(b'\0'*(-f.tell()%16));f.close()
    open(d+'/lines.txt','w',newline='').write('\r\n'.join(out)+'\r\n')
    for f in('levels.o6meta','packs.o6meta','opensix_lite.dll'):shutil.copyfile(W+'/friend-pack/template/'+f,d+'/'+f)
    if m.get('stickers'):shutil.copyfile(W+'/'+m['designs'],d+'/stickers.bin')
    open(d+'/pack.txt','w',newline='').write('\r\n'.join('%s=%s'%x for x in(('format','2'),('id',m['id']),('title',m['title']),('donor',m['donor']),('spawn',m['spawn']),('stickers',','.join(m.get('stickers',[]))),('streams',','.join(x['stream'] for x in M))))+'\r\n')
    # What the installer needs to keep an older version of one of the others (made by make-older.py)
    for x in M:
        if x is not m and os.path.isdir(W+'/friend-pack/older/'+x['id']):
            shutil.copytree(W+'/friend-pack/older/'+x['id'],d+'/older/'+x['id'])
            if x.get('stickers'):shutil.copyfile(W+'/'+x['designs'],d+'/older/'+x['id']+'/stickers.bin')
    open(d+'/checksums.txt','w',newline='').write(''.join('%s %s\r\n'%(sha(d+'/'+f),f) for f in files(d) if f!='checksums.txt'))
    shutil.copyfile(H+'/Mod.ps1',p+'/Mod.ps1')
    for f,mode in(('1-Install','Install'),('2-Uninstall','Uninstall'),('3-Check','Check')):open(p+'/'+f+'.cmd','w',newline='').write('@echo off\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%%~dp0Mod.ps1" -Mode %s\r\npause\r\n'%mode)
    open(p+'/README.txt','w',newline='').write(open(H+'/readme/'+m['id']+'.txt').read().replace('\n','\r\n'))
# Every set of these mods: the lines that count give the same data as the launcher's own list for that set.
P={m['id']:pack_lines(O+'/'+m['folder']) for m in M};F={m['id']:O+'/'+m['folder'] for m in M};sets=0
for s in subsets(P):
    if not s:continue
    got={key(l):data_hash(F[i],n,l) for i,n,l in choose({i:P[i] for i in s})};want={}
    for i,k,_,l in rows:
        if i[0]!='*' and of.get(k) in s:want[key(l)]=hashlib.sha1(bytes_of('levels',l)).hexdigest().upper()
    for n in T:
        for e,v in T[n].items():
            a={i for i in allids if frozenset([i]) in v}&s
            if a:want[e]=hashlib.sha1(bytes_of(n,v[frozenset(a)] if frozenset(a) in v else v[s])).hexdigest().upper()
    assert got==want,('differs from the launcher',set(s),len(got),len(want),[k for k in want if got.get(k)!=want[k]][:4]);sets+=1
print(sets,'sets of mods checked against the launcher')
for m in M:
    p=O+'/'+m['folder'];z=p+'/'+m['folder']+'.zip'
    with zipfile.ZipFile(z,'w',zipfile.ZIP_DEFLATED) as f:
        for x in('1-Install.cmd','2-Uninstall.cmd','3-Check.cmd','Mod.ps1','README.txt'):f.write(p+'/'+x,m['folder']+'/'+x)
        for x in files(p+'/data'):f.write(p+'/data/'+x,m['folder']+'/data/'+x)
    print(m['folder'],len(P[m['id']]),'lines',os.path.getsize(z)>>20,'MB zip')
print('Now test-pack.py. Do not send anything before it says ALL GOOD.')
