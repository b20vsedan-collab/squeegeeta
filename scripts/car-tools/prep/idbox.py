import sys,json,numpy as np
sys.path.insert(0,'D:/GTA6/Squeegeeta/squeegeeta-data/car-tools')
from streams import load
W='D:/GTA6/Squeegeeta/squeegeeta-data/car-tools/work/'; Z=json.load(open(W+'zones.json'))
for a in sys.argv[sys.argv.index('--')+1:]:
    car,f=a.split('='); T=[l.split() for l in open(W+'mat-%s.txt'%car)]; Zi={i for v in Z[car].values() for i in v}; R={}
    for x in load(W+f):
        if not any(e[0]==24 and e[2]==4 for e in x['el']): continue
        i=x['s'][24].reshape(-1,4)[:,3][x['t'][:,0]]; q=x['p'][x['t']]; ar=np.linalg.norm(np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]),axis=1)/2
        for k in np.unique(i): R.setdefault(int(k),[]).append((ar[i==k],q[i==k].reshape(-1,3)))
    print('##',car,f)
    for k in sorted(R):
        s=sum(a.sum() for a,_ in R[k]); p=np.concatenate([b for _,b in R[k]]); lo,hi=np.percentile(p,2,0),np.percentile(p,98,0)
        if s>.008: print('%3d%s %s %5.2fm2 x%5.2f..%5.2f y%5.2f..%5.2f z%5.2f..%5.2f'%(k,' ' if k in Zi else '-',T[k][1][-8:],s,lo[0],hi[0],lo[1],hi[1],lo[2],hi[2]))
