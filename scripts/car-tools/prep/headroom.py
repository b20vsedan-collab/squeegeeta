import sys,numpy as np
sys.path.insert(0,'D:/GTA6/Squeegeeta/squeegeeta-data/car-tools')
from streams import load
from mathutils import Vector
from mathutils.bvhtree import BVHTree
W='D:/GTA6/Squeegeeta/squeegeeta-data/car-tools/work/'
def tree(f):
    V=[];T=[];n=0
    for x in load(W+f): V+=x['p'].tolist(); T+=(x['t'].astype(int)+n).tolist(); n+=len(x['p'])
    return BVHTree.FromPolygons(V,T)
import re
for l in open(W+'seatpts.txt'):
    name,f,pts=l.rstrip('\n').split('|'); t=tree(f)
    for q in pts.split(';'):
        x,y,z=map(float,q.split(',')); r=[]
        for dy in (.1,0,-.1,-.2,-.3,-.4):
            # the lowest surface over the head's height, taken from .45 over the seat point
            h=[t.ray_cast(Vector((x+dx,y+dy,z+.45)),Vector((0,0,1)))[0] for dx in (-.07,0,.07)]; h=[p.z-z for p in h if p]; r.append('%+.1f:%s'%(dy,'%.2f'%min(h) if h else 'open'))
        d=[t.ray_cast(Vector((x+dx,y+dy,z+.25)),Vector((0,0,-1)))[0] for dx in (-.06,0,.06) for dy in (-.04,0,.04)]; d=[p.z-z for p in d if p]
        b=[t.ray_cast(Vector((x,y,z+h)),Vector((0,-1,0)))[0] for h in (.2,.3,.4)]
        print('%-12s seat %5.2f %5.2f %5.2f cushion %+.3f back %s roof over seat, by place: %s'%(name,x,y,z,np.median(d) if d else 9,' '.join('%.2f'%(y-p.y) if p else '-' for p in b),' '.join(r)))
