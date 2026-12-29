"""The 600RR's design in the bike's side view (y forward, z up, metres): polygons traced from the factory photo, fitted by landmarks. Writes design.json."""
import json,numpy as np
S=lambda x,y:((x-980)/1000,(600-y)/1000)  # side.png's pixels
def tps(a,b):
    a,b=np.array(a,float),np.array(b,float);U=lambda r:np.where(r>0,r*r*np.log(r+1e-12),0);n=len(a);K=U(np.linalg.norm(a[:,None]-a[None],axis=2))+np.eye(n)*200
    P=np.c_[np.ones(n),a];W=np.linalg.solve(np.block([[K,P],[P.T,np.zeros((3,3))]]),np.r_[b,np.zeros((3,2))])
    return lambda q:(lambda q:U(np.linalg.norm(q[:,None]-a[None],axis=2))@W[:n]+np.c_[np.ones(len(q)),q]@W[n:])(np.array(q,float))
F=tps([(50,455),(610,580),(335,233),(890,335),(862,450),(500,797),(1570,625),(1395,735),(908,140)],[S(843,265),S(1195,342),S(1062,122),S(1360,165),S(1385,270),S(1065,513),S(1810,390),S(1690,446),S(1410,42)])
R=tps([(85,115),(1145,630),(865,300),(915,470),(880,610)],[S(78,57),S(610,330),S(455,150),S(485,245),S(485,322)])
def smooth(p,n=2):
    p=np.array(p,float)
    return p
RED,BLK,DARK,WHT,SIL,GRY=(178,14,24),(9,9,10),(24,24,26),(236,236,236),(176,178,182),(120,122,126)
G=[]
def add(where,poly,c):G.append([where,[list(map(float,x)) for x in poly],c])
TK=lambda x,y:(-.2+x/1715,.55-(y-760)/1715)
TL=lambda x,y:(-.95+x/2000,.6-y/2000)
T2=tps([(40,320),(440,20),(1075,165),(945,305),(540,450),(800,355),(970,330),(300,385)],[TK(108,1130),TK(490,882),TK(993,962),TK(993,1108),TK(710,1262),TK(850,1188),TK(1030,1138),TK(420,1186)])
R2=tps([(48,28),(235,60),(1060,285),(1105,685),(800,660),(560,515),(930,465),(275,130)],[TL(92,110),TL(262,128),TL(857,303),TL(1162,662),TL(905,642),TL(690,532),TL(912,480),TL(352,203)])
# tank
add('tank',T2([(362,38),(430,28),(520,26),(600,42),(680,72),(760,106),(850,138),(900,165),(940,215),(985,265),(1000,330),(800,352),(760,300),(705,268),(650,240),(560,186),(480,130),(420,76)]),BLK)
# (its foot runs on under the seam, where the fairing's black patch takes over at the same two places: one piece of vinyl)
add('tank',np.r_[T2([(343,186),(400,202),(460,221),(560,262),(640,288),(690,306),(715,332),(712,385)]),[(.2695,.288),(.272,.24),(.226,.24),(.2285,.271),(.212,.290)],T2([(545,335),(500,290),(430,243)])],BLK)
add('tank',[(.45,.36),(.45,.24),(.296,.24),(.296,.3015),(.300,.306),(.36,.345)],BLK)
# upper fairing: black, with the red shapes on it
add('fair',[(-2,-2),(2,-2),(2,2),(-2,2)],BLK)
# (the owner's bike and the factory photo: one red band from a tip under the headlight, split by a black wedge; its upper part
# runs into the strap that goes on up the tank, its lower one ends in a point at the panel's rear corner)
def curve(*p,n=14):
    p=np.array(p,float);q=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]);o=[]
    for a,b,c,d in zip(q,q[1:],q[2:],q[3:]):
        for t in np.linspace(0,1,n,endpoint=False):o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return [tuple(x) for x in o]+[tuple(p[-1])]
