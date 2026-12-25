import sys,numpy as np,bpy
sys.path.insert(0,'D:/GTA6/Squeegeeta/squeegeeta-data/car-tools')
from streams import load
from mathutils import Vector
from mathutils.bvhtree import BVHTree
W='D:/GTA6/Squeegeeta/squeegeeta-data/car-tools/work/'
def tree(f):
    V=[];T=[];n=0
    for x in load(W+f): V+=x['p'].tolist(); T+=(x['t'].astype(int)+n).tolist(); n+=len(x['p'])
    return BVHTree.FromPolygons(V,T)
A=tree('stock/game_chavosxs_hi.streams'); B=tree('db8/out/made_chavosxs_hi.streams')
S={'front L':((-.415,.350,-.013),(-.396,.245,-.048)),'rear L':((-.384,-.710,-.033),(-.436,-.684,-.047))}
def m(t,p):
    x,y,z=p; down=[]; back=[]
    for dx in (-.06,0,.06):
        for dy in (-.04,0,.04):
            r=t.ray_cast(Vector((x+dx,y+dy,z+.25)),Vector((0,0,-1))); down.append(r[0].z-z if r[0] else np.nan)
        for h in (.2,.3,.4):
            r=t.ray_cast(Vector((x+dx,y,z+h)),Vector((0,-1,0))); back.append((h,y-r[0].y if r[0] else np.nan))
    up=t.ray_cast(Vector((x,y,z+.3)),Vector((0,0,1))); fw=t.ray_cast(Vector((x,y,z+.12)),Vector((0,1,0)))
    return 'cushion %+.3f'%np.nanmedian(down),'back at .2/.3/.4: '+' '.join('%.2f'%np.nanmedian([b for h,b in back if h==q]) for q in (.2,.3,.4)),'roof %.2f'%(up[0].z-z if up[0] else -1),'ahead %.2f'%(fw[0].y-y if fw[0] else -1)
for n,(new,old) in S.items(): print(n,'DB8',m(B,new)); print(n,'STOCK',m(A,old)); print(n,'DB8 at the donor point',m(B,old))

for dz,dy in ((0,.05),(.04,.05),(.04,.08),(.06,.06),(.05,.1)): print('rear try DB8',dy,dz,m(B,(-.384,-.71+dy,-.033+dz)))
for dz,dy in ((0,.03),(.02,.0),(.0,.05),(-.02,.04)): print('front try DB8',dy,dz,m(B,(-.415,.35+dy,-.013+dz)))
