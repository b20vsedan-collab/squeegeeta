# mkdamage.py <pack> <streams> <bones.txt> <out> <origin x,y,z> <bone>...: places and damage values (slot 33) of those bones' vertices, for OPENSIX_PART_DAMAGE
import sys,numpy as np
sys.path.insert(0,'D:/GTA6/Squeegeeta/squeegeeta-data/car-tools')
from streams import load
S,B,O,C=sys.argv[1:5]; K=sys.argv[5:]; N=[l.split()[1] for l in open(B)]; c=np.array([float(q) for q in C.split(',')],np.float32); P=[];D=[]
for x in load(S):
    e=[q for q in x['el'] if q[0]==20]; d=x['s'].get(33)
    if not e or d is None or d.shape[1]!=8: continue
    b=x['s'][20]; b=b[:,0] if e[0][2]==1 else np.ascontiguousarray(b).view(np.uint16).reshape(len(x['p']),-1)[:,0]
    m=np.isin(b,[N.index(k) for k in K])&(np.ascontiguousarray(d).view(np.uint16).reshape(-1,4)[:,0]<0x8000); P.append(x['p'][m]-c); D.append(d[m])
P=np.vstack(P).astype(np.float32);D=np.vstack(D); k=np.random.default_rng(1).permutation(len(P))[:9000]
open(O,'wb').write(np.hstack([P[k].view(np.uint8).reshape(-1,12) if P[k].flags.c_contiguous else np.ascontiguousarray(P[k]).view(np.uint8).reshape(-1,12),D[k]]).tobytes()); print(O,len(k),P.min(0).round(2),P.max(0).round(2))
