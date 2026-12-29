-- Squeegeeta: native sitting, reactive stand-up and knee-knocker poses for Twelve O'Clock.
-- Original code; native riding task, vehicle dynamics, and stock camera stay active.
local M=require("wheelie_pose_math")
local N,I=vise.native,vise.input
local P=vise.anim and vise.anim.pose
local v,add,sub,mul,dot,cross,len,unit=M.v,M.add,M.sub,M.mul,M.dot,M.cross,M.length,M.unit
local state=M.new_state()
local ped0,bike0,rig,rear,knock,oldpitch,seatGrip,gripIds
local stand,standJob,standDone,fitTurn,standProfile,fitPulse=nil,nil,false,false,1,0
local lastBikeZ,verticalVelocity,bob=nil,0,0
local smoothPitch,smoothRate,smoothRoll,reactiveRetryAt=nil,0,0,0
local watchFit,watchSampled,watchRejected
local lastSolved,solveFailAt,viewLogged
local lastPoseWeight=0
local pegBias=v(0,0,0)
local lastCamera,lastWrite,clock,poseSent,failed= nil,-10,0,false,false
local standEye,lastStandSignal=nil,-1
local function signalStand(active)
    if vise.events and vise.events.emit and (active and clock-lastStandSignal>.15 or not active and lastStandSignal>=0) then
        pcall(vise.events.emit,"sq.wheelie.stand",active)
        lastStandSignal=active and clock or -1
    end
end

local poseHandle,poseMode=nil,nil
local rootSupport,probe,settledAt=nil,nil,nil
local contactFailures=0
local attachmentFault=false
local bridgeWarm=false
local warmRetryAt=0
local gearRefreshPending=false
local calibrationQueue,calibrationKey={},nil
local gearLocal,gearRows,gearCheck,gearVerify
local fitJob,blockedBike,unavailable,balanced,nextSampleAt,calibrationLogged
local fitIndex,fitRetry,fitRetryAt=1,0,nil
local firstFitRig,firstFitRear,firstFitIds,firstFitGrip,firstFitUsed
local fitProfiles={"height","legacy","middle"}
local promptLabel,promptStandLabel,promptHud,poseReadback,promptMenuOpen,promptRendered
local promptReady=false
local promptGateLogged=false
-- Default controller scheme's Circle/B action is duck/crouch. Do not touch
-- R3 (look behind), L3, or any frontend/back action.
local CIRCLE_DRIVING={vise.joaat("INPUT_VEH_DUCK"),vise.joaat("INPUT_DUCK"),vise.joaat("INPUT_CONTEXT_B"),vise.joaat("INPUT_MELEE_ATTACK")}
local SQUARE_DRIVING={vise.joaat("INPUT_RELOAD"),vise.joaat("INPUT_VEH_RELOAD"),vise.joaat("INPUT_VEH_SELECT_NEXT_WEAPON")}
local function num(x) return type(x)=="number" and x==x and math.abs(x)<1e7 end
local function native(name,sig,...)
    return N.call(name,sig,...)
end
local function gameplayPrompt()
    -- A missing optional camera/UI native must never disable the rider pose.
    local ok1,game=pcall(native,"CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b")
    local ok2,cinematic=pcall(native,"CAMERA::IS_CINEMATIC_CAM_RENDERING","->b")
    if (not ok1 or not ok2 or type(game)~="boolean" or type(cinematic)~="boolean") and not promptGateLogged then
        promptGateLogged=true;vise.log("Squeegeeta wheelie stance: contextual camera gate unavailable; native seated pose remains active")
    end
    local ok3,fp=pcall(native,"CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE","->b")
    -- The native gameplay-rendering flag may be false in the full FP
    -- camera even while the player has normal control. Cinematics remain excluded.
    return ok2 and cinematic==false and ((ok1 and game==true) or (ok3 and fp==true))
end
local function vec(name,sig,...)
    local x,y,z=native(name,sig,...)
    if not (num(x) and num(y) and num(z)) then return nil end
    return v(x,y,z)
end
-- The inspected GTA VI native accepts the 16-bit tag; the live model's
-- skeleton validates every tag before sampling its actual axes.
local TAG={ROOT=0,Pelvis=56200,Spine_Root=11569,Spine0=14410,Spine1=14411,Spine2=14412,Spine3=14413,Spine4=14414,
    Spine5=14415,Spine6=14416,L_Clavicle=30226,L_UpperArm=37873,L_Forearm=53675,L_Hand=34606,
    R_Clavicle=54802,R_UpperArm=46065,R_Forearm=54187,R_Hand=22798,Neck0=14283,Neck1=14284,Neck2=14285,Head=21030,
    L_Thigh=65478,L_Calf=55120,L_Foot=45454,L_Toe0=53081,BM_Head=15074,OH_Head=27981,Ponytail_Root=16217,Watch_Root=21713,PH_Head=57278,PH_Hat=60761,PH_Hat_loc=37762,R_Thigh=6884,R_Calf=43312,R_Foot=33646}
local function basis(origin,x,y,z)
    if not (origin and x and y and z) then return nil end
    x,y,z=sub(x,origin),sub(y,origin),sub(z,origin)
    if math.abs(len(x)-1)>0.12 or math.abs(len(y)-1)>0.12 or math.abs(len(z)-1)>0.12 then return nil end
    x=unit(x); y=unit(sub(y,mul(x,dot(x,y)))); if not y then return nil end
    local zz=cross(x,y); if dot(zz,unit(z))<0.93 then return nil end
    return {p=origin,x=x,y=y,z=zz}
end
local function vehicleBasis(b)
    local function p(x,y,z) return vec("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS","h,v3->v3",b,x,y,z) end
    return basis(p(0,0,0),p(1,0,0),p(0,1,0),p(0,0,1))
end
local function localVector(b,a) return v(dot(a,b.x),dot(a,b.y),dot(a,b.z)) end
local function localPoint(b,a) return localVector(b,sub(a,b.p)) end
local function worldVector(b,a) return add(add(mul(b.x,a[1]),mul(b.y,a[2])),mul(b.z,a[3])) end
local function boneFrame(p,name,b,validate)
    local tag=TAG[name]
    if validate then
        local i=native("PED::GET_PED_BONE_INDEX","h,i32->i32",p,tag)
        if type(i)~="number" or i<0 then return nil end
    end
    local function pt(x,y,z) return vec("PED::GET_PED_BONE_COORDS","h,i32,v3->v3",p,tag,x,y,z) end
    local o,x,y=pt(0,0,0),pt(1,0,0),pt(0,1,0)
    if not (o and x and y) then return nil end
    local z=cross(sub(x,o),sub(y,o))
    -- Validate native axes as a proper rotation, derive the redundant Z.
    if math.abs(dot(sub(x,o),sub(y,o)))>.08 then return nil end
    local f=basis(o,x,y,add(o,z))
    if not f then return nil end
    return {p=localPoint(b,f.p),q=M.qbasis(localVector(b,f.x),localVector(b,f.y),localVector(b,f.z))}