TIP=(.785,.207);WED=(.53,.243)
UP=curve(TIP,(.70,.226),(.60,.246),(.50,.262),(.42,.273),(.372,.281));UNDER=curve(WED,(.44,.253),(.375,.259),(.335,.263))
add('fair',UP+curve((.372,.281),(.336,.2885),(.310,.296),(.296,.3035),(.285,.32))+[(.262,.33)]+curve((.266,.305),(.271,.288),(.298,.2735),(.335,.263))[:-1]+UNDER[::-1]+curve(WED,(.46,.2235),(.38,.200),(.30,.173),(.22,.141),(.15,.104),(.104,.0805))
    +curve((.104,.0805),(.15,.0955),(.22,.121),(.30,.146),(.37,.163),(.43,.1735),(.492,.1785))+curve((.492,.1785),(.475,.1805),(.452,.1805))[1:]+curve((.452,.1805),(.50,.190),(.57,.197),(.64,.2015),(.72,.2045),TIP)[1:],RED)
# the rear corner, red, with a spike to the front between the two
add('fair',curve((.43,.231),(.36,.2275),(.305,.2275),(.262,.2415),(.237,.260),(.222,.285))+[(.10,.300),(.10,.186)]+curve((.140,.186),(.21,.1905),(.28,.200),(.35,.213),(.43,.231)),RED)
# tail: black beside the rear seat, 600RR inside it at the top
add('tail',R2([(284,143),(350,152),(420,168),(580,203),(700,234),(752,248),(752,300),(690,396),(600,346),(500,288),(400,224),(330,175)]),BLK)
# the flash above the headlight
NS=lambda x,y:(.35+x/2000,.62-y/2000)
add('nose',[NS(*q) for q in [(560,318),(600,326),(640,344),(690,372),(750,420),(828,502),(750,466),(690,424),(640,392),(600,378),(560,372)]],BLK)
add('nose',[(.6,-.2),(1,-.2),(1,.209),(.6,.209)],BLK)  # under the headlight
# the lower front panel
add('panel',[S(*q) for q in [(1080,532),(1095,505),(1140,500),(1340,540),(1480,480),(1560,440),(1700,450),(1480,660),(1400,1010),(1376,1000),(1345,935),(1322,770),(1328,712),(1303,640),(1272,612)]],DARK)
# letters: unit height, serif slabs
def H():return [[(0,0),(.5,0),(.5,.2),(.36,.2),(.36,.4),(.74,.4),(.74,.2),(.6,.2),(.6,0),(1.1,0),(1.1,.2),(.98,.2),(.98,.8),(1.1,.8),(1.1,1),(.6,1),(.6,.8),(.74,.8),(.74,.62),(.36,.62),(.36,.8),(.5,.8),(.5,1),(0,1),(0,.8),(.12,.8),(.12,.2),(0,.2)]],[]
def ell(cx,cy,a,b):t=np.linspace(0,2*np.pi,40)[:-1];return [(cx+a*np.cos(x),cy+b*np.sin(x)) for x in t]
def O():return [ell(.55,.5,.55,.52)],[ell(.55,.5,.27,.3)]
def N():return [[(0,0),(.42,0),(.42,.2),(.3,.2),(.3,.62),(.82,0),(1.02,0),(1.02,.8),(1.14,.8),(1.14,1),(.72,1),(.72,.8),(.84,.8),(.84,.42),(.36,1),(0,1),(0,.8),(.12,.8),(.12,.2),(0,.2)]],[]
def D():return [[(0,0),(.6,0)]+[(.6+.48*np.sin(x),.5-.5*np.cos(x)) for x in np.linspace(0,np.pi,24)]+[(0,1),(0,.8),(.12,.8),(.12,.2),(0,.2)]],[[(.38,.22),(.58,.22)]+[(.58+.22*np.sin(x),.5-.28*np.cos(x)) for x in np.linspace(0,np.pi,16)]+[(.38,.78)]]
def Aa():return [[(0,0),(.42,0),(.42,.18),(.34,.18),(.39,.32),(.75,.32),(.8,.18),(.72,.18),(.72,0),(1.18,0),(1.18,.18),(1.08,.18),(.74,1),(.42,1),(.1,.18),(0,.18)]],[[(.46,.48),(.68,.48),(.57,.8)]]
def word():
    x=0;o=[]
    for g,wd in((H,1.18),(O,1.17),(N,1.2),(D,1.14),(Aa,1.18)):
        a,b=g();o+= [('+',[(x+p,q) for p,q in s]) for s in a]+[('-',[(x+p,q) for p,q in s]) for s in b];x+=wd
    return o,x
