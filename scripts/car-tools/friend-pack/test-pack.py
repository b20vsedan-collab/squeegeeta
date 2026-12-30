"""Installs the finished zips into a scratch game folder with the real loader, in every order, and reads every file back through it.
python -I test-pack.py <folder with the packs> <game folder> <scratch folder> [folder with old packs]. Close the game first, or add 'open' (then the installers'
'is the game running' check is left out, in the scratch copies only). Add 'rest' to leave out the orders (parts 1-3), while
looking for a mistake: that ends without ALL GOOD. Needs about 6 GB free. The game folder is only read."""
import sys,os,re,json,hashlib,shutil,subprocess,zipfile,time
H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H)
from friendpack import *
REST='rest' in sys.argv;OPEN='open' in sys.argv;sys.argv=[a for a in sys.argv if a not in('rest','open')]   # open: the user's game may run meanwhile
def unzip(z,to):
    zipfile.ZipFile(z).extractall(to)
    if OPEN:
        # Only in the scratch copies: the running game is another one, in another folder. Everything else of the installer stays as it is.
        for r,_,F in os.walk(to):
            for f in F:
                if f.endswith('Mod.ps1'):
                    t=open(os.path.join(r,f),encoding='utf-8-sig',newline='').read();n=re.sub(r'Get-Process [\w, ]*\bsqueegta\b[\w, ]*?(?= -ErrorAction)','Get-Process no-such-process',t)
                    if n!=t:open(os.path.join(r,f),'w',encoding='utf-8-sig',newline='').write(n)
D,G,X=[os.path.abspath(a) for a in sys.argv[1:4]];OLD=os.path.abspath(sys.argv[4]) if len(sys.argv)>4 else None
assert not os.path.exists(X) or os.path.exists(X+'/.friend-pack-scratch'),'the scratch folder has something else in it'
shutil.rmtree(X,ignore_errors=True);os.makedirs(X);open(X+'/.friend-pack-scratch','w').close()
M={m['id']:m for m in json.load(open(H+'/packs.json'))['mods']};g=X+'\\GTA6';lau=X+'\\launcher';TT='\\data\\ttdb\\vehicles\\ttdb_vehicles_loose_1_1.ttpf';os.makedirs(os.path.dirname(g+TT));os.makedirs(lau)
for n in SIZE:
    f=g+'\\'+n+'.rpf';open(f,'wb').close();subprocess.run(['fsutil','sparse','setflag',f],check=True,capture_output=True)
    with open(G+'/'+n+'.rpf','rb') as a,open(f,'r+b') as b:b.write(a.read(4<<20));a.seek(-END[n],2);b.seek(SIZE[n]-END[n]);b.write(a.read())   # (truncate would write 76 GB of zeros)
shutil.copyfile(G+TT,g+TT)
subprocess.run(['C:/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe','-nologo','-platform:x64','-out:'+lau+'\\vodka.exe',H+'\\host.cs'],check=True)
for m in M.values():unzip(D+'/'+m['folder']+'/'+m['folder']+'.zip',X)
lines={i:pack_lines(X+'/'+M[i]['folder']) for i in M}
def sha(f):
    h=hashlib.sha256()
    with open(f,'rb') as s:
        while b:=s.read(8<<20):h.update(b)
    return h.hexdigest()
def tree(top,skip=()):return {os.path.relpath(os.path.join(r,f),top):(None if f.endswith('.rpf') else sha(os.path.join(r,f))) for r,_,F in os.walk(top) for f in F if f not in skip}
own=tree(g);ownl=tree(lau)
def run(folder,mode,ps=None,ok=True):
    ps=ps or 'Mod.ps1';p=subprocess.run(['powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-File',folder+'\\'+ps,'-Mode',mode,'-Game',g,'-LauncherDir',lau,'-Yes'],capture_output=True,text=True)
    assert ok is None or (p.returncode==0)==ok,(mode,folder,p.stdout[-900:],p.stderr[-900:]);return p.stdout+p.stderr
