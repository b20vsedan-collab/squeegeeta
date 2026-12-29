-- Original Squeegeeta wheelie stance math. No engine calls in this module.
-- Coordinates: bike right +X, forward +Y, up +Z; quaternions XYZW.
local M = {}
local sqrt,abs,sin,cos,rad=math.sqrt,math.abs,math.sin,math.cos,math.rad
local atan2=math.atan2 or math.atan
local function clamp(x,a,b) return math.max(a, math.min(b,x)) end
local function v(x,y,z) return {x,y,z} end
local function add(a,b) return v(a[1]+b[1],a[2]+b[2],a[3]+b[3]) end
local function sub(a,b) return v(a[1]-b[1],a[2]-b[2],a[3]-b[3]) end
local function mul(a,s) return v(a[1]*s,a[2]*s,a[3]*s) end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function cross(a,b) return v(a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]) end
local function length(a) return sqrt(dot(a,a)) end
local function unit(a) local l=length(a); if l<1e-7 then return nil end; return mul(a,1/l) end
local function mix(a,b,t) return add(a,mul(sub(b,a),t)) end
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
    local a=v(q[1],q[2],q[3]); local t=mul(cross(a,p),2)
    return add(add(p,mul(t,q[4])),cross(a,t))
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
M.clamp,M.bend=clamp,bend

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
    if length(sub(ref.Head.p,ref.Pelvis.p))<0.3 or length(sub(ref.Head.p,ref.Pelvis.p))>0.95 then return nil end
    return r
end
local function rigid(ref,pivot,shift,rot,name)
    local a=ref[name]; return frame(add(add(pivot,shift),rotate(rot,sub(a.p,pivot))),qmul(rot,a.q))
end
-- The native clip owns ROOT orientation and its two shared child frames.
-- Rebase the target around their CURRENT frames (not the early lift sample).
-- This lets absolute child rotations close the IK chains even as the clip
-- continues changing the pelvis and spine orientations at balance.
local function body(r,shift,rot,shared,rootTarget,straight,axis)
    local out={}
    local ref=r.ref
    shared=shared or ref
    local rp=rootTarget or add(ref.ROOT.p,shift)
    local move=sub(rp,shared.ROOT.p)
    out.ROOT=frame(rp,shared.ROOT.q)
    out.Pelvis=frame(add(shared.Pelvis.p,move),shared.Pelvis.q)
    out.Spine_Root=frame(add(shared.Spine_Root.p,move),shared.Spine_Root.q)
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
local function arms(r,out,hands)
    for _,s in ipairs({"L","R"}) do
        local a,b,c,cl=s.."_UpperArm",s.."_Forearm",s.."_Hand",s.."_Clavicle"
        local h=hands and hands[s] or r.ref[c]
        local old=out[a]
        if not chain(r,out,a,b,c,h.p,r.ref[b].p,h.q) then
            -- The clavicle is a real extra joint, not a stretched arm. Move the
            -- shoulder towards its grip by the least feasible amount.
            local cp=out[cl].p
            local d0=sub(old.p,cp)
            local len=length(d0)
            local toward=unit(sub(h.p,cp))
            local found=false
            if toward and len>0.06 and len<0.25 then
                for i=1,10 do
                    local dir=unit(mix(unit(d0),toward,i/10))
                    local sp=add(cp,mul(dir,len))
                    out[a]=frame(sp,old.q)
                    if chain(r,out,a,b,c,h.p,r.ref[b].p,h.q) then
                        out[cl].q=normq(qmul(arc(d0,sub(sp,cp)),out[cl].q))
                        found=true;break
                    end
                end
            end
            if not found then return false end
        end
    end
    return true
end
-- Find a real reachable knee contact near the rear seat. Choose hip/torso
-- angles by solving both arms and the brake-side leg across a small search.
-- A fitting job first rejects hip positions that cannot preserve both leg lengths.
-- Search toward the desired pose first, then validate one blend sample per work item.
local function foldedLeg(knee,calf,pitch)
    -- The video shows the shin following the tail in BIKE space, not
    -- pointing up into the world. Keep the ankle beside the tail and the
    -- toe angled downward/outboard (rather than a high heel kick).
    local ankle=add(knee,mul(unit(v(-.32,-.49,.81)),calf))
    local vertical=v(0,sin(rad(pitch)),cos(rad(pitch)))
    local forward=v(0,cos(rad(pitch)),-sin(rad(pitch)))
    local toe=unit(add(add(mul(vertical,-.90),mul(forward,-.25)),v(-.25,0,0)))
    return ankle,toe