end
local function boneIndex(b,name)
    local i=native("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME","h,u32->i32",b,vise.joaat(name))
    return type(i)=="number" and i>=0 and i or nil
end
local function vehicleBone(b,id,f)
    if id==nil then return nil end
    local p=vec("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE","h,i32->v3",b,id)
    return p and localPoint(f,p) or nil
end
local function findBone(b,names)
    for _,name in ipairs(names) do local i=boneIndex(b,name); if i then return i end end
end
-- Do not read the complete 28-joint rig in the first wheel-up callback.
-- Wait for a stable native seat animation; capture the complete
-- reference once the stock wheelie clip becomes coherent, before fitting.
local function sample(p,b,f)
    local ref={}
    for _,n in ipairs(M.names) do
        ref[n]=boneFrame(p,n,f,true)
        if not ref[n] then return nil end
    end
    ref.L_Toe0=boneFrame(p,"L_Toe0",f,true)
    local r=M.prepare(ref)
    if not r then return nil end
    local back=vehicleBone(b,findBone(b,{"seat_r","seat_pside_f","seat_dside_r"}),f)
    local front=vehicleBone(b,findBone(b,{"seat_f","seat_dside_f","seat_dside"}),f)
    -- Rear seat anchors in the stock Double T and Sanchez are both ~0.42 m
    -- behind the driver. Unknown/invalid rear anchors mean seated only.
    if not front or (back and (front[2]-back[2]<0.12 or front[2]-back[2]>0.85 or math.abs(front[3]-back[3])>0.45)) then back=nil end
    if back and front then r.seatSpan=front[2]-back[2] end
    local ids={L=findBone(b,{"hbgrip_l","handlebar_l","grip_l"}),R=findBone(b,{"hbgrip_r","handlebar_r","grip_r"})}
    local gs={L=vehicleBone(b,ids.L,f),R=vehicleBone(b,ids.R,f)}
    return r,back,ids,gs
end
local function getHands(b,f)
    if not (seatGrip and gripIds) then return nil end
    local h={}
    local a=vehicleBone(b,gripIds.L,f); local c=vehicleBone(b,gripIds.R,f)
    local rot=nil
    if a and c and seatGrip.L and seatGrip.R then
        rot=M.arc(sub(seatGrip.R,seatGrip.L),sub(c,a))
    end
    for _,side in ipairs({"L","R"}) do
        local now=side=="L" and a or c
        local grip=seatGrip[side]
        local r=rig.ref[side.."_Hand"]
        if now and grip and len(sub(now,grip))<0.30 then
            local d=sub(r.p,grip)
            h[side]={p=add(now,rot and M.rotate(rot,d) or d),q=rot and M.qmul(rot,r.q) or r.q}
        else h[side]=r end
    end
    return h
end
local function publish(delta,force)
    -- VISE writes its own small atomic store. The renderer gates FP.
    -- 10 Hz while transitioning, 3 Hz heartbeat even at perfect balance.
    -- An incrementing timestamp ensures a stable pose is still a new
    -- write if the storage service deduplicates identical strings.
    if delta then
        if not force and clock-lastWrite<0.10 then return end
        if not force and lastCamera and len(sub(delta,lastCamera))<0.015 and clock-lastWrite<0.30 then return end
        local n=len(delta)
        if n>0.60 then delta=mul(delta,0.60/n) end
        lastWrite=clock
        local ok,accepted=pcall(vise.storage.set,"sq_wheelie_view",string.format("%.5f,%.5f,%.5f,@%d",delta[1],delta[2],delta[3],math.floor(clock*1000)))
        if ok and accepted~=false then
            lastCamera=delta
            if not viewLogged then
                viewLogged=true
                vise.log(string.format("Squeegeeta wheelie view: mailbox published %.3f,%.3f,%.3f m",delta[1],delta[2],delta[3]))
            end
        end
    else
        signalStand(false);standEye=nil
        if not lastCamera then return end
        pcall(vise.storage.remove,"sq_wheelie_view")
        lastCamera=nil;lastWrite=clock
    end
end
-- The rig owns PH_Hat under BM_Head and PH_Hat_loc under PH_Hat.
-- Record their native LOCAL transforms before moving the head. If a native
-- animation leaves an attachment helper in its old position, only restore
-- that measured local relationship, never detach or teleport an accessory.
local gearNames={"BM_Head","PH_Head","PH_Hat","PH_Hat_loc","OH_Head","Ponytail_Root"}
local gearParents={BM_Head="Head",PH_Head="BM_Head",PH_Hat="BM_Head",PH_Hat_loc="PH_Hat",OH_Head="Head",Ponytail_Root="BM_Head"}
local function gearFrames(p,f,validate)
    local frames={Head=boneFrame(p,"Head",f,false)}
    if not frames.Head then return nil end
    for _,n in ipairs(gearNames) do
        if frames[gearParents[n]] then
            local ok,frame=pcall(boneFrame,p,n,f,validate)
            if ok then frames[n]=frame end
        end
    end
    return frames
end
local function sampleGear(p,f)
    local frames=gearFrames(p,f,true)
    local locals={}
    if frames then
        for _,n in ipairs(gearNames) do
            local parent=frames[gearParents[n]]
            if frames[n] and parent then locals[n]=M.localof(parent,frames[n]) end
        end
    end
    return locals
