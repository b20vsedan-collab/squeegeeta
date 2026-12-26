import sys; src=open('zones2.py').read().split("for car in (")[0]; exec(src)
import re,json
out={}
for car in ('double','blista2','sugoi','chavosxs','sfb1000','sovereign107'):
    D=load(car); T=[l.split() for l in open('work/mat-%s.txt'%('double' if car=='double' else car))]; ty=lambda i:(i.get('type') or '')[-8:]
    tx=lambda i,m:(i.find(U+m).text if i.find(U+m) is not None else None) or ''
    own={i.find('name').text for i in E.parse('work/vinfo/%s_vehicleinfo.xml'%car).getroot().iter('Item') if i.get('type') and i.find('name') is not None}
    best=(0,None)
    for n in own:
        for i in D[n]:
            if ty(i)=='0CAEF606' and i.find(U+'61E1E572') is not None:
                z=[q for e in i.find(U+'61E1E572') for q in D.get(e.text,[]) if ty(q)=='6225734F']
                if len(z)>best[0]: best=(len(z),n,z)
    g2=collections.defaultdict(set)
    for L in D.values():
        for i in L:
            if ty(i)=='501FF112': g2[tx(i,'662D9B79')].add(tx(i,'178CC382')[-8:])
    print('#####',car,best[:2]); used=set(); out[car]={}
    for q in best[2]:
        e=q.find(U+'E9BF9F2D'); ids=[int(x) for x in re.findall(r'\d+',e.text or '')] or [int(x.text) for x in e if x.text]; used|=set(ids); z=tx(q,'662D9B79')
        m=collections.Counter(T[k][1][-8:] for k in ids if k<len(T)); out[car][z]=ids
        print(' ',z[-8:],'/'.join(sorted(g2.get(z,['-'])))[:44],'ids',','.join(map(str,ids))[:95],dict(m.most_common(2)))
    f=collections.defaultdict(list); [f[T[i][1][-8:]].append(i) for i in range(len(T)) if i not in used]
    print('  NEVER',{k:v[:8] for k,v in f.items()})
json.dump(out,open('work/zones.json','w'))