CBR=[('+',[(88,108),(135,102),(300,120),(323,133),(322,152),(285,153),(262,137),(215,128),(190,133),(172,150),(180,165),(210,175),(250,180),(296,176),(288,193),(262,199),(200,190),(150,173),(120,152),(100,131)]),
('+',[(334,153),(480,171),(530,190),(528,204),(502,211),(518,225),(505,240),(470,250),(420,243),(306,212),(314,199),(343,199),(360,169),(340,165)]),('-',[(404,179),(455,187),(449,197),(394,190)]),('-',[(384,206),(440,215),(431,227),(373,215)]),
('+',[(546,199),(690,232),(748,265),(735,281),(676,279),(768,350),(728,336),(612,284),(625,264),(690,264),(660,251),(612,242),(588,272),(560,272),(482,256),(500,246),(522,244),(545,211)])]
WING=[('+',[(250,50),(300,88),(420,128),(560,198),(650,258),(700,298),(713,335),(708,368),(655,383),(612,408),(480,362),(385,326),(425,300),(350,272),(332,232),(310,182),(272,120)])]+[('-',[(a,b),(c,d),(c+2,d-6),(a-2,b-9)]) for a,b,c,d in((300,140,520,215),(325,190,540,255),(342,232,540,285),(360,266,560,310))]
def place(where,shapes,at,width,deg,c,k=None,mirror=False,shear=0,flipy=False):
    """where on both sides; the right side reads towards the front (+y), the left side towards the rear"""
    P=np.concatenate([np.array(s,float) for _,s in shapes]);lo,hi=P.min(0),P.max(0);sc=width/(hi[0]-lo[0]);m=(lo+hi)/2
    for side in('R','L'):
        for sign,s in shapes:
            q=(np.array(s,float)-m)*sc
            if flipy:q[:,1]*=-1
            q[:,0]+=shear*q[:,1];a=np.radians(deg if side=='R' else -deg)
            if side=='L' and mirror:q[:,0]*=-1;a=np.radians(-deg)
            r=np.stack([q[:,0]*np.cos(a)-q[:,1]*np.sin(a),q[:,0]*np.sin(a)+q[:,1]*np.cos(a)],1)
            # view coordinates of this side: right = +y on the right side, -y on the left
            y=at[0]+(r[:,0] if side=='R' else -r[:,0]);G.append([where+side,[[float(u),float(v)] for u,v in zip(y,at[1]+r[:,1])],c if sign=='+' else k])
def unrot(s,deg):
    a=np.radians(deg);return [(g,[(x*np.cos(a)-y*np.sin(a),x*np.sin(a)+y*np.cos(a)) for x,y in p]) for g,p in s]
w,_=word()
e=T2([(765,165)])[0];t=T2([(742,222)])[0]
place('panel',unrot(CBR,-17),(.290,.028),.135,-17,WHT,DARK,flipy=True)
json.dump(dict(shapes=G,tanklogo=dict(at=list(map(float,T2([(752,188)])[0])),w=.092),bellylogo=dict(at=list(map(float,S(1165,946))),w=.30),racing=dict(at=(.309,-.003),width=.066,deg=-17,c=[205,20,28]),rr=dict(w=.082,a=(-.661,.4572),b=(-.661,.4572))),open('design.json','w'));print(len(G))