end
local function checkGear(p,f,verify)
    if not gearLocal or not next(gearLocal) then return end
    local frames=gearFrames(p,f,true)
    if not frames then return end
    local rows={}
    local worst,angular,observed=0,0,0
    for _,n in ipairs(gearNames) do
        local l=gearLocal[n];local parent=frames[gearParents[n]]
        if l and frames[n] and parent then
            observed=observed+1
            local now=M.localof(parent,frames[n])
            local d=len(sub(now.p,l.p))
            local q=math.abs(now.q[1]*l.q[1]+now.q[2]*l.q[2]+now.q[3]*l.q[3]+now.q[4]*l.q[4])
            local angle=math.deg(2*math.acos(M.clamp(q,0,1)))
            worst=math.max(worst,d);angular=math.max(angular,angle)
            if n=="Ponytail_Root" then
                -- Correct a grossly displaced attachment root only. The
                -- individual hair strands/secondary simulation stay native.
                if d>.060 or angle>50 then
                    local row={bone=n,pos={x=l.p[1],y=l.p[2],z=l.p[3]}}
                    if angle>50 then row.rot={x=l.q[1],y=l.q[2],z=l.q[3],w=l.q[4]} end
                    rows[#rows+1]=row
                end
            elseif d>.035 or angle>12 then
                rows[#rows+1]={bone=n,rot={x=l.q[1],y=l.q[2],z=l.q[3],w=l.q[4]},
                    pos={x=l.p[1],y=l.p[2],z=l.p[3]}}
            end
        end
    end
    vise.log(string.format("Squeegeeta wheelie stance: headgear%s local drift %.3f m / %.1f deg; %d/%d helpers need native locals; ponytail=%s",verify and " verification" or "",worst,angular,#rows,observed,tostring(frames.Ponytail_Root~=nil)))
    if not verify then
        if #rows>0 then gearRows=rows;gearVerify=true;gearCheck=clock+.23 end
        -- Also refresh once for a settled elevated pose with valid helper
        -- frames: separately rendered equipment may be stale even when the
        -- skeleton reports correct locals. Never refresh every tick.
        gearRefreshPending=true
    end
end
-- Watch_Root is a direct child of SKEL_ROOT in both inspected body rigs,
-- NOT a child of the forearm. Resolve its actual worn wrist from the stock
-- clip; a parked/inactive Watch_Root must never be moved.
local function sampleWatch(p,f)
    local ok,w=pcall(boneFrame,p,"Watch_Root",f,true)
    if not ok or not w then return nil end
    local best,dist=nil,.18
    for _,side in ipairs({"L","R"}) do
        local hand=boneFrame(p,side.."_Hand",f,false)
        local forearm=boneFrame(p,side.."_Forearm",f,false)
        if hand and forearm then
            local d=len(sub(w.p,hand.p))
            if d<dist then
                best={parent=side.."_Forearm",offset=M.localof(forearm,w)}
                dist=d
            end
        end
    end
    if best then vise.log("Squeegeeta wheelie stance: worn watch follows "..best.parent)
    else vise.log("Squeegeeta wheelie stance: watch root parked or not on a wrist; unchanged") end
    return best
end
local function watchRow(result)
    if not watchFit or watchRejected then return nil end
    local target=M.worldof(result.world[watchFit.parent],watchFit.offset)
    local l=M.localof(result.world.ROOT,target)
    return {bone="Watch_Root",pos={x=l.p[1],y=l.p[2],z=l.p[3]},rot={x=l.q[1],y=l.q[2],z=l.q[3],w=l.q[4]}}
end
local function refreshAttachments(p)
    if not p or attachmentFault or not N.handle_valid(p) then return end
    -- Verified 1.0.2.1 native PROCESS_ENTITY_ATTACHMENTS(Entity) updates
    -- the attached entities using the current evaluated skeleton. Do not
    -- remove, respawn or reattach the rider's hat/helmet.
    local ok=pcall(native,"ENTITY::PROCESS_ENTITY_ATTACHMENTS","h->",p)
    if not ok then
        attachmentFault=true
        vise.log("Squeegeeta wheelie stance: attachment refresh native unavailable")
    end
end
local function clearPose()
    if poseSent and poseHandle and P then
        -- Verified SDK: clear_all drops overrides published by THIS script,
        -- not the other mods'. TTL is independent protection on interruption.
        if P.clear_all then pcall(P.clear_all) else
            for _,name in ipairs(M.names) do pcall(P.clear,poseHandle,"SKEL_"..name) end
            for _,name in ipairs(gearNames) do pcall(P.clear,poseHandle,name) end
            pcall(P.clear,poseHandle,"Watch_Root")
        end
    end
    pegBias=v(0,0,0)
    poseSent=false;poseHandle=nil;poseMode=nil;gearRows=nil;gearCheck=nil;gearVerify=nil;gearRefreshPending=false
end
local verifiedPed,verifiedBike
local function reset(cleanLanding)
    -- A successful root probe describes the current mounted rig. Keep it
    -- across ordinary touchdowns only, never across a change of rider/bike.
    if cleanLanding and rootSupport and ped0 and bike0 then
        verifiedPed,verifiedBike=ped0,bike0
    else verifiedPed,verifiedBike=nil,nil end
    clearPose()
    publish(nil)
    rig,rear,knock,oldpitch,seatGrip,gripIds=nil,nil,nil,nil,nil,nil
    ped0,bike0=nil,nil
    stand,standJob,standDone,fitTurn,standProfile,fitPulse=nil,nil,false,false,1,0
    lastBikeZ,verticalVelocity,bob=nil,0,0
    smoothPitch,smoothRate,smoothRoll,reactiveRetryAt=nil,0,0,0;watchFit,watchSampled,watchRejected=nil,nil,nil
    lastSolved,solveFailAt,viewLogged=nil,nil,nil;lastPoseWeight=0
    fitJob=nil;rootSupport=nil;probe=nil;settledAt=nil;balanced=nil;contactFailures=0;gearLocal=nil;gearRows=nil;gearCheck=nil
    fitIndex,fitRetry,fitRetryAt=1,0,nil
    nextSampleAt=nil;calibrationLogged=nil
    firstFitRig,firstFitRear,firstFitIds,firstFitGrip,firstFitUsed=nil,nil,nil,nil,nil
    promptLabel=nil;promptStandLabel=nil;poseReadback=nil;promptRendered=false
    state=M.new_state()
end
local function fail(reason)
    reset()
    if not failed then vise.log("Squeegeeta wheelie stance: "..tostring(reason).." (native riding unchanged)") end
    failed=true
end
local function canUse(p,b)
    if not (P and P.set_many and P.is_available and P.is_available()) then
        if not unavailable then vise.log("Squeegeeta wheelie stance: VISE batch pose service unavailable");unavailable=true end
        return false
    end
    return N.handle_valid(p) and N.handle_valid(b)
        and native("VEHICLE::GET_DRIVER_OF_VEHICLE","h->h",b)==p
        and native("PED::IS_PED_DEAD_OR_DYING","h,b->b",p,true)==false
        and native("PED::IS_PED_RAGDOLL","h->b",p)==false
        and native("ENTITY::IS_ENTITY_IN_WATER","h->b",b)==false
        and native("CAMERA::IS_SCREEN_FADED_IN","->b")~=false
end
-- Absolute root position in the ped entity's local frame. Convert the
-- complete target point, including origins. A small additive shift based
-- on an EARLY clip pose left 8-11 cm of live root error at balance.
local function addRootRow(bones,target,p,f)
    local pedBasis=vehicleBasis(p)
    if not pedBasis then return false end
    local t=localPoint(pedBasis,add(f.p,worldVector(f,target)))
    bones[#bones+1]={bone="SKEL_ROOT",pos={x=t[1],y=t[2],z=t[3]}}
    return true
end
local function bonePoint(p,n,f)
    local w=vec("PED::GET_PED_BONE_COORDS","h,i32,v3->v3",p,TAG[n],0,0,0)
    return w and localPoint(f,w) or nil
end
local function stopStanding(reason)
    clearPose()
    rootSupport=false;probe=nil;knock=nil;fitJob=nil;stand=nil;standJob=nil;standDone=true;rear=nil;settledAt=nil
    state.unlocked=false;state.standing=false;state.k=0;state.s=0;state.target="seated";contactFailures=0
    promptLabel=nil;promptStandLabel=nil;promptRendered=false
    vise.log("Squeegeeta wheelie stance: "..reason.."; stock seated body retained")
end
local function tick(dt,b,kind,enabled,uiOpen,assistUp,cameraEnabled,targetPitch)
    clock=clock+M.clamp(type(dt)=="number" and dt or 0.016,0,0.1)
    dt=M.clamp(type(dt)=="number" and dt or 0.016,0,0.1)
    if failed then return end
    if #calibrationQueue>0 then vise.log(table.remove(calibrationQueue,1)) end
    if not enabled or uiOpen or not b or (kind~="street" and kind~="dirt") then if rig or state.active or verifiedBike then reset() end; blockedBike=nil;return end
    -- The FK bridge is lazily installed on the first set_many call. An
    -- additive identity on the grounded rider is invisible, expires quickly
    -- and initializes it BEFORE the first assisted lift.
    if verifiedBike and verifiedBike~=b then reset() end
    if not assistUp and not state.active and not blockedBike then
        if not bridgeWarm and clock>=warmRetryAt and P and P.set_many and P.is_available and P.is_available() then
            warmRetryAt=clock+.5
            local rider=native("PLAYER::PLAYER_PED_ID","->h")
            if canUse(rider,b) and native("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS","h->b",b)==true then
                local ok,accepted=pcall(P.set_many,rider,{{bone="SKEL_Head",rot={x=0,y=0,z=0,w=1}}},{weight=1,additive=true,ttl=130})
                if ok and accepted then
                    bridgeWarm=true
                    vise.log("Squeegeeta wheelie stance: FK bridge warmed on grounded bike")
                end
            end
        end
        return
    end
    local p=native("PLAYER::PLAYER_PED_ID","->h")
    if not canUse(p,b) then if rig or state.active or verifiedBike then reset() end;return end
    if ped0 and (p~=ped0 or b~=bike0) then reset() end
    local fw=vec("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",b)
    if not fw then reset();return end
    local pitch=math.deg(math.atan2(fw[3],math.sqrt(fw[1]^2+fw[2]^2)))
    local designPitch=M.clamp(num(targetPitch) and targetPitch or math.max(pitch,60),50,82)
    local rate=oldpitch and (pitch-oldpitch)/math.max(dt,0.005) or 0
    oldpitch=pitch
    if blockedBike then
        if blockedBike~=b or pitch<10 or native("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS","h->b",b)==true then blockedBike=nil else return end
    end
    local up=false
    if pitch>=10 or state.active then
        up=native("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS","h->b",b)==false
        if native("ENTITY::IS_ENTITY_IN_AIR","h->b",b)==true then reset();return end
    end
    -- Respect vendor cancellation even at a high pitch. M.step debounces brief gaps.
    if not assistUp then up=false end
    if not state.active and not (assistUp and up and pitch>=15) then return end
    if pitch>89 then reset();return end
    local f=vehicleBasis(b)
    if not f then reset();return end
    -- The posed body is already attached to the bike's moving frame. Add
    -- only a small suspension/inertia response to actual bike Z motion,
    -- with no wind, periodic sine wave or change to vehicle dynamics.
    if lastBikeZ then
        local vz=M.clamp((f.p[3]-lastBikeZ)/math.max(dt,.008),-3,3)
        local alpha=1-math.exp(-dt*7)
        verticalVelocity=verticalVelocity+(vz-verticalVelocity)*alpha
        local want=M.clamp(-(vz-verticalVelocity)*.045,-.018,.018)
        bob=bob+(want-bob)*(1-math.exp(-dt*11))
    end
    lastBikeZ=f.p[3]
    -- Damped pitch and roll from the live bike basis, not a looping pose
    -- animation. Rate drives compliant upper-body lag; pose movement
    -- fades in with the style blend.
    local alpha=1-math.exp(-dt*7)
    smoothPitch=smoothPitch and smoothPitch+(pitch-smoothPitch)*alpha or pitch
    smoothRate=smoothRate+(M.clamp(rate,-70,70)-smoothRate)*alpha
    local roll=math.deg(math.asin(M.clamp(f.x[3],-1,1)))
    smoothRoll=smoothRoll+(roll-smoothRoll)*alpha
    if not rig then
        ped0,bike0=p,b
        if verifiedPed==p and verifiedBike==b then rootSupport=true end
        verifiedPed,verifiedBike=nil,nil
        -- No expensive skeletal native reads on the first lift frame.
        rig={samplePitch=pitch}
        state=M.step(state,dt,true,up,pitch,rate,false,false)
        return
    end
    -- A short aborted lift can land before calibration. Finish its state
    -- here even though no full skeleton has been captured yet.
    if not balanced and state.active and not up and pitch<12 then reset();return end
    if not gearLocal then
        if state.time<.25 then state=M.step(state,dt,true,up,pitch,rate,false,false);return end
        local ok,g=pcall(sampleGear,p,f)
        gearLocal=ok and g or {}
        state=M.step(state,dt,true,up,pitch,rate,false,false)
        return
    end
    -- Refresh the rig after the wheel is up and the stock riding clip has
    -- settled. Seated mode leaves every native joint untouched.
    -- A rejected fit is not a permanent property of this lift. If the
    -- native clip has moved substantially, allow one new sampled fit.
    if fitRetryAt and clock>=fitRetryAt and math.abs(pitch-(rig.samplePitch or pitch))>=8 and fitRetry<2 and not state.landing and up and state.target=="seated" and state.k+state.s==0 then
        balanced=false;fitIndex=1;fitRetry=fitRetry+1;fitRetryAt=nil;fitJob=nil;stand=nil;standJob=nil;standDone=false;standProfile=1
    end
    if not balanced and up and not state.landing and (not nextSampleAt or clock>=nextSampleAt) and state.time>=0.45 and (pitch>=42 or (state.time>=1.1 and pitch>=35)) then
        -- A launch with one leg still dropping to the road creates a false
        -- peg anchor for the entire lift. Compare in bike space (roll safe).
        local left,right=bonePoint(p,"L_Foot",f),bonePoint(p,"R_Foot",f)
        if not left or not right or math.abs(left[3]-right[3])>.09 then
            if not nextSampleAt then vise.log("Squeegeeta wheelie stance: waiting for level rider pegs") end
            nextSampleAt=clock+.12
            state=M.step(state,dt,true,up,pitch,rate,false,false)
            return
        end
        local fresh,back,ids,gs=sample(p,b,f)
        balanced=false
        if fresh then
                fresh.samplePitch=pitch
                rig,rear,gripIds,seatGrip=fresh,back,ids,gs
                if not firstFitRig then firstFitRig,firstFitRear,firstFitIds,firstFitGrip=rig,rear,gripIds,seatGrip end
                balanced=true;nextSampleAt=nil
                vise.log("Squeegeeta wheelie stance: reference refreshed at wheel-up pitch "..string.format("%.1f",pitch))
        end
        if not balanced then nextSampleAt=clock+.4 end
        state=M.step(state,dt,true,up,pitch,rate,false,false)
        return
    end
    if balanced and not watchSampled and state.k+state.s==0 and not probe then
        watchSampled=true
        local ok,w=pcall(sampleWatch,p,f)
        watchFit=ok and w or nil
        state=M.step(state,dt,true,up,pitch,rate,false,false)
        return
    end
    local hands=getHands(b,f)
    local kneePending=balanced and state.k+state.s==0 and not knock and rear and not state.landing and not fitRetryAt and rootSupport~=false
    local standPending=balanced and not stand and not standDone and not state.landing and rootSupport~=false
    fitTurn=not fitTurn
    fitPulse=(fitPulse or 0)+1
    local fitWhilePosed=state.k+state.s>0
    local didFit=false
    -- Continue the missing stand fit even if the knee button was picked
    -- first. One fitting item every fourth posed frame; never run two
    -- expensive full-body solves in one posed callback.
    if standPending and (not kneePending or fitTurn) and (not fitWhilePosed or (fitPulse%3==0 and dt<=.055)) then
        didFit=true
        local passenger=native("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",b)
        if passenger~=0 then standDone=true
        elseif not standJob then
            local profile=standProfile==1 and "stand" or "stand-relaxed"
            standJob=M.begin_fit(rig,rear,designPitch,hands,profile)
            if not standJob or #standJob.candidates==0 then
                standJob=nil;standProfile=standProfile+1;standDone=standProfile>2
            end
        else
            local done,k=M.advance_fit(standJob,1)
            if done and k then
                stand=k;standJob=nil;standDone=true
                vise.log(string.format("Squeegeeta wheelie stance: selected stand; vertical head +%.2f m hip +%.2f m",stand.headLift,stand.hipLift))
            elseif done or (standJob.work>=(standProfile==1 and 12 or 48) and not standJob.validation) then
                vise.log("Squeegeeta wheelie stance: "..standJob.profile.." fit exhausted; trying reduced lift")
                standJob=nil;standProfile=standProfile+1;standDone=standProfile>2
            end
        end
    elseif kneePending then
        -- Try the raised target, then the original proven fit, then a
        -- middle seat position if the first two fail. All are real limb IK, not
        -- forced poses. One work item per frame; don't spend the entire
        -- wheelie searching an unachievable preferred target.
        local passenger=native("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",b)
        if type(passenger)=="number" and passenger==0 then
            local profile=fitProfiles[fitIndex]
            if not profile then
                if not firstFitUsed and firstFitRig and firstFitRear and firstFitRig~=rig then
                    -- A later stock animation can itself be a poor IK
                    -- reference. Retain the first full wheel-up sample and
                    -- try its previously supported legacy geometry once.
                    firstFitUsed=true
                    rig,rear,gripIds,seatGrip=firstFitRig,firstFitRear,firstFitIds,firstFitGrip
                    fitIndex=2;stand=nil;standJob=nil;standDone=false;standProfile=1
                    vise.log("Squeegeeta wheelie stance: refreshed fit failed; trying original lift sample")
                else
                    fitRetryAt=clock+.5
                    vise.log("Squeegeeta wheelie stance: all seat profiles exhausted; will retry on a changed riding clip")
                end
            elseif not fitJob then
                local angle=profile=="legacy" and math.max(rig.samplePitch or pitch,55) or designPitch
                fitJob=M.begin_fit(rig,rear,angle,hands,profile)
                if not fitJob or #fitJob.candidates==0 then
                    vise.log("Squeegeeta wheelie stance: fit "..profile.." no geometric candidates; trying next")
                    fitJob=nil;fitIndex=fitIndex+1
                else
                    vise.log(string.format("Squeegeeta wheelie stance: fit %s at %.1f degrees: %d candidates",profile,angle,#fitJob.candidates))
                end
            else
                local done,k=M.advance_fit(fitJob,1)
                local cap=profile=="height" and 36 or 100
                if done and k then
                    knock=k;fitJob=nil
                    vise.log(string.format("Squeegeeta wheelie stance: selected %s; vertical head +%.2f m hip +%.2f m",profile,knock.headLift,knock.hipLift))
                elseif done or (fitJob.work>=cap and not fitJob.validation) then
                    vise.log("Squeegeeta wheelie stance: fit "..profile.." exhausted; trying next")
                    fitJob=nil;fitIndex=fitIndex+1
                end
            end
        else rear=nil;fitJob=nil;vise.log("Squeegeeta wheelie stance: rear passenger; seated only") end
    end
    -- Before the full-body pose, verify the actual ROOT channel moves. VISE
    -- can accept a pose batch while silently skipping shared animation channels.
    -- Only a small root-only displacement is used for the short transition probe;
    -- no neck or other joints are overridden. Never apply altered limbs
    -- when the root cannot move.
    if state.landing or not up or state.target=="seated" then
        if probe then clearPose();probe=nil end
    elseif state.target~="seated" and rootSupport==nil and (state.target=="knee" and knock or state.target=="stand" and stand) then
        local chosen=state.target=="knee" and knock or stand
        local actual=bonePoint(p,"ROOT",f)
        if not actual then stopStanding("root readback unavailable")
        elseif not probe then
            local dir=unit(chosen.shift)
            if dir then probe={base=actual,delta=mul(dir,0.075),dir=dir,start=clock,hits=0}
            else stopStanding("invalid root displacement") end
        elseif probe.verifiedAt then
            -- Complete the eased root-only test back at the original
            -- pose before starting the full-body blend.
            if clock-probe.verifiedAt>=.16 then
                rootSupport=true
                if knock then knock.rootBase=probe.base end
                if stand then stand.rootBase=probe.base end
                probe=nil;clearPose()
            end
        else
            local d=sub(actual,probe.base)
            local travel=dot(d,probe.dir)
            local sideways=len(sub(d,mul(probe.dir,travel)))
            if clock-probe.start>=.13 and travel>=0.043 and travel<=0.125 and sideways<0.055 then
                probe.hits=probe.hits+1
            else probe.hits=0 end
            if probe.hits>=2 then
                probe.verifiedAt=clock
                vise.log(string.format("Squeegeeta wheelie stance: ROOT lift verified %.3f m (requested %.3f m)",travel,len(probe.delta)))
            elseif clock-probe.start>=0.40 then
                stopStanding(string.format("ROOT channel did not follow the lift probe (%.3f m); no distorted knee-knocker",travel))
            end
        end
    end
    local pad=I.pad_connected()
    local circle=pad and I.pad_just_pressed("B")
    local square=pad and I.pad_just_pressed("X")
    local uiAvailable=promptReady and (not promptMenuOpen or not promptMenuOpen())
    local viewOK=pad and uiAvailable and up and pitch>=12 and (state.unlocked or state.time>=2.4) and gameplayPrompt()
    local ready={knee=knock~=nil and (standDone or state.time>=3.0) and rootSupport~=false,stand=stand~=nil and rootSupport~=false}
    -- Reserve Circle during the 100 ms lead-in before the HUD unlock.
    if viewOK and state.active and not state.landing and ready.knee then
        for _,action in ipairs(CIRCLE_DRIVING) do pcall(native,"PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,action,false) end
    end
    local context=viewOK and state.unlocked and state.active and not state.landing and promptRendered
    local pressed=nil
    if context and circle and not square and promptLabel and ready.knee then pressed="knee"
    elseif context and square and not circle and promptStandLabel and ready.stand then pressed="stand" end
    local wasTarget,wasUnlocked=state.target,state.unlocked
    state=M.step(state,dt,true,up,pitch,rate,pressed,ready,rootSupport==true)
    local eligible=viewOK and state.unlocked and state.active and not state.landing
    if eligible then
        promptLabel=ready.knee and (state.target=="knee" and "SIT DOWN" or "KNEE-KNOCKER") or nil
        promptStandLabel=ready.stand and (state.target=="stand" and "SIT DOWN" or "STAND UP") or nil
        if promptRendered and promptStandLabel then
            for _,action in ipairs(SQUARE_DRIVING) do pcall(native,"PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,action,false) end
        end
    else promptLabel=nil;promptStandLabel=nil;promptRendered=false end
    if state.unlocked and not wasUnlocked then
        vise.log("Squeegeeta wheelie stance: controls unlocked; seated until Circle/B or Square/X")
    elseif pressed and state.target~=wasTarget then
        if wasTarget=="seated" and state.k+state.s<=.06 and rootSupport==true and not poseSent then
            local base=bonePoint(p,"ROOT",f)
            if base then if knock then knock.rootBase=base end;if stand then stand.rootBase=base end end
        end
        vise.log("Squeegeeta wheelie stance: "..pressed.." button -> "..state.target)
    end
    if not state.active and not state.landing then reset(true);return end
    if state.k+state.s<=0 then
        publish(nil)
        state.recoveryLimit=nil
        lastSolved=nil;solveFailAt=nil;lastPoseWeight=0;settledAt=nil;poseReadback=nil;contactFailures=0
        if not probe then clearPose();return end
        if poseMode~="probe" then clearPose() end
        local rows={}
        local q=probe.verifiedAt and 1-(clock-probe.verifiedAt)/.16 or (clock-probe.start)/.13
        q=M.clamp(q,0,1);q=q*q*(3-2*q)
        if not addRootRow(rows,add(probe.base,mul(probe.delta,q)),p,f) then
            stopStanding("ped entity basis unavailable");return
        end
        local ok,err=P.set_many(p,rows,{weight=1,additive=false,ttl=130})
        if not ok then stopStanding(err or "absolute ROOT channel rejected");return end
        poseHandle,poseSent,poseMode=p,true,"probe"
        return
    end
    if not pressed and not didFit and dt<=.055 and gearCheck and clock>=gearCheck and up and not state.landing then
        -- Deliberately separate these native frame reads from the solve.
        local verify=gearVerify
        gearCheck=nil;gearVerify=nil
        pcall(checkGear,p,f,verify)
        local key=tostring(p)..":"..tostring(b)
        if not calibrationLogged and rear and calibrationKey~=key then
            calibrationLogged=true;calibrationKey=key
            calibrationQueue[#calibrationQueue+1]=string.format("SQ wheelie ref sample=%.2f pitch=%.2f rear=%.5f,%.5f,%.5f span=%.5f",rig.samplePitch,pitch,rear[1],rear[2],rear[3],rig.seatSpan or .42)
            local rows={}
            for _,n in ipairs(M.names) do
                local a=rig.ref[n];local x,q=a.p,a.q
                rows[#rows+1]=string.format("%s=%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f",n,x[1],x[2],x[3],q[1],q[2],q[3],q[4])
            end
            local toe=rig.ref.L_Toe0
            if toe then rows[#rows+1]=string.format("L_Toe0=%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f",toe.p[1],toe.p[2],toe.p[3],toe.q[1],toe.q[2],toe.q[3],toe.q[4]) end
            for i=1,#rows,2 do
                calibrationQueue[#calibrationQueue+1]="SQ wheelie ref "..rows[i]..(rows[i+1] and "; "..rows[i+1] or "")
            end
        end

        if watchFit and not watchRejected then
            local actual=bonePoint(p,"Watch_Root",f)
            local wristFrame=boneFrame(p,watchFit.parent,f,false)
            local expected=wristFrame and M.worldof(wristFrame,watchFit.offset).p
            if actual and expected then vise.log(string.format("Squeegeeta wheelie stance: watch relative to live forearm error %.3f m",len(sub(actual,expected)))) end
        end

        return
    end
    if didFit and fitWhilePosed then return end
    -- Compare the evaluated rider to the PREVIOUS published solution.
    -- During partial weight the native clip still contributes to the limbs.
    if lastSolved and lastPoseWeight>=.99 and poseSent and not state.landing then
        local bad=0
        for _,n in ipairs({"L_Hand","R_Hand","R_Foot"}) do
            local actual=bonePoint(p,n,f)
            if actual and len(sub(actual,lastSolved.world[n].p))>.26 then bad=bad+1 end
        end
        -- Correct only a persistent common shift. Never chase a single
        -- moving limb or feed the result back into the calibrated IK pose.
        local foot=bonePoint(p,"R_Foot",f)
        local root=bonePoint(p,"ROOT",f)
        if foot and root and state.k+state.s>.98 then
            local e=sub(lastSolved.world.R_Foot.p,foot)
            local re=sub(lastSolved.world.ROOT.p,root)
            if state.s>.99 then
                local other=bonePoint(p,"L_Foot",f)
                if other then e=mul(add(e,sub(lastSolved.world.L_Foot.p,other)),.5) end
            end
            if len(e)<.075 and len(sub(e,re))<.025 then
                pegBias=add(pegBias,mul(e,1-math.exp(-dt*5)))
                pegBias=mul(pegBias,math.min(1,.035/math.max(len(pegBias),.001)))
            else pegBias=mul(pegBias,math.exp(-dt*8)) end
        end
        if bad>=2 then
            stopStanding("gross contact mismatch; stance released for this lift")
            publish(nil);lastSolved=nil;lastPoseWeight=0
            state.fromK,state.fromS,state.tk,state.ts=0,0,0,0
            return
        end
    end
    local mode="standing"
    local brake=I.pad_connected() and I.pad_axis("LT") or 0
    local result
    local total=state.k+state.s
    local blend=M.clamp(total/.22,0,1)
    local poseWeight=blend*blend*(3-2*blend)
    -- Once a persistent failure has committed to sitting, do not revive
    -- a stale elevated target at full weight on the first good frame.
    if solveFailAt and state.target=="seated" then
        state.recoveryLimit=lastPoseWeight
    elseif state.target~="seated" then state.recoveryLimit=nil end
    if state.recoveryLimit then poseWeight=math.min(poseWeight,state.recoveryLimit) end
    if mode=="standing" then
        local shared={}
        for _,n in ipairs({"ROOT","Pelvis","Spine_Root"}) do shared[n]=boneFrame(p,n,f,false) end
        if shared.ROOT and shared.Pelvis and shared.Spine_Root then
            local motion=clock>=reactiveRetryAt and {pitch=smoothPitch,rate=smoothRate,roll=smoothRoll,bob=bob} or nil
            result=M.solve_styles(rig,shared.ROOT,state.lean,knock,stand,state.k,state.s,pitch,hands,brake,shared,motion)
            if not result and motion then
                -- Keep one bounded solve per callback. Retry the known
                -- contact-fit on the next tick if the movement is out of reach.
                reactiveRetryAt=clock+.18
                return
            end
        end
        if result then
            solveFailAt=nil;lastSolved=result
        elseif lastSolved then
            -- A single bad live steering/clip sample is not a reason to snap
            -- to sitting. Briefly keep the last good contact solve, then
            -- ease the owned rows back into the native clip if it persists.
            solveFailAt=solveFailAt or clock
            local elapsed=clock-solveFailAt
            if elapsed>.10 and state.target~="seated" then state.target="seated" end
            local fade=M.clamp(1-(elapsed-.10)/.35,0,1)
            poseWeight=math.min(poseWeight,lastPoseWeight,fade*fade*(3-2*fade))
            result=lastSolved
        else
            state.target="seated";mode="seated"
        end
    end
    if not result or mode~="standing" then
        clearPose();publish(nil);return
    end
    if poseMode~=mode then clearPose() end
    -- Cached solution remains immutable, even when a transient frame failed.
    local rows={}
    -- One absolute batch. Mixing additive neck rows with absolute body
    -- rows caused severe whole-rig distortion in the live bridge.
    for _,row in ipairs(result.bones) do rows[#rows+1]=row end
    if not addRootRow(rows,add(result.rootTarget,mul(pegBias,total)),p,f) then
        stopStanding("ped entity basis unavailable");return
    end
    local baseCount=#rows
    local wrist=watchRow(result)
    if wrist then rows[#rows+1]=wrist end
    if gearRows then for _,row in ipairs(gearRows) do rows[#rows+1]=row end end
    local opts={weight=poseWeight,additive=false,ttl=130}
    local ok,err
    if #rows>baseCount then
        local called,accepted,detail=pcall(P.set_many,p,rows,opts)
        ok,err=called and accepted,called and detail or accepted
        if not ok then
            while #rows>baseCount do table.remove(rows) end
            gearRows=nil;watchRejected=wrist~=nil
            ok,err=P.set_many(p,rows,opts)
        end
    else ok,err=P.set_many(p,rows,opts) end
    if not ok then fail(err or "pose service rejected batch");return end
    poseHandle,poseSent,poseMode=p,true,mode
    lastPoseWeight=poseWeight
    bridgeWarm=true
    -- Only one refresh after the settled pose's helper check has evaluated.
    if gearRefreshPending=="applied" then
        refreshAttachments(p);gearRefreshPending=false
    elseif gearRefreshPending==true then gearRefreshPending="applied" end
    -- Read the actual rendered joint positions, not just the requested batch.
    -- Allow animation frames to consume a settled pose before checking.
    local settled=not solveFailAt and state.lean>=0.99 and not state.landing and ((state.k==1 and "knee-knocker") or (state.s==1 and "stand-up"))
    if not settled then settledAt=nil;poseReadback=nil;contactFailures=0
    elseif poseReadback~=settled then
        settledAt=settledAt or clock
        if clock-settledAt>=0.16 then
            local actual=bonePoint(p,"Head",f)
            if actual then
                local baseline=result.stockHead or rig.ref.Head.p
                local measured=sub(actual,baseline)
                vise.log(string.format("Squeegeeta wheelie stance readback %s: head target %.2f,%.2f,%.2f m; measured %.2f,%.2f,%.2f m; WORLD vertical target %.2f measured %.2f m at %.1f deg",settled,result.head[1],result.head[2],result.head[3],measured[1],measured[2],measured[3],worldVector(f,result.head)[3],worldVector(f,measured)[3],pitch))
            end
            poseReadback=settled;settledAt=nil;gearCheck=clock;gearVerify=nil
            if settled=="knee-knocker" or settled=="stand-up" then
                local knee,ankle=result.world.L_Calf.p,result.world.L_Foot.p
                local hip,head=result.world.Pelvis.p,result.world.Head.p
                local grip=result.world.R_Hand.p
                vise.log(string.format("Squeegeeta wheelie geometry: ankle above knee %.3f m; hip above knee %.3f m; head above right grip %.3f m",worldVector(f,sub(ankle,knee))[3],worldVector(f,sub(hip,knee))[3],worldVector(f,sub(head,grip))[3]))
                local errors={}
                local worst=0
                for _,n in ipairs({"ROOT","Pelvis","L_Calf","L_Foot","R_Foot","L_Hand","R_Hand"}) do
                    local a=bonePoint(p,n,f)
                    local e=a and len(sub(a,result.world[n].p)) or 999
                    errors[#errors+1]=string.format("%s=%.3f",n,e)
                    worst=math.max(worst,e)
                end
                vise.log("Squeegeeta wheelie stance contact errors (m): "..table.concat(errors,", "))
                if worst>0.12 then
                    contactFailures=contactFailures+1
                    if contactFailures>=3 then
                        state.target="seated";contactFailures=0
                        vise.log("Squeegeeta wheelie stance: persistent rig mismatch; easing to native seated pose")
                        poseReadback=nil;settledAt=nil
                    end
                    -- A single animation/steering frame must not permanently
                    -- cancel this wheelie. Verify persistent disruption.
                    poseReadback=nil;settledAt=clock
                else contactFailures=0 end
            end
        end
    end
    if cameraEnabled then
        -- Publish the same calibrated pose in both camera modes. The
        -- viewport hook is the authoritative first-person driver gate;
        -- the Lua native can disagree during a camera switch. The actual
        -- head readback can also be hidden/culled in FP. Use the verified
        -- FK displacement plus a small positional eye offset in the
        -- direction of the head (never change the horizon/look controls).
        local delta=result.head
        local stockQ=result.stockQ or rig.ref.Head.q
        local eye=mul(unit(v(.055267,.278055,-.000191)),.09)
        if result.world and result.world.Head then
            delta=add(delta,sub(M.rotate(result.world.Head.q,eye),M.rotate(stockQ,eye)))
        end
        if mode=="standing" then delta=mul(delta,poseWeight) end
        local world=worldVector(f,delta)
        local standing=state.s>.96 and not state.landing
        signalStand(standing)
        -- Hold the settled eye offset in a level heading frame. Retain
        -- limited suspension travel without accumulating pitch/roll drift.
        local dir=unit(v(f.y[1],f.y[2],0))
        if standing and dir then
            local right=v(dir[2],-dir[1],0)
            local eyeNow=v(dot(world,right),dot(world,dir),world[3])
            standEye=standEye or eyeNow
            local d=sub(eyeNow,standEye)
            local eyePos=add(standEye,mul(d,math.min(.25,.018/math.max(.001,len(d)))))
            world=add(add(mul(right,eyePos[1]),mul(dir,eyePos[2])),v(0,0,eyePos[3]))
        else standEye=nil end
        publish(world,false)
    else publish(nil) end
end
-- Do not carry a previous session's head displacement into a new ride.
pcall(vise.storage.remove,"sq_wheelie_view")
local R={}
-- Reuse the installed UI kit's native game-frame HUD layer; its vendor tick
-- already draws this, so no extra UI thread, asset pack or game interaction.
function R.bind_ui(UI,menuOpen)
    if not (UI and UI.hud and UI.hints and UI.draw and UI.look) then return end
    if promptHud then return end
    local D,H=UI.draw,UI.look.hints
    promptMenuOpen=menuOpen
    local ok,h=pcall(UI.hud,function()
        promptRendered=false
        if (not promptLabel and not promptStandLabel) or (menuOpen and menuOpen()) then return end
        local x,capY=D.width()-H.right,H.cap_top
        local rows={}
        if promptLabel then rows[#rows+1]={"btn_b",promptLabel} end
        if promptStandLabel then rows[#rows+1]={"btn_x",promptStandLabel} end
        -- XInput/TrueKeys reports the user's DualSense as Xbox. Show the
        -- requested PlayStation face glyphs regardless of that virtual pad.
        local b=H.button
        local ink,white={22,22,25,1},{249,249,249,1}
        local size=D.cap_size(H.cap,"heavy")
        for i=#rows,1,-1 do
            local label=rows[i][2]
            local cy=capY-(#rows-i)*(b+5)
            local y=cy-(H.cap_top-H.button_top)
            D.shape("circle",x-b,y,b,b,ink)
            if rows[i][1]=="btn_b" then
                D.shape("circle",x-b+b*.10,y+b*.10,b*.80,b*.80,white)
                D.shape("circle",x-b+b*.25,y+b*.25,b*.50,b*.50,ink)
            elseif D.rect then
                D.rect(x-b+b*.19,y+b*.19,b*.62,b*.62,white)
                D.rect(x-b+b*.32,y+b*.32,b*.36,b*.36,ink)
            else
                D.text("X",x-b/2,y+b*.15,{size=size,face="heavy",color=white,align="center",capline=true})
            end
            local right=x-b-H.word_gap
            for _,dx in ipairs({-H.outline,H.outline}) do
                for _,dy in ipairs({-H.outline,H.outline}) do
                    D.text(label,right+dx,cy+dy,{size=size,face="heavy",color=ink,align="right",capline=true,tracking=H.tracking})
                end
            end
            D.text(label,right,cy,{size=size,face="heavy",color=white,align="right",capline=true,tracking=H.tracking})
        end
        promptRendered=true
    end)
    if ok and h then promptHud=h;promptReady=true else vise.log("Squeegeeta wheelie stance: contextual HUD unavailable") end
end
function R.tick(...)
    local ok,err=pcall(tick,...)
    if not ok then fail(err) end
end
function R.reset() reset() end
return R
