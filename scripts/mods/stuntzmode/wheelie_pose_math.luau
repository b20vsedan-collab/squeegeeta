-- Original Squeegeeta wheelie stance math. No engine calls in this module.
-- Coordinates: bike right +X, forward +Y, up +Z; quaternions XYZW.
local M = {}
local sqrt,abs,sin,cos,rad=math.sqrt,math.abs,math.sin,math.cos,math.rad
local atan2=math.atan2 or math.atan
local function clamp(x,a,b) return math.max(a, math.min(b,x)) end
local function v(x,y,z) return {x,y,z} end
local function add(a,b) return {a[1]+b[1],a[2]+b[2],a[3]+b[3]} end
local function sub(a,b) return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
local function mul(a,s) return {a[1]*s,a[2]*s,a[3]*s} end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function cross(a,b) return v(a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]) end
local function length(a) return sqrt(dot(a,a)) end
local function unit(a) local l=length(a); if l<1e-7 then return nil end; return mul(a,1/l) end
local function mix(a,b,t) return {a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t} end
local function normq(q)
    local n=sqrt(q[1]^2+q[2]^2+q[3]^2+q[4]^2)
    if n<1e-7 then return {0,0,0,1} end
    return {q[1]/n,q[2]/n,q[3]/n,q[4]/n}
end
local function qmul(a,b)
    local x,y,z,w=a[1],a[2],a[3],a[4]
    local X,Y,Z,W=b[1],b[2],b[3],b[4]
    return {w*X+x*W+y*Z-z*Y,w*Y-x*Z+y*W+z*X,w*Z+x*Y-y*X+z*W,w*W-x*X-y*Y-z*Z}
end
local function inv(q) return {-q[1],-q[2],-q[3],q[4]} end
local function rotate(q,p)
    -- Unrolled: a solve does hundreds, and VISE counts every step of a tick.
    local x,y,z,w,a,b,c=q[1],q[2],q[3],q[4],p[1],p[2],p[3]
    local i,j,k=2*(y*c-z*b),2*(z*a-x*c),2*(x*b-y*a)
    return {a+w*i+y*k-z*j,b+w*j+z*i-x*k,c+w*k+x*j-y*i}
end
local function arc(a,b)
    a,b=unit(a),unit(b)
    if not a or not b then return {0,0,0,1} end
    local d=clamp(dot(a,b),-1,1)
    if d < -0.99999 then
        local axis=unit(cross(a,abs(a[1])<0.8 and v(1,0,0) or v(0,1,0)))
        return {axis[1],axis[2],axis[3],0}
    end
    local c=cross(a,b); return normq({c[1],c[2],c[3],1+d})
end
local function blendq(a,b,t)
    local d=a[1]*b[1]+a[2]*b[2]+a[3]*b[3]+a[4]*b[4]
    if d<0 then b={-b[1],-b[2],-b[3],-b[4]} end
    return normq({a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t,a[4]+(b[4]-a[4])*t})
end
local function share(q,t) -- t of a rotation, also more than all of it
    if q[4]<0 then q={-q[1],-q[2],-q[3],-q[4]} end
    local n=sqrt(q[1]^2+q[2]^2+q[3]^2)
    if n<1e-7 then return {0,0,0,1} end
    local h=atan2(n,q[4])*t;local f=sin(h)/n
    return {q[1]*f,q[2]*f,q[3]*f,cos(h)}
end
local function axisq(axis,angle)
    local a=unit(axis); local h=angle/2
    return {a[1]*sin(h),a[2]*sin(h),a[3]*sin(h),cos(h)}
end
local function qbasis(x,y,z)
    -- Column axes of a proper, orthonormal frame.
    local a,b,c=x[1],y[1],z[1]
    local d,e,f=x[2],y[2],z[2]
    local g,h,i=x[3],y[3],z[3]
    local t=a+e+i; local q
    if t>0 then local s=sqrt(t+1)*2; q={(h-f)/s,(c-g)/s,(d-b)/s,s/4}
    elseif a>e and a>i then local s=sqrt(1+a-e-i)*2; q={s/4,(b+d)/s,(c+g)/s,(h-f)/s}
    elseif e>i then local s=sqrt(1+e-a-i)*2; q={(b+d)/s,s/4,(f+h)/s,(c-g)/s}
    else local s=sqrt(1+i-a-e)*2; q={(c+g)/s,(f+h)/s,s/4,(d-b)/s} end
    return normq(q)
end
local function frame(p,q) return {p=p,q=q} end
local function localof(parent,child)
    local r=inv(parent.q)
    return frame(rotate(r,sub(child.p,parent.p)),normq(qmul(r,child.q)))
end
local function worldof(parent,child)
    return frame(add(parent.p,rotate(parent.q,child.p)),normq(qmul(parent.q,child.q)))
end
-- Use an elbow/knee plane, not just aim a bone, to avoid axial twisting.
local function segmentq(ref,a,b,c,ta,tb,tc)
    local old=unit(sub(b,a)); local new=unit(sub(tb,ta))
    if not old or not new then return ref end
    local q=arc(old,new)
    local n1=unit(cross(sub(b,a),sub(c,b))); local n2=unit(cross(sub(tb,ta),sub(tc,tb)))
    if n1 and n2 then
        local r=rotate(q,n1)
        local angle=atan2(dot(new,cross(r,n2)),clamp(dot(r,n2),-1,1))
        q=qmul(axisq(new,angle),q)
    end
    return normq(qmul(q,ref))
end
-- Two-bone geometric IK: preserve both real segment lengths, no bone stretching.
local function bend(a,b,tip,pole,l1,l2)
    local delta=sub(tip,a); local d=length(delta)
    if d<0.001 or d>l1+l2+0.001 or d<abs(l1-l2)-0.001 then return nil end
    local u=unit(delta)
    local x=clamp((l1*l1-l2*l2+d*d)/(2*d),-l1,l1)
    local base=add(a,mul(u,x))
    local p=sub(sub(pole,a),mul(u,dot(sub(pole,a),u)))
    p=unit(p) or unit(cross(u,v(1,0,0))) or unit(cross(u,v(0,1,0)))
    return add(base,mul(p,sqrt(math.max(0,l1*l1-x*x))))
end
M.v,M.add,M.sub,M.mul,M.dot,M.cross,M.length,M.unit,M.mix=v,add,sub,mul,dot,cross,length,unit,mix
M.qmul,M.inv,M.rotate,M.arc,M.axisq,M.qbasis,M.localof,M.worldof=qmul,inv,rotate,arc,axisq,qbasis,localof,worldof
M.clamp,M.bend,M.share,M.blendq=clamp,bend,share,blendq

-- Both locally inspected player rigs have this hierarchy, including the two roots
-- which are siblings under SKEL_ROOT, and Spine6 / Neck2 (not V-era Spine3).
local names={"ROOT","Pelvis","Spine_Root","Spine0","Spine1","Spine2","Spine3","Spine4","Spine5","Spine6",
    "L_Clavicle","L_UpperArm","L_Forearm","L_Hand","R_Clavicle","R_UpperArm","R_Forearm","R_Hand",
    "Neck0","Neck1","Neck2","Head","L_Thigh","L_Calf","L_Foot","R_Thigh","R_Calf","R_Foot"}
local par={Pelvis="ROOT",Spine_Root="ROOT",Spine0="Spine_Root",Spine1="Spine0",Spine2="Spine1",
    Spine3="Spine2",Spine4="Spine3",Spine5="Spine4",Spine6="Spine5",Neck0="Spine6",Neck1="Neck0",Neck2="Neck1",Head="Neck2"}
for _,s in ipairs({"L","R"}) do
    par[s.."_Clavicle"]="Spine6"; par[s.."_UpperArm"]=s.."_Clavicle"
    par[s.."_Forearm"]=s.."_UpperArm"; par[s.."_Hand"]=s.."_Forearm"
    par[s.."_Thigh"]="Pelvis"; par[s.."_Calf"]=s.."_Thigh"; par[s.."_Foot"]=s.."_Calf"
end
M.names,M.parent=names,par
function M.prepare(ref)
    for _,name in ipairs(names) do if not ref[name] then return nil end end
    local r={ref=ref,loc={}}
    for _,name in ipairs(names) do if par[name] then r.loc[name]=localof(ref[par[name]],ref[name]) end end
    for _,s in ipairs({"L","R"}) do
        for _,pair in ipairs({{"Thigh","Calf"},{"Calf","Foot"},{"UpperArm","Forearm"},{"Forearm","Hand"}}) do
            local l=length(sub(ref[s.."_"..pair[1]].p,ref[s.."_"..pair[2]].p))
            if l<0.12 or l>0.65 then return nil end
        end
    end
    if ref.L_Toe0 then r.toe=localof(ref.L_Foot,ref.L_Toe0) end
    if length(sub(ref.Head.p,ref.Pelvis.p))<0.3 or length(sub(ref.Head.p,ref.Pelvis.p))>0.95 then return nil end
    return r
end
-- Measured in the reference clip: degrees of torso lean ahead of plumb, how far
-- the knee's hip sits back of plumb, and metres the standing hips sit behind the
-- pegs, all at the pitch the clip is ridden at.
M.RIDE,M.LEAN,M.KNEE_BACK,M.STAND_BACK=60,27,8,.38
-- The hair hangs from the back of the skull. Seated that point is 3 to 12 cm behind
-- the base of the neck; a neck that follows the leaning chest put it 6 cm in front
-- and the hair fell past the throat. So the neck itself comes up straight, the chin
-- with it: degrees of chin, and the most degrees the neck may lean ahead of plumb.
M.CHIN,M.NECK=7,6
-- What the rider touches, the same few places on every bike: the rider's cushion and
-- the step up to the back seat, the back seat's top and the tank's top. `known` is
-- measured (bike_seats.luau); the rest is estimated from the bike's seat bones, halfway
-- between the bikes that were measured. Never from the rider: Jason's seated hips are
-- 12 cm higher than Lucia's on the same bike.
function M.shape(ref,rear,known,front)
    known=known or {}
    local y=rear and rear[2] or -.62
    local z=front and front[3] or rear and rear[3]-.105 or .385
    return {step=known.step or y+.14,seat=known.seat or z-.065,
        pad=known.pad or (rear and rear[3]-.02 or z+.08),
        tank=known.tank or {.08,z+.075},peg=known.peg}
end
-- A boot in the skeleton's own standing pose: which way the sole's normal and the toes
-- point in the foot bone, the same in both bodies and on both sides.
local SOLE,AHEAD=v(-.3894,.9211,0),v(.9211,.3894,0)
local FLAT=inv(qbasis(AHEAD,SOLE,cross(AHEAD,SOLE)))
-- The boot of a leg that stands on the pad: the ball of the foot on it, the toes flat,
-- the heel up as far as an ankle needs. A sole flat on a seat that is tipped 60
-- degrees would fold the shin onto the boot.
M.ANKLE=12
local function planted(r,leg,pitch)
    local t=rad(clamp((pitch or M.RIDE)-M.ANKLE,8,54))
    local way=leg.ball.way
    local function boot(tilt)
        local ahead=add(mul(way,cos(tilt)),v(0,0,-sin(tilt)))
        local up=add(mul(way,sin(tilt)),v(0,0,cos(tilt)))
        return normq(qmul(qbasis(ahead,up,cross(ahead,up)),FLAT))
    end
    local out={}
    for key,value in pairs(leg) do out[key]=value end
    out.boot=boot(t);out.flat=boot(0)
    out.p=sub(leg.ball.at,rotate(out.boot,leg.ball.toe))
    return out
end
local function rigid(ref,pivot,shift,rot,name)
    local a=ref[name]; return frame(add(add(pivot,shift),rotate(rot,sub(a.p,pivot))),qmul(rot,a.q))
