exec(open('pre2.py').read().split("print('zones reached'")[0])
want=sys.argv[3].split(',')
for p in [i for i in R.iter('Item') if (i.get('type') or '')[-8:]=='51019114']:
    Zg=collections.defaultdict(dict); Gm={}
    for e in p.find(U+'E89B8540'):
        for q in D[e.text]:
            if ty(q)!='0CAEF606': continue
            for f in q.find(U+'61E1E572'):
                for i in D[f.text]:
                    if ty(i)=='501FF112': Zg[tx(i,'662D9B79')][int(i.find(U+'1470EDC0').get('value'))]=tx(i,'178CC382')
                    if ty(i) in ('B94308F5','C328E66E','84F5099B'):
                        m=tx(i,'C8D27281') or tx(i,'2C89A8D2'); 
                        if m: Gm.setdefault(tx(i,'group') or i.find('group').text,[]).append((ty(i)[0],m))
    H=collections.defaultdict(list)
    for z in zone:
        if z in Zg:
            for k,g in Zg[z].items(): H[(g[-8:],(Gm.get(g) or [('','none')])[0][1][-8:])].append('%s@%d'%('+'.join(zone[z][:6]),k))
    print('##',p.find('name').text[-8:],{k:v for k,v in H.items() if k[0] in ('70DECFAE','A16130B6','4C440679','13C5157C','F6014AB0','E506A8BB','D6C40C36','4EC57C33','7ED76B9F','A1EEF4F7')})
    U1=[i for i in range(237) if not any(str(i) in v for v in zone.values())]
import glob
f=[g for g in glob.glob('work/vinfo/%s_dep_*.xml'%car) if 'F14244FD' in open(g,encoding='utf-8').read()][0]; m=[x.text for x in E.parse(f).getroot().iter(U+'4F9F7603')][:256]
K=collections.defaultdict(list); [K[m[i][-8:]].append(i) for i in U1]; print('NEVER REPAINTED',dict(K)); print('COL',{h:col.get('0x'+h) for h in ('CAFC226F','26400A11')})
