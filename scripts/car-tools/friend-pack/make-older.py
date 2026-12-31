"""Once: what the installer needs to keep a pack from before December 30, 2026 (folder friend-cars) when another of the mods goes in.
python -I make-older.py <folder with those packs> <friend-pack folder>: writes <friend-pack folder>/older/<id>/pack.txt and lines.txt.
Their vehicles' data is what the packs have now. Only the tags of the shared lines were another kind, and the very first ones had wrong places."""
import sys,os,hashlib
H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H)
from friendpack import *
A,O=sys.argv[1:3];SIZES='415B9E84B59548EB','73A8'
for i,folder,title,donor,spawn,st in(('cbr','Honda-CBR600RR-DoubleT-Mod','Honda CBR600RR','Double-T','double','cbr'),('crx','Honda-CRX-Blista-Mod','Honda CR-X SiR','Blista','blista2',''),('zx6r','Kawasaki-ZX6R-CarbonRS-Mod','Kawasaki Ninja ZX-6R','Carbon RS','carbonrs','cbr,zx6r')):
    p=A+'/'+folder;out=[];k=0
    for n,t,l in pack_lines(p):
        data_hash(p,n,l)   # its place is inside the data
        if key(l)==SIZES:t='@cbr,zx6r:'+(('cbr',) if i=='cbr' else ('zx6r','cbr+zx6r'))[k];k+=1
        elif t!='*':t='@cbr,crx,zx6r:'+t
        out.append('\t'.join((n,t,l)))
    assert k==st.count('r') and all(x.split('\t')[1]=='*' or x.split('\t')[1][0]=='@' and x.split('\t')[1][-1]!='-' for x in out)
    d=O+'/older/'+i;os.makedirs(d,exist_ok=True);sha=lambda f:hashlib.sha256(open(f,'rb').read()).hexdigest().upper()
    open(d+'/lines.txt','w',newline='').write('\r\n'.join(out)+'\r\n')
    open(d+'/pack.txt','w',newline='').write('\r\n'.join(('format=2','id='+i,'title='+title,'donor='+donor,'spawn='+spawn,'stickers='+st,'levels='+sha(p+'/data/levels.bin'),'packs='+sha(p+'/data/packs.bin')))+'\r\n')
    print(i,len(out),'lines')