def mod(i,mode,ok=True):return run(X+'\\'+M[i]['folder'],mode,ok=ok)
seen={}
def right(s,what):
    """Exactly what these mods must give, however they got there."""
    s=frozenset(s)
    if not s:
        a=tree(g);assert a==own,('not as before',what,{k for k in set(a)|set(own) if a.get(k)!=own.get(k)});b=tree(lau,['opensix-mods.log','opensix-status.txt']);assert b==ownl,('launcher not as before',what,set(b)^set(ownl));return
    out={f:sha(g+'\\mods\\'+f) for f in('opensix-lite.txt','levels.o6tail','packs.o6tail','levels.o6meta','packs.o6meta')};out['stickers']=sha(g+TT)
    assert seen.setdefault(s,out)==out,('depends on the order',what,set(s),[k for k in out if out[k]!=seen[s][k]])
    for i in s:t=mod(i,'Check');assert 'Installed.' in t,(what,i,t)
    want={key(l):data_hash(X+'/'+M[i]['folder'],n,l) for i,n,l in choose({i:lines[i] for i in s})};L=[l.strip() for l in open(g+'/mods/opensix-lite.txt') if l[0]!='#'];keys=[key(l) for l in L]
    assert sorted(keys)==sorted(want),('entries',what,len(keys),len(want));open(X+'/reads.txt','w').write('\n'.join('%s %d %d %s'%(START[k[0]][0],place(l),size(l),want[k]) for k,l in zip(keys,L)))
    for f in[os.path.join(r,x) for r,_,F in os.walk(X) for x in F if x=='opensix-mods.log']:os.remove(f)
    p=subprocess.run([lau+'\\vodka.exe',X+'\\reads.txt'],capture_output=True,text=True,env=dict(os.environ,LARP_GAME_DIR=g));assert p.returncode==0,('READ THROUGH THE LOADER',what,set(s),p.stdout,p.stderr[-500:]);return p.stdout.strip()
def clean(why):
    for i in sorted(M):mod(i,'Uninstall')
    right([],why)
t0=time.time();say=lambda *a:print('%4d s'%(time.time()-t0),*a,flush=True)
# 1. Every step there is between two sets of mods, both ways: with that every order is covered.
todo=set() if REST else {(s,i) for s in subsets(M) for i in M};at=frozenset();steps=0
while todo:
    q=[(at,[])];been={at};way=None
    while q and way is None:
        s,w=q.pop(0)
        for i in sorted(M):
            if (s,i) in todo:way=w+[i];break
            n=s^{i}
            if n not in been:been.add(n);q.append((n,w+[i]))
    for i in way:
        mod(i,'Uninstall' if i in at else 'Install');todo.discard((at,i));to=at^{i};r=right(to,'%s -> %s'%('+'.join(sorted(at)),'+'.join(sorted(to))));steps+=1;say('+'.join(sorted(at)) or 'nothing','->','+'.join(sorted(to)) or 'nothing',r or 'all as before');at=to
clean('after the walk');say(steps,'steps: every order is right')
ids=sorted(M);st=[i for i in ids if M[i].get('stickers')];no=[i for i in ids if not M[i].get('stickers')]
# 2. Twice in, twice out, out without being in.
for i in ids if not REST else []:mod(i,'Uninstall');mod(i,'Install');mod(i,'Install');right([i],'twice in');mod(i,'Uninstall');mod(i,'Uninstall');right([],'twice out')
say('twice in and out')
# 3. Stopped half way: the next installer or uninstaller, whichever it is, mends it.
for a in ids if not REST else []:
    for b in ids:
        if a==b:continue
        mod(a,'Install');open(g+'/mods/friend-mods/made.txt','w').write('not finished');os.remove(g+'/mods/opensix-lite.txt');os.remove(g+'/mods/levels.o6tail');assert 'did not finish' in mod(a,'Check');mod(b,'Install');right([a,b],'stopped, then another in')
        open(g+'/mods/friend-mods/made.txt','w').write('not finished');os.remove(g+'/mods/packs.o6meta');mod(a,'Uninstall');right([b],'stopped, then one out');mod(b,'Uninstall');right([],'stopped, all out')
