-- Squeegeeta: native sitting, knee-knocker, stand-up on the back seat and spreader for Twelve O'Clock.
-- Original code; native riding task, vehicle dynamics, and stock camera stay active.
local M=require("wheelie_pose_math")
local N,I=vise.native,vise.input
local P=vise.anim and vise.anim.pose
local v,add,sub,mul,dot,cross,len,unit=M.v,M.add,M.sub,M.mul,M.dot,M.cross,M.length,M.unit
local state=M.new_state()
local ped0,bike0,rig,rear,knock,oldpitch,seatGrip,gripIds
local stand,standJob,standDone,fitTurn,standProfile,fitPulse=nil,nil,false,0,1,0
local spread,spreadJob,spreadDone=nil,nil,false
local lastBikeZ,lastClimb,jolt=nil,nil,0
local life,lifeDt=M.new_life(),0
-- Fitted poses by rider and bike MODEL, and a press made before they are ready.
local proven,wanted={},nil
local rough,waitedFrom=false,nil
local padHeld,rootMisses,grossMisses=false,0,0
-- How often this lift's pose was let go of, and when last seen in first person.
local guard={strikes=0,fpAt=-10,said=false,followed=false}
local smoothPitch,smoothRate,smoothRoll=nil,0,0
local watchFit,watchSampled,watchRejected
local lastSolved,solveFailAt,viewLogged
local lastPoseWeight=0
local pegBias=v(0,0,0)
local lastCamera,lastWrite,clock,poseSent,failed= nil,-10,0,false,false
local lastStandSignal,eyeLevel,camBase,lastBasis=-1,nil,nil,nil
local calm,viewRaw,viewRate=0,nil,nil
local settledView,viewFP=false,false
local lastLevel,levelled,viewTurn,viewTick=0,0,0,false
-- The view is not dropped with everything else when a lift is cut short (a hop, a blip in
-- the readings): it waits a moment for the next one, else it fell to the tank and back.
local viewDue,eyesIn,airFor=nil,0,0
local FITS={"knee","stand","knee","spread"} -- the knee takes the longest to find
-- The seats' real heights by bike, and which modded bike is picked for which
-- ("double=own.cbr600rr,..."), given by the launcher.
local seatsOK,SEATS=pcall(require,"bike_seats")
local picks=""
local function signalStand(active)
    if vise.events and vise.events.emit and (active and clock-lastStandSignal>.15 or not active and lastStandSignal>=0) then
        pcall(vise.events.emit,"sq.wheelie.stand",active)
        lastStandSignal=active and clock or -1
    end
end