end
-- The native clip owns ROOT orientation and its two shared child frames.
-- Rebase the target around their CURRENT frames (not the early lift sample).
-- This lets absolute child rotations close the IK chains even as the clip
-- continues changing the pelvis and spine orientations at balance.
local function body(r,shift,rot,shared,rootTarget,straight,axis,tilt)
    local out={}
    local ref=r.ref
    shared=shared or ref
    local rp=rootTarget or add(ref.ROOT.p,shift)
    local move=sub(rp,shared.ROOT.p)
    if tilt then
        -- ROOT is ours to turn; the two that hang on it come along as they are.
        -- About the hips themselves (the same spot as ROOT on the game's own bodies).
        local turn=axisq(v(1,0,0),rad(-tilt))
        local hip=sub(ref.Pelvis.p,ref.ROOT.p)
        out.ROOT=frame(add(rp,sub(hip,rotate(turn,hip))),normq(qmul(turn,ref.ROOT.q)))
        for _,n in ipairs({"Pelvis","Spine_Root"}) do out[n]=worldof(out.ROOT,localof(shared.ROOT,shared[n])) end
    else
        out.ROOT=frame(rp,shared.ROOT.q)
        out.Pelvis=frame(add(shared.Pelvis.p,move),shared.Pelvis.q)
        out.Spine_Root=frame(add(shared.Spine_Root.p,move),shared.Spine_Root.q)
    end
    local p=ref.Spine0.p
    local spinePivot=worldof(out.Spine_Root,r.loc.Spine0).p
    local torsoShift=sub(spinePivot,p)
    for _,n in ipairs(names) do
        if n~="ROOT" and not n:find("_Thigh") and not n:find("_Calf") and not n:find("_Foot") and n~="Pelvis" and n~="Spine_Root" then
            out[n]=rigid(ref,p,torsoShift,rot,n)
        end
    end
    -- Keep the measured spine segment lengths, but unfold the sport-bike
    -- crouch across all six real spine joints rather than rotating it as one
    -- rigid block. Rebuild each dependent shoulder and neck frame by FK.
    if straight and straight>0 and axis then
        local direction=unit(axis)
        for i=0,5 do
            local n,child="Spine"..i,"Spine"..(i+1)
            local a=out[n]
            local offset=rotate(a.q,r.loc[child].p)
            local d=unit(offset)
            if d then a.q=normq(qmul(arc(d,unit(mix(d,direction,straight)) or d),a.q)) end
            out[child]=worldof(a,r.loc[child])
        end
        for _,n in ipairs({"L_Clavicle","L_UpperArm","L_Forearm","L_Hand","R_Clavicle","R_UpperArm","R_Forearm","R_Hand","Neck0","Neck1","Neck2","Head"}) do
            out[n]=worldof(out[par[n]],r.loc[n])
        end
    end
    for _,s in ipairs({"L","R"}) do
        out[s.."_Thigh"]=worldof(out.Pelvis,r.loc[s.."_Thigh"])
    end
    return out
end
-- How far the hips lean forward with a pose, degrees from the seated lean. Left as they
-- sit, standing legs bend 40 degrees too far back and spread ones 130 forward, which wrings
-- the clothes round the hips. They go most of the way with the back; the legs then
-- must be within what a hip does.
M.HIP_BACK,M.HIP_FORWARD,M.HOLLOW=5,95,28
local function hipTilt(r,pose,chest)
    local ref=r.ref
    local up=rotate(ref.ROOT.q,v(0,0,1))
    local lean=math.deg(atan2(up[2],up[3]))
    local flex,n,kneel=0,0,nil
    for _,s in ipairs({"L","R"}) do
        local leg=pose[s]
        if leg and leg.folded then
            local d=sub(leg.pole,add(ref[s.."_Thigh"].p,pose.shift))
            kneel=math.deg(atan2(d[2],-d[3]))
        else
            local d=sub(leg and leg.p or ref[s.."_Foot"].p,add(ref[s.."_Thigh"].p,pose.shift))
            local a=math.deg(atan2(d[2],-d[3]))
            flex,n=flex+(a<-120 and a+360 or a),n+1
        end
    end
    local torso=sub(ref.Head.p,ref.Spine0.p)
    local turn=.8*(chest-math.deg(atan2(torso[2],torso[3])))
    if n>0 then
        flex=lean+flex/n+turn
        turn=turn+math.max(0,M.HIP_BACK-flex)-math.max(0,flex-M.HIP_FORWARD)
    end
    -- A kneeling thigh behind the hips drags the shorts off the shirt: the hips follow it,
    -- as far as the back can hollow.
    if kneel then turn=turn+clamp(M.HIP_BACK-lean-kneel-turn,0,M.HOLLOW) end
    return clamp(turn,-60,60)
end
local function chain(r,out,a,b,c,tip,pole,tipq)
    local ref=r.ref; local pa=out[a].p
    local l1,l2=length(sub(ref[b].p,ref[a].p)),length(sub(ref[c].p,ref[b].p))
    local pb=bend(pa,nil,tip,pole,l1,l2)
    if not pb then return false end
    out[a]=frame(pa,segmentq(ref[a].q,ref[a].p,ref[b].p,ref[c].p,pa,pb,tip))
    -- Calf/forearm uses the same plane correction but aligns its own primary segment.
    local old=unit(sub(ref[c].p,ref[b].p)); local new=unit(sub(tip,pb))
    local q=arc(old,new)
    local n1=unit(cross(sub(ref[b].p,ref[a].p),sub(ref[c].p,ref[b].p)))
    local n2=unit(cross(sub(pb,pa),sub(tip,pb)))
    if n1 and n2 then local rr=rotate(q,n1); q=qmul(axisq(new,atan2(dot(new,cross(rr,n2)),clamp(dot(rr,n2),-1,1))),q) end
    out[b]=frame(pb,normq(qmul(q,ref[b].q)))
    out[c]=frame(tip,tipq or qmul(out[b].q,r.loc[c].q))
    return true
end
-- Hands off the grips, from the user's reference clips. Directions as the rider sees them, not
-- the bike: x right, y ahead, z up in the world. Left side; the right one is mirrored.
-- arm, forearm, palm ("in": towards where the elbow bends).
M.ARMS={
    hang={v(-.24,-.10,-.97),v(-.12,.14,-.98),v(1,0,0)},
    load={v(-.16,-.30,-.94),v(.02,.12,-.99),v(1,0,0)},
    back={v(-.36,-.44,-.82),v(-.26,-.24,-.93),v(1,0,0)},
    ahead={v(-.26,.34,-.90),v(-.12,.86,-.50),v(1,0,0)},
    -- Never dead straight: a locked elbow looks like a shop dummy's.
    point={v(-.95,-.12,-.16),v(-.94,.20,.04),v(0,0,-1)},
    reach={v(-.91,-.27,-.24),v(-.95,.04,-.12),v(0,0,-1)},
    wave={v(-.93,-.08,.16),v(-.88,.24,.30),v(0,0,-1)},
    -- The forearm straight up and well away from the helmet: nearer, it was a salute.
    flex={v(-.96,-.10,.16),v(-.06,.06,1),"in"},
    pump={v(-.90,-.06,.36),v(.50,.02,.87),"in"},
    high={v(-.62,.06,.78),v(-.26,.36,.90),v(1,0,0)},
    higher={v(-.76,-.04,.60),v(-.42,.40,.82),v(1,0,0)},
    -- Low and out, the elbow loose: how an arm floats beside someone who lies back.
    wing={v(-.76,-.12,-.60),v(-.86,.42,-.30),v(.25,0,-1)},
}
-- How far the hand is open in each: 0 the fist it holds the grip with, 1 nearly flat.
M.OPEN={hang=.80,load=.78,back=.76,ahead=.76,point=1,reach=.94,wave=1,wing=.92,flex=0,pump=0,high=1,higher=.92}
-- What they do, one after the other: pose, seconds on the way there, seconds held. From `again` it repeats.
-- Hardly anything is held: he drifts from one to the next like someone at ease.
M.COMBO={
    sit={again=2,{"hang",.36,.08},{"load",.24,0},{"point",.62,.25},{"reach",.90,0},{"wave",.70,.10},{"point",.60,.15},{"hang",.78,.15},{"ahead",.50,0},{"back",.62,0},{"ahead",.60,0},{"hang",.50,.45}},
    stand={again=2,{"hang",.36,0},{"flex",.62,.22},{"pump",.26,.12},{"flex",.30,.06},{"pump",.26,.16},{"flex",.34,.20},{"hang",.78,.05},{"load",.22,0},{"point",.62,.20},{"reach",.80,.10},{"hang",.70,0},{"ahead",.50,0},{"back",.62,0},{"hang",.50,.30}},
    -- Never both held, never both doing the same: an arm straight up and one straight out, kept there,
    -- was a scarecrow. One rises while the other sinks, and in between both are down.
    noneL={again=2,{"hang",.34,0},{"point",.78,.12},{"wing",.65,0},{"ahead",.72,.14},{"hang",.50,.08},{"reach",.98,0}},
    noneR={again=2,{"hang",.42,0},{"ahead",.45,0},{"high",.90,.18},{"higher",.60,0},{"wing",.80,.08},{"hang",.70,.20}},
}
local function limbs(r,s,name)
    r.free=r.free or {}
    local key=s..name
    if r.free[key] then return r.free[key] end
    local ref,m=r.ref,s=="L" and 1 or -1
    local function side(d) return unit(v(d[1]*m,d[2],d[3])) end
    local U,F,H=ref[s.."_UpperArm"],ref[s.."_Forearm"],ref[s.."_Hand"]
    local want=M.ARMS[name]
    local u,f=side(want[1]),side(want[2])
    local d1,d2=unit(sub(F.p,U.p)),unit(sub(H.p,F.p))
    -- An elbow is a hinge: it is turned so that it bends the way the rig's own does.
    local h0,h=unit(cross(d1,d2)),unit(cross(u,f))
    local function turned(q,d,h1,d1,h2)
        return normq(qmul(qbasis(d1,h2,cross(d1,h2)),qmul(inv(qbasis(d,h1,cross(d,h1))),q)))
    end
    local uq=turned(U.q,d1,h0,u,h);local fq=turned(F.q,d2,h0,f,h)
    -- The hand's own fingers and palm, read off it as it lies on the grip.
    local palm=rotate(inv(H.q),v(0,0,-1));local finger=rotate(inv(H.q),v(-.1*m,1,-.1))
    finger=unit(sub(finger,mul(palm,dot(finger,palm))))
    local to=want[3]=="in" and cross(h,f) or side(want[3])
    to=unit(sub(to,mul(f,dot(to,f))))
    local hq=normq(qmul(qbasis(f,to,cross(f,to)),inv(qbasis(finger,palm,cross(finger,palm)))))
    -- Half of the hand's turn is made by the forearm, as in life.
    local plain=rotate(normq(qmul(fq,r.loc[s.."_Hand"].q)),palm);plain=unit(sub(plain,mul(f,dot(plain,f))))
    if plain then fq=normq(qmul(axisq(f,.5*atan2(dot(f,cross(plain,to)),dot(plain,to))),fq)) end
    -- (And the elbow and the wrist by themselves, as they sit on the joint before.)
    r.free[key]={uq,normq(qmul(inv(uq),fq)),normq(qmul(inv(fq),hq))}
    return r.free[key]
end
-- A limb has weight: it comes after what it is told, swings a little past it and settles.
-- `target`: a direction or a rotation. Small steps, so that it is the same at any frame rate.
local function chase(s,key,target,hz,damp,dt)
    local a=s[key]
    if not a then a={x={},v={}};for i=1,#target do a.x[i],a.v[i]=target[i],0 end;s[key]=a end
    local sign=1
    if #target==4 and target[1]*a.x[1]+target[2]*a.x[2]+target[3]*a.x[3]+target[4]*a.x[4]<0 then sign=-1 end
    local n=math.max(1,math.ceil(dt*60-.05));local h=dt/n;local w=6.2831853*hz
    for _=1,n do for i=1,#target do
        a.v[i]=(a.v[i]+(target[i]*sign-a.x[i])*w*w*h)/(1+2*damp*w*h);a.x[i]=a.x[i]+a.v[i]*h
    end end
    return a.x
end
-- What the rest of him does about it: the back leans away from an arm or a leg that is out and turns
-- after it, the shoulder goes up with the arm. `limbs`: the state of the limbs, `free`: the arms (M.combo),
-- `gs`: how far each is off its grip, `solo`: the leg. Degrees: side (right), twist (to the left), bow.
function M.react(r,s,free,gs,solo,dt,much)
    local side,twist,bow=0,0,0
    local lift={L=0,R=0}
    for _,n in ipairs({"L","R"}) do
        local arm,g=free and free[n],gs and gs[n] or 0
        if arm and g>0 then
            local U,F,H=r.ref[n.."_UpperArm"],r.ref[n.."_Forearm"],r.ref[n.."_Hand"];local m=n=="L" and 1 or -1
            local d=mix(rotate(qmul(arm[1],inv(U.q)),unit(sub(F.p,U.p))),rotate(qmul(arm[2],inv(F.q)),unit(sub(H.p,F.p))),.5)
            side=side+g*m*2.6*-d[1]*m
            twist=twist+g*m*(4.5*-d[1]*m-9*d[2])
            bow=bow-g*3.5*math.max(0,d[3])
            lift[n]=g*clamp(9*(d[3]+.45),0,11)
        end
    end
    -- Nothing to hold on to but the seat and the hooked boot: he lies back.
    bow=bow-10*(gs and math.min(gs.L or 0,gs.R or 0) or 0)
    if solo then side=side-solo.w*7*solo[1][1];twist=twist+solo.w*(7*solo[1][1]+3*solo[2][1]) end
    local a=chase(s,"body",{side*much,twist*much,bow*much},1.35,.62,dt)
    local b=chase(s,"lift",{lift.L*much,lift.R*much},1.9,.75,dt)
    return {side=a[1],twist=a[2],bow=a[3],L=b[1],R=b[2]}
end
-- One arm of a combo after `t` seconds: three rotations, the rider's directions. The elbow comes
-- after the shoulder and the hand after both, so that the arm swings.
function M.combo(r,s,name,t,state,dt)
    local list=M.COMBO[name];local out={}
    for joint=1,3 do
        local at=math.max(0,t-(joint-1)*(state and .035 or .055));local i,from=1,"hang"
        while true do
            local step=list[i]
            if at<step[2]+step[3] then
                local e=clamp(at/step[2],0,1);e=e*e*(3-2*e)
                out[joint]=blendq(limbs(r,s,from)[joint],limbs(r,s,step[1])[joint],e)
                if joint==3 then out.open=M.OPEN[from]+(M.OPEN[step[1]]-M.OPEN[from])*e end
                break
            end
            at=at-step[2]-step[3];from=step[1];i=i+1
            if i>#list then
                i=list.again
                local round=0;for n=i,#list do round=round+list[n][2]+list[n][3] end
                at=at%round
            end
        end
    end
    if state then
        local m=s=="L" and 1 or -1
        for j=1,3 do
            -- Shoulder, elbow, wrist, each on the one before: with every part on a spring of its own in the
            -- world the elbow bent the wrong way and the wrist broke off to the side in a quick swing.
            local q=normq(chase(state,s..j,out[j],2.75-.2*j,.98-.13*j,dt))
            -- The wind and his own breath: never quite still, and no joint in step with another.
            local w=j==1 and 1.5 or 1.1;local p=j*1.3+(m>0 and 0 or 2)
            local up,fro=w*sin(1.9*t+p)+.35*sin(6.1*t+p*2),.8*w*sin(1.35*t+p*1.7)
            local sway=qmul(axisq(v(0,1,0),rad(up)),axisq(v(0,0,1),rad(fro)))
            out[j]=normq(j==1 and qmul(sway,q) or qmul(q,sway))
        end
        out.open=clamp(chase(state,s.."open",{out.open},2.2,.8,dt)[1],0,1)
    end
    out[2]=normq(qmul(out[1],out[2]));out[3]=normq(qmul(out[2],out[3]))
    return out
end
-- One finger as it holds the grip (three joints, each on the one before) and how it lies opened. A bone runs
-- along its own x, so whatever that is off the bone before is the bend; opened, a little of it stays,
-- more to the little finger's side. (Three times 20 degrees were a claw.) The thumb (0) lay around the
-- grip: it comes up beside the hand, out of `palm`, the way the fingers bend in the hand's own space.
function M.finger(held,which,palm)
    local out={}
    for j=1,3 do
        local x=rotate(held[j],v(1,0,0))
        local want=x
        if which==0 and j==1 then
            if palm then want=unit(sub(x,mul(palm,.85*math.max(0,dot(x,palm))))) or x end
        else
            local bent=math.acos(clamp(x[1],-1,1))
            local left=which==0 and bent*.35 or math.min(bent,rad((j==2 and 11 or 6)+1.5*(which-1)))
            local side=unit(v(0,x[2],x[3]))
            if side then want=add(v(cos(left),0,0),mul(side,sin(left))) end
        end
        out[j]=normq(qmul(arc(x,want),held[j]))
    end
    return out
end
-- The arm let go of its grip: `g` 0 on it, 1 free. Joint by joint, so it never stretches.
local function letgo(r,out,s,free,g,pitch)
    if not free or g<=0 then return end
    local parent=out[s.."_Clavicle"];local q0=parent.q
    local lay=axisq(v(1,0,0),-rad(pitch))
    local names={s.."_UpperArm",s.."_Forearm",s.."_Hand"}
    local l={}
    for i,n in ipairs(names) do
        l[i]=localof(i==1 and parent or out[names[i-1]],out[n])
        local q=qmul(lay,free[i])
        l[i].q=blendq(l[i].q,normq(qmul(inv(q0),q)),g);q0=q
    end
    for i,n in ipairs(names) do out[n]=worldof(parent,l[i]);parent=out[n] end
end
function M.free_arm(r,s,clavicle,grip,free,g,pitch)
    local out={}
    out[s.."_Clavicle"]=clavicle;out[s.."_UpperArm"]=worldof(clavicle,r.loc[s.."_UpperArm"])
    local a,b,c=s.."_UpperArm",s.."_Forearm",s.."_Hand"
    -- Live, the shoulder can be a little too far from the grip measured before.
    local most=.985*(length(sub(r.ref[b].p,r.ref[a].p))+length(sub(r.ref[c].p,r.ref[b].p)))
    local d=sub(grip.p,out[a].p);local far=length(d)
    local tip=far>most and add(out[a].p,mul(d,most/far)) or grip.p
    if not chain(r,out,a,b,c,tip,r.ref[b].p,grip.q) then return nil end
    letgo(r,out,s,free,g,pitch)
    return out
end
-- Seated, the back over the hips as the game holds them: `rest`, how each joint sat on the one before
-- (Spine0 to Spine6, both collar bones), turned by what M.react says.
M.UPPER={"Spine0","Spine1","Spine2","Spine3","Spine4","Spine5","Spine6","L_Clavicle","R_Clavicle"}
function M.upper(r,root,rest,re)
    local out={Spine_Root=root}
    for _,n in ipairs(M.UPPER) do out[n]=worldof(out[par[n]],rest[n]) end
    local up=unit(sub(out.Spine6.p,out.Spine0.p)) or v(0,0,1)
    local ahead=unit(cross(up,v(1,0,0))) or v(0,1,0)
    local turn=qmul(axisq(up,rad(re.twist)),qmul(axisq(ahead,rad(re.side)),axisq(v(1,0,0),rad(-re.bow))))
    for i=1,6 do
        local n="Spine"..i;local still=out[n].q
        out[n]=frame(worldof(out["Spine"..(i-1)],rest[n]).p,normq(qmul(share(turn,i/6),still)))
    end
    for _,s in ipairs({"L","R"}) do
        local n=s.."_Clavicle";out[n]=worldof(out[par[n]],rest[n])
        out[n].q=normq(qmul(axisq(v(0,1,0),rad(s=="L" and re.L or -re.R)),out[n].q))
    end
    return out
end
-- The left boot off its peg, out and back around the end of it, and up under it: the peg lies across his
-- instep, in the crook of the ankle, and he pulls himself to the bike with it. `t`: how far. Seated, on the
-- hips as the game holds them. `fix`: what the boot was seen to miss by (M.miss).
M.HOOK={toes=-47,over=.054,out=-.212}
function M.hook(r)
    if r.hook then return r.hook end
    local foot,toe=r.ref.L_Foot,r.ref.L_Toe0
    local d=toe and sub(toe.p,foot.p) or v(-.02,.09,-.075)
    local far,along=length(d),unit(d)
    local straight=unit(v(0,d[2],d[3]))
    -- Not measured on this bike: under the ball of his foot, where the game's rider stands on it.
    local peg=r.shape and r.shape.peg
    if not peg then
        local ball=add(foot.p,d);peg={ball[2]+.035*straight[3],ball[3]-.035*straight[2]}
    end
    local a=rad(M.HOOK.toes);local ahead,up=v(0,cos(a),sin(a)),v(0,-sin(a),cos(a))
    -- The toes straight ahead, down to that angle, and the sole a little outwards.
    local q=qmul(axisq(ahead,rad(8)),qmul(axisq(v(1,0,0),a-atan2(straight[3],straight[2])),qmul(arc(along,straight),foot.q)))
    local mid=sub(v(M.HOOK.out,peg[1],peg[2]),mul(up,M.HOOK.over))
    r.hook={p=sub(mid,mul(ahead,far*.5)),q=normq(q),peg=v(M.HOOK.out,peg[1],peg[2])}
    return r.hook
end
function M.brace(r,pelvis,t,fix)
    local ref=r.ref;local out={Pelvis=pelvis,L_Thigh=worldof(pelvis,r.loc.L_Thigh)}
    local e=t*t*(3-2*t);local round=sin(math.pi*t);local hook=M.hook(r)
    -- Back over the peg with the toes up first, then down behind it: straight there they went through it.
    local d=clamp((t-.28)/.58,0,1);d=d*d*(3-2*d)
    local tip=add(ref.L_Foot.p,mul(sub(hook.p,ref.L_Foot.p),e));tip[3]=ref.L_Foot.p[3]+(hook.p[3]-ref.L_Foot.p[3])*d
    tip=add(tip,mul(v(-.105,-.075,.012),round))
    local q=normq(qmul(axisq(v(1,0,0),rad(20*(e-d)*3-8*d*(1-d)*4)),blendq(ref.L_Foot.q,hook.q,e)))
    if fix then tip=add(tip,mul(fix.p,e));q=normq(qmul(share(fix.q,e),q)) end
    if not chain(r,out,"L_Thigh","L_Calf","L_Foot",tip,ref.L_Calf.p,q) then return nil end
    return out
end
-- The boot as it was seen against where it belongs: what is missing is added, a third at a time. nil: it
-- does not come nearer, or is so far off that something else is the matter.
function M.miss(r,got,fix)
    local hook=M.hook(r);local d=sub(hook.p,got.p)
    if length(d)>.22 then return nil end
    fix=fix or {p=v(0,0,0),q={0,0,0,1}}
    local p=add(fix.p,mul(d,.3));local far=length(p)
    if far>.12 then p=mul(p,.12/far) end
    local q=normq(qmul(share(qmul(hook.q,inv(got.q)),.3),fix.q))
    local turned=2*math.acos(clamp(math.abs(q[4]),0,1))
    if turned>rad(35) then q=share(q,rad(35)/turned) end
    return {p=p,q=q},length(d),M.angle(hook.q,got.q)
end
-- Standing on the left leg, the right one swings: back and up behind him, out to his side,
-- behind the standing leg to the other side. Thigh and shin, the rider's directions.
M.LEGS={
    behind={v(.10,-.30,-.95),v(.04,-.88,-.47)},
    kick={v(.10,-.81,-.58),v(.04,-.99,.10)},
    out={v(.54,.10,-.84),v(.46,-.34,-.82)},
    -- (The thigh comes across too: with the shin alone the foot looked twisted off to the side.)
    cross={v(-.16,-.24,-.96),v(-.56,-.68,-.47)},
}
M.SWING={again=3,{"behind",.38,0},{"kick",.52,.22},{"behind",.42,0},{"out",.44,.05},{"behind",.38,0},{"cross",.42,.06},{"behind",.38,0},{"out",.44,.05},{"behind",.38,0},{"cross",.42,.16},{"behind",.36,0},{"kick",.50,.26}}
function M.swing(t,state,dt)
    local out={}
    for joint=1,2 do
        local at=math.max(0,t-(joint-1)*.07);local i,from=1,"behind"
        while true do
            local step=M.SWING[i]
            if at<step[2]+step[3] then
                -- Through the middle without stopping there: a swing, not stations.
                local e=clamp(at/step[2],0,1)
                e=step[3]>0 and sin(e*math.pi/2) or 1-cos(e*math.pi/2)
                out[joint]=unit(mix(M.LEGS[from][joint],M.LEGS[step[1]][joint],e))
                break
            end
            at=at-step[2]-step[3];from=step[1];i=i+1
            if i>#M.SWING then
                i=M.SWING.again
                local round=0;for n=i,#M.SWING do round=round+M.SWING[n][2]+M.SWING[n][3] end
                at=at%round
            end
        end
    end
    if state then
        for j=1,2 do out[j]=unit(chase(state,"leg"..j,out[j],2.6-.5*j,.85-.17*j,dt)) or out[j] end
        local a,b=1.4*sin(1.7*t+.6),2.4*sin(2.3*t)
        out[1]=rotate(axisq(v(0,1,0),rad(a)),out[1]);out[2]=rotate(axisq(v(1,0,0),rad(b)),out[2])
    end
    -- How far he bows over the bars: with the leg up behind him.
    out.bow=clamp((-out[2][2]-.70)/.28,0,1)*clamp((out[2][3]+.35)/.45,0,1)
    out.toe=66-18*out.bow+8*abs(out[1][1])
    if state then out.toe=chase(state,"toe",{out.toe},1.6,.45,dt)[1]+2.5*sin(2.1*t+1) end
    return out
end
local function arms(r,out,hands,pitch)
    for _,s in ipairs({"L","R"}) do
        local a,b,c,cl=s.."_UpperArm",s.."_Forearm",s.."_Hand",s.."_Clavicle"
        local h=hands and hands[s] or r.ref[c]
        local ref=r.ref
        -- Near its full length an arm takes the shoulder along, just as far as it needs. In
        -- ten coarse steps the elbow popped in and out by 7 cm from one frame to the next.
        local most=.985*(length(sub(ref[b].p,ref[a].p))+length(sub(ref[c].p,ref[b].p)))
        if length(sub(h.p,out[a].p))>most then
            local cp,sp=out[cl].p,out[a].p
            local d0=sub(sp,cp);local len=length(d0)
            local from,toward=unit(d0),unit(sub(h.p,cp))
            if from and toward and len>.06 and len<.25 then
                -- On its circle about the collar bone, turned towards the grip until the arm fits.
                local d=length(sub(h.p,cp))
                local need=math.acos(clamp((len*len+d*d-most*most)/(2*len*d),-1,1))
                local side=unit(sub(from,mul(toward,dot(from,toward)))) or v(0,0,1)
                out[a]=frame(add(cp,add(mul(toward,len*cos(need)),mul(side,len*sin(need)))),out[a].q)
                out[cl].q=normq(qmul(arc(d0,sub(out[a].p,cp)),out[cl].q))
            end
        end
        local lift=hands and hands.lift and hands.lift[s] or 0
        if abs(lift)>.01 then
            local turned=normq(qmul(axisq(v(0,1,0),rad(s=="L" and lift or -lift)),out[cl].q))
            out[a]=frame(add(out[cl].p,rotate(qmul(turned,inv(out[cl].q)),sub(out[a].p,out[cl].p))),out[a].q);out[cl].q=turned
        end
        if not chain(r,out,a,b,c,h.p,ref[b].p,h.q) then return false end
        if hands and hands.free then letgo(r,out,s,hands.free[s],hands.gs and hands.gs[s] or hands.g or 0,pitch or M.RIDE) end
    end
    return true
end
-- Find a real reachable knee contact near the rear seat. Choose hip/torso
-- angles by solving both arms and the brake-side leg across a small search.
-- A fitting job first rejects hip positions that cannot preserve both leg lengths.
-- Search toward the desired pose first, then validate one blend sample per work item.
local function foldedLeg(knee,calf,pitch)
    -- The reference clip: the shin lies straight back over the tail, level or
    -- a little down in the WORLD at a riding pitch near 60 degrees, the boot
    -- close to the middle of the tail and its toe hanging down behind. Steep
    -- enough to pass over the raised pillion seat behind the rider's.
    local ankle=add(knee,mul(unit(v(-.06,-.69,.72)),calf))
    local vertical=v(0,sin(rad(pitch)),cos(rad(pitch)))
    local forward=v(0,cos(rad(pitch)),-sin(rad(pitch)))
    local toe=unit(add(add(mul(vertical,-.90),mul(forward,-.25)),v(-.10,0,0)))
    return ankle,toe
end
function M.begin_fit(r,rear,pitch,hands,profile)
    profile=profile or "height"
    if profile=="seat" or profile=="spread" then return M.begin_trick(r,rear,pitch,hands,profile) end
    local isStand=profile=="stand" or profile=="stand-relaxed"
    if not rear and not isStand then return nil end
    local ref=r.ref
    local legacy=profile=="legacy"
    -- A pillion often sits higher than the native seated hips. Do not
    -- reject it using a fixed bike-local pelvis plane. Let the actual two
    -- limb lengths and arm reach decide whether a pose is possible.
    local forward=legacy and .015 or (profile=="middle" and clamp((r.seatSpan or .42)*.30,.03,.13) or clamp((r.seatSpan or .42)*.76,.09,.34))
    local knee=rear and add(rear,v(-0.07,forward,legacy and .07 or .06)) or ref.L_Calf.p
    if rear and profile=="height" then
        -- ON the rider's cushion, just before the step up to the back seat.
        local shape=r.shape or M.shape(ref,rear)
        knee=v(rear[1]-.045,shape.step+.125,shape.seat-.003)
    end
    if not isStand and length(sub(knee,ref.Pelvis.p))>1.0 then return nil end
    local thigh=length(sub(ref.L_Calf.p,ref.L_Thigh.p))
    local calf=length(sub(ref.L_Foot.p,ref.L_Calf.p))
    -- A long rearward calf points toward the road when the bike is pitched
    -- up. Fold it UP and back beside the pillion, so the ankle is roughly
    -- well above the knee in world height at the balance angle, rather
    -- than extended horizontally behind the bike.
    local ankle,toeDir=foldedLeg(knee,calf,pitch)
    if isStand then ankle,knee,toeDir=ref.L_Foot.p,ref.L_Calf.p,nil end
    local rthigh=length(sub(ref.R_Calf.p,ref.R_Thigh.p))
    local rcalf=length(sub(ref.R_Foot.p,ref.R_Calf.p))
    local oldtorso=sub(ref.Head.p,ref.Spine0.p)
    -- Poses are ranked at the pitch a wheelie is really ridden at, not at the
    -- highest one the slider allows: ranking at 78 degrees gave a rider bolt
    -- upright over the bars. Both leans are measured from the reference clip,
    -- M.reactive keeps them there while the bike's own pitch changes.
    local support=M.RIDE-(legacy and 0 or M.KNEE_BACK)
    local want=legacy and clamp(pitch+5,25,85) or M.RIDE+M.LEAN
    local standPitch=M.RIDE
    local vertical=v(0,sin(rad(pitch)),cos(rad(pitch)))
    local hips,angles={},{}
    if isStand then
        -- Both verified native rider pegs remain fixed. No fabricated
        -- passenger peg on models that don't expose one. Raise the hips
        -- by real leg reach and choose torso by grip contact.
        for h=20,110,5 do angles[#angles+1]=h end
        local fw=v(0,cos(rad(standPitch)),-sin(rad(standPitch)))
        local peg=mix(ref.L_Foot.p,ref.R_Foot.p,.5)
        local seat=mix(ref.L_Thigh.p,ref.R_Thigh.p,.5)
        local relaxed=profile=="stand-relaxed"
        for h=0,75,15 do
            for _,dz in ipairs(relaxed and {.10,.15,.20,.25} or {.16,.20,.24,.28,.32,.36,.40,.44}) do
                local shift=mul(v(0,sin(rad(h)),cos(rad(h))),dz)
                local lk=bend(add(ref.L_Thigh.p,shift),nil,ref.L_Foot.p,ref.L_Calf.p,thigh,calf)
                local rk=bend(add(ref.R_Thigh.p,shift),nil,ref.R_Foot.p,ref.R_Calf.p,rthigh,rcalf)
                if lk and rk and (relaxed or shift[3]>=.10) then
                    local lreach=length(sub(add(ref.L_Thigh.p,shift),ref.L_Foot.p))/(thigh+calf)
                    local rreach=length(sub(add(ref.R_Thigh.p,shift),ref.R_Foot.p))/(rthigh+rcalf)
                    -- Hips behind the pegs, knees soft: room for the ride to
                    -- move the body before a leg runs out.
                    local reach=(lreach+rreach)*.5
                    local behind=-dot(sub(add(seat,shift),peg),fw)
                    if math.max(lreach,rreach)<.965 then
                        hips[#hips+1]={shift=shift,cost=abs(behind-M.STAND_BACK)*4+abs(reach-.88)*4}
                    end
                end
            end
        end
        table.sort(hips,function(a,b) return a.cost<b.cost end)
        while #hips>20 do table.remove(hips) end
    else
    for h=10,legacy and 85 or 110,5 do
        -- The left hip a little outside its knee: the body stays over the middle.
        local lateral=profile=="middle" and 0.04 or (legacy and 0.06 or -0.10)
        local hip=add(knee,mul(unit(v(lateral,sin(rad(h)),cos(rad(h)))),thigh))
        local shift=sub(hip,ref.L_Thigh.p)
        local hipLift=dot(shift,vertical)
        -- At 78 degrees a forward shift is a genuine rise even when the
        -- bike-local Z component is small. Keep the old fitted profile
        -- intact as a fallback, otherwise allow the actual geometry.
        local rises=legacy and shift[3]>.08 or (not legacy and shift[3]>-.06 and (hipLift>.015 or shift[3]>.04))
        if rises and shift[3]<0.55 and length(shift)<0.65 then
            local lk=bend(hip,nil,ankle,knee,thigh,calf)
            local rk=bend(add(ref.R_Thigh.p,shift),nil,ref.R_Foot.p,ref.R_Calf.p,rthigh,rcalf)
            if lk and rk and length(sub(lk,knee))<0.006 then
                local cost=legacy and (abs(h-want)*0.008+abs(shift[1])*3+abs(shift[2])*0.5)
                    or (abs(h-support)*.03+abs(shift[1])*.4)
                hips[#hips+1]={shift=shift,cost=cost}
            end
        end
        angles[#angles+1]=h
    end
    end
    table.sort(hips,function(a,b) return a.cost<b.cost end)
    table.sort(angles,function(a,b) return abs(a-want)<abs(b-want) end)
    -- A cheap priority ordering, not an exhaustive IK pass in the tick callback.
    local candidates={}
    for i,h in ipairs(hips) do
        for _,t in ipairs(angles) do
            candidates[#candidates+1]={i=i,angle=t,cost=h.cost+abs(t-want)*(legacy and .015 or .02)}
        end
    end
    table.sort(candidates,function(a,b) return a.cost<b.cost end)
    return {rig=r,ref=ref,knee=knee,ankle=ankle,oldtorso=oldtorso,hands=hands,pitch=pitch,toeDir=toeDir,profile=profile,work=0,
        hips=hips,candidates=candidates,next_candidate=1}
end
-- One leg of the spreader about its hip: the thigh lies along the tank and stays there, what
-- swings is the shin below the knee. From three clips of real ones: the hips are on the tank
-- while the legs still hang out wide and low (`late` 0), then they swing up past the bars (1).
local THIGH,SHIN={v(.62,.70,.30),v(.80,.22,-.30)},{v(.30,.94,-.04),v(.50,.02,-.85)}
local function flung(ref,s,hip,late,up,open)
    local sign=s=="L" and -1 or 1
    local function way(two,share)
        local d=unit(mix(two[2],two[1],late))
        d=rotate(qmul(axisq(v(0,0,1),rad(-(open or 0)*share)),axisq(v(1,0,0),rad((up or 0)*share))),d)
        return v(sign*d[1],d[2],d[3])
    end
    local knee=add(hip,mul(way(THIGH,.12),length(sub(ref[s.."_Calf"].p,ref[s.."_Thigh"].p))))
    return add(knee,mul(way(SHIN,1),length(sub(ref[s.."_Foot"].p,ref[s.."_Calf"].p)))),knee
end
-- The two show poses, from the user's clip of a stunt rider.
-- "seat": the balls of both feet on the pillion seat, legs nearly straight, hips over or
-- behind the boots, arms out to the bars. "spread": up on top of the tank, laid back as
-- far as the arms reach, both legs along the tank and past the bars in a wide V.
function M.begin_trick(r,rear,pitch,hands,profile)
    if profile=="seat" and not rear then return nil end
    local ref=r.ref
    local seat=profile=="seat"
    local hipL,hipR=ref.L_Thigh.p,ref.R_Thigh.p
    local middle=mix(hipL,hipR,.5)
    -- Stood up: legs near plumb over the boots, bent at the waist to reach the bars.
    local want=seat and 92 or 27
    local shape=r.shape or M.shape(ref,rear)
    local torso=sub(ref.Head.p,ref.Spine0.p)
    -- Shoulder to grip decides nearly everything here: throw out the rest cheaply.
    local arm={}
    for _,s in ipairs({"L","R"}) do
        arm[s]=length(sub(ref[s.."_Forearm"].p,ref[s.."_UpperArm"].p))+length(sub(ref[s.."_Hand"].p,ref[s.."_Forearm"].p))
    end
    local angles={}
    for h=seat and 45 or 2,seat and 125 or 62,seat and 8 or 5 do
        local rot=arc(torso,v(0,sin(rad(h)),cos(rad(h))))
        angles[#angles+1]={h=h,L=rotate(rot,sub(ref.L_UpperArm.p,ref.Spine0.p)),R=rotate(rot,sub(ref.R_UpperArm.p,ref.Spine0.p))}
    end
    local hips={}
    if seat then
        local toe=r.toe and r.toe.p or v(.13,0,0)
        local ground=length(toe)*.24+.012 -- the toe joint over the ground, with a shoe's sole
        local function side(sign,lead)
            return planted(r,{lead=lead,out=v(sign*.15,0,.05),bow=v(sign*.10,0,.05),
                ball={at=v(sign*.072,shape.step-.11,shape.pad+ground),way=unit(v(sign*.14,1,0)),toe=v(toe[1],toe[2],-sign*toe[3])}},M.RIDE)
        end
        local L,R=side(-1,0),side(1,0) -- M.STEPS says which goes first
        local at=mix(L.p,R.p,.5)
        local most=length(sub(ref.L_Calf.p,hipL))+length(sub(ref.L_Foot.p,ref.L_Calf.p))
        for h=42,90,8 do
            for _,reach in ipairs({.955,.90,.80}) do
                local up=v(0,sin(rad(h)),cos(rad(h)))
                local hip=add(at,mul(up,most*reach))
                local pole=add(mix(at,hip,.5),v(0,.16,-.12))
                hips[#hips+1]={shift=sub(hip,middle),cost=abs(h-58)*.016+abs(reach-.955)*2,
                    L={p=L.p,ball=L.ball,boot=L.boot,flat=L.flat,lead=L.lead,out=L.out,bow=L.bow,pole=add(pole,v(-.13,0,0))},
                    R={p=R.p,ball=R.ball,boot=R.boot,flat=R.flat,lead=R.lead,out=R.out,bow=R.bow,pole=add(pole,v(.13,0,0))}}
            end
        end
    else
        -- Sat against the BACK of the tank, where it rises from the seat, the cap in front of
        -- him: on top of it he was over the bars with his arms folded. The joint of her seated
        -- hips is 9.5 cm over what she sits on, his by as much more as his thighs are longer.
        local thighs=length(sub(ref.L_Calf.p,ref.L_Thigh.p))
        local foot=shape.tank[1]-.35 -- where the tank starts to rise, about
        for _,y in ipairs({-.17,-.13,-.09,-.04,.02}) do
            for _,z in ipairs({0,.03}) do
                local at=shape.tank[1]+y
                local rise=clamp((at-foot)/.35,0,1);rise=rise*(1.5-.5*rise) -- rounded, not a ramp
                local sat=shape.seat+(shape.tank[2]-shape.seat)*rise
                local shift=sub(v(0,at,sat+.095*clamp(thighs/.418,.9,1.2)+z),ref.Pelvis.p);local side={}
                for _,s in ipairs({"L","R"}) do
                    local sign=s=="L" and -1 or 1
                    local hip=add(ref[s.."_Thigh"].p,shift)
                    local at,knee=flung(ref,s,hip,1)
                    side[s]={p=at,pole=knee,
                        lead=s=="L" and .45 or -.25,out=v(sign*.16,.06,.05),bow=v(sign*.12,0,.10)}
                end
                hips[#hips+1]={shift=shift,cost=abs(y+.17)*2+abs(z)*3,L=side.L,R=side.R}
            end
        end
    end
    local candidates={}
    for i,h in ipairs(hips) do
        -- Unrolled, as `rotate` is: this is the heaviest tick of a ride.
        local base,l,m=add(ref.Spine0.p,h.shift),ref.L_Hand.p,ref.R_Hand.p
        local lx,ly,lz,mx,my,mz=base[1]-l[1],base[2]-l[2],base[3]-l[3],base[1]-m[1],base[2]-m[2],base[3]-m[3]
        for _,a in ipairs(angles) do
            local p,q=a.L,a.R
            local x,y,z,X,Y,Z=lx+p[1],ly+p[2],lz+p[3],mx+q[1],my+q[2],mz+q[3]
            local far=math.max(sqrt(x*x+y*y+z*z)-arm.L,sqrt(X*X+Y*Y+Z*Z)-arm.R)
            if far<.05 then
                candidates[#candidates+1]={i=i,angle=a.h,cost=h.cost+abs(a.h-want)*(seat and .017 or .040)+math.max(0,far+.01)*6}
            end
        end
    end
    table.sort(candidates,function(a,b) return a.cost<b.cost end)
    return {rig=r,ref=ref,oldtorso=torso,hands=hands,pitch=pitch,profile=profile,work=0,hips=hips,candidates=candidates,next_candidate=1}
end
-- One leg of a sampled rig replaced by the mirror image of the other. In first
-- person the game holds the rider's feet at different heights.
function M.mirror_leg(ref,good)
    local bad=good=="L" and "R" or "L"
    local t,c,f=bad.."_Thigh",bad.."_Calf",bad.."_Foot"
    local out={[t]=frame(ref[t].p,ref[t].q)}
    local function flip(p) return v(-p[1],p[2],p[3]) end
    -- The right side's bones have the left's x and y axes mirrored and z reversed.
    local q=ref[good.."_Foot"].q
    local fx,fy=flip(rotate(q,v(1,0,0))),flip(rotate(q,v(0,1,0)))
    local tmp={ref=ref,loc={[c]=localof(ref[t],ref[c]),[f]=localof(ref[c],ref[f])}}
    if not chain(tmp,out,t,c,f,flip(ref[good.."_Foot"].p),flip(ref[good.."_Calf"].p),qbasis(fx,fy,cross(fx,fy))) then return nil end
    local made={}
    for name,value in pairs(ref) do made[name]=value end
    made[t],made[c],made[f]=out[t],out[c],out[f]
    if bad=="L" and ref.L_Toe0 then made.L_Toe0=worldof(out[f],localof(ref.L_Foot,ref.L_Toe0)) end
    return made
end
-- A work item is ONE candidate arm solve or ONE validation pose, never a full
-- row of 16 candidates or 11 simultaneous solve calls. VISE limits callbacks
-- to 120000 VM steps, including the vendor wheelie controller.
function M.advance_fit(job,budget)
    if not job then return true,nil end
    local r,ref=job.rig,job.ref
    for _=1,budget do
        job.work=job.work+1
        if job.validation then
            local k,j=job.validation,job.blend
            local pose=M.solve(r,ref.ROOT,1,k,j/10,job.pitch,job.hands,0)
            -- Rest on the cushion, not a millimetre fit: 6 mm threw away every pose of a
            -- rider whose knee landed 9 mm off (Jason on the CBR), and the button was gone.
            local miss=pose and j==10 and k.kind=="knee" and sub(pose.world.L_Calf.p,k.knee)
            if miss and length(miss)>=.03 and length(miss)<.16 and (job.nudged or 0)<3 then
                -- The hips turn with the pose, so the knee can land beside its spot: a body
                -- seated a little askew (first person) lost every candidate by 3 to 5 cm.
                -- Hips over by as much as it missed, and the whole pose is looked at again.
                job.nudged=(job.nudged or 0)+1
                k.shift=sub(k.shift,miss);job.blend=10
                if job.nudged==1 then job.nudgeFrom=true end
            elseif not pose or (j==10 and k.kind=="knee" and length(sub(pose.world.L_Calf.p,k.knee))>=0.03) then
                job.validation=nil
            elseif job.nudgeFrom then
                job.nudgeFrom=nil;job.blend=0 -- lands now: the way there, on the hips as moved
            elseif j==10 and k.kind=="knee" and (job.ride or 0)<4 then
                -- It must also carry the ride: a pose at the end of an arm's or a leg's
                -- reach failed about once a second on the road, and each time the rider
                -- folded onto the tank, face down, and came up again.
                job.ride=(job.ride or 0)+1
                local low,push=job.ride%2==1,job.ride<3 and 1 or -1
                if not M.solve(r,ref.ROOT,1,k,1,low and 40 or 80,job.hands,0,nil,
                    {pitch=low and 40 or 80,roll=0,bob=.03*push,lean=9*push,side=8*push,nod=0,yaw=0,tilt=0}) then
                    job.validation=nil;job.ride=0
                end
            elseif j==10 then
                job.ride=0
                local vertical=v(0,sin(rad(job.pitch)),cos(rad(job.pitch)))
                k.headLift=dot(pose.head,vertical);k.hipLift=dot(k.shift,vertical)
                return true,k
            else
                job.blend=j+1
            end
        else
            local c=job.candidates[job.next_candidate]
            if not c then return true,nil end
            job.next_candidate=job.next_candidate+1
            local shift=job.hips[c.i].shift
            local rot=arc(job.oldtorso,v(0,sin(rad(c.angle)),cos(rad(c.angle))))
            local axis=v(0,sin(rad(c.angle)),cos(rad(c.angle)))
            local isStand=job.profile=="stand" or job.profile=="stand-relaxed"
            local trick=job.profile=="seat" or job.profile=="spread"
            local straight=(job.profile=="height" or isStand or trick) and .5 or 0
            local out=body(r,shift,rot,nil,nil,straight,axis)
            local delta=sub(out.Head.p,ref.Head.p)
            local highEnough=job.profile=="legacy" and delta[3]>.08 or
                (job.profile~="legacy" and dot(delta,v(0,sin(rad(job.pitch)),cos(rad(job.pitch))))>(job.profile=="middle" and .01 or .04))
            if trick then
                local hip=job.hips[c.i]
                if arms(r,out,job.hands) then
                    job.validation={shift=shift,angle=c.angle,L=hip.L,R=hip.R,straight=straight,fitPitch=job.pitch,kind=job.profile,hop=job.profile=="spread" and .10 or .03}
                    job.blend=0
                end
            elseif highEnough and arms(r,out,job.hands) then
                job.validation={shift=shift,angle=c.angle,knee=job.knee,ankle=job.ankle,straight=straight,fitPitch=job.pitch,kind=isStand and "stand" or "knee"}
                if not isStand then
                    job.validation.L={p=job.ankle,pole=job.knee,toe=job.toeDir,lead=.65,out=v(-.115,0,.045),bow=v(-.15,0,.11),folded=true}
                end
                job.blend=0;job.nudged=0;job.nudgeFrom=nil
            end
        end
    end
    return false,nil
end
function M.fit_knocker(r,rear,pitch,hands)
    local job=M.begin_fit(r,rear,pitch,hands)
    while true do
        local done,best=M.advance_fit(job,32)
        if done then return best end
    end
end
-- Zero stance weight means no owned pose channels, not a second sitting clip.
local necks={"Neck0","Neck1","Neck2","Head"}
local function rotrow(n,q)
    return {bone="SKEL_"..n,rot={x=q[1],y=q[2],z=q[3],w=q[4]}}
end
function M.seated(r)
    return {bones={},head=v(0,0,0),world=r.ref,stockHead=r.ref.Head.p,stockQ=r.ref.Head.q,shift=v(0,0,0)}
end

-- What keeps the rider alive. Every part of the body is a mass on a spring that
-- the ride pushes: it lags, swings past and comes to rest, none of them together.
-- u: pitch, rate (deg, deg/s), roll (deg), jolt (m/s the bike was just thrown up),
-- steer (-1..1, right +), gas and brake (0..1), look (deg the camera looks right).
local function spring(s,name,target,hz,damp,dt)
    local a=s[name];if not a then a={0,0};s[name]=a end
    local w=6.2831853*hz
    a[2]=(a[2]+(target-a[1])*w*w*dt)/(1+2*damp*w*dt)
    a[1]=a[1]+a[2]*dt
    return a[1]
end
function M.new_life() return {t=0} end
function M.live(s,dt,u)
    dt=clamp(dt,.001,.05);s.t=s.t+dt
    local t,rate,roll=s.t,clamp(u.rate or 0,-60,60),clamp(u.roll or 0,-25,25)
    local gas,brake,steer=clamp(u.gas or 0,0,1),clamp(u.brake or 0,0,1),clamp(u.steer or 0,-1,1)
    local dip=s.dip;if not dip then dip={0,0};s.dip=dip end
    dip[2]=clamp(dip[2]-clamp(u.jolt or 0,-3,3)*.16,-.5,.5)
    -- Legs held out in the air (the spreader): each a weight on its own spring, slower than
    -- the body and never in step with the other. They lag when the nose comes up, drop when the
    -- wheel hits a bump, swing past and settle; the feet follow, looser still.
    local kick=clamp(u.jolt or 0,-3,3)
    for name,by in pairs({legL=46,legR=38,footL=-60,footR=-72}) do
        local a=s[name];if not a then a={0,0};s[name]=a end
        a[2]=clamp(a[2]-kick*by,-150,150)
    end
    local legL=clamp(spring(s,"legL",-rate*.30-2.5*gas+3*brake,1.25,.20,dt),-6,11)
    local legR=clamp(spring(s,"legR",-rate*.26-2.5*gas+3*brake,1.5,.22,dt),-6,11)
    local look=u.look or 0
    -- Looking back past the shoulder is the camera's business, not the neck's.
    -- From well to the side on the head comes round to the road again: held against its
    -- stop for as long as the camera stood there, the neck looked locked.
    if abs(look)>50 then look=(look>0 and 1 or -1)*math.max(0,50-(abs(look)-50)*.8) end
    if abs(look)<6 then look=steer*22 end
    return {pitch=u.pitch,rate=0,
        roll=roll,
        legL=legL+1.6*sin(1.45*t)+.8*sin(3.1*t+1),legR=legR+1.5*sin(1.23*t+2)+.9*sin(2.7*t),
        openL=clamp(spring(s,"openL",roll*.22-3*steer,1.05,.25,dt),-6,6)+1.3*sin(1.1*t+1),
        openR=clamp(spring(s,"openR",-roll*.22+3*steer,1.2,.25,dt),-6,6)+1.3*sin(.97*t+2.5),
        footL=clamp(spring(s,"footL",-legL*.7,1.9,.24,dt),-13,13)+2.2*sin(1.9*t),
        footR=clamp(spring(s,"footR",-legR*.7,2.2,.24,dt),-13,13)+2.2*sin(1.6*t+1.4),
        bob=clamp(spring(s,"dip",0,2.1,.38,dt),-.035,.035)+.002*sin(1.7*t),
        lean=clamp(spring(s,"lean",7*brake-5*gas-rate*.16,1.15,.42,dt),-11,11)+1.1*sin(1.31*t)+.7*sin(2.77*t+1),
        side=clamp(spring(s,"side",5*steer-roll*.45,.95,.45,dt),-10,10)+1.0*sin(.93*t+.5)+.6*sin(2.13*t),
        nod=clamp(spring(s,"nod",-rate*.22+dip[2]*22+4*brake,1.9,.40,dt),-12,12)+1.0*sin(1.9*t+2),
        yaw=clamp(spring(s,"yaw",look,1.25,.62,dt),-55,55)+2.2*sin(.53*t)+1.3*sin(1.21*t+2),
        tilt=clamp(spring(s,"tilt",-roll*.4+steer*5,1.4,.45,dt),-14,14)}
end
-- Turn a movement into a body pose. Hands, feet and the knee stay on their
-- contacts: hips swing about the pegs or the knee, never slide along the seat.
function M.reactive(r,knock,motion)
    if type(motion)~="table" then return knock end
    local p=clamp(motion.pitch or M.RIDE,35,86)
    -- From the back seat the arms are nearly out already: no further back than that.
    local change=clamp(p-M.RIDE,knock.kind=="seat" and -7 or -20,22)
    local bob=clamp(motion.bob or 0,-.037,.037)
    local lean,side=motion.lean or 0,motion.side or 0
    local shift=knock.shift
    local ref=r.ref
    if knock.kind=="seat" then
        local set={}
        for key,value in pairs(knock) do set[key]=value end
        for _,s in ipairs({"L","R"}) do set[s]=planted(r,knock[s],p) end
        knock=set
    end
    local function about(point,hip,turn)
        local rel=sub(add(hip,knock.shift),point)
        return sub(rotate(axisq(v(1,0,0),rad(turn)),rel),rel)
    end
    local function foot(s) return knock[s] and knock[s].p or ref[s.."_Foot"].p end
    -- The body stays plumb in the world as the bike comes up and goes down.
    if knock.kind=="knee" then
        shift=add(shift,about(knock.knee,ref.L_Thigh.p,clamp(-change*.40+lean*.35+bob*130,-9,9)))
    elseif knock.kind=="spread" then
        -- Sat down: the seat carries the hips, the back does the balancing.
        -- Pressed to the tank: no bump lifts them off it.
        bob=bob*.3
        shift=add(shift,v(side*.0006,0,0))
        local set={}
        for key,value in pairs(knock) do set[key]=value end
        for _,s in ipairs({"L","R"}) do
            local leg=knock[s];local moved={}
            for key,value in pairs(leg) do moved[key]=value end
            local hip=add(ref[s.."_Thigh"].p,knock.shift)
            moved.fling={motion["late"..s] or 1,motion["leg"..s] or 0,motion["open"..s] or 0}
            moved.p,moved.pole=flung(ref,s,hip,moved.fling[1],moved.fling[2],moved.fling[3])
            moved.point=(s=="L" and 30 or 37)+(motion["foot"..s] or 0)
            set[s]=moved
        end
        knock=set
    else
        local hip=mix(ref.L_Thigh.p,ref.R_Thigh.p,.5)
        local peg=mix(foot("L"),foot("R"),.5)
        local legs=unit(sub(add(hip,knock.shift),peg)) or v(0,0,1)
        -- Knees soak up a bump and give a little as the body leans on the bars.
        local move=add(about(peg,hip,clamp(-change*.42+lean*.25,-9,9)),mul(legs,bob-abs(lean)*.0012))
        shift=add(shift,add(move,v(side*.0022,0,0)))
    end
    -- A leg on its peg runs out gradually, instead of the whole solve failing
    -- on one frame and the body jumping to a smaller movement.
    for _,s in ipairs({"R","L"}) do
        if not (knock[s] and knock[s].folded) then
            local hip=ref[s.."_Thigh"].p
            local most=length(sub(ref[s.."_Calf"].p,hip))+length(sub(ref[s.."_Foot"].p,ref[s.."_Calf"].p))
            local way=sub(add(hip,shift),foot(s));local far=length(way)
            local soft,limit=.94*most,.99*most
            if knock.kind=="spread" or knock.kind=="seat" then soft=.965*most end
            if far>soft then
                local kept=soft+(limit-soft)*(1-math.exp(-(far-soft)/(limit-soft)))
                shift=sub(shift,mul(way,(far-kept)/far))
            end
        end
    end
    local out={}
    for key,value in pairs(knock) do out[key]=value end
    out.shift=shift
    out.angle=knock.angle+(knock.kind=="spread" and clamp(change*.45,-6,10) or clamp(change*.62,-13,13))+lean*(knock.kind=="spread" and .45 or 1)+bob*140
    out.side=side
    out.gazePitch=p
    out.gazeRoll=motion.tilt or clamp(motion.roll or 0,-14,14)
    out.gazeYaw,out.gazeNod=motion.yaw or 0,motion.nod or 0
    return out
end

-- Standing: solve with a SINGLE displaced root; all descendant offsets must
-- remain native. The two sibling pelvis/spine translations in the old batch
-- were shared stand-ins and were skipped by VISE. Do NOT write those channels.
-- Return absolute local rotations and one bike-space root target; enforce
-- contact against the current shared-parent orientations, not stale deltas.
-- `poses` is a list of {pose,weight}: one pose, or several while one turns into
-- another. A leg without its own entry in a pose (`L`, `R`) stays on its peg.
local function trySolve(r,root,lean,poses,pitch,hands,brake,shared,motion)
    local k=0
    for _,e in ipairs(poses) do k=k+e[2] end
    if k<=0 then return M.seated(r) end
    local ref=r.ref
    local live={}
    local knock={shift=v(0,0,0),angle=0,side=0,straight=0}
    for i,e in ipairs(poses) do
        local a,u=M.reactive(r,e[1],motion),e[2]/k
        live[i]={a,u}
        knock.shift=add(knock.shift,mul(a.shift,u))
        for _,n in ipairs({"angle","side","straight"}) do knock[n]=knock[n]+(a[n] or 0)*u end
        knock.rootBase=knock.rootBase or a.rootBase
        knock.gazePitch,knock.gazeRoll,knock.gazeYaw,knock.gazeNod=a.gazePitch,a.gazeRoll,a.gazeYaw,a.gazeNod
    end
    local shift=mul(knock.shift,k)
    local bounce=mul(v(0,sin(rad(pitch)),cos(rad(pitch))),clamp(type(motion)=="number" and motion or 0,-.018,.018)*k)
    -- Up off the seat and onto the next place, not dragged across the bike to it.
    local hop=0
    for _,e in ipairs(live) do
        local phase=k*e[2]
        hop=hop+(e[1].hop or 0)*4*phase*(1-phase)
    end
    -- Into the spreader it is a real jump (M.step): its own flight, not the small hop.
    local leap=type(motion)=="table" and motion.leap or 0
    -- Up is the world's up: with the nose at 78 degrees the bike's own is nearly level.
    bounce=add(bounce,v(0,0,hop*(1-leap)))
    if leap>0 then bounce=add(bounce,mul(v(0,sin(rad(pitch)),cos(rad(pitch))),motion.jump or 0)) end
    shift=add(shift,bounce)
    -- On one leg: over the standing foot, and bowed as the other goes up behind.
    local solo=type(motion)=="table" and motion.solo or nil
    local react=type(motion)=="table" and motion.react or nil
    -- (Its knee gives a little under him, more with the other leg far out.)
    if solo then shift=add(shift,mul(v(-.045,-.010*sin(rad(pitch))*(1+abs(solo[1][1])),-.010*cos(rad(pitch))*(1+abs(solo[1][1]))),solo.w)) end
    if react then shift=add(shift,v(-.0016*react.side,0,0)) end
    local torso=sub(ref.Head.p,ref.Spine0.p)
    -- The chest does not travel in step with the hips: it folds towards the
    -- bars while the legs are pushing and opens again as they arrive.
    local fold=sin(math.pi*clamp(k,0,1))*7+(type(motion)=="table" and motion.crouch or 0)+(solo and 15*solo.w*solo.bow or 0)+(react and react.bow or 0)
    local chest,over=rad(knock.angle+fold),rad(knock.side+(react and react.side or 0))
    local late=k*k*(3-2*k)*.35+k*.65
    local dir=mix(torso,mul(v(sin(over),sin(chest)*cos(over),cos(chest)*cos(over)),length(torso)),late)
    local rot=arc(torso,dir)
    if react then rot=normq(qmul(axisq(unit(dir),rad(react.twist)),rot)) end
    local rootTarget=knock.rootBase and add(mix(knock.rootBase,add(ref.ROOT.p,knock.shift),k),bounce) or nil
    local tilt=0
    for _,e in ipairs(live) do tilt=tilt+hipTilt(r,e[1],e[1].angle)*e[2] end
    tilt=tilt*late
    -- Offline the hips are taken to turn; live, only once the game was seen to do it
    -- (`turns`, how much of it arrives). Else everything is solved on where they are.
    local turns=not shared and 1 or shared.turns
    local out=body(r,shift,rot,shared,rootTarget,knock.straight*k,dir,turns and tilt*turns)
    local toes
    for _,s in ipairs({"L","R"}) do
        local thigh,calf,boot=s.."_Thigh",s.."_Calf",s.."_Foot"
        local at,pole,lead,onpeg=v(0,0,0),v(0,0,0),0,0
        local aside,bow,between=v(0,0,0),v(0,0,0),1
        -- Each leg keeps its own time (M.step): one stands while the other steps.
        -- `w`: this leg's share of each pose, `kl` how far it is off its seated place.
        local w,kl,flying,off={},0,false,0
        for i,e in ipairs(poses) do w[i]=e[s] or e[2];kl=kl+w[i];if e[1][s] then off=off+w[i];flying=flying or e[1][s].fling~=nil and w[i]>0 end end
        for i,e in ipairs(live) do
            local leg,u=e[1][s],kl>0 and w[i]/kl or e[2]
            between=between-u*u
            local hip=add(ref[thigh].p,e[1].shift)
            if leg and leg.fling then
                -- About the hips where they really are: they turn with the pose.
                hip=out[thigh].p
                local p,knee=flung(ref,s,hip,leg.fling[1],leg.fling[2],leg.fling[3])
                leg={p=p,pole=knee,lead=leg.lead,out=leg.out,bow=leg.bow}
            end
            at=add(at,mul(leg and leg.p or ref[boot].p,u))
            -- Which way the knee points off the hip-to-boot line, not a spot in space:
            -- that line sweeps past any fixed spot and the knee flicks round.
            pole=add(pole,mul(sub(leg and leg.pole or ref[calf].p,mix(hip,leg and leg.p or ref[boot].p,.5)),u))
            if leg then
                lead=lead+leg.lead*u
                -- Round the outside of the bike, never through it, on the way
                -- there, back, and from one pose to the next.
                -- Only from the peg and to it: from one place on the seat to the next is a
                -- small step, and two sweeps at once threw the leg far out into the air.
                local phase=w[i];local sweep=4*phase*clamp(1-off,0,1)
                if leg.fling or flying then sweep=4*phase*(1-phase) end
                aside=add(aside,mul(leg.out,sweep))
                bow=add(bow,v(leg.bow[1]*sweep*phase*phase,leg.bow[2]*sweep*phase,leg.bow[3]*sweep*phase))
            else onpeg=onpeg+u end
        end
        -- One leg goes first, the other follows; in a jump both leave together.
        local plant=kl+lead*(1-leap)*kl*(1-kl)
        local tip=add(mix(ref[boot].p,at,plant),aside)
        if not flying then
            local step=0
            for i,e in ipairs(live) do if e[1][s] then step=step+w[i]*(off-w[i]) end end
            tip=add(tip,add(v(s=="L" and -.10*step or .10*step,0,0),mul(v(0,sin(rad(pitch)),cos(rad(pitch))),.24*step)))
        end
        -- On the way a leg may be asked for more than it has: it comes along instead.
        local span=sub(tip,out[thigh].p);local far=length(span)
        local most=.985*(length(sub(ref[calf].p,ref[thigh].p))+length(sub(ref[boot].p,ref[calf].p)))
        if far>most and (k<1 or #live>1) then tip=add(out[thigh].p,mul(span,most/far)) end
        local seated=sub(ref[calf].p,mix(ref[thigh].p,ref[boot].p,.5))
        pole=add(add(mix(out[thigh].p,tip,.5),mix(seated,pole,plant)),bow)
        -- Two poses can want the knee on opposite sides: it goes round the outside.
        pole=add(pole,v((s=="L" and -1 or 1)*(flying and .25 or .05)*between*kl,0,0))
        -- In the jump the boots swing out level with the hips, where a knee that was under
        -- the leg would snap over it: it is drawn up in front of him instead.
        pole=add(pole,v(0,.4*between*kl*leap,0))
        if solo and s=="R" and solo.w>0 then
            local l1,l2=length(sub(ref[calf].p,ref[thigh].p)),length(sub(ref[boot].p,ref[calf].p))
            local up,ahead=v(0,sin(rad(pitch)),cos(rad(pitch))),v(0,cos(rad(pitch)),-sin(rad(pitch)))
            local function to(d) return add(v(d[1],0,0),add(mul(ahead,d[2]),mul(up,d[3]))) end
            local w=solo.w
            local knee=add(out[thigh].p,mul(to(solo[1]),l1))
            local foot=add(knee,mul(to(solo[2]),l2))
            -- Up off the seat first, then away.
            tip=add(mix(tip,foot,w),mul(add(up,mul(ahead,-.8)),.07*4*w*(1-w)))
            local span=sub(tip,out[thigh].p);local far=length(span)
            if far>.995*(l1+l2) then tip=add(out[thigh].p,mul(span,.995*(l1+l2)/far)) end
            pole=mix(pole,add(knee,mul(sub(knee,mix(out[thigh].p,foot,.5)),2)),w)
        end
        local level=ref[boot].q
        if s=="R" then level=normq(qmul(axisq(v(1,0,0),rad(-10*clamp(brake or 0,0,1)*kl*onpeg)),level)) end
        if not chain(r,out,thigh,calf,boot,tip,pole,nil) then return nil end
        -- A boot on its peg keeps the stock angle. Elsewhere it is aimed: the rig's
        -- foot-to-toe axis is measured where available, otherwise its real local +X.
        local toeLocal=ref.L_Toe0 and rotate(inv(ref.L_Foot.q),sub(ref.L_Toe0.p,ref.L_Foot.p)) or v(1,0,0)
        if s=="R" then toeLocal=v(toeLocal[1],toeLocal[2],-toeLocal[3]) end
        local follow,q=out[boot].q,level
        for i,e in ipairs(live) do
            local leg=e[1][s]
            if leg then
                if leg.boot and r.toe then
                    local loc=r.toe.q
                    if s=="R" then loc={-loc[1],-loc[2],loc[3],loc[4]} end
                    toes=toes or {}
                    toes[s]=blendq(loc,normq(qmul(qmul(inv(leg.boot),leg.flat),loc)),clamp(w[i],0,1))
                end
                -- Off the pegs the ankle is loose: the toes point on past the shin, by `point`
                -- degrees off its line (a foot on its peg: about a right angle), and out a little.
                local loose
                if leg.point then
                    local shin=unit(sub(out[boot].p,out[calf].p));local toe=rotate(follow,toeLocal)
                    local off=unit(sub(toe,mul(shin,dot(toe,shin))))
                    if off then
                        loose=normq(qmul(axisq(shin,rad(s=="L" and 9 or -12)),
                            qmul(arc(toe,add(mul(shin,math.cos(rad(leg.point))),mul(off,sin(rad(leg.point))))),follow)))
                    end
                end
                local target=leg.boot or loose or leg.toe and normq(qmul(arc(rotate(follow,toeLocal),leg.toe),follow)) or follow
                q=blendq(q,target,w[i])
            end
        end
        if solo and s=="R" and solo.w>0 then
            -- The ankle hangs loose off the shin.
            local shin=unit(sub(out[boot].p,out[calf].p));local toe=rotate(follow,toeLocal)
            local off=unit(sub(toe,mul(shin,dot(toe,shin))))
            -- Pointed as it goes up behind him, drawn up a little as it swings out and round.
            local flex=rad(solo.toe or 64)
            if off then q=blendq(q,normq(qmul(arc(toe,add(mul(shin,math.cos(flex)),mul(off,sin(flex)))),follow)),solo.w) end
        end
        out[boot].q=q
    end
    if not arms(r,out,hands,pitch) then return nil end
    -- The neck hangs off the live chest from its native local joints, then the
    -- four joints share a turn towards where the rider looks. The look lags the
    -- bike and swings with it (M.live), so the head is carried, not pinned.
    for _,n in ipairs(necks) do out[n]=worldof(out[par[n]],r.loc[n]) end
    local gaze=knock.gazePitch or pitch
    local vertical=v(0,sin(rad(gaze)),cos(rad(gaze)))
    local forward=v(0,cos(rad(gaze)),-sin(rad(gaze)))
    local yaw,nod=rad(clamp(knock.gazeYaw or 0,-70,70)),rad(clamp(knock.gazeNod or 0,-15,15)+M.CHIN)
    local look=unit(v(.055267,.278055,-.000191))
    local face=unit(rotate(out.Head.q,look))
    local wanted=add(mul(add(mul(forward,cos(yaw)),v(sin(yaw),0,0)),cos(nod)),mul(vertical,sin(nod)))
    local angle=math.acos(clamp(dot(face,wanted),-1,1))
    local turn=arc(face,wanted)
    -- Keep the crown up (its own tilt on top), a bare arc rolls the head over.
    local crown=rotate(qmul(turn,out.Head.q),v(1,0,0))
    local lean=rad(knock.gazeRoll or 0)
    local top=add(mul(vertical,cos(lean)),mul(cross(wanted,vertical),sin(lean)))
    top=unit(sub(top,mul(wanted,dot(top,wanted)))); crown=unit(sub(crown,mul(wanted,dot(crown,wanted))))
    if top and crown then
        turn=qmul(axisq(wanted,clamp(atan2(dot(wanted,cross(crown,top)),dot(crown,top)),-.6,.6)),turn)
    end
    -- A neck turns so far and no further, but it runs out gradually: at a hard stop the
    -- head jerked on the way into the spreader and out of it.
    local function reach(a,limit) return 1/(1+(a/rad(limit))^4)^.25 end
    local most=.92*reach(.92*angle,66)
    local correction=blendq({0,0,0,1},normq(turn),k*most)
    -- Seated, the game itself holds the head up, over a riding clip that looks down at
    -- the tank. Come from where it was seen to hold it, and go back there: a head that
    -- starts from the body's own place, or from the clip, bows for a moment.
    local rest=type(motion)=="table" and motion.rest
    if rest then
        local from=normq(qmul(axisq(v(1,0,0),rad(rest.pitch-pitch)),rest.q))
        local whole=normq(qmul(blendq({0,0,0,1},normq(turn),most),out.Head.q))
        correction=normq(qmul(blendq(from,whole,k),inv(out.Head.q)))
        local far=2*math.acos(clamp(abs(correction[4]),0,1))
        correction=share(correction,reach(far,74))
    end
    -- Share gaze across the chain. Rebuild child offsets after each
    -- rotation so head helpers follow the same transform as the skull.
    local headq=normq(qmul(correction,out.Head.q))
    local function place(turned)
        local parent=out.Spine6
        for i,n in ipairs(necks) do
            local joint=out[n]
            joint.p=worldof(parent,r.loc[n]).p
            if n=="Head" then joint.q=headq
            elseif turned then joint.q=normq(qmul(turned,joint.q))
            else joint.q=normq(qmul(share(correction,i==1 and .16 or (i==2 and .36 or .60)),joint.q)) end
            parent=joint
        end
    end
    place()
    -- Then the neck as a whole is stood up under that head.
    local neck=unit(sub(out.Head.p,out.Neck0.p))
    local chestUp=unit(sub(out.Spine6.p,out.Spine2.p))
    if neck and chestUp then
        local ahead=clamp(math.deg(atan2(dot(chestUp,forward),dot(chestUp,vertical)))+15,-90,90)
        -- Eased into its limits: at a hard one the head stopped with a jerk.
        ahead=M.NECK*ahead/sqrt(M.NECK^2+ahead^2)
        local tilt=dot(neck,v(1,0,0))
        local stood=add(add(mul(vertical,cos(rad(ahead))),mul(forward,sin(rad(ahead)))),v(tilt,0,0))
        place(share(arc(neck,stood),k))
    end
    local bones={}
    for _,n in ipairs(names) do
        if n~="ROOT" then
            local l=localof(out[par[n]],out[n])
            -- FK must close without ANY non-root position writes.
            if n~="Pelvis" and n~="Spine_Root" and length(sub(l.p,r.loc[n].p))>0.001 then return nil end
            if n~="Pelvis" and n~="Spine_Root" then bones[#bones+1]=rotrow(n,l.q) end
        end
    end
    for s,q in pairs(toes or {}) do bones[#bones+1]=rotrow(s.."_Toe0",q) end
    return {bones=bones,toes=toes,head=sub(out.Head.p,ref.Head.p),world=out,shift=shift,rootTarget=out.ROOT.p,tilt=tilt}
end

-- Convex blend of the two world-space stance targets. Limb lengths and
-- contact points are re-solved, rather than snapping between joint batches.
function M.root_turned(r,tilt) return normq(qmul(axisq(v(1,0,0),rad(-tilt)),r.ref.ROOT.q)) end
function M.solve_poses(r,root,lean,poses,pitch,hands,brake,shared,motion)
    local pose=trySolve(r,root,lean,poses,pitch,hands,brake,shared,motion)
    if pose or type(motion)~="table" then return pose end
    -- Out of reach: the same movement, half as far. Contacts always win.
    local less={halved=true}
    for key,value in pairs(motion) do less[key]=value end
    for _,key in ipairs({"bob","lean","side","jump","crouch","legL","legR","openL","openR"}) do less[key]=(motion[key] or 0)*.35 end
    less.pitch=M.RIDE+((motion.pitch or M.RIDE)-M.RIDE)*.4
    return trySolve(r,root,lean,poses,pitch,hands,brake,shared,less)
end
function M.solve(r,root,lean,knock,k,pitch,hands,brake,shared,motion)
    if not knock or k<=0 then return M.seated(r) end
    return M.solve_poses(r,root,lean,{{knock,k}},pitch,hands,brake,shared,motion)
end

-- The small bones that carry the cloth and flesh round a hip turn with the thigh by a
-- share of its bend and a share of its twist. Those shares are read off one measured
-- pose (`thigh0`, `helper0`), then answer for another thigh. All local rotations.
local THIGH_AT_REST={-.0227,.0375,-.0154,.9989} -- standing, left; the right one mirrored
function M.follow(side,thigh0,helper0,thigh1)
    local rest=THIGH_AT_REST
    if side=="R" then rest={-rest[1],-rest[2],rest[3],rest[4]} end
    local function parts(q)
        if q[4]<0 then q={-q[1],-q[2],-q[3],-q[4]} end
        local twist=normq({q[1],0,0,q[4]})
        local swing=qmul(q,inv(twist))
        if swing[4]<0 then swing={-swing[1],-swing[2],-swing[3],-swing[4]} end
        return swing,twist
    end
    local s0,t0=parts(qmul(inv(rest),thigh0));local s1,t1=parts(qmul(inv(rest),thigh1));local hs,ht=parts(helper0)
    local bend=2*atan2(sqrt(s0[1]^2+s0[2]^2+s0[3]^2),s0[4]);local turned=2*atan2(t0[1],t0[4])
    local n=s0[1]^2+s0[2]^2+s0[3]^2
    local along=n>1e-6 and (hs[1]*s0[1]+hs[2]*s0[2]+hs[3]*s0[3])/sqrt(n) or 0
    local bent=bend>.2 and clamp(2*math.asin(clamp(along,-1,1))/bend,-1.2,1.2) or 0
    local twisted=abs(turned)>.12 and clamp(2*atan2(ht[1],ht[4])/turned,-1.2,1.2) or 0
    local function guess(sw,tw) return qmul(share(sw,bent),share(tw,twisted)) end
    return normq(qmul(guess(s1,t1),qmul(inv(guess(s0,t0)),helper0))),bent,twisted
end
function M.angle(a,b) return math.deg(2*math.acos(clamp(abs(a[1]*b[1]+a[2]*b[2]+a[3]*b[3]+a[4]*b[4]),0,1))) end

M.UNLOCK=.9
-- Seconds from the press to being there. off: back from the spreader.
-- The jump into the spreader, seconds: the legs load, both boots leave at once, he lands on
-- the tank and gives. HIGH: metres over the straight way there. DIP: how far he loads.
-- TRAIL: how far into the flight the legs start to come up, SWING: until they hang still.
M.JUMP={wind=.15,sit=.11,fly=.38,land=.38,high=.19,dip=.08,crouch=10,trail=.45,swing=1.25}
M.TIME={spread=.52,stand=.78,knee=.56,kneel=.74,over_stand=1.1,over_knee=1.0,off=.62,down=.54,sit=.68}
-- When the hips, the left and the right leg move, as shares of that time. One foot (or
-- the knee) always stands: up, the left steps and then the right; down, the right goes
-- back to its peg first. The hips push off before a boot leaves and settle after it.
M.STEPS={
    all={{0,1},{0,1},{0,1}},
    stand={{0,.90},{.15,.56},{.52,1}},
    kneel={{.10,1},{.46,1},{.04,.50}},
    sit={{.12,1},{.46,.96},{0,.50}},
    off={{0,1},{0,.92},{0,.92}},
    -- From over the bars by way of the pegs (the third number: there by then). The body
    -- goes straight over: sat down first, it stopped dead and the head nodded.
    over_stand={{.04,1},{.46,.74,.46},{.70,1,.45}},
    over_knee={{.04,1},{.50,1,.50},{.50,1,.48}},
    land={{.12,1},{.22,.86},{0,.64}},
}
-- State separate from the physics controller. Landing is latched until contact.
function M.new_state() return {active=false,time=0,unlocked=false,standing=false,target="seated",landing=false,touched=false,down=0,contact=0,lean=0,k=0,s=0,x=0,again=0} end
local function approach(a,b,dt,duration)
    local step=dt/duration
    if a<b then return math.min(b,a+step) end
    return math.max(b,a-step)
end
function M.step(s,dt,eligible,up,pitch,rate,toggle,ready,rootReady)
    dt=clamp(dt,0,0.1)
    if not eligible then return M.new_state() end
    if up and pitch>=12 then s.contact=0 else s.contact=s.contact+dt end
    if s.active and not up and pitch<18 then
        s.touched=true;s.landing=true
    end
    -- Once both wheels really touched, do not lose that fact when the
    -- player lifts again before the fade finishes. A new lift is a new state.
    if s.landing and s.touched and up and pitch>=15 then return M.new_state() end
    -- The nose dipped and was caught again before the wheel touched: that is a new
    -- wheelie too. Waiting for a touchdown left its buttons dead to the end.
    s.again=s.landing and up and pitch>=28 and rate>-6 and (s.again or 0)+dt or 0
    if s.again>=.25 and s.k+s.s+s.x<=0 then return M.new_state() end
    if not s.active and not s.landing and up and pitch>=15 then s.active=true end
    if s.active and not s.landing then
        if up then s.time=s.time+dt end
        if not up and s.contact>0.07 then s.landing=true end
        if pitch<12 then s.landing=true end
        if pitch<29 and rate< -4 then s.down=s.down+dt else s.down=math.max(0,s.down-dt*2) end
        if s.down>=0.16 then s.landing=true end
        if not s.landing and s.time>=M.UNLOCK and ready and (ready.knee or ready.stand or ready.spread) then s.unlocked=true end
        if s.unlocked and not s.landing and toggle and ready and ready[toggle] then
            s.target=s.target==toggle and "seated" or toggle
        end
    end
    if s.landing then s.unlocked=false;s.target="seated" end
    local target=rootReady and s.target or "seated"
    s.standing=target~="seated"
    local tk,ts,tx=target=="knee" and 1 or 0,target=="stand" and 1 or 0,target=="spread" and 1 or 0
    -- Legs do not go from over the bars to behind the rider in one swing: M.STEPS takes
    -- them by way of the pegs. Into the spreader he jumps, over it all.
    local flown=s.x>.05 or s.legs and math.max(s.legs.L.x,s.legs.R.x)>.05
    if s.tk~=tk or s.ts~=ts or s.tx~=tx or (s.landing and not s.fadeLanding) then
        s.fromK,s.fromS,s.fromX=s.k,s.s,s.x
        -- A rider jumps into these: a second of travel looked like slow motion.
        s.tk,s.ts,s.tx=tk,ts,tx
        s.fade=0
        s.fadeLanding=s.landing
        s.jumping=tx==1 and {t=0,wind=s.k+s.s>.3 and M.JUMP.wind or M.JUMP.sit,sat=s.k+s.s<=.3} or nil
        local seat=s.legs and (s.legs.L.s>.5 or s.legs.R.s>.5) or s.s>.3
        local way=tx==1 and "spread" or flown and ts==1 and "over_stand" or flown and tk==1 and "over_knee" or ts==1 and "stand" or tk==1 and (seat and "kneel" or "knee") or s.x>.3 and "off" or seat and "sit" or "down"
        s.duration=s.landing and .44 or M.TIME[way]
        s.steps=M.STEPS[s.landing and seat and "land" or way] or M.STEPS.all
        local L,R=s.legs and s.legs.L or s,s.legs and s.legs.R or s
        s.fromL,s.fromR={k=L.k,s=L.s,x=L.x},{k=R.k,s=R.s,x=R.x}
    end
    s.fade=math.min(1,(s.fade or 0)+dt/(s.duration or .55))
    local a=s.fade*s.fade*(3-2*s.fade)
    local jump,crouch,leap=0,0,0
    if s.jumping then
        local j,J=s.jumping,M.JUMP
        j.t=j.t+dt;leap=1
        local u=clamp((j.t-j.wind)/J.fly,0,1)
        if j.t<j.wind then
            -- Loading: down into the knees and over the bars. From the seat there is no
            -- further down; there the first of it is the push off the pegs.
            local w=clamp(j.t/j.wind,0,1);w=w*w*(3-2*w)
            a=j.sat and .10*w or 0
            jump=j.sat and 0 or -J.dip*w;crouch=J.crouch*w
        elseif u<1 then
            -- Off at once and slower towards the top: thrown, not carried.
            local first=j.sat and .10 or 0
            a=first+(1-first)*(.7*u*u*(3-2*u)+.3*u*(2-u))
            local gone=clamp(u*3,0,1);gone=1-gone*gone*(3-2*gone)
            jump=J.high*4*u*(1-u)-(j.sat and 0 or J.dip*gone);crouch=J.crouch*gone
        else
            -- Down against the tank and staying there: the back gives once, and that is all.
            a=1
            local e=clamp((j.t-j.wind-J.fly)/J.land,0,1)
            crouch=J.crouch*5*e*(1-e)*(1-e)
            if e>=1 and j.t>=j.wind+J.fly*J.trail+J.swing+.06 then s.jumping=nil end
        end
        -- The legs trail: still out wide as he lands, up past the bars after it, a little over
        -- and back. One is a touch ahead of the other.
        for side,after in pairs({L=0,R=.06}) do
            local e=math.max(0,j.t-j.wind-J.fly*J.trail-after)
            s["late"..side]=1-math.exp(-4.3*e)*(math.cos(5.7*e)+.754*sin(5.7*e))
        end
        s.jump,s.crouch,s.leap=jump,crouch,leap
    else
        -- Called off in the air: out of it softly.
        local keep=math.exp(-dt/.07)
        s.jump,s.crouch,s.leap=(s.jump or 0)*keep,(s.crouch or 0)*keep,(s.leap or 0)*keep
        if s.leap<.01 then s.jump,s.crouch,s.leap=0,0,0 end
        for _,side in ipairs({"lateL","lateR"}) do s[side]=1+((s[side] or 1)-1)*keep end
    end
    local function part(from,window,out)
        local b=a
        local via=not s.jumping and window[3]
        if via and s.fade<via then
            local u=s.fade/via;b=1-u*u*(3-2*u)
            out.k,out.s,out.x=from.k*b,from.s*b,from.x*b
            return out
        elseif via then from={k=0,s=0,x=0} end
        if not s.jumping then b=clamp((s.fade-window[1])/(window[2]-window[1]),0,1);b=b*b*(3-2*b) end
        out.k,out.s,out.x=from.k+(tk-from.k)*b,from.s+(ts-from.s)*b,from.x+(tx-from.x)*b
        local total=out.k+out.s+out.x
        if total>1 then out.k,out.s,out.x=out.k/total,out.s/total,out.x/total end
        return out
    end
    local steps=s.steps or M.STEPS.all
    part({k=s.fromK,s=s.fromS,x=s.fromX},steps[1],s)
    s.legs={L=part(s.fromL or {k=s.fromK,s=s.fromS,x=s.fromX},steps[2],{}),R=part(s.fromR or {k=s.fromK,s=s.fromS,x=s.fromX},steps[3],{})}
    s.lean=approach(s.lean,s.active and not s.landing and 1 or 0,dt,0.35)
    if s.landing and s.contact>=0.13 and s.k<=0 and s.s<=0 and s.x<=0 and s.lean<=0 then return M.new_state() end
    return s
end
return M