end
function M.begin_fit(r,rear,pitch,hands,profile)
    profile=profile or "height"
    local isStand=profile=="stand" or profile=="stand-relaxed"
    if not rear and not isStand then return nil end
    local ref=r.ref
    local legacy=profile=="legacy"
    -- A pillion often sits higher than the native seated hips. Do not
    -- reject it using a fixed bike-local pelvis plane. Let the actual two
    -- limb lengths and arm reach decide whether a pose is possible.
    local forward=legacy and .015 or (profile=="middle" and clamp((r.seatSpan or .42)*.14,.015,.065) or clamp((r.seatSpan or .42)*.46,.05,.20))
    local knee=rear and add(rear,v(-0.07,forward,legacy and .07 or .09)) or ref.L_Calf.p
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
    -- Rank support in the typical riding attitude, independently of the
    -- extreme pitch used for reach validation.
    local support=clamp((r.samplePitch or 42)+14,52,65)
    local want=clamp(pitch+5,25,85)
    local standPitch=clamp((r.samplePitch or pitch)+16,48,68)
    if isStand then want=clamp(standPitch-12,30,60) end
    local vertical=v(0,sin(rad(pitch)),cos(rad(pitch)))
    local oldTorsoHeight=dot(oldtorso,vertical)
    local hips,angles={},{}
    if isStand then
        -- Both verified native rider pegs remain fixed. No fabricated
        -- passenger peg on models that don't expose one. Raise the hips
        -- by real leg reach and choose torso by grip contact.
        -- The previous "tallest" score put the hips and shoulders
        -- towards the handlebar at typical 50-65 degree live pitches.
        -- Rank the hips against the observed balance range, not the
        -- maximum configured wheelie angle. Keep some arm extension.
        for h=20,85,5 do angles[#angles+1]=h end
        local up=v(0,sin(rad(standPitch)),cos(rad(standPitch)))
        local fw=v(0,cos(rad(standPitch)),-sin(rad(standPitch)))
        for h=15,profile=="stand-relaxed" and 75 or 60,15 do
            for _,dz in ipairs(profile=="stand-relaxed" and {.10,.15,.20,.25} or {.24,.30,.36,.40,.44,.48}) do
                local shift=mul(v(0,sin(rad(h)),cos(rad(h))),dz)
                local lk=bend(add(ref.L_Thigh.p,shift),nil,ref.L_Foot.p,ref.L_Calf.p,thigh,calf)
                local rk=bend(add(ref.R_Thigh.p,shift),nil,ref.R_Foot.p,ref.R_Calf.p,rthigh,rcalf)
                if lk and rk and (profile=="stand-relaxed" or shift[3]>=.175) then
                    local lreach=length(sub(add(ref.L_Thigh.p,shift),ref.L_Foot.p))/(thigh+calf)
                    local rreach=length(sub(add(ref.R_Thigh.p,shift),ref.R_Foot.p))/(rthigh+rcalf)
                    -- Leave real joint travel for suspension and pitch response.
                    local reach=(lreach+rreach)*.5
                    if math.max(lreach,rreach)<.965 then
                        hips[#hips+1]={shift=shift,cost=-dot(shift,up)*2+math.max(0,dot(shift,fw))*3+abs(reach-.87)*4}
                    end
                end
            end
        end
        table.sort(hips,function(a,b) return a.cost<b.cost end)
        while #hips>20 do table.remove(hips) end
    else
    for h=10,legacy and 85 or 110,5 do
        local lateral=profile=="middle" and 0.04 or 0.06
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
                    or (abs(h-support)*.055+abs(shift[1])*.4-hipLift)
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
    local angleScore={}
    local up=v(0,sin(rad(standPitch)),cos(rad(standPitch)))
    local fw=v(0,cos(rad(standPitch)),-sin(rad(standPitch)))
    local grip=hands and hands.R.p or ref.R_Hand.p
    local torsoLen=length(oldtorso)
    for _,t in ipairs(angles) do
        local head=add(ref.Spine0.p,mul(v(0,sin(rad(t)),cos(rad(t))),torsoLen))
        angleScore[t]={height=torsoLen*cos(rad(t-pitch))-oldTorsoHeight,
            up=dot(sub(head,ref.Head.p),up),behind=dot(sub(head,grip),fw)}
    end
    local clearance=profile=="stand-relaxed" and -.16 or -.28
    for i,h in ipairs(hips) do
        local rise=dot(h.shift,vertical)
        local standRise,standBehind=dot(h.shift,up),dot(h.shift,fw)
        for _,t in ipairs(angles) do
            local a=angleScore[t]
            local cost=legacy and (h.cost+abs(t-want)*.015) or (h.cost-(rise+a.height)*5+abs(t-want)*.001)
            if not isStand and not legacy then cost=h.cost+abs(t-support-6)*.024-rise end
            if isStand then
                cost=h.cost-2*(a.up+standRise)+abs(a.behind+standBehind-clearance)*8+abs(t-want)*.018
            end
            candidates[#candidates+1]={i=i,angle=t,cost=cost}
        end
    end
    table.sort(candidates,function(a,b) return a.cost<b.cost end)
    return {rig=r,ref=ref,knee=knee,ankle=ankle,oldtorso=oldtorso,hands=hands,pitch=pitch,toeDir=toeDir,profile=profile,work=0,
        hips=hips,candidates=candidates,next_candidate=1}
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
            if not pose or (j==10 and k.kind~="stand" and length(sub(pose.world.L_Calf.p,k.knee))>=0.006) then
                job.validation=nil
            elseif j==10 then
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
            local straight=(job.profile=="height" or isStand) and .8 or 0
            local out=body(r,shift,rot,nil,nil,straight,axis)
            local delta=sub(out.Head.p,ref.Head.p)
            local highEnough=job.profile=="legacy" and delta[3]>.08 or
                (job.profile~="legacy" and dot(delta,v(0,sin(rad(job.pitch)),cos(rad(job.pitch))))>(job.profile=="middle" and .01 or .04))
            if highEnough and arms(r,out,job.hands) then
                job.validation={shift=shift,angle=c.angle,knee=job.knee,ankle=job.ankle,toeDir=job.toeDir,straight=straight,fitPitch=job.pitch,kind=isStand and "stand" or "knee"}
                job.blend=0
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

-- Pose response is driven by actual bike movement. No authored oscillation.
-- All displacement stays within measured reach and is solved back to the
-- same contacts. A knee-on-seat rider pivots the hip around the knee rather
-- than sliding the knee along the seat.
function M.reactive(r,knock,motion)
    if type(motion)~="table" then return knock end
    local p=M.clamp(motion.pitch or 60,28,82)
    local change=clamp(p-58,-25,22)
    local bob=clamp(motion.bob or 0,-.018,.018)
    local rate=clamp(motion.rate or 0,-45,45)
    local share=knock.kind=="stand" and 0 or (knock.kneeShare or 1)
    local shift=knock.shift
    local up=v(0,sin(rad(p)),cos(rad(p)))
    if share<1 then
        -- Rising wheelie: extend legs progressively; dip: absorb with knees.
        local amount=clamp(change*.0017+bob,-.043,.043)*(1-share)
        shift=add(shift,mul(unit(knock.shift) or up,amount))
    end
    if share>0 then
        local hip=add(r.ref.L_Thigh.p,knock.shift)
        local rel=sub(hip,knock.knee)
        local turn=rad(clamp(-change*.35-rate*.045+bob*150,-5,5)*share)
        shift=add(shift,sub(rotate(axisq(v(1,0,0),turn),rel),rel))
    end
    local out={}
    for key,value in pairs(knock) do out[key]=value end
    out.shift=shift
    -- Upper body subtly shifts relative to the seat as pitch changes;
    -- wrists and feet remain constrained by the IK.
    out.angle=knock.angle+clamp(change*.27-rate*.065+bob*105,-8,8)
    out.gazePitch=p
    out.gazeRate=rate
    out.gazeRoll=clamp(motion.roll or 0,-14,14)
    return out
end

-- Standing: solve with a SINGLE displaced root; all descendant offsets must
-- remain native. The two sibling pelvis/spine translations in the old batch
-- were shared stand-ins and were skipped by VISE. Do NOT write those channels.
-- Return absolute local rotations and one bike-space root target; enforce
-- contact against the current shared-parent orientations, not stale deltas.
local function trySolve(r,root,lean,knock,k,pitch,hands,brake,shared,motion)
    if not knock or k<=0 then return M.seated(r,lean,pitch) end
    local ref=r.ref; knock=M.reactive(r,knock,motion); local shift=mul(knock.shift,k)
    local bounce=mul(v(0,sin(rad(pitch)),cos(rad(pitch))),clamp(type(motion)=="number" and motion or 0,-.018,.018)*k)
    shift=add(shift,bounce)
    local torso=sub(ref.Head.p,ref.Spine0.p)
    local dir=mix(torso,mul(v(0,sin(rad(knock.angle)),cos(rad(knock.angle))),length(torso)),k)
    local rot=arc(torso,dir)
    local rootTarget=knock.rootBase and add(mix(knock.rootBase,add(ref.ROOT.p,knock.shift),k),bounce) or nil
    local out=body(r,shift,rot,shared,rootTarget,(knock.straight or 0)*k,dir)
    local ankle,toeDir=foldedLeg(knock.knee,length(sub(ref.L_Foot.p,ref.L_Calf.p)),knock.fitPitch or 65)
    local pole=knock.knee
    if knock.kind=="stand" then ankle,pole,toeDir=ref.L_Foot.p,ref.L_Calf.p,nil
    elseif knock.kind=="blend" then
        ankle=mix(ref.L_Foot.p,ankle,knock.kneeShare)
        pole=mix(ref.L_Calf.p,pole,knock.kneeShare)
    end
    -- Bring the leg under the rider before the pelvis finishes rising.
    local plant=k+.65*k*(1-k)*(knock.kind=="stand" and 0 or (knock.kneeShare or 1))
    local lefttip,leftpole=mix(ref.L_Foot.p,ankle,plant),mix(ref.L_Calf.p,pole,plant)
    -- Sweep around the left edge of the pillion before folding inward.
    -- Use the same arc for stand-to-knee and for the reverse transition.
    local phase=k*(knock.kind=="stand" and 0 or (knock.kneeShare or 1))
    local sweep=4*phase*(1-phase)
    lefttip=add(lefttip,v(-.065*sweep,0,.045*sweep))
    leftpole=add(leftpole,v(-.15*sweep*phase*phase,0,.11*sweep*phase))
    local rq=normq(qmul(axisq(v(1,0,0),rad(-10*clamp(brake or 0,0,1)*k)),ref.R_Foot.q))
    if not chain(r,out,"L_Thigh","L_Calf","L_Foot",lefttip,leftpole,nil)
       or not chain(r,out,"R_Thigh","R_Calf","R_Foot",ref.R_Foot.p,ref.R_Calf.p,rq)
       or not arms(r,out,hands) then return nil end
    if knock.kind=="stand" then out.L_Foot.q=ref.L_Foot.q end
    -- Aim the boot along the folded calf rather than leaving the toes
    -- pointing down as in the stock footpeg pose. The rig's foot-to-toe
    -- axis is measured where available, otherwise its real local +X.
    local toeLocal=ref.L_Toe0 and rotate(inv(ref.L_Foot.q),sub(ref.L_Toe0.p,ref.L_Foot.p)) or v(1,0,0)
    if toeDir then
        local q=out.L_Foot.q
        local target=normq(qmul(arc(rotate(q,toeLocal),toeDir),q))
        out.L_Foot.q=blendq(ref.L_Foot.q,target,k*(knock.kneeShare or 1))
    end
    -- Build the neck from its native local joint frames. Use a compliant
    -- distributed correction, not a rigid neck block aimed at a fixed point.
    for _,n in ipairs(necks) do out[n]=worldof(out[par[n]],r.loc[n]) end
    local gaze=knock.gazePitch or pitch
    local vertical=v(0,sin(rad(gaze)),cos(rad(gaze)))
    local forward=v(0,cos(rad(gaze)),-sin(rad(gaze)))
    local nd=unit(sub(out.Head.p,out.Neck0.p))
    local roll=knock.gazeRoll or 0
    local lag=knock.gazeRate or 0
    if nd then
        local desired=unit(add(add(vertical,mul(forward,.14)),v(-roll*.012,0,0)))
        local angle=math.acos(clamp(dot(nd,desired),-1,1))
        local q=blendq({0,0,0,1},arc(nd,desired),k*math.min(.38,rad(12)/math.max(angle,1e-6)))
        for i,n in ipairs(necks) do
            local base=worldof(out[par[n]],r.loc[n])
            if i<4 then
                local part=blendq({0,0,0,1},q,i==1 and .52 or (i==2 and .31 or .17))
                base.q=normq(qmul(part,base.q))
            end
            out[n]=base
        end
    end
    -- Allow the head to lag a little behind balance corrections rather than
    -- pinning it to one world heading. Keep the correction bounded.
    local look=unit(v(.055267,.278055,-.000191))
    local face=unit(rotate(out.Head.q,look))
    local wanted=unit(add(add(forward,mul(vertical,clamp(-lag*.003,-.12,.12))),v(-roll*.008,0,0)))
    local angle=math.acos(clamp(dot(face,wanted),-1,1))
    local correction=blendq({0,0,0,1},arc(face,wanted),k*math.min(.68,rad(36)/math.max(angle,1e-6)))
    -- Share gaze across the chain. Rebuild child offsets after each
    -- rotation so head helpers follow the same transform as the skull.
    local parent=out.Spine6
    for i,n in ipairs(necks) do
        local joint=out[n]
        joint.p=worldof(parent,r.loc[n]).p
        local fraction=i==1 and .16 or (i==2 and .36 or (i==3 and .60 or 1))
        joint.q=normq(qmul(blendq({0,0,0,1},correction,fraction),joint.q))
        parent=joint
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
    return {bones=bones,head=sub(out.Head.p,ref.Head.p),world=out,shift=shift,rootTarget=out.ROOT.p}
end

-- Convex blend of the two world-space stance targets. Limb lengths and
-- contact points are re-solved, rather than snapping between joint batches.
function M.solve(r,root,lean,knock,k,pitch,hands,brake,shared,motion)
    local pose=trySolve(r,root,lean,knock,k,pitch,hands,brake,shared,motion)
    if pose or type(motion)~="table" then return pose end
    -- At reach limits relax body travel while keeping gaze and contacts.
    local fixed={}
    for key,value in pairs(knock) do fixed[key]=value end
    fixed.gazePitch, fixed.gazeRate, fixed.gazeRoll=motion.pitch,motion.rate,motion.roll
    return trySolve(r,root,lean,fixed,k,pitch,hands,brake,shared,nil)
end

function M.solve_styles(r,root,lean,knee,stand,wk,ws,pitch,hands,brake,shared,motion)
    local total=wk+ws
    if total<=0 then return M.seated(r,lean,pitch) end
    if wk<=0 then return M.solve(r,root,lean,stand,ws,pitch,hands,brake,shared,motion) end
    if ws<=0 then return M.solve(r,root,lean,knee,wk,pitch,hands,brake,shared,motion) end
    local f=wk/total
    local blend={kind="blend",kneeShare=f,knee=knee.knee,shift=mix(stand.shift,knee.shift,f),
        angle=stand.angle+(knee.angle-stand.angle)*f,straight=(stand.straight or 0)*(1-f)+(knee.straight or 0)*f,
        fitPitch=knee.fitPitch,rootBase=knee.rootBase or stand.rootBase}
    return M.solve(r,root,lean,blend,total,pitch,hands,brake,shared,motion)
end

-- State separate from the physics controller. Landing is latched until contact.
function M.new_state() return {active=false,time=0,unlocked=false,standing=false,target="seated",landing=false,touched=false,down=0,contact=0,lean=0,k=0,s=0} end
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
    if not s.active and not s.landing and up and pitch>=15 then s.active=true end
    if s.active and not s.landing then
        if up then s.time=s.time+dt end
        if not up and s.contact>0.07 then s.landing=true end
        if pitch<12 then s.landing=true end
        if pitch<29 and rate< -4 then s.down=s.down+dt else s.down=math.max(0,s.down-dt*2) end
        if s.down>=0.16 then s.landing=true end
        if not s.landing and s.time>=2.5 and ready and (ready.knee or ready.stand) then s.unlocked=true end
        if s.unlocked and not s.landing and toggle and ready and ready[toggle] then
            s.target=s.target==toggle and "seated" or toggle
        end
    end
    if s.landing then s.unlocked=false;s.target="seated" end
    local target=rootReady and s.target or "seated"
    s.standing=target~="seated"
    local tk,ts=target=="knee" and 1 or 0,target=="stand" and 1 or 0
    if s.tk~=tk or s.ts~=ts or (s.landing and not s.fadeLanding) then
        s.fromK,s.fromS=s.k,s.s
        s.tk,s.ts=tk,ts
        s.fade=0
        s.fadeLanding=s.landing
        s.duration=s.landing and .48 or .82
    end
    s.fade=math.min(1,(s.fade or 0)+dt/(s.duration or .82))
    local a=s.fade*s.fade*(3-2*s.fade)
    s.k=s.fromK+(tk-s.fromK)*a
    s.s=s.fromS+(ts-s.fromS)*a
    local total=s.k+s.s
    if total>1 then s.k=s.k/total;s.s=s.s/total end
    s.lean=approach(s.lean,s.active and not s.landing and 1 or 0,dt,0.35)
    if s.landing and s.contact>=0.13 and s.k<=0 and s.s<=0 and s.lean<=0 then return M.new_state() end
    return s
end
return M