say('stopped half way')
# 4. Somebody else's pack for the same loader was there first: aside, and back at the end.
os.makedirs(g+'/mods');files={f:f.encode()*999 for f in('levels.o6tail','packs.o6tail','levels.o6meta','packs.o6meta','opensix-lite.txt')}
for f,b in files.items():open(g+'/mods/'+f,'wb').write(b)
assert not os.path.exists(lau+'/mods'),'an empty folder stayed in the launcher';os.makedirs(lau+'/mods');open(lau+'/mods/opensix_lite.dll','wb').write(b'another build')
for i in ids:mod(i,'Install')
right(ids,'over another pack')
for i in ids:mod(i,'Uninstall')
assert {f:open(g+'/mods/'+f,'rb').read() for f in os.listdir(g+'/mods')}==files,'the other pack did not come back';assert os.listdir(lau+'/mods')==['opensix_lite.dll'] and open(lau+'/mods/opensix_lite.dll','rb').read()==b'another build'
shutil.rmtree(g+'/mods');shutil.rmtree(lau+'/mods');right([],'after the other pack');say('another pack aside and back')
# 5. The game's files repaired with the mods in; an antivirus takes the loader.
for i in ids:mod(i,'Install')
shutil.copyfile(G+TT,g+TT);assert 'designs are gone' in mod(st[0],'Check');mod(st[0],'Install');right(ids,'repaired, one in again');shutil.copyfile(G+TT,g+TT)
os.remove(lau+'/mods/opensix_lite.dll');assert 'loader is gone' in mod(no[0] if no else ids[0],'Check') or st;mod(ids[-1],'Install');right(ids,'loader back');shutil.copyfile(G+TT,g+TT);clean('repaired, all out');say('game repaired, loader taken')
# 6. Another mod in the sticker file: one with designs says no and changes nothing, one without goes in.
with open(g+TT,'r+b') as f:f.seek(5000);f.write(b'somebody else')
foreign=tree(g)
for i in st:t=mod(i,'Install',ok=False);assert 'Nothing was changed' in t,t;a=tree(g);assert a==foreign,('changed after a no',set(a)^set(foreign))
for i in no:mod(i,'Install');mod(i,'Uninstall');assert tree(g)==foreign
shutil.copyfile(G+TT,g+TT);right([],'after the other sticker mod')
# ... and one that came after ours stays when ours go.
mod(st[0],'Install')
with open(g+TT,'r+b') as f:f.seek(5000);f.write(b'somebody else')
s=sha(g+TT)
for i in no:mod(i,'Install');mod(i,'Uninstall')
mod(st[0],'Uninstall');assert sha(g+TT)==s;shutil.rmtree(g+'/mods',ignore_errors=True);shutil.copyfile(G+TT,g+TT);right([],'after a later sticker mod');say('other sticker mods')
# 7. The packs from before December 30, 2026, in any mix, under a new one.
if OLD:
    ps={'cbr':'CBRMod.ps1','crx':'CRXMod.ps1','zx6r':'ZX6RMod.ps1'};o=X+'\\old'
    for i in ps:unzip(OLD+'/'+M[i]['folder']+'/'+M[i]['folder']+'.zip',o)
    for was in(['zx6r'],['cbr'],['crx'],['cbr','zx6r'],['cbr','crx','zx6r']):
        for i in was:run(o+'\\'+M[i]['folder'],'Install',ps[i])
        for new in ps:
            mod(new,'Install');right([new],'%s old, then new %s'%(was,new));mod(new,'Uninstall');right([],'old gone')
            for i in was:run(o+'\\'+M[i]['folder'],'Install',ps[i])
        mod(was[0],'Uninstall');right([],'old out with the new uninstaller')
    say('old packs')
shutil.rmtree(X);print('the rest is right, now without "rest"' if REST else 'ALL GOOD')
