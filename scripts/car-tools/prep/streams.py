import numpy as np, struct
def load(path):
    b=open(path,'rb').read(); at=0; out=[]
    while at<len(b):
        sh,n,m,e=struct.unpack_from('<4i',b,at); at+=16
        el=[struct.unpack_from('<3i',b,at+12*i) for i in range(e)]; at+=12*e
        p=np.frombuffer(b,np.float32,n*3,at).reshape(n,3); at+=12*n; s={}
        for slot,f,st in el: s[slot]=np.frombuffer(b,np.uint8,n*st,at).reshape(n,st); at+=n*st
        t=np.frombuffer(b,np.uint16,m,at).reshape(-1,3); at+=2*m
        out.append(dict(shader=sh,n=n,el=el,p=p,s=s,t=t))
    return out
def near(Q,P,r=.02):
    # index of the nearest P for each Q, -1 past r
    o=np.argsort(P[:,1]); S=P[o]; out=np.full(len(Q),-1)
    lo=np.searchsorted(S[:,1],Q[:,1]-r); hi=np.searchsorted(S[:,1],Q[:,1]+r)
    for i in range(len(Q)):
        if hi[i]>lo[i]:
            d=((S[lo[i]:hi[i]]-Q[i])**2).sum(1); k=d.argmin()
            if d[k]<r*r: out[i]=o[lo[i]+k]
    return out
