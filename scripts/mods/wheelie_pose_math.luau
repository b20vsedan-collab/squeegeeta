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
    local fold=rad(clamp(pitch+48,65,138))
    return add(knee,mul(unit(v(-0.22,-cos(fold),sin(fold))),calf)),
        unit(v(-0.14,-cos(fold+rad(8)),sin(fold+rad(8))))
end
function M.begin_fit(r,rear,pitch,hands,profile)
    if not rear then return nil end
    local ref=r.ref
    profile=profile or "height"
    local legacy=profile=="legacy"
    -- A pillion often sits higher than the native seated hips. Do not
    -- reject it using a fixed bike-local pelvis plane. Let the actual two
    -- limb lengths and arm reach decide whether a pose is possible.
    local forward=legacy and .015 or (profile=="middle" and clamp((r.seatSpan or .42)*.14,.015,.065) or clamp((r.seatSpan or .42)*.46,.05,.20))
    local knee=add(rear,v(-0.07,forward,legacy and .07 or .09))
    if length(sub(knee,ref.Pelvis.p))>1.0 then return nil end
    local thigh=length(sub(ref.L_Calf.p,ref.L_Thigh.p))
    local calf=length(sub(ref.L_Foot.p,ref.L_Calf.p))
    -- A long rearward calf points toward the road when the bike is pitched
    -- up. Fold it UP and back beside the pillion, so the ankle is roughly
    -- well above the knee in world height at the balance angle, rather
    -- than extended horizontally behind the bike.
    local ankle,toeDir=foldedLeg(knee,calf,pitch)
    local rthigh=length(sub(ref.R_Calf.p,ref.R_Thigh.p))
    local rcalf=length(sub(ref.R_Foot.p,ref.R_Calf.p))
    local oldtorso=sub(ref.Head.p,ref.Spine0.p)
    local want=clamp(pitch+5,25,85)
    local vertical=v(0,sin(rad(pitch)),cos(rad(pitch)))
    local oldTorsoHeight=dot(oldtorso,vertical)
    local hips,angles={},{}
    for h=10,legacy and 85 or 110,5 do
        local lateral=profile=="middle" and 0.04 or 0.12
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
                    or (-hipLift*2+abs(shift[1])*0.4+abs(h-want)*0.001)
                hips[#hips+1]={shift=shift,cost=cost}
            end
        end
        angles[#angles+1]=h
    end
    table.sort(hips,function(a,b) return a.cost<b.cost end)
    table.sort(angles,function(a,b) return abs(a-want)<abs(b-want) end)
    -- A cheap priority ordering, not an exhaustive IK pass in the tick callback.
    local candidates={}
    for i,h in ipairs(hips) do
        for _,t in ipairs(angles) do
            local torsoHeight=length(oldtorso)*cos(rad(t-pitch))
            local headLift=dot(h.shift,vertical)+torsoHeight-oldTorsoHeight
            candidates[#candidates+1]={i=i,angle=t,cost=legacy and (h.cost+abs(t-want)*.015) or (h.cost-headLift*5+abs(t-want)*.001)}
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
            if not pose or (j==10 and length(sub(pose.world.L_Calf.p,k.knee))>=0.006) then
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
            local straight=job.profile=="height" and .8 or 0
            local out=body(r,shift,rot,nil,nil,straight,axis)
            local delta=sub(out.Head.p,ref.Head.p)
            local highEnough=job.profile=="legacy" and delta[3]>.08 or
                (job.profile~="legacy" and dot(delta,v(0,sin(rad(job.pitch)),cos(rad(job.pitch))))>(job.profile=="middle" and .01 or .04))
            if highEnough and arms(r,out,job.hands) then
                job.validation={shift=shift,angle=c.angle,knee=job.knee,ankle=job.ankle,toeDir=job.toeDir,straight=straight,fitPitch=job.pitch}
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
-- Seated is the native pose, including the original hands, legs and pelvis.
-- A local additive delta only affects each neck joint, without overwriting
-- the current animation. These axes come from the sampled player bone frames.
local necks={"Neck0","Neck1","Neck2","Head"}
local function rotrow(n,q)
    return {bone="SKEL_"..n,rot={x=q[1],y=q[2],z=q[3],w=q[4]}}
end
function M.seated(r,lean,pitch,liveSpine)
    local ref=r.ref
    local out={}
    for _,n in ipairs(names) do out[n]=ref[n] end
    out.Spine6=liveSpine or ref.Spine6
    local stock=out.Spine6
    local bones={}
    local roles={-18,-14,-8,20}
    local pitchDelta=clamp((r.samplePitch or pitch)-pitch,-32,32)*lean
    for i,n in ipairs(necks) do
        local l=r.loc[n]
        local side=axisq(rotate(inv(ref[n].q),v(0,1,0)),rad(roles[i]*lean))
        local up=axisq(rotate(inv(ref[n].q),v(1,0,0)),rad(pitchDelta*(i==4 and .55 or .15)))
        local q=normq(qmul(side,up))
        bones[#bones+1]=rotrow(n,q)
        out[n]=worldof(out[par[n]],frame(l.p,normq(qmul(l.q,q))))
        stock=worldof(stock,l)
    end
    return {bones=bones,head=sub(out.Head.p,stock.p),world=out,stockHead=stock.p,shift=v(0,0,0)}
end
-- Standing: solve with a SINGLE displaced root; all descendant offsets must
-- remain native. The two sibling pelvis/spine translations in the old batch
-- were shared stand-ins and were skipped by VISE. Do NOT write those channels.
-- Return absolute local rotations and one bike-space root target; enforce
-- contact against the current shared-parent orientations, not stale deltas.
function M.solve(r,root,lean,knock,k,pitch,hands,brake,shared)
    if not knock or k<=0 then return M.seated(r,lean,pitch) end
    local ref=r.ref; local shift=mul(knock.shift,k)
    local torso=sub(ref.Head.p,ref.Spine0.p)
    local dir=mix(torso,mul(v(0,sin(rad(knock.angle)),cos(rad(knock.angle))),length(torso)),k)
    local rot=arc(torso,dir)
    local rootTarget=knock.rootBase and mix(knock.rootBase,add(ref.ROOT.p,knock.shift),k) or nil
    local out=body(r,shift,rot,shared,rootTarget,(knock.straight or 0)*k,dir)
    local ankle,toeDir=foldedLeg(knock.knee,length(sub(ref.L_Foot.p,ref.L_Calf.p)),pitch)
    local lefttip,leftpole=mix(ref.L_Foot.p,ankle,k),mix(ref.L_Calf.p,knock.knee,k)
    local rq=normq(qmul(axisq(v(1,0,0),rad(-10*clamp(brake or 0,0,1)*k)),ref.R_Foot.q))
    if not chain(r,out,"L_Thigh","L_Calf","L_Foot",lefttip,leftpole,nil)
       or not chain(r,out,"R_Thigh","R_Calf","R_Foot",ref.R_Foot.p,ref.R_Calf.p,rq)
       or not arms(r,out,hands) then return nil end
    -- Aim the boot along the folded calf rather than leaving the toes
    -- pointing down as in the stock footpeg pose. The rig's foot-to-toe
    -- axis is measured where available, otherwise its real local +X.
    local toeLocal=ref.L_Toe0 and rotate(inv(ref.L_Foot.q),sub(ref.L_Toe0.p,ref.L_Foot.p)) or v(1,0,0)
    if toeDir then
        local q=out.L_Foot.q
        local target=normq(qmul(arc(rotate(q,toeLocal),toeDir),q))
        out.L_Foot.q=blendq(q,target,k)
    end
    -- Blend the seated neck correction away as the body rises, keep gaze
    -- bounded relative to the actual sampled head orientation.
    local seated=M.seated(r,lean*(1-k),pitch)
    for i,n in ipairs(necks) do
        local q=seated.bones[i].rot
        out[n]=worldof(out[par[n]],frame(r.loc[n].p,normq(qmul(r.loc[n].q,{q.x,q.y,q.z,q.w}))))
    end
    -- Straighten the neck toward real vertical as the hips lift. This is
    -- a bounded real neck rotation, not a translation or a bone stretch.
    local vertical=v(0,sin(rad(pitch)),cos(rad(pitch)))
    local forward=v(0,cos(rad(pitch)),-sin(rad(pitch)))
    local nd=unit(sub(out.Head.p,out.Neck0.p))
    if nd then
        local desired=unit(add(vertical,mul(forward,.12)))
        local angle=math.acos(clamp(dot(nd,desired),-1,1))
        local q=blendq({0,0,0,1},arc(nd,desired),k*math.min(1,rad(22)/math.max(angle,1e-6)))
        local pivot=out.Neck0.p
        for _,n in ipairs(necks) do out[n]=rigid(out,pivot,v(0,0,0),q,n) end
    end
    -- Both shipped skeletons use this exact SKEL_Head -> PH_Look axis.
    -- Align the face towards the actual horizontal heading, relative to the
    -- newly posed neck; cap the correction instead of flipping the head.
    local look=unit(v(.055267,.278055,-.000191))
    local face=unit(rotate(out.Head.q,look))
    local angle=math.acos(clamp(dot(face,forward),-1,1))
    local correction=blendq({0,0,0,1},arc(face,forward),k*math.min(1,rad(42)/math.max(angle,1e-6)))
    out.Head.q=normq(qmul(correction,out.Head.q))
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

-- State separate from the physics controller. Landing is latched until contact.
function M.new_state() return {active=false,time=0,unlocked=false,standing=false,landing=false,touched=false,down=0,contact=0,lean=0,k=0} end
local function approach(a,b,dt,duration)
    local step=dt/duration
    if a<b then return math.min(b,a+step) end
    return math.max(b,a-step)
end
function M.step(s,dt,eligible,up,pitch,rate,toggle,canstand)
    dt=clamp(dt,0,0.1)
    if not eligible then return M.new_state() end
    if up and pitch>=12 then s.contact=0 else s.contact=s.contact+dt end
    if s.active and not up and pitch<18 then
        s.touched=true;s.landing=true
    end
    -- Once both wheels really touched, do not lose that fact when the
    -- player lifts again before the fade finishes. A new lift is a new state.
    if s.landing and s.touched and (up or s.contact>=0.07) then return M.new_state() end
    if not s.active and not s.landing and up and pitch>=15 then s.active=true end
    if s.active and not s.landing then
        if up then s.time=s.time+dt end
        if not up and s.contact>0.07 then s.landing=true end
        if pitch<12 then s.landing=true end
        if pitch<29 and rate< -4 then s.down=s.down+dt else s.down=math.max(0,s.down-dt*2) end
        if s.down>=0.16 then s.landing=true end
        if not s.landing and s.time>=2.5 and not s.unlocked and canstand then
            s.unlocked=true; s.standing=true
        elseif s.unlocked and not s.landing and toggle then s.standing=not s.standing end
    end
    if s.landing then s.unlocked=false; s.standing=false end
    s.k=approach(s.k,s.standing and 1 or 0,dt,0.42)
    s.lean=approach(s.lean,s.active and not s.landing and 1 or 0,dt,0.30)
    if s.landing and s.contact>=0.13 and s.k<=0 and s.lean<=0 then return M.new_state() end
    return s
end
return M