local poseHandle,poseMode=nil,nil
local rootSupport,settledAt=nil,nil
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
-- Both boots on the back seat; bikes without one get the stand on the pegs.
local standProfiles={"seat","stand","stand-relaxed"}
local promptLabel,promptStandLabel,promptSpreadLabel,promptHud,poseReadback,promptMenuOpen,promptRendered
local promptReady=false
local promptGateLogged=false
-- What the game does with Circle and Square on a bike. VEHICLE_MELEE is the kick.
-- From Truekeys' dump of the game's own bindings: reload's button (Square, on the
-- user's layout Circle), jump's (Cross, there Square), the default Circle's and
-- Triangle's: VEH_EXIT is jumping off the bike.
-- Menus and the camera stay the game's.
local STANCE_BUTTONS={}
for _,name in ipairs({"VEHICLE_MELEE","VEH_RELOAD","RELOAD","VEH_SMASH_WINDOW","VEH_COUNTER_JACKING","VEHICLE_CALLOUT","VEH_TRANSITION",
    "MELEE_ATTACK","MELEE_ATTACK_LIGHT","MELEE_ATTACK_HEAVY","SHOVE","CONTEXT_X","EMOTE_GREET",
    "VEH_HANDBRAKE","VEH_JUMP","JUMP","VEH_TRAVERSAL","VEH_DROP_PROJECTILE","CONTEXT_A","CONTEXT_ACTION_ALT","EMOTE_COMM",
    "VEH_EXIT","ENTER","VEH_RAPPEL","CONTEXT_Y","IGNITE","LOOT","LOOT2","DYNAMIC_SCENARIO","EMOTE_DANCE","INTERACT_LOCKON_Y","QUICK_SWAP_WEAPON",
    "VEH_DUCK","DUCK","VEH_AUTODRIVE_TOGGLE","VEH_CAR_BOOST","CONTEXT_B","CONTEXT_ACTION","EMOTE_TAUNT","VEH_SELECT_NEXT_WEAPON",
    "VEH_HANDBRAKE_ALT","VEH_PUSHBIKE_REAR_BRAKE",
    -- L1, the clutch: the gun, and the weapon wheel when it is held.
    "VEH_AIM","VEH_CAR_AIM","VEH_TOGGLE_HOLSTER","OPEN_WHEEL_MENU","TOGGLE_HOLSTER","QUICK_EQUIP_ITEM",
    -- R3, the no hander: look behind and what else is on it.
    "LOOK_BEHIND","VEH_LOOK_BEHIND","PING","PING_SP","CINEMATIC_CAM_HOLD","CINEMATIC_CAM_CHANGE_SHOT","FOCUS_CAM_HOLD","CONSUMABLE_INFO_CARD","STUNT_JUMP_CANCEL_CINEMATIC_CAMERA"}) do
    STANCE_BUTTONS[#STANCE_BUTTONS+1]=vise.joaat("INPUT_"..name)
end
local function num(x) return type(x)=="number" and x==x and math.abs(x)<1e7 end
local function native(name,sig,...)
    return N.call(name,sig,...)
end
-- From the moment the wheel is up until it is down again the three buttons belong to
-- the stances, also while the poses are still being fitted. Only the game's ACTIONS
-- are switched off: the pad itself must stay as it is, VISE reads the same one
-- (hiding the buttons in the player hid them from this script too).
guard.fingerButtons={vise.joaat("INPUT_INTERACT_MIDDLE_FINGER"),vise.joaat("INPUT_VEH_ATTACK"),vise.joaat("INPUT_VEH_CAR_ATTACK")}
local function blockButtons()
    if not I.pad_connected() then return end
    for _,action in ipairs(STANCE_BUTTONS) do pcall(native,"PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,action,false) end
    -- R1 is the finger: the game's own animation, its button held for the player while `guard.up`.
    -- The attack on the same button only with empty hands: with the wheel up nobody shoots.
    for i,action in ipairs(guard.fingerButtons) do
        if guard.up and (i==1 or guard.unarmed) then pcall(native,"PAD::SET_CONTROL_VALUE_NEXT_FRAME","i32,u32,f32->b",0,action,1.0)
        else pcall(native,"PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,action,false) end
    end
end
local function stanceButtonDown() return I.pad_connected() and (I.pad_is_down("B") or I.pad_is_down("X") or I.pad_is_down("Y") or I.pad_is_down("RB") or I.pad_is_down("A") or I.pad_is_down("RS") or I.pad_is_down("LB")) end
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
    L_Thigh=65478,L_Calf=55120,L_Foot=45454,L_Toe0=53081,R_Toe0=41273,
    RB_L_Hip=13150,RB_L_Thigh01=49802,RB_L_Thigh02=49803,RB_L_Thigh03=49804,RB_L_ThighRoll=61747,
    RB_R_Hip=15364,RB_R_Thigh01=48266,RB_R_Thigh02=48267,RB_R_Thigh03=48268,RB_R_ThighRoll=58057,BM_Head=15074,OH_Head=27981,Ponytail_Root=16217,Watch_Root=21713,PH_Head=57278,PH_Hat=60761,PH_Hat_loc=37762,R_Thigh=6884,R_Calf=43312,R_Foot=33646}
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
-- The bike's last few places, newest first, and the rider's own spot on it.
local bases,seatSpot={},nil
local function noteBasis(f)
    if bases[1] and len(sub(bases[1].p,f.p))<.002 then bases[1]=f;return end
    table.insert(bases,1,f);bases[4]=nil
end
local function localVector(b,a) return v(dot(a,b.x),dot(a,b.y),dot(a,b.z)) end
local function localPoint(b,a) return localVector(b,sub(a,b.p)) end
local function worldVector(b,a) return add(add(mul(b.x,a[1]),mul(b.y,a[2])),mul(b.z,a[3])) end
-- The place of the bike that the rider is at NOW, should the game have moved one of them and
-- not yet the other. Told by where the rider sits on the bike, learnt at a standstill. (Taken
-- for the cause of the first-person flicker once; the log of December 30 says 0 frames there,
-- the cause was checkHang's.)
local function riderBase(p,at)
    local now,last=bases[1],bases[2]
    at=at or vec("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS","h,v3->v3",p,0,0,0)
    if not (now and last and at) then return now,0 end
    if seatSpot then
        local best,which,off=nil,0,.25
        for i,b in ipairs(bases) do
            local d=len(sub(localPoint(b,at),seatSpot.at))
            if d<off-(i>1 and .03 or 0) then best,which,off=b,i-1,d end
        end
        if best then return best,which end
    end
    return now,0
end
-- At a standstill both are in the same place whatever the view.
local function learnSeat(p,b)
    if seatSpot and seatSpot.ped==p and seatSpot.bike==b and clock-seatSpot.when<2 then return end
    if bases.due and clock<bases.due then return end
    bases.due=clock+.25
    local f=vehicleBasis(b);if not f then return end
    local still=bases.still
    bases.still=f
    if not still or len(sub(still.p,f.p))>.02 then return end
    local at=vec("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS","h,v3->v3",p,0,0,0)
    if not at then return end
    local spot,was=localPoint(f,at),bases.spot
    bases.spot=spot
    if not was or len(sub(was,spot))>.01 then return end -- still getting on
    if not (seatSpot and seatSpot.ped==p and seatSpot.bike==b) then
        vise.log(string.format("Squeegeeta wheelie stance: the rider's spot on the bike %.2f,%.2f,%.2f",spot[1],spot[2],spot[3]))
    end
    seatSpot={at=spot,ped=p,bike=b,when=clock}
end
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
    local rf=riderBase(p) or f
    for _,n in ipairs(M.names) do
        ref[n]=boneFrame(p,n,rf,true)
        if not ref[n] then return nil end
    end
    ref.L_Toe0=boneFrame(p,"L_Toe0",rf,true)
    if riderBase(p)~=rf then return nil end -- moved on in the middle: another try
    local r=M.prepare(ref)
    if not r then return nil end
    local back=vehicleBone(b,findBone(b,{"seat_r","seat_pside_f","seat_dside_r"}),f)
    local front=vehicleBone(b,findBone(b,{"seat_f","seat_dside_f","seat_dside"}),f)
    -- Rear seat anchors in the stock Double T and Sanchez are both ~0.42 m
    -- behind the driver. Unknown/invalid rear anchors mean seated only.
    if not front or (back and (front[2]-back[2]<0.12 or front[2]-back[2]>0.85 or math.abs(front[3]-back[3])>0.45)) then back=nil end
    if back and front then r.seatSpan=front[2]-back[2] end
    local known,name
    if seatsOK and back then
        for _,entry in ipairs(SEATS) do
            if math.abs(entry.rear[1]-back[2])<.003 and math.abs(entry.rear[2]-back[3])<.003 then
                name=(","..picks..","):match("[,]"..entry.bike.."=([%w_%.]+),") or "stock"
                known=entry[name]
            end
        end
    end
    r.shape=M.shape(r.ref,back,known,front)
    vise.log(string.format("Squeegeeta wheelie stance: seats of this bike %s: step %.3f cushion %.3f back seat %.3f tank %.3f,%.3f",
        known and "measured ("..name..")" or "estimated",r.shape.step,r.shape.seat,r.shape.pad,r.shape.tank[1],r.shape.tank[2]))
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
-- The way she rides over the ground, for the view of a pose. The game hangs its camera on
-- the bike, and the nearer the bike is to upright the more a slight lean turns it off the
-- road. The right stick is hers: the view is let go while she looks round, and for a moment after.
local travel,road,roadShare,lookedAt=v(0,0,0),nil,0,-9
local function readRoad(f,before,dt)
    travel=mul(travel,math.exp(-dt/.25))
    if before then
        local went=sub(f.p,before.p)
        if len(went)<4 then travel=add(travel,v(went[1],went[2],0)) end
    end
    if I.pad_connected() and math.abs(I.pad_axis("RX") or 0)>.18 then lookedAt=clock end
    local speed=len(travel)/.25
    local way=speed>.5 and unit(travel) or nil
    if way and dot(way,unit(v(f.y[1],f.y[2],0)) or way)<.5 then way=nil end -- sliding or rolling back
    local want=way and M.clamp((speed-2)/3,0,1) or 0
    if clock-lookedAt<1 then want=0 end
    if way then road=way end
    roadShare=roadShare+(want-roadShare)*(1-math.exp(-dt/(want<roadShare and .12 or .35)))
end
local lastRoad=v(0,0,0)
-- Degrees the first-person look of a pose is lowered: the nose of the bike comes into the
-- bottom of the picture (at 12 only the front tyre did). More standing, where the eyes are
-- higher over it. In the spreader he looks at the dash and the bars, as in the user's tutorial
-- clip: horizon a third from the top. Seated: not at all. The player takes 0 to 45.
local LOOK_DOWN={knee=28,stand=32,spread=20}
local lastDown,lookDown=0,LOOK_DOWN.knee
local function publish(delta,level)
    -- VISE writes its own small atomic store. The renderer gates FP.
    -- 15 Hz while moving, 3 Hz heartbeat even at perfect balance.
    -- An incrementing timestamp ensures a stable pose is still a new
    -- write if the storage service deduplicates identical strings.
    if delta then
        -- After a pause at once: the clothes wait for it.
        if lastCamera and clock-lastWrite<0.065 then return end
        level=M.clamp(level or 0,0,1)
        local along=road and mul(road,roadShare*eyesIn) or v(0,0,0)
        local all=state.k+state.s+state.x
        if all>.01 then lookDown=(LOOK_DOWN.knee*state.k+LOOK_DOWN.stand*state.s+LOOK_DOWN.spread*state.x)/all end
        local down=lookDown*eyesIn
        if lastCamera and math.abs(down-lastDown)<.2 and len(sub(along,lastRoad))<.004 and len(sub(delta,lastCamera))<0.008 and math.abs(level-lastLevel)<.03 and clock-lastWrite<0.30 then return end
        local n=len(delta)
        if n>1.1 then delta=mul(delta,1.1/n) end
        lastWrite=clock
        local ok,accepted=pcall(vise.storage.set,"sq_wheelie_view",string.format("%.5f,%.5f,%.5f,@%d,r%.2f,h%.4f,%.4f,d%.1f",delta[1],delta[2],delta[3],math.floor(clock*1000),level,along[1],along[2],down))
        if ok and accepted~=false then
            lastCamera=delta;lastLevel=level;lastRoad=along;lastDown=down
            if not viewLogged then
                viewLogged=true
                vise.log(string.format("Squeegeeta wheelie view: mailbox published %.3f,%.3f,%.3f m",delta[1],delta[2],delta[3]))
            end
        end
    else
        signalStand(false);eyeLevel=nil;camBase=nil;viewRaw=nil;viewRate=nil
        if not lastCamera then return end
        pcall(vise.storage.remove,"sq_wheelie_view")
        lastCamera=nil;lastWrite=clock
    end
end
-- Nothing to ask of the view while seated. But with a hand or the boot off, his arms, leg and
-- back are ours: unless the player's program hears of that, a loose shirt stays on the game's
-- own rider, sleeves at the grips (the same as in the poses, see clothes.rs).
function guard.hush()
    if rig and not state.landing and (guard.brace>0 or guard.g>0) then
        signalStand(false);eyeLevel=nil;viewRaw=nil;viewRate=nil
        publish(v(0,0,0),0)
    else publish(nil) end
end
-- Where the game's first-person camera sits on the bike. It is NOT at the rider's
-- eyes: about 18 cm behind the seated head, fixed to the bike, so a wheelie turns
-- it down behind the screen. Measured in first person; that spot until then. The
-- camera's place can be a frame old, so it is compared with the bike of both frames.
local function firstPerson()
    local ok,fp=pcall(native,"CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE","->b")
    return ok and fp==true
end
local viewMoved=-9
local function cameraBase(f,before,dt,fp)
    -- Its place on the bike is fixed. While we hold the view elsewhere the game may answer
    -- with OUR place, so what was measured seated stands; a pose first seen from third
    -- person has nothing measured yet and is looked at as before.
    if eyesIn>.01 then viewMoved=clock end
    if not camBase then guard.camTime=0 end
    if clock-viewMoved<.5 and (guard.camTime or 0)>.6 then fp=false end
    local usual=add(rig.ref.Head.p,v(0,-.175,.04))
    camBase=camBase or usual
    if fp then
        local seen,cam=pcall(vec,"CAMERA::GET_GAMEPLAY_CAM_COORD","->v3")
        if seen and cam then
            local best,off=nil,.40
            for _,b in ipairs({f,before or f}) do
                local at=localPoint(b,cam);local d=len(sub(at,usual))
                if d<off then best,off=at,d end
            end
            if best then guard.camTime=(guard.camTime or 0)+dt;camBase=add(camBase,mul(sub(best,camBase),1-math.exp(-dt/(settledView and .8 or .25)))) end
        end
    end
    return camBase
end
-- The rig owns PH_Hat under BM_Head and PH_Hat_loc under PH_Hat.
-- Record their native LOCAL transforms before moving the head. If a native
-- animation leaves an attachment helper in its old position, only restore
-- that measured local relationship, never detach or teleport an accessory.
local gearNames={"BM_Head","PH_Head","PH_Hat","PH_Hat_loc","OH_Head","Ponytail_Root"}
local gearParents={BM_Head="Head",PH_Head="BM_Head",PH_Hat="BM_Head",PH_Hat_loc="PH_Hat",OH_Head="Head",Ponytail_Root="BM_Head"}
local viewOut,limbRows,checkHang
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
local function watchRow(result,p,f)
    if not watchFit or watchRejected then return nil end
    local arm,root=result.world[watchFit.parent],result.world.ROOT
    if guard.off>0 and watchFit.parent=="L_Forearm" then -- the game moves that arm
        local rf=riderBase(p) or f
        local a,r=boneFrame(p,"L_Forearm",rf,false),boneFrame(p,"ROOT",rf,false)
        if a and r then arm,root=a,r end
    end
    local target=M.worldof(arm,watchFit.offset)
    local l=M.localof(root,target)
    return {bone="Watch_Root",pos={x=l.p[1],y=l.p[2],z=l.p[3]},rot={x=l.q[1],y=l.q[2],z=l.q[3],w=l.q[4]}}
end
-- The cloth round the hips (loose shorts most of all) hangs on helper bones that the
-- game sets for ITS riding pose. If they still stand as they did seated once a pose has
-- moved the thighs, they are ours to carry along; if the game moves them, hands off.
local HELPERS={"Hip","Thigh01","Thigh02","Thigh03","ThighRoll"}
local helperRef,helperOwn,helperSide,helperCheck=nil,nil,nil,nil
local function readHelpers(p,f,s)
    local pelvis,thigh=boneFrame(p,"Pelvis",f,false),boneFrame(p,s.."_Thigh",f,false)
    if not pelvis or not thigh then return nil end
    local out={thigh=M.localof(pelvis,thigh).q}
    for _,n in ipairs(HELPERS) do
        local ok,h=pcall(boneFrame,p,"RB_"..s.."_"..n,f,true)
        if ok and h then out[n]=M.localof(thigh,h) end
    end
    return out
end
local function checkHelpers(p,f,s)
    local was=helperRef and helperRef[s];local now=was and readHelpers(p,f,s)
    if not now then return end
    local moved=M.angle(was.thigh,now.thigh)
    local words={}
    for _,n in ipairs(HELPERS) do
        if was[n] and now[n] then
            local d=M.angle(was[n].q,now[n].q)
            local _,bent,twisted=M.follow(s,was.thigh,was[n].q,now.thigh)
            local frozen=moved>20 and d<3 and (math.abs(bent)>.08 or math.abs(twisted)>.08)
            helperOwn=helperOwn or {}
            helperOwn[s..n]=frozen or nil
            words[#words+1]=string.format("%s %.0f deg bend %.2f twist %.2f%s",n,d,bent,twisted,frozen and " (carried)" or "")
        end
    end
    vise.log(string.format("Squeegeeta wheelie stance: %s thigh moved %.0f deg, its helpers: %s",s,moved,#words>0 and table.concat(words,"; ") or "none"))
end
local function helperRows(rows,world)
    if not helperOwn or not helperRef then return end
    for _,s in ipairs({"L","R"}) do
        local was,thigh=helperRef[s],nil
        for _,n in ipairs(HELPERS) do
            if was and helperOwn[s..n] then
                thigh=thigh or M.localof(world.Pelvis,world[s.."_Thigh"]).q
                local q=M.follow(s,was.thigh,was[n].q,thigh)
                rows[#rows+1]={bone="RB_"..s.."_"..n,rot={x=q[1],y=q[2],z=q[3],w=q[4]}}
            end
        end
    end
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
local function modelKey(p,b)
    local ok1,rider=pcall(native,"ENTITY::GET_ENTITY_MODEL","h->u64",p)
    local ok2,bike=pcall(native,"ENTITY::GET_ENTITY_MODEL","h->u64",b)
    return ok1 and ok2 and tostring(rider)..":"..tostring(bike) or nil
end
local function cameraShown() return lastCamera~=nil end
-- X: one hand off the bars, R3: both, seated. `trick`: which, `brace`: the left boot under its peg,
-- `g`: how far the hands are off, `solo` and `one`: standing on one leg, wanted and how far.
function guard.still()
    guard.trick,guard.kind,guard.brace,guard.g,guard.at,guard.neck=nil,nil,0,0,0,nil
    guard.solo,guard.one,guard.swing=false,0,0
    guard.limb,guard.react,guard.rest={},nil,nil
    guard.handLabel,guard.bothLabel=nil,nil
end
guard.still()
local function reset(soft)
    -- The fitted poses describe this kind of rider on this kind of bike: every later
    -- wheelie on it has them at once, in either view, also after a crash or a menu.
    -- A guessed sample (`rough`, first person only) serves until the feet were seen level.
    if rootSupport and balanced and rig and ped0 and N.handle_valid(ped0) and N.handle_valid(bike0) then
        local key=modelKey(ped0,bike0)
        local had=key and proven[key]
        if key and not (rough and had and not had.rough) then proven[key]={rough=rough,rig=rig,rear=rear,knock=knock,stand=stand,spread=spread,gripIds=gripIds,seatGrip=seatGrip,helperRef=helperRef,helperOwn=helperOwn} end
    end
    wanted=nil;rough=false;waitedFrom=nil;guard.up,guard.t,guard.off,guard.label,guard.check=false,0,0,nil,nil;guard.still()
    clearPose()
    if soft and cameraShown() and levelled>.2 then viewDue=viewDue or clock+.4
    else publish(nil);levelled=0;viewDue=nil end
    rig,rear,knock,oldpitch,seatGrip,gripIds=nil,nil,nil,nil,nil,nil
    ped0,bike0=nil,nil
    stand,standJob,standDone,fitTurn,standProfile,fitPulse=nil,nil,false,0,1,0
    spread,spreadJob,spreadDone=nil,nil,false
    lastBikeZ,lastClimb,jolt=nil,nil,0;lastBasis=nil;airFor=0
    life,lifeDt,rootMisses,grossMisses=M.new_life(),0,0,0
    guard.strikes,guard.said=0,false
    smoothPitch,smoothRate,smoothRoll=nil,0,0;watchFit,watchSampled,watchRejected=nil,nil,nil
    lastSolved,solveFailAt,viewLogged=nil,nil,nil;lastPoseWeight=0
    helperRef,helperOwn,helperSide,helperCheck=nil,nil,nil,nil
    fitJob=nil;rootSupport=nil;settledAt=nil;balanced=nil;contactFailures=0;gearLocal=nil;gearRows=nil;gearCheck=nil
    fitIndex,fitRetry,fitRetryAt=1,0,nil
    nextSampleAt=nil;calibrationLogged=nil
    firstFitRig,firstFitRear,firstFitIds,firstFitGrip,firstFitUsed=nil,nil,nil,nil,nil
    promptLabel=nil;promptStandLabel=nil;promptSpreadLabel=nil;poseReadback=nil;promptRendered=false
    state=M.new_state()
end
local function fail(reason)
    balanced=nil;proven={}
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
-- Turning the hips: `ok` once the game was seen to follow, false once it was seen not to.
local hips={mix=0,shown=0,wait=0}
local function addRootRow(bones,target,p,f,turned)
    -- Both of one frame, or the pose lands a frame's travel beside the bike.
    -- Moved in the middle of the four reads: no basis at all, read it again.
    local pedBasis=vehicleBasis(p) or vehicleBasis(p)
    if not pedBasis then return false end
    f=riderBase(p,pedBasis.p) or f
    local t=localPoint(pedBasis,add(f.p,worldVector(f,target)))
    local row={bone="SKEL_ROOT",pos={x=t[1],y=t[2],z=t[3]}}
    if turned then
        local function axis(a) return localVector(pedBasis,worldVector(f,M.rotate(turned,a))) end
        local q=M.qbasis(axis(v(1,0,0)),axis(v(0,1,0)),axis(v(0,0,1)))
        row.rot={x=q[1],y=q[2],z=q[3],w=q[4]}
    end
    bones[#bones+1]=row
    return true
end
-- The bike can move on between two reads of one tick: a frame's travel, 17 cm at a jog
-- and half a metre at speed. Anything compared across that is not a fault of the pose.
local function steady(b,f)
    local at=vec("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS","h,v3->v3",b,0,0,0)
    return at~=nil and len(sub(at,f.p))<.02
end
local function bonePoint(p,n,f)
    local w=vec("PED::GET_PED_BONE_COORDS","h,i32,v3->v3",p,TAG[n],0,0,0)
    return w and localPoint(f,w) or nil
end
-- First person: the game hangs the arms and legs somewhere else on the body than the clip
-- does (it makes up for a body that is not where it seated it): each limb whole, its shape
-- right, 20 to 59 cm off, while hips, spine and head are right. Our rows only turned these joints,
-- so that place stayed. There they get their own place too: the one they have in the body.
local LIMBS={}
for _,s in ipairs({"L_","R_"}) do for _,n in ipairs({"Clavicle","UpperArm","Forearm","Hand","Thigh","Calf","Foot"}) do LIMBS[s..n]=true end end
local ROOTS={"L_Clavicle","R_Clavicle","L_Thigh","R_Thigh"}
-- Seen by the joints themselves whether the game takes it. If they still hang elsewhere,
-- what is missing is added, a few times, and dropped for good if that does not bring them home.
local hang={fix={},tries=0,off=false,at=0}
limbRows=function(rows,result)
    if hang.kind~=state.target then hang.kind,hang.fix,hang.tries,hang.first,hang.done=state.target,{},0,nil,false end
    if not viewFP then return end
    for _,row in ipairs(rows) do
        local n=row.bone:gsub("^SKEL_","")
        if LIMBS[n] then
            local at=rig.loc[n].p
            if hang.fix[n] then at=add(at,hang.fix[n]) end
            row.pos={x=at[1],y=at[2],z=at[3]}
        end
    end
end
checkHang=function(p,b,f)
    if hang.off or hang.done or not viewFP or clock<hang.at then return end
    hang.at=clock+.2
    local rf=riderBase(p) or f
    local off,worst,words={},0,{}
    for _,n in ipairs(ROOTS) do
        local parent,joint=boneFrame(p,M.parent[n],rf,false),bonePoint(p,n,rf)
        if not (parent and joint) then return end
        off[n]=sub(M.localof(parent,{p=joint,q=parent.q}).p,rig.loc[n].p)
        worst=math.max(worst,len(off[n]))
        words[#words+1]=string.format("%s %.3f,%.3f,%.3f",n,off[n][1],off[n][2],off[n][3])
    end
    if not steady(b,f) or riderBase(p)~=rf then return end -- moved on in the middle
    local good=worst<.05
    if hang.good~=good or not good then
        vise.log(string.format("Squeegeeta wheelie stance: first person, joints off their place on the body by %s (%s)",table.concat(words," | "),
            good and "good" or "correction "..hang.tries))
    end
    hang.good=good
    if good then hang.at=clock+1.5;return end
    hang.first=hang.first or worst
    hang.tries=hang.tries+1
    if hang.tries>8 then
        if worst>hang.first*.5 then hang.fix={};hang.off=true;vise.log("Squeegeeta wheelie stance: the game does not take the joints' place; correction dropped") end
        hang.done=true;return
    end
    for n,e in pairs(off) do hang.fix[n]=sub(hang.fix[n] or v(0,0,0),mul(e,.6)) end
end
local function together(errors) -- every error the same way and as far: the bike moved, not a limb
    local mean=v(0,0,0)
    for _,e in ipairs(errors) do mean=add(mean,mul(e,1/#errors)) end
    for _,e in ipairs(errors) do if len(sub(e,mean))>.05 then return false end end
    return #errors>1
end
-- Sat down at once, but the fitted poses and the buttons stay: one bad moment (the view
-- switched in the middle of a pose) used to take all of it away for good.
local function letGo(reason)
    clearPose()
    guard.up,guard.t,guard.off=false,0,0;guard.still()
    wanted=nil;settledAt=nil;poseReadback=nil;contactFailures=0
    state.standing=false;state.k=0;state.s=0;state.x=0;state.legs=nil;state.target="seated"
    vise.log("Squeegeeta wheelie stance: "..reason.."; seated, the buttons stay")
end
local function stopStanding(reason)
    clearPose()
    local key=ped0 and N.handle_valid(ped0) and N.handle_valid(bike0) and modelKey(ped0,bike0)
    if key then proven[key]=nil end
    rootSupport=false;wanted=nil;knock=nil;fitJob=nil;stand=nil;standJob=nil;standDone=true;spread=nil;spreadJob=nil;spreadDone=true;rear=nil;settledAt=nil
    guard.up,guard.t,guard.off,guard.label=false,0,0,nil;guard.still()
    state.unlocked=false;state.standing=false;state.k=0;state.s=0;state.x=0;state.legs=nil;state.target="seated";contactFailures=0
    promptLabel=nil;promptStandLabel=nil;promptSpreadLabel=nil;promptRendered=false
    vise.log("Squeegeeta wheelie stance: "..reason.."; stock seated body retained")
end
-- Through the rider's eyes, first person only (the view hook decides), and only as far as
-- a pose is taken: seated the view stays where the game has it, just level, so that
-- standing up or kneeling is seen to rise over the screen. It is the way from where the game's camera sits to the
-- rider's EYES, as solved or as the game seats them: the head bone is at the base of the
-- skull. The hook holds the horizon and keeps the look on the road by the same share.
viewOut=function(f,before,dt,head)
    local eye=add(head.p,M.rotate(head.q,add(mul(unit(v(.055267,.278055,-.000191)),.12),v(.09,0,0))))
    local seat=cameraBase(f,before,dt,viewFP)
    -- Bike origin, but level and turned with the road only: the eyes stay plumb
    -- while the bike turns under them.
    local way=unit(v(f.y[1],f.y[2],0)) or v(0,1,0)
    local across=v(way[2],-way[1],0)
    local w=worldVector(f,eye)
    -- Near balance the nose stands up in front of the face: look over it, more so the
    -- lower the head is (its edge was 12 degrees over the horizon at 75).
    local low=M.clamp(1-state.s-state.k*.25,0,1)
    local lift=.05+(.05+.17*low)*M.clamp((smoothPitch-(state.k+state.s+state.x>0 and 50 or 30))/25,0,1)
    -- In the spreader there is no looking over it, for a real one either: the tank, the bars
    -- and his own legs from where his eyes are, the road over the top of them.
    lift=lift*(1-M.clamp(state.x,0,1))
    local level=v(dot(w,across),dot(w,way),w[3]+lift)
    -- Quick while she moves into a pose, slow once she is in it.
    settledView=state.k==1 or state.s==1 or state.x==1
    local tau=settledView and .42 or .10
    eyeLevel=eyeLevel and add(eyeLevel,mul(sub(level,eyeLevel),1-math.exp(-dt/tau))) or level
    local want=add(add(mul(across,eyeLevel[1]),mul(way,eyeLevel[2])),v(0,0,eyeLevel[3]))
    viewDue=nil
    local posed=M.clamp(state.k+state.s+state.x,0,1);posed=posed*posed*(3-2*posed)
    -- Switched to in the middle of a pose: up there at once.
    eyesIn=viewFP and guard.seen and eyesIn+(posed-eyesIn)*(1-math.exp(-dt/(posed<eyesIn and .16 or .10))) or posed
    guard.seen=viewFP
    local raw=sub(want,worldVector(f,seat))
    -- The view shows this up to a fifth of a second later, and the game's camera
    -- swings with the bike meanwhile: send where it will be needed then.
    if viewRaw then
        local speed=mul(sub(raw,viewRaw),1/math.max(dt,.008))
        local n=len(speed);if n>1.5 then speed=mul(speed,1.5/n) end
        viewRate=viewRate and add(viewRate,mul(sub(speed,viewRate),1-math.exp(-dt/.10))) or v(0,0,0)
    end
    viewRaw=raw
    signalStand(state.k+state.s+state.x>.5 and not state.landing)
    publish(mul(viewRate and add(raw,mul(viewRate,.13)) or raw,levelled*eyesIn),levelled)
end
local function tick(dt,b,kind,enabled,uiOpen,assistUp,cameraEnabled,targetPitch)
    clock=clock+M.clamp(type(dt)=="number" and dt or 0.016,0,0.1)
    dt=M.clamp(type(dt)=="number" and dt or 0.016,0,0.1)
    if failed then return end
    if viewDue and clock>viewDue then viewDue=nil;levelled=0;publish(nil) end
    -- A button still down as the wheel lands would reach the game as a fresh press.
    if padHeld and not state.active then
        if stanceButtonDown() then blockButtons() else padHeld=false end
    end
    if #calibrationQueue>0 then vise.log(table.remove(calibrationQueue,1)) end
    if not enabled or uiOpen or not b or (kind~="street" and kind~="dirt") then if rig or state.active then reset() end; blockedBike=nil;return end
    -- The FK bridge is lazily installed on the first set_many call. An
    -- additive identity on the grounded rider is invisible, expires quickly
    -- and initializes it BEFORE the first assisted lift.
    if not assistUp and not state.active and not blockedBike then
        if not bases.due or clock>=bases.due then
            local rider=native("PLAYER::PLAYER_PED_ID","->h")
            if rider and native("VEHICLE::GET_DRIVER_OF_VEHICLE","h->h",b)==rider then learnSeat(rider,b) end
        end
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
    if not canUse(p,b) then if rig or state.active then reset() end;return end
    if ped0 and (p~=ped0 or b~=bike0) then reset() end
    local fw=vec("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",b)
    if not fw then reset(true);return end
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
        -- A hop off a kerb or a crest is part of the wheelie; a jump is not.
        if native("ENTITY::IS_ENTITY_IN_AIR","h->b",b)==true then
            airFor=airFor+dt
            if airFor>.9 or not state.active then reset(true);return end
            up=true
        else airFor=0 end
    end
    -- Respect vendor cancellation even at a high pitch. M.step debounces brief gaps.
    if not assistUp and airFor==0 then up=false end
    if not state.active and not (assistUp and up and pitch>=15) then return end
    if pitch>89 then reset(true);return end
    blockButtons();padHeld=true
    local pad=I.pad_connected()
    local uiAvailable=promptReady and (not promptMenuOpen or not promptMenuOpen())
    do
        -- Just-pressed lasts one tick: read it before anything below returns early.
        local circle=pad and I.pad_just_pressed("B")
        local square=pad and I.pad_just_pressed("X")
        local triangle=pad and I.pad_just_pressed("Y")
        if (circle and 1 or 0)+(square and 1 or 0)+(triangle and 1 or 0)==1 and uiAvailable and not state.landing and gameplayPrompt() then
            -- (On his feet Circle will be the staggered stand, with the knee from there; until then the knee.)
            wanted={kind=circle and "knee" or square and "stand" or "spread",at=clock}
        end
        local cross,stick=pad and I.pad_just_pressed("A"),pad and I.pad_just_pressed("RS")
        if stick and state.target=="stand" then
            -- On his feet, R3 is the one leg; it puts the foot back too.
            stick=false
            if uiAvailable and state.unlocked and not state.landing and gameplayPrompt() then
                guard.solo=not guard.solo
                vise.log("Squeegeeta wheelie stance: flamingo "..(guard.solo and "on" or "off"))
            end
        end
        if (cross or stick) and uiAvailable and rig and state.unlocked and not state.landing and state.target~="spread" and gameplayPrompt() then
            local kind=cross and "one" or state.target=="seated" and state.k+state.s+state.x<=0 and "none" or nil
            if kind or guard.trick then
                guard.trick=guard.trick==nil and kind or nil
                guard.up=false
                vise.log("Squeegeeta wheelie stance: "..(guard.trick=="one" and "one hander" or guard.trick=="none" and "no hander" or "hands back"))
            end
        end
        if pad and I.pad_just_pressed("RB") and uiAvailable and state.unlocked and not state.landing and state.target~="spread" and gameplayPrompt() then
            guard.up=not guard.up;guard.trick=nil
            local ok,armed=pcall(native,"WEAPON::IS_PED_ARMED","h,i32->b",p,7)
            guard.unarmed=ok and armed==false
            guard.check=guard.up and clock+.8 or nil
            vise.log("Squeegeeta wheelie stance: finger "..(guard.up and "up" or "down")..(guard.unarmed and "" or ", armed"))
        end
        if state.landing or state.target=="spread" then guard.up=false;guard.trick=nil end
        if state.landing or state.target~="stand" or wanted then guard.solo=false end
        local seated=state.target=="seated" and state.k+state.s+state.x<=0
        -- Off the seat and back on it with both hands and both boots where they belong.
        if wanted and seated or not seated and state.target=="seated" then guard.trick=nil end
        local quick=wanted and 1.7 or 1
        if guard.trick then
            if guard.g<=0 then guard.kind=guard.trick;guard.at=0;guard.limb={body=guard.limb.body,lift=guard.limb.lift} end
            -- Seated he hooks the boot under the peg first; on his knee or feet nothing has to hold him.
            if seated then guard.brace=math.min(1,guard.brace+dt/.62) end
            if guard.kind==guard.trick and (not seated or guard.brace>=1) then guard.g=math.min(1,guard.g+dt/.52) else guard.g=math.max(0,guard.g-dt/.52) end
        else
            guard.g=math.max(0,guard.g-dt*quick/.62)
            if guard.g<=0 then guard.brace=math.max(0,guard.brace-dt*quick/.55) end
        end
        if not seated then guard.brace=0 end
        if guard.g>0 then guard.at=guard.at+dt else guard.kind=nil end
        guard.one=M.clamp(guard.one+(guard.solo and state.s>.98 and dt or -dt)/.36,0,1)
        guard.swing=guard.one>0 and guard.swing+dt or 0
        guard.t=M.clamp((guard.t or 0)+(guard.up and dt or -dt)/.34,0,1)
        guard.off=guard.t*guard.t*(3-2*guard.t)
    end
    local f=vehicleBasis(b)
    if not f then reset(true);return end
    -- What the road just did to the bike: the change of its climb, for M.live.
    if lastBikeZ then
        local climb=M.clamp((f.p[3]-lastBikeZ)/math.max(dt,.008),-6,6)
        if lastClimb then jolt=jolt+climb-lastClimb end
        lastClimb=climb
    end
    lastBikeZ=f.p[3];lifeDt=lifeDt+dt
    local basisBefore=lastBasis;lastBasis=f
    if seatSpot and (seatSpot.ped~=p or seatSpot.bike~=b) then seatSpot=nil end
    noteBasis(f)
    readRoad(f,basisBefore,dt)
    if not seatSpot and basisBefore and len(sub(basisBefore.p,f.p))<.01 then
        local at=vec("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS","h,v3->v3",p,0,0,0)
        if at then seatSpot={at=localPoint(f,at),ped=p,bike=b,when=clock} end
    end
    -- Damped pitch and roll from the live bike basis, not a looping pose
    -- animation. Rate drives compliant upper-body lag; pose movement
    -- fades in with the style blend.
    local alpha=1-math.exp(-dt*7)
    smoothPitch=smoothPitch and smoothPitch+(pitch-smoothPitch)*alpha or pitch
    smoothRate=smoothRate+(M.clamp(rate,-70,70)-smoothRate)*alpha
    local roll=math.deg(math.asin(M.clamp(f.x[3],-1,1)))
    smoothRoll=smoothRoll+(roll-smoothRoll)*alpha
    -- Up fast, down with the wheel.
    local hold=cameraEnabled and up and pitch>=11 and not state.landing and 1 or 0
    levelled=levelled+(hold-levelled)*(1-math.exp(-dt/(hold==1 and .09 or .16)))
    if levelled<.004 then levelled=0 end
    if cameraEnabled and state.k+state.s+state.x<=0 and rig and rig.ref then
        viewFP=firstPerson()
        -- Not in the same tick as a piece of fitting: each is a good part of the budget.
        viewTurn=(viewTurn+1)%3
        local fitting=balanced and not state.landing and rootSupport~=false and not ((knock or fitRetryAt or not rear) and (stand or standDone) and (spread or spreadDone))
        viewTick=fitting and viewTurn==0
        local rising=viewFP and levelled>0 and eyesIn>.01
        local head=rising and (viewTick or not fitting) and boneFrame(p,"Head",riderBase(p) or f,false)
        if viewFP and levelled>0 and not rising then
            eyesIn=0;guard.seen=true;eyeLevel=nil;viewRaw=nil;viewRate=nil
            viewDue=nil;cameraBase(f,basisBefore,dt,true);signalStand(false)
            publish(v(0,0,0),levelled)
        elseif head then viewOut(f,basisBefore,fitting and dt*3 or dt,head) elseif not (viewFP and fitting) then guard.hush() end
        viewTick=viewTick and head~=nil
    elseif cameraEnabled and not (rig and rig.ref) and levelled>0 and not viewDue and firstPerson() then
        eyesIn=0
        publish(v(0,0,0),levelled) -- not measured yet: the horizon at least
    end
    if not rig then
        ped0,bike0=p,b
        -- No expensive skeletal native reads on the first lift frame.
        rig={samplePitch=pitch}
        local key=modelKey(p,b);local had=key and proven[key]
        if had and had.rough and not firstPerson() then had=nil end
        if had and native("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",b)==0 then
            rig,rear,knock,stand,spread,gripIds,seatGrip=had.rig,had.rear,had.knock,had.stand,had.spread,had.gripIds,had.seatGrip
            balanced,rootSupport,rough=true,true,had.rough
            helperRef,helperOwn=had.helperRef,had.helperOwn
            standDone,spreadDone=stand~=nil,spread~=nil
            vise.log("Squeegeeta wheelie stance: this rider and bike are known; no new measurement")
        end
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
    if fitRetryAt and clock>=fitRetryAt and math.abs(pitch-(rig.samplePitch or pitch))>=8 and fitRetry<2 and not state.landing and up and state.target=="seated" and state.k+state.s+state.x==0 then
        balanced=false;fitIndex=1;fitRetry=fitRetry+1;fitRetryAt=nil;fitJob=nil;stand=nil;standJob=nil;standDone=false;standProfile=1;spread=nil;spreadJob=nil;spreadDone=false
    end
    if not balanced and up and not state.landing and (not nextSampleAt or clock>=nextSampleAt) and state.time>=0.45 and (pitch>=42 or (state.time>=1.1 and pitch>=35) or (state.time>=1.7 and pitch>=27)) then
        -- A launch with one leg still dropping to the road creates a false
        -- peg anchor for the entire lift. Compare in bike space (roll safe).
        local rf=riderBase(p) or f
        local left,right=bonePoint(p,"L_Foot",rf),bonePoint(p,"R_Foot",rf)
        local even=left and right and math.abs(left[3]-right[3])<=.09
        -- In first person the game never holds the feet level: waiting for that hid the
        -- poses until the view was changed. Give a launching leg time to come up, then
        -- take the higher boot as the one on its peg and mirror it to the other side.
        waitedFrom=waitedFrom or clock
        local patience=firstPerson() and .35 or 1.6
        if not even and not (left and right and clock-waitedFrom>=patience) then
            if not nextSampleAt then vise.log(string.format("Squeegeeta wheelie stance: waiting for level rider pegs (left %.2f right %.2f)",left and left[3] or -9,right and right[3] or -9)) end
            nextSampleAt=clock+.12
            state=M.step(state,dt,true,up,pitch,rate,false,false)
            return
        end
        local fresh,back,ids,gs=sample(p,b,f)
        rough=not even
        if fresh and not even then
            local made=M.mirror_leg(fresh.ref,left[3]>right[3] and "L" or "R")
            local again=made and M.prepare(made)
            if again then again.seatSpan,again.shape=fresh.seatSpan,fresh.shape end
            fresh=again
            vise.log(string.format("Squeegeeta wheelie stance: feet at left %.2f,%.2f right %.2f,%.2f; lower leg mirrored: %s",left[2],left[3],right[2],right[3],tostring(fresh~=nil)))
        end
        balanced=false
        if fresh then
                fresh.samplePitch=pitch
                rig,rear,gripIds,seatGrip=fresh,back,ids,gs
                if not firstFitRig then firstFitRig,firstFitRear,firstFitIds,firstFitGrip=rig,rear,gripIds,seatGrip end
                balanced=true;nextSampleAt=nil;rootSupport=true
                vise.log("Squeegeeta wheelie stance: reference refreshed at wheel-up pitch "..string.format("%.1f",pitch))
        end
        if not balanced then nextSampleAt=clock+.4 end
        state=M.step(state,dt,true,up,pitch,rate,false,false)
        return
    end
    if balanced and not watchSampled and state.k+state.s+state.x==0 then
        watchSampled=true
        local ok,w=pcall(sampleWatch,p,f)
        watchFit=ok and w or nil
        if not helperRef then helperSide="L" end
        state=M.step(state,dt,true,up,pitch,rate,false,false)
        return
    end
    if balanced and helperSide and state.k+state.s+state.x==0 and not state.landing then
        -- One leg a tick, seated as the game has it, before the first pose.
        helperRef=helperRef or {};helperRef[helperSide]=readHelpers(p,f,helperSide)
        helperSide=helperSide=="L" and "R" or nil
        state=M.step(state,dt,true,up,pitch,rate,false,false)
        return
    end
    local hands=getHands(b,f)
    if balanced and rig and guard.g<=0 and guard.off<=0 and not (fitJob or standJob or spreadJob) then guard.readFinger(p,f) end
    if hands and guard.g>0 and guard.kind then
        -- One hand leaves after the other, and is back before it.
        local gs={}
        for s,late in pairs({L=0,R=guard.kind=="none" and .30 or 0}) do local e=M.clamp((guard.g-late)/(1-.30*(guard.kind=="none" and 1 or 0)),0,1);gs[s]=e*e*(3-2*e) end
        -- A copy: the fits keep the hands on the grips.
        hands={L=hands.L,R=hands.R,g=gs.L,gs=gs,free={}}
        if guard.kind=="none" then for _,s in ipairs({"L","R"}) do hands.free[s]=M.combo(rig,s,"none"..s,guard.at,guard.limb,dt) end
        else hands.free.L=M.combo(rig,"L",state.s>.5 and "stand" or "sit",guard.at,guard.limb,dt) end
    end
    if hands and hands.free then guard.sendFingers(p,hands) end
    if hands and rig then
        -- The leg, and what his back and shoulders do about it all.
        if guard.one>0 then guard.leg=M.swing(guard.swing,guard.limb,dt);guard.leg.w=guard.one*guard.one*(3-2*guard.one)*M.clamp(state.s,0,1)
        else guard.leg,guard.limb.leg1,guard.limb.leg2=nil,nil,nil end
        local busy=guard.g>0 or guard.one>0
        if busy then guard.quiet=0 else guard.quiet=(guard.quiet or 9)+dt end
        if guard.quiet<1.5 then
            -- On his feet the hand that holds on has only so much arm left, less with the wheel lower: with the whole
            -- lean it no longer reached, the pose had no solution and he sat down.
            local posed=state.k+state.s+state.x>0
            local room=(firstPerson() and .3 or 1)*(posed and .4+.6*M.clamp((pitch-60)/8,0,1) or 1)
            local re=M.react(rig,guard.limb,hands.free,hands.gs,guard.leg,dt,room)
            if posed and solveFailAt then guard.give=math.max(0,(guard.give or 1)-8*dt) elseif guard.g<=0 then guard.give=1 end
            local give=posed and guard.give or 1
            if give<1 then for n,x in pairs(re) do re[n]=x*give end end
            guard.react=re
            if state.k+state.s+state.x>0 then hands={L=hands.L,R=hands.R,g=hands.g,gs=hands.gs,free=hands.free,lift=guard.react} end
        else guard.react,guard.limb.body,guard.limb.lift=nil,nil,nil end
    end
    if guard.check and clock>=guard.check and f then
        -- Once a press, for the log: does the game take the button, and where is the hand?
        guard.check=nil
        local ok,down=pcall(native,"PAD::IS_CONTROL_PRESSED","i32,u32->b",0,guard.fingerButtons[1])
        local hand,chest=bonePoint(p,"L_Hand",riderBase(p) or f),bonePoint(p,"L_UpperArm",riderBase(p) or f)
        local d=hand and chest and sub(hand,chest) or v(0,0,0)
        vise.log(string.format("Squeegeeta wheelie stance: finger button held: %s; left hand from the shoulder %.2f,%.2f,%.2f m, from its grip %.2f m, %s",
            tostring(ok and down),d[1],d[2],d[3],hand and hands and len(sub(hand,hands.L.p)) or -1,state.target))
    end
    local kneePending=balanced and not knock and rear and not state.landing and not fitRetryAt and rootSupport~=false
    local standPending=balanced and not stand and not standDone and not state.landing and rootSupport~=false
    local spreadPending=balanced and not spread and not spreadDone and not state.landing and rootSupport~=false
    if viewTick then viewTick=false;kneePending,standPending,spreadPending=false,false,false end
    fitPulse=(fitPulse or 0)+1
    local fitWhilePosed=state.k+state.s+state.x>0
    local didFit=false
    -- Continue the missing stand fit even if the knee button was picked
    -- first. One fitting item every fourth posed frame; never run two
    -- expensive full-body solves in one posed callback.
    -- The next one after the last that had its turn. A count to three kept step with the
    -- view's own count to three: in first person one pose lost every single turn.
    local waiting,turn,slot={knee=kneePending,stand=standPending,spread=spreadPending},nil,nil
    for i=1,4 do local at=(fitTurn+i-1)%4+1;if not turn and waiting[FITS[at]] then turn,slot=FITS[at],at end end
    if turn=="spread" and (not fitWhilePosed or (fitPulse%3==0 and dt<=.055)) then
        didFit=true;fitTurn=slot
        if native("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",b)~=0 then spreadDone=true
        elseif not spreadJob then
            spreadJob=M.begin_fit(rig,rear,designPitch,{L=hands and hands.L,R=hands and hands.R},"spread")
            if not spreadJob or #spreadJob.candidates==0 then spreadJob=nil;spreadDone=true;vise.log("Squeegeeta wheelie stance: no spreader on this bike") end
        else
            local done,k=M.advance_fit(spreadJob,1)
            if done or spreadJob.work>=60 then
                spread=done and k or nil;spreadJob=nil;spreadDone=true
                vise.log("Squeegeeta wheelie stance: spreader "..(spread and "selected" or "out of reach on this bike"))
            end
        end
    elseif turn=="stand" and (not fitWhilePosed or (fitPulse%3==0 and dt<=.055)) then
        didFit=true;fitTurn=slot
        local passenger=native("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",b)
        if passenger~=0 then standDone=true
        elseif not standJob then
            local profile=standProfiles[standProfile]
            standJob=M.begin_fit(rig,rear,designPitch,{L=hands and hands.L,R=hands and hands.R},profile)
            if not standJob or #standJob.candidates==0 then
                standJob=nil;standProfile=standProfile+1;standDone=standProfile>#standProfiles
            end
        else
            local done,k=M.advance_fit(standJob,1)
            if done and k then
                stand=k;standJob=nil;standDone=true
                vise.log(string.format("Squeegeeta wheelie stance: selected stand (%s); vertical head +%.2f m hip +%.2f m",stand.kind=="seat" and "back seat" or "pegs",stand.headLift,stand.hipLift))
            elseif done or (standJob.work>=(standJob.profile=="stand" and 12 or 48) and not standJob.validation) then
                vise.log("Squeegeeta wheelie stance: "..standJob.profile.." fit exhausted; trying the next")
                standJob=nil;standProfile=standProfile+1;standDone=standProfile>#standProfiles
            end
        end
    elseif turn=="knee" and (not fitWhilePosed or (fitPulse%3==0 and dt<=.055)) then
        didFit=true;fitTurn=slot
        -- Try the raised target, then the original proven fit, then a
        -- middle seat position if the first two fail. All are real limb IK, not
        -- forced poses. One work item per frame; don't spend the entire
        -- wheelie searching an unachievable preferred target.
        local passenger=native("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",b)
        if type(passenger)=="number" and passenger==0 then
            local profile=fitProfiles[fitIndex]
            if not profile then
                if not fitWhilePosed and not firstFitUsed and firstFitRig and firstFitRear and firstFitRig~=rig then
                    -- A later stock animation can itself be a poor IK
                    -- reference. Retain the first full wheel-up sample and
                    -- try its previously supported legacy geometry once.
                    firstFitUsed=true
                    rig,rear,gripIds,seatGrip=firstFitRig,firstFitRear,firstFitIds,firstFitGrip
                    fitIndex=2;stand=nil;standJob=nil;standDone=false;standProfile=1;spread=nil;spreadJob=nil;spreadDone=false
                    vise.log("Squeegeeta wheelie stance: refreshed fit failed; trying original lift sample")
                else
                    fitRetryAt=clock+.5
                    vise.log("Squeegeeta wheelie stance: all seat profiles exhausted; will retry on a changed riding clip")
                end
            elseif not fitJob then
                local angle=profile=="legacy" and math.max(rig.samplePitch or pitch,55) or designPitch
                fitJob=M.begin_fit(rig,rear,angle,{L=hands and hands.L,R=hands and hands.R},profile)
                if not fitJob or #fitJob.candidates==0 then
                    vise.log("Squeegeeta wheelie stance: fit "..profile.." no geometric candidates; trying next")
                    fitJob=nil;fitIndex=fitIndex+1
                else
                    vise.log(string.format("Squeegeeta wheelie stance: fit %s at %.1f degrees: %d candidates",profile,angle,#fitJob.candidates))
                end
            else
                local done,k=M.advance_fit(fitJob,1)
                local cap=profile=="height" and 48 or 100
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
    local viewOK=pad and uiAvailable and up and pitch>=12 and gameplayPrompt()
    local ready={knee=knock~=nil and rootSupport~=false,stand=stand~=nil and rootSupport~=false,spread=spread~=nil and rootSupport~=false}
    local pressed=nil
    if wanted and (clock-wanted.at>2.5 or state.landing) then wanted=nil end
    if wanted and viewOK and guard.brace<=0 and guard.one<=0 and (guard.g<=0 or state.k+state.s+state.x>0) and state.active and state.time>=M.UNLOCK and ready[wanted.kind] then pressed,wanted=wanted.kind,nil end
    local wasTarget,wasUnlocked=state.target,state.unlocked
    state=M.step(state,dt,true,up,pitch,rate,pressed,ready,true)
    local eligible=viewOK and state.unlocked and state.active and not state.landing
    if eligible then
        promptLabel=ready.knee and (state.target=="knee" and "SIT DOWN" or "KNEE-KNOCKER") or nil
        promptStandLabel=ready.stand and (state.target=="stand" and "SIT DOWN" or "STAND UP") or nil
        promptSpreadLabel=ready.spread and (state.target=="spread" and "SIT DOWN" or "SPREADER") or nil
    else promptLabel=nil;promptStandLabel=nil;promptSpreadLabel=nil;promptRendered=false end
    -- L1 held: the clutch. The player's program opens the bike's own (clutch.rs); the assist gets a
    -- steady gas instead of the revs, so that neither a blip nor letting go moves the front.
    guard.revLabel=eligible and state.target~="spread" and "REV BOMB" or nil
    guard.squeezed=guard.revLabel~=nil and I.pad_is_down("LB") and not (I.pad_is_down("DPAD_UP") or I.pad_is_down("DPAD_DOWN") or I.pad_is_down("DPAD_LEFT") or I.pad_is_down("DPAD_RIGHT"))
    guard.label=eligible and rig and state.target~="spread" and (guard.up and "HAND DOWN" or "FLIP OFF") or nil
    guard.handLabel=guard.label and (guard.trick and "GRAB THE BARS" or "ONE HANDER") or nil
    guard.bothLabel=guard.label and not guard.trick and state.target=="seated" and "NO HANDER" or nil
    if guard.label and state.target=="stand" then guard.bothLabel=guard.solo and "FOOT DOWN" or "FLAMINGO" end
    if state.unlocked and not wasUnlocked then
        vise.log("Squeegeeta wheelie stance: controls unlocked; seated until Circle, Square or Triangle")
    elseif pressed and state.target~=wasTarget then
        if wasTarget=="seated" and state.k+state.s+state.x<=.06 and not poseSent then
            local base=bonePoint(p,"ROOT",riderBase(p) or f)
            if base then for _,pose in pairs({knee=knock,stand=stand,spread=spread}) do pose.rootBase=base end end
            -- And how the game holds the head just now: a pose starts from there and ends there.
            local seen=boneFrame(p,"Head",riderBase(p) or f,false)
            guard.head=seen and {q=seen.q,pitch=pitch} or guard.head
            life,lifeDt,jolt=M.new_life(),dt,0
        end
        vise.log("Squeegeeta wheelie stance: "..pressed.." button -> "..state.target)
    end
    if not state.active and not state.landing then reset(true);return end
    if state.k+state.s+state.x<=0 then
        if not cameraEnabled then guard.hush() end
        state.recoveryLimit=nil
        lastSolved=nil;solveFailAt=nil;lastPoseWeight=0;settledAt=nil;poseReadback=nil;contactFailures=0
        if (guard.brace>0 or guard.g>0) and rig and not state.landing then guard.sendSeated(p,f,hands,pitch)
        else guard.neck,guard.rest=nil,nil;clearPose() end
        return
    end
    if not pressed and not didFit and dt<=.055 and gearCheck and clock>=gearCheck and up and not state.landing then
        -- Deliberately separate these native frame reads from the solve.
        local verify=gearVerify
        gearCheck=nil;gearVerify=nil
        if helperRef and not helperOwn and state.k==0 then
            -- The knee pose bends the hips about as much as sitting: nothing to see there.
            helperOwn={};helperCheck="L"
        end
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
    if didFit then return end -- a fit and a pose together are too much for one tick
    if helperCheck and state.s+state.x>.99 and not pressed then
        local s=helperCheck;helperCheck=s=="L" and "R" or nil
        pcall(checkHelpers,p,f,s)
        return
    end
    -- Compare the evaluated rider to the PREVIOUS published solution.
    -- During partial weight the native clip still contributes to the limbs.
    if lastSolved and lastPoseWeight>=.99 and poseSent and not state.landing then
        local bad,errors=0,{}
        local rf=riderBase(p) or f
        for _,n in ipairs({"L_Hand","R_Hand","R_Foot"}) do
            local actual=not (n=="R_Foot" and guard.one>0) and not (n=="L_Hand" and guard.off>0 or n:find("_Hand") and guard.g>0) and bonePoint(p,n,rf)
            if actual then
                local e=sub(actual,lastSolved.world[n].p);errors[#errors+1]=e
                if len(e)>.26 then bad=bad+1 end
            end
        end
        -- Correct only a persistent common shift. Never chase a single
        -- moving limb or feed the result back into the calibrated IK pose.
        local foot=bonePoint(p,"R_Foot",rf)
        local root=bonePoint(p,"ROOT",rf)
        if foot and root and state.k+state.s+state.x>.98 and guard.one<=0 then
            local e=sub(lastSolved.world.R_Foot.p,foot)
            local re=sub(lastSolved.world.ROOT.p,root)
            if state.s>.99 or state.x>.99 then
                local other=bonePoint(p,"L_Foot",rf)
                if other then e=mul(add(e,sub(lastSolved.world.L_Foot.p,other)),.5) end
            end
            if len(e)<.075 and len(sub(e,re))<.025 then
                pegBias=add(pegBias,mul(e,1-math.exp(-dt*5)))
                pegBias=mul(pegBias,math.min(1,.035/math.max(len(pegBias),.001)))
            else pegBias=mul(pegBias,math.exp(-dt*8)) end
        end
        -- The pose service can accept the root row and ignore it: limbs solved for
        -- a raised body on one still in the seat. Seen here, on the pose itself; a
        -- separate test movement before the first pose was a visible twitch.
        local moved=root and len(sub(lastSolved.world.ROOT.p,root))>.13
        if bad>0 or moved then
            if not steady(b,f) or riderBase(p)~=rf then bad,moved=0,false elseif bad>0 and together(errors) then bad=0 end
        end
        -- Through her own eyes the body is hardly seen and the game carries it differently;
        -- the switch between the views is a cut. Neither is a reason to give the pose up.
        if viewFP then guard.fpAt=clock end
        if root and not moved and len(sub(lastSolved.world.ROOT.p,rig.ref.ROOT.p))>.2 then guard.followed=true end
        -- Hips where they were asked for: the body follows, only its limbs hang elsewhere (checkHang).
        local blind=(guard.followed or root and not moved) and clock-guard.fpAt<1
        rootMisses=moved and rootMisses+1 or 0
        grossMisses=bad>=2 and grossMisses+1 or 0
        if (grossMisses>=4 or rootMisses>=4) and not (blind and guard.said) then
            local off={}
            for i,e in ipairs(errors) do off[i]=string.format("%.2f,%.2f,%.2f",e[1],e[2],e[3]) end
            vise.log(string.format("Squeegeeta wheelie stance: off by hands and right foot %s; hips %.2f m; first person %s; weight %.2f",
                table.concat(off," | "),root and len(sub(lastSolved.world.ROOT.p,root)) or -1,tostring(viewFP),lastPoseWeight))
            guard.said=true
        end
        if blind then grossMisses,rootMisses=0,0 end
        if grossMisses>=4 or rootMisses>=4 then
            guard.strikes=guard.strikes+1
            local why=grossMisses>=4 and "gross contact mismatch" or "the body did not follow"
            if guard.strikes>=3 then stopStanding(why.."; stance released for this lift") else letGo(why) end
            grossMisses,rootMisses=0,0
            publish(nil);lastSolved=nil;lastPoseWeight=0
            state.fromK,state.fromS,state.fromX,state.tk,state.ts,state.tx=0,0,0,0,0,0;state.fromL,state.fromR=nil,nil
            return
        end
    end
    local mode="standing"
    local brake=I.pad_connected() and I.pad_axis("LT") or 0
    local result
    local total=state.k+state.s+state.x
    local blend=M.clamp(total/.35,0,1)
    local poseWeight=blend*blend*(3-2*blend)
    -- Once a persistent failure has committed to sitting, do not revive
    -- a stale elevated target at full weight on the first good frame.
    if solveFailAt and state.target=="seated" then
        state.recoveryLimit=lastPoseWeight
    elseif state.target~="seated" then state.recoveryLimit=nil end
    if state.recoveryLimit then poseWeight=math.min(poseWeight,state.recoveryLimit) end
    -- The body comes from the game's own by `poseWeight`: that one leans into every turn,
    -- and starting from a seat measured earlier it jumped aside for a frame. The neck does
    -- not: under the rows is the bare riding clip, which looks down at the tank, so the
    -- head bowed and jumped up again. It is given by `service`: whole, unless a pose fails.
    local service=state.recoveryLimit and math.min(1,(guard.given or 1)) or 1
    if mode=="standing" then
        local shared={}
        local rf=riderBase(p) or f
        for _,n in ipairs({"ROOT","Pelvis","Spine_Root"}) do shared[n]=boneFrame(p,n,rf,false) end
        if not steady(b,f) or riderBase(p)~=rf then
            -- The bike moved on between the reads: the hips would jump by a frame's travel.
            f=vehicleBasis(b) or f;lastBasis=f;noteBasis(f);rf=riderBase(p) or f
            for _,n in ipairs({"ROOT","Pelvis","Spine_Root"}) do shared[n]=boneFrame(p,n,rf,false) end
        end
        if shared.ROOT and shared.Pelvis and shared.Spine_Root then
            local heading=0
            local seen,value=pcall(native,"CAMERA::GET_GAMEPLAY_CAM_RELATIVE_HEADING","->f32")
            if seen and num(value) then heading=(value+180)%360-180 end
            local motion=M.live(life,lifeDt,{pitch=smoothPitch,rate=smoothRate,roll=smoothRoll,jolt=jolt,look=-heading,
                steer=pad and I.pad_axis("LX") or 0,gas=pad and I.pad_axis("RT") or 0,brake=brake})
            lifeDt,jolt=0,0
            -- Through her own eyes the ride's movement is carried by the body, not by
            -- the head: a rider looks at one point. Third person keeps all of it.
            viewFP=firstPerson()
            calm=calm+((viewFP and 1 or 0)-calm)*(1-math.exp(-dt/.25))
            for _,n in ipairs({"bob","lean","side","nod","yaw","tilt"}) do motion[n]=motion[n]*(1-.75*calm) end
            motion.jump,motion.crouch,motion.leap=state.jump or 0,state.crouch or 0,state.leap or 0
            motion.lateL,motion.lateR=state.lateL or 1,state.lateR or 1
            local poses={}
            local L,R=state.legs and state.legs.L or state,state.legs and state.legs.R or state
            for _,e in ipairs({{knock,state.k,L=L.k,R=R.k},{stand,state.s,L=L.s,R=R.s},{spread,state.x,L=L.x,R=R.x}}) do if e[1] and (e[2]>0 or e.L>0 or e.R>0) then poses[#poses+1]=e end end
            motion.rest=guard.head
            motion.solo,motion.react=guard.leg,guard.react
            local settled=poseWeight>.99 and (state.k==1 or state.s==1 or state.x==1)
            if hips.ok==nil and hips.sent and settled then
                -- The first time ever: eased in over a settled pose, solved on the hips as
                -- they are, and watched.
                if M.angle(hips.sent,rig.ref.ROOT.q)>8 then
                    hips.wait=hips.wait+dt
                    local off=M.angle(hips.sent,shared.ROOT.q)
                    hips.shown=off<4 and hips.shown+1 or 0
                    if hips.shown>=4 or hips.wait>.7 then
                        hips.ok=hips.shown>=4
                        if not hips.ok then hips.mix=0 end
                        vise.log(string.format("Squeegeeta wheelie stance: hips %s (%.1f deg off)",hips.ok and "turn with the pose" or "can't be turned; left as seated",off))
                    end
                end
            end
            hips.sent=nil
            if hips.ok or hips.ok==nil and settled then hips.mix=math.min(1,hips.mix+dt*(hips.ok and 2 or .8)) end
            shared.turns=hips.ok and hips.mix*poseWeight or nil
            result=M.solve_poses(rig,shared.ROOT,state.lean,poses,pitch,hands,brake,shared,motion)
        end
        if result then
            solveFailAt=nil;lastSolved=result
        elseif lastSolved then
            -- A single bad live steering/clip sample is not a reason to snap
            -- to sitting. Briefly keep the last good contact solve, then
            -- ease the owned rows back into the native clip if it persists.
            solveFailAt=solveFailAt or clock
            local elapsed=clock-solveFailAt
            if elapsed>.30 and state.target~="seated" then state.target="seated" end
            local fade=M.clamp(1-(elapsed-.30)/.35,0,1)
            poseWeight=math.min(poseWeight,lastPoseWeight,fade*fade*(3-2*fade))
            service=math.min(service,(guard.given or 1),fade*fade*(3-2*fade))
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
    local neck
    if poseWeight<.999 and service>poseWeight then
        -- Still partly the game's body: where its chest really is, the neck makes up for,
        -- a share at each joint, and the head stays as solved.
        neck={}
        local chest=boneFrame(p,"Spine6",riderBase(p) or f,false)
        local off=chest and M.qmul(chest.q,M.inv((poseSent and guard.was or result).world.Spine6.q)) or {0,0,0,1}
        local parent=chest and M.qmul(off,result.world.Spine6.q) or result.world.Spine6.q
        for i,n in ipairs({"Neck0","Neck1","Neck2","Head"}) do
            local q=M.qmul(M.share(off,1-i/4),result.world[n].q)
            local l=M.qmul(M.inv(parent),q)
            neck[i]={bone="SKEL_"..n,rot={x=l[1],y=l[2],z=l[3],w=l[4]}}
            parent=q
        end
    end
    guard.was=result
    for _,row in ipairs(result.bones) do if not (neck and (row.bone:find("Neck") or row.bone=="SKEL_Head")) then rows[#rows+1]=row end end
    limbRows(rows,result)
    if hips.ok~=false and hips.mix>0 and result.tilt then hips.sent=M.root_turned(rig,result.tilt*hips.mix) end
    if not addRootRow(rows,add(result.rootTarget,mul(pegBias,total)),p,f,hips.sent) then
        stopStanding("ped entity basis unavailable");return
    end
    local baseCount=#rows
    helperRows(rows,result.world)
    local wrist=watchRow(result,p,f)
    if wrist then rows[#rows+1]=wrist end
    if gearRows then for _,row in ipairs(gearRows) do rows[#rows+1]=row end end
    local opts={weight=poseWeight,additive=false,ttl=130}
    local ok,err
    -- With the finger up the left arm is the game's: ours lets go of it, and takes it back after.
    local arm
    if guard.off>0 then
        arm={}
        for i=baseCount,1,-1 do if guard.arm[(rows[i].bone:gsub("^SKEL_",""))] then arm[#arm+1]=table.remove(rows,i);baseCount=baseCount-1 end end
    end
    if #rows>baseCount then
        local called,accepted,detail=pcall(P.set_many,p,rows,opts)
        ok,err=called and accepted,called and detail or accepted
        if not ok then
            while #rows>baseCount do table.remove(rows) end
            gearRows=nil;watchRejected=wrist~=nil;helperOwn=helperOwn and {}
            ok,err=P.set_many(p,rows,opts)
        end
    else ok,err=P.set_many(p,rows,opts) end
    if ok and neck then ok,err=P.set_many(p,neck,{weight=service,additive=false,ttl=130}) end
    if ok and arm and guard.off<.99 then ok,err=P.set_many(p,arm,{weight=poseWeight*(1-guard.off),additive=false,ttl=130}) end
    if not ok then fail(err or "pose service rejected batch");return end
    poseHandle,poseSent,poseMode=p,true,mode
    lastPoseWeight,guard.given=poseWeight,service
    bridgeWarm=true
    -- Only one refresh after the settled pose's helper check has evaluated.
    if gearRefreshPending=="applied" then
        refreshAttachments(p);gearRefreshPending=false
    elseif gearRefreshPending==true then gearRefreshPending="applied" end
    if poseWeight>.99 and total>.99 and (state.leap or 0)==0 and not solveFailAt then checkHang(p,b,f) end
    -- Read the actual rendered joint positions, not just the requested batch.
    -- Allow animation frames to consume a settled pose before checking.
    local settled=not solveFailAt and state.lean>=0.99 and not state.landing and ((state.k==1 and "knee-knocker") or (state.s==1 and "stand-up") or (state.x==1 and "spreader"))
    if settled and state.jumping then settledAt=nil
    elseif not settled then settledAt=nil;poseReadback=nil;contactFailures=0
    elseif poseReadback~=settled then
        settledAt=settledAt or clock
        if clock-settledAt>=0.16 then
            local rf,behind=riderBase(p)
            rf=rf or f
            local actual=bonePoint(p,"Head",rf)
            if actual then
                local baseline=result.stockHead or rig.ref.Head.p
                local measured=sub(actual,baseline)
                vise.log(string.format("Squeegeeta wheelie stance readback %s: head target %.2f,%.2f,%.2f m; measured %.2f,%.2f,%.2f m; WORLD vertical target %.2f measured %.2f m at %.1f deg",settled,result.head[1],result.head[2],result.head[3],measured[1],measured[2],measured[3],worldVector(f,result.head)[3],worldVector(f,measured)[3],pitch))
            end
            poseReadback=settled;settledAt=nil;gearCheck=clock;gearVerify=nil
            do
                local knee,ankle=result.world.L_Calf.p,result.world.L_Foot.p
                local hip,head=result.world.Pelvis.p,result.world.Head.p
                local grip=result.world.R_Hand.p
                vise.log(string.format("Squeegeeta wheelie geometry: ankle above knee %.3f m; hip above knee %.3f m; head above right grip %.3f m",worldVector(f,sub(ankle,knee))[3],worldVector(f,sub(hip,knee))[3],worldVector(f,sub(head,grip))[3]))
                local errors={}
                local worst,limbs=0,{}
                for _,n in ipairs({"ROOT","Pelvis","L_Calf","L_Foot","R_Foot","L_Hand","R_Hand"}) do
                    local free=n=="L_Hand" and guard.off>0 or n:find("_Hand") and guard.g>0 or n=="R_Foot" and guard.one>0
                    local a=bonePoint(p,n,rf)
                    local e=free and 0 or a and len(sub(a,result.world[n].p)) or 999
                    errors[#errors+1]=string.format("%s=%.3f",n,e)
                    worst=math.max(worst,e)
                    if a and not free and n~="ROOT" and n~="Pelvis" then limbs[#limbs+1]=sub(a,result.world[n].p) end
                end
                errors[#errors+1]=string.format("rider %d frame(s) behind the bike, a frame is %.2f m",behind or 0,bases[2] and len(sub(bases[1].p,bases[2].p)) or 0)
                local later=riderBase(p)
                if later and later~=rf then errors[#errors+1]="moved on between the reads" end
                if worst>.12 and (not steady(b,f) or later~=rf or together(limbs)) then
                    worst=0;errors[#errors+1]="the bike moved between the reads, not counted"
                end
                vise.log("Squeegeeta wheelie stance contact errors (m): "..table.concat(errors,", "))
                if worst>0.12 and not viewFP then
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
    -- Nothing asked of the view then, but the player's program still hears of the pose (the clothes).
    if cameraEnabled then viewOut(f,basisBefore,dt,result.world.Head) else publish(v(0,0,0),0) end
end
-- Do not carry a previous session's head displacement into a new ride.
pcall(vise.storage.remove,"sq_wheelie_view")
pcall(vise.storage.remove,"sq_wheelie_clutch")
guard.arm={L_Clavicle=true,L_UpperArm=true,L_Forearm=true,L_Hand=true}
-- The fingers, by the names and numbers the game gives them (a hash of the name). Read once for a rider and
-- bike, a finger a tick, while the hand is on its grip; opened as the arm is off it (M.OPEN). A batch of their own: if the game
-- does not take it the hands stay fists, as they were, and nothing else is lost.
guard.fingers={}
function guard.tag(name)
    local h=0
    for i=1,#name do
        h=(h*16+name:upper():byte(i))%4294967296
        local top=math.floor(h/268435456)
        if top>0 then
            -- h ~ (top << 4), and the top four bits off.
            h=h-top*268435456
            local low=math.floor(h/16)%16;local mixed,bit=0,1
            for _=1,4 do if math.floor(low/bit)%2~=math.floor(top/bit)%2 then mixed=mixed+bit end;bit=bit*2 end
            h=h+(mixed-low)*16
        end
    end
    return h%65167+368
end
function guard.readFinger(p,f)
    local got=guard.fingers
    if got.rig~=rig then got={rig=rig,off=got.off,told=got.told,at=0,miss=0,L={},R={}};guard.fingers=got end -- another rider, another hand
    if got.off or got.done then return end
    if got.at>9 or got.miss>60 then
        got.done=true
        if got.told~=got.at then got.told=got.at;vise.log("Squeegeeta wheelie stance: "..got.at.." of 10 fingers can open") end
        return
    end
    local s,which=got.at<5 and "L" or "R",got.at%5
    local rf=riderBase(p) or f
    local before=boneFrame(p,s.."_Hand",rf,false);local held={}
    got.miss=got.miss+1 -- unless it goes well: the same one again on the next tick
    for j=1,3 do
        local n=s.."_Finger"..which..(j-1)
        TAG[n]=TAG[n] or guard.tag("SKEL_"..n)
        local now=before and boneFrame(p,n,rf,true)
        if not now or len(sub(now.p,before.p))>.16 then return end
        -- Along its x? If not these are not the bones they are taken for.
        if j>1 and M.dot(M.unit(sub(now.p,before.p)) or v(0,0,0),M.rotate(before.q,v(1,0,0)))<.8 then return end
        held[j]=M.qmul(M.inv(before.q),now.q);before=now
    end
    got[s][which+1]={held=held,open=M.finger(held,which)}
    if which==2 then
        -- The way the middle finger bends is the way the palm looks: the thumb was read before it.
        local x=M.rotate(held[1],v(1,0,0));local thumb=got[s][1]
        thumb.open=M.finger(thumb.held,0,M.unit(v(0,x[2],x[3])))
    end
    got.at,got.miss=got.at+1,got.miss-1
end
function guard.sendFingers(p,hands)
    local got=guard.fingers
    if got.off or not got.done then return end
    local made
    for _,s in ipairs({"L","R"}) do
        local free,side=hands.free[s],got[s]
        local g=free and (hands.gs and hands.gs[s] or hands.g) or 0
        if g>0 and #side==5 then
            -- Open once it is clear of the grip, closed again as it comes back to it. Made anew only when it
            -- has moved, and one hand a tick.
            local o=(free.open or 0)*M.clamp((g-.25)/.6,0,1)
            if not side.rows or not made and math.abs(o-side.o)>.004 then
                local rows={};side.rows,side.o,made=rows,o,true
                for which,e in ipairs(side) do for j=1,3 do
                    local q=M.blendq(e.held[j],e.open[j],o)
                    rows[#rows+1]={bone="SKEL_"..s.."_Finger"..(which-1)..(j-1),rot={x=q[1],y=q[2],z=q[3],w=q[4]}}
                end end
            end
            local ok,taken,why=pcall(P.set_many,p,side.rows,{weight=1,additive=false,ttl=130})
            if not (ok and taken) then
                got.off=true;vise.log("Squeegeeta wheelie stance: fingers not taken: "..tostring(ok and why or taken));return
            end
        else side.rows=nil end
    end
end
-- How the game holds the seated head: under any row of ours it would drop to the riding clip's.
function guard.readNeck(p,f,pitch)
    local rf=riderBase(p) or f
    local chest=boneFrame(p,"Spine6",rf,false);local got={pitch=pitch}
    for i,n in ipairs({"Neck0","Neck1","Neck2","Head"}) do
        local now=chest and boneFrame(p,n,rf,false)
        if not now then return end
        got[i]=M.qmul(M.inv(chest.q),now.q)
    end
    -- And the back, joint by joint, for the same reason.
    local rest={};local before={Spine_Root=boneFrame(p,"Spine_Root",rf,false)}
    for _,n in ipairs(M.UPPER) do
        local now,up=boneFrame(p,n,rf,false),before[M.parent[n]]
        if not now or not up then rest=nil;break end
        before[n]=now;rest[n]={p=M.localof(up,now).p,q=M.localof(up,now).q}
    end
    guard.neck,guard.rest=got,rest
end
-- Is the boot really under the peg? In a clip it was 5 cm further out than it was asked to be, the toes
-- turned out. So it is looked at, a few times a second, and what it misses by is added.
function guard.seeHook(p,rf)
    local h=guard.hook
    if not h or h.rig~=rig then h={rig=rig,n=0,at=0};guard.hook=h end
    if h.fix then
        -- Eased in: added in steps it would be a twitch.
        local was=h.shown or {p=v(0,0,0),q={0,0,0,1}};local e=1-math.exp(-9*M.clamp(clock-(h.tick or clock),0,.05))
        h.shown={p=add(was.p,mul(sub(h.fix.p,was.p),e)),q=M.blendq(was.q,h.fix.q,e)}
    end
    h.tick=clock
    if guard.brace<1 then h.since,h.last=nil,nil;return end
    h.since=h.since or clock
    if h.off or clock-h.since<.15 or clock<h.at then return end
    h.at=clock+.07
    local got=boneFrame(p,"L_Foot",rf,false)
    if not got or riderBase(p)~=rf then return end
    -- Only when it was there the last time too: the bike moving on between two reads is no fault of the boot.
    local last=h.last;h.last=got.p
    if not last or len(sub(got.p,last))>.02 then return end
    local fix,far,turn=M.miss(rig,got,h.fix)
    if not fix then h.wild=(h.wild or 0)+1;if h.wild>5 then h.off,h.fix=true,{p=v(0,0,0),q={0,0,0,1}};vise.log("Squeegeeta wheelie stance: boot under the peg: the game holds it elsewhere") end;return end
    h.wild=0;h.fix=fix;h.first=h.first or far;h.n=h.n+1
    if h.n==25 then
        if far>.03 and far>h.first*.6 then h.off,h.fix=true,{p=v(0,0,0),q={0,0,0,1}} end
        vise.log(string.format("Squeegeeta wheelie stance: boot under the peg: %.3f m off at first, %.3f m and %.0f degrees now%s; moved by %.3f,%.3f,%.3f",
            h.first,far,turn,h.off and ", so left alone" or "",fix.p[1],fix.p[2],fix.p[3]))
    end
end
-- Seated the body stays the game's: only the boot, the arms that are off, the neck, and the watch.
function guard.sendSeated(p,f,hands,pitch)
    if not guard.neck then guard.readNeck(p,f,pitch);if not poseSent then return end end
    local rf=riderBase(p) or f
    viewFP=firstPerson()
    local function send(world,names,weight)
        local rows={}
        for _,n in ipairs(names) do
            local l=M.localof(world[M.parent[n]],world[n])
            rows[#rows+1]={bone="SKEL_"..n,rot={x=l.q[1],y=l.q[2],z=l.q[3],w=l.q[4]}}
        end
        limbRows(rows)
        local ok,taken=pcall(P.set_many,p,rows,{weight=M.clamp(weight,0,1),additive=false,ttl=130})
        if ok and taken then poseHandle,poseSent=p,true end
        return ok and taken
    end
    if guard.brace>0 then
        local pelvis=boneFrame(p,"Pelvis",rf,false)
        local leg=pelvis and M.brace(rig,pelvis,guard.brace,guard.hook and guard.hook.shown)
        if leg then send(leg,{"L_Thigh","L_Calf","L_Foot"},guard.brace/.2) end
        guard.seeHook(p,rf)
    end
    local re=guard.react
    local base=re and guard.rest and boneFrame(p,"Spine_Root",rf,false)
    -- The back is ours for as long as this lasts, so it needs its own sway: held, it looked set in plaster.
    if base then
        local t,steer=clock,pad and I.pad_axis("LX") or 0
        local much=M.clamp(guard.g>0 and guard.g or guard.brace,0,1)*(viewFP and .3 or 1)
        guard.steer=(guard.steer or 0)+(steer-(guard.steer or 0))*(1-math.exp(-8*M.clamp(lifeDt,0,.05)));lifeDt=0
        re={side=re.side+much*(2.5*guard.steer+.9*math.sin(.93*t)+.5*math.sin(2.13*t)),twist=re.twist+much*(.8*math.sin(.71*t+1)),
            bow=re.bow+much*(.8*math.sin(1.31*t)+.4*math.sin(2.77*t)),L=re.L,R=re.R}
    end
    local upper=base and M.upper(rig,base,guard.rest,re)
    if upper then
        local names={};for i,n in ipairs(M.UPPER) do names[i]=n end
        -- Not taken: then only the arms, on the back as the game has it.
        if not send(upper,names,(guard.g>0 and guard.g or guard.brace)/.2) then upper=nil end
    end
    if hands and (hands.free or upper) then
        for _,s in ipairs({"L","R"}) do
            local free=hands.free and hands.free[s]
            -- The hand that stays on its grip has to stay there while the back moves.
            local clavicle=(free or upper) and (upper and upper[s.."_Clavicle"] or boneFrame(p,s.."_Clavicle",rf,false))
            local arm=clavicle and M.free_arm(rig,s,clavicle,hands[s],free,hands.gs and hands.gs[s] or 0,pitch)
            if arm then
                send(arm,{s.."_UpperArm",s.."_Forearm",s.."_Hand"},(guard.g>0 and guard.g or guard.brace)/.2)
                if s=="L" and watchFit and not watchRejected and watchFit.parent=="L_Forearm" and guard.g>.2 then
                    local root=boneFrame(p,"ROOT",rf,false)
                    local wrist=root and watchRow({world={L_Forearm=arm.L_Forearm,ROOT=root}},p,f)
                    if wrist then pcall(P.set_many,p,{wrist},{weight=1,additive=false,ttl=130}) end
                end
            end
        end
    end
    local chest=guard.neck and (upper and upper.Spine6 or boneFrame(p,"Spine6",rf,false))
    if chest and poseSent then
        -- As it was held, and level as the bike goes up and down.
        local turn=M.axisq(v(1,0,0),math.rad(M.clamp(guard.neck.pitch-pitch,-30,30)))
        -- His eyes stay on the road while the back turns: that is taken out again on the way up the neck.
        local still=upper and M.upper(rig,base,guard.rest,{side=0,twist=0,bow=0,L=0,R=0}).Spine6.q or chest.q
        local parent,neck=chest.q,{}
        for i,n in ipairs({"Neck0","Neck1","Neck2","Head"}) do
            local q=M.qmul(M.share(turn,i/4),M.qmul(upper and M.blendq(chest.q,still,i/4) or chest.q,guard.neck[i]));local l=M.qmul(M.inv(parent),q)
            neck[i]={bone="SKEL_"..n,rot={x=l[1],y=l[2],z=l[3],w=l[4]}};parent=q
        end
        pcall(P.set_many,p,neck,{weight=1,additive=false,ttl=130})
    end
end
local R={}
guard.caps={btn_r1="R1",btn_r3="R3",btn_l1="L1"}
-- Tells the player's program of the clutch: at once when it changes, then four times a second.
function guard.squeeze()
    if guard.squeezed then
        if guard.squeezedAt and clock-guard.squeezedAt<.25 then return end
        if not guard.squeezedAt then vise.log("Squeegeeta wheelie stance: clutch in") end
        guard.squeezedAt=clock
        pcall(vise.storage.set,"sq_wheelie_clutch",string.format("@%d",math.floor(clock*1000)))
    elseif guard.squeezedAt then
        guard.squeezedAt=nil
        pcall(vise.storage.remove,"sq_wheelie_clutch")
    end
end
-- Reuse the installed UI kit's native game-frame HUD layer; its vendor tick
-- already draws this, so no extra UI thread, asset pack or game interaction.
function R.bind_ui(UI,menuOpen)
    if not (UI and UI.hud and UI.hints and UI.draw and UI.look) then return end
    if promptHud then return end
    local D,H=UI.draw,UI.look.hints
    promptMenuOpen=menuOpen
    local ok,h=pcall(UI.hud,function()
        promptRendered=false
        if (not promptLabel and not promptStandLabel and not promptSpreadLabel and not guard.label and not guard.revLabel) or (menuOpen and menuOpen()) then return end
        local x,capY=D.width()-H.right,H.cap_top
        local rows={}
        if guard.label then rows[#rows+1]={"btn_r1",guard.label} end
        if guard.revLabel then rows[#rows+1]={"btn_l1",guard.revLabel} end
        if guard.bothLabel then rows[#rows+1]={"btn_r3",guard.bothLabel} end
        if guard.handLabel then rows[#rows+1]={"btn_a",guard.handLabel} end
        if promptSpreadLabel then rows[#rows+1]={"btn_y",promptSpreadLabel} end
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
            elseif rows[i][1]=="btn_a" then
                D.text("X",x-b/2,y+b*.15,{size=size,face="heavy",color=white,align="center",capline=true})
            elseif guard.caps[rows[i][1]] then
                D.text(guard.caps[rows[i][1]],x-b/2,y+b*.24,{size=size*.8,face="heavy",color=white,align="center",capline=true})
            elseif rows[i][1]=="btn_y" and D.rect then
                -- A triangle of thin bars: the layer has no such shape.
                local bars=12
                for part=1,2 do
                    local top,tall,wide=part==1 and .13 or .33,part==1 and .62 or .32,part==1 and .74 or .37
                    for n=1,bars do
                        local w=b*wide*n/bars
                        D.rect(x-b/2-w/2,y+b*(top+tall*(n-1)/bars),w,b*tall/bars+.4,part==1 and white or ink)
                    end
                end
            elseif D.rect then
                D.rect(x-b+b*.19,y+b*.19,b*.62,b*.62,white)
                D.rect(x-b+b*.32,y+b*.32,b*.36,b*.36,ink)
            else
                D.text(rows[i][1]=="btn_y" and "Y" or "X",x-b/2,y+b*.15,{size=size,face="heavy",color=white,align="center",capline=true})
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
-- Returns the gas the assist is to go by while the clutch is in; nil: the trigger's own.
function R.tick(...)
    guard.squeezed,guard.revLabel=false,nil
    local ok,err=pcall(tick,...)
    if not ok then guard.squeezed=false;fail(err) end
    guard.squeeze()
    return guard.squeezed and .5 or nil
end
function R.bikes(text) picks=tostring(text or "") end
function R.reset() balanced=nil;guard.squeezed=false;guard.squeeze();reset();proven={} end
return R
