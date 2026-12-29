-- Squeegeeta: seated head lean and knee-knocker pose for Twelve O'Clock.
-- Original code; native riding task, vehicle dynamics, and stock camera stay active.
local M=require("wheelie_pose_math")
local N,I=vise.native,vise.input
local P=vise.anim and vise.anim.pose
local v,add,sub,mul,dot,cross,len,unit=M.v,M.add,M.sub,M.mul,M.dot,M.cross,M.length,M.unit
local state=M.new_state()
local ped0,bike0,rig,rear,knock,oldpitch,seatGrip,gripIds
local lastCamera,lastWrite,clock,poseSent,failed= nil,-10,0,false,false
local poseHandle=nil
local fitJob,blockedBike,loggedPose,unavailable
local promptLabel,promptHud,promptPlayStation,poseReadback,promptMenuOpen,promptRendered
local promptReady=false
local promptGateLogged=false
-- Default controller scheme's Circle/B action is duck/crouch. Do not touch
-- R3 (look behind), L3, or any frontend/back action.
local CIRCLE_DRIVING={vise.joaat("INPUT_VEH_DUCK"),vise.joaat("INPUT_DUCK")}
local function num(x) return type(x)=="number" and x==x and math.abs(x)<1e7 end
local function native(name,sig,...)
    return N.call(name,sig,...)
end
local function gameplayPrompt()
    -- A missing optional camera/UI native must never disable the rider pose.
    local ok1,game=pcall(native,"CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b")
    local ok2,cinematic=pcall(native,"CAMERA::IS_CINEMATIC_CAM_RENDERING","->b")
    if (not ok1 or not ok2 or type(game)~="boolean" or type(cinematic)~="boolean") and not promptGateLogged then
        promptGateLogged=true;vise.log("Squeegeeta wheelie stance: contextual camera gate unavailable; automatic stance remains active")
    end
    return ok1 and game==true and ok2 and cinematic==false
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
    L_Thigh=65478,L_Calf=55120,L_Foot=45454,R_Thigh=6884,R_Calf=43312,R_Foot=33646}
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
    local f=basis(pt(0,0,0),pt(1,0,0),pt(0,1,0),pt(0,0,1))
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
local function sample(p,b,f)
    local ref={}
    for _,n in ipairs(M.names) do
        ref[n]=boneFrame(p,n,f,true)
        if not ref[n] then return nil end
    end
    local r=M.prepare(ref)
    if not r then return nil end
    local back=vehicleBone(b,findBone(b,{"seat_r","seat_pside_f","seat_dside_r"}),f)
    local front=vehicleBone(b,findBone(b,{"seat_f","seat_dside_f","seat_dside"}),f)
    -- Rear seat anchors in the stock Double T and Sanchez are both ~0.42 m
    -- behind the driver. Unknown/invalid rear anchors mean seated only.
    if not front or (back and (front[2]-back[2]<0.12 or front[2]-back[2]>0.85 or math.abs(front[3]-back[3])>0.45)) then back=nil end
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
    -- VISE writes its own small atomic store. Only first-person wheelies
    -- publish, max 10 Hz while transitioning, 3 Hz heartbeat at balance.
    if delta then
        if not force and clock-lastWrite<0.10 then return end
        if not force and lastCamera and len(sub(delta,lastCamera))<0.015 and clock-lastWrite<0.30 then return end
        local n=len(delta)
        if n>0.60 then delta=mul(delta,0.60/n) end
        lastWrite=clock
        if vise.storage.set("sq_wheelie_view",string.format("%.5f,%.5f,%.5f",delta[1],delta[2],delta[3])) then lastCamera=delta end
    elseif lastCamera then
        pcall(vise.storage.remove,"sq_wheelie_view")
        lastCamera=nil;lastWrite=clock
    end
end
local function clearPose()
    if poseSent and poseHandle and P then
        -- Verified SDK: clear_all drops overrides published by THIS script,
        -- not the other mods'. TTL is independent protection on interruption.
        if P.clear_all then pcall(P.clear_all) else
            for _,name in ipairs(M.names) do if name~="ROOT" then pcall(P.clear,poseHandle,"SKEL_"..name) end end
        end
    end
    poseSent=false;poseHandle=nil
end
local function reset()
    clearPose()
    publish(nil)
    rig,rear,knock,oldpitch,seatGrip,gripIds=nil,nil,nil,nil,nil,nil
    ped0,bike0=nil,nil
    fitJob=nil
    promptLabel=nil;poseReadback=nil;promptRendered=false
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
local function tick(dt,b,kind,enabled,uiOpen,assistUp,cameraEnabled)
    clock=clock+M.clamp(type(dt)=="number" and dt or 0.016,0,0.1)
    dt=M.clamp(type(dt)=="number" and dt or 0.016,0,0.1)
    if failed then return end
    if not enabled or uiOpen or not b or (kind~="street" and kind~="dirt") then if rig or state.active then reset() end; blockedBike=nil;return end
    if not assistUp and not state.active and not blockedBike then return end
    local p=native("PLAYER::PLAYER_PED_ID","->h")
    if not canUse(p,b) then if rig or state.active then reset() end;return end
    if ped0 and (p~=ped0 or b~=bike0) then reset() end
    local fw=vec("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",b)
    if not fw then reset();return end
    local pitch=math.deg(math.atan2(fw[3],math.sqrt(fw[1]^2+fw[2]^2)))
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
    if not state.active and not (assistUp and up and pitch>=15) then return end
    if pitch>89 then reset();return end
    local f=vehicleBasis(b)
    if not f then reset();return end
    if not rig then
        ped0,bike0=p,b
        rig,rear,gripIds,seatGrip=sample(p,b,f)
        if not rig then reset();blockedBike=b;vise.log("Squeegeeta wheelie stance: rider calibration unavailable for this lift");return end
        rig.samplePitch=pitch
        -- Keep the entire sampled skeleton coherent, but do not run IK in
        -- the same callback as this one-time native readback.
        state=M.step(state,dt,true,up,pitch,rate,false,false)
        return
    end
    local hands=getHands(b,f)
    if not knock and rear and not state.landing then
        -- Start fitting as soon as the native ride is calibrated. Each tick
        -- performs at most one expensive work item, including blend validation.
        local passenger=native("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",b)
        if type(passenger)=="number" and passenger==0 then
            if not fitJob then
                fitJob=M.begin_fit(rig,rear,math.max(pitch,55),hands)
                if not fitJob then rear=nil;vise.log("Squeegeeta wheelie stance: no safely reachable rear seat; seated only") end
            else
                local done,k=M.advance_fit(fitJob,1)
                if done then
                    knock=k;fitJob=nil
                    if not knock then rear=nil;vise.log("Squeegeeta wheelie stance: no safely reachable rear seat; seated only")
                    else vise.log("Squeegeeta wheelie stance: rear seat fit and full blend validated") end
                end
            end
        else rear=nil;fitJob=nil;vise.log("Squeegeeta wheelie stance: rear passenger; seated only") end
    end
    local pad=I.pad_connected()
    -- Consume the raw edge even before unlock so a held button cannot toggle
    -- when the hint first appears. A fresh press is required after 2.5 s.
    local circle=pad and I.pad_just_pressed("B")
    local uiAvailable=promptReady and (not promptMenuOpen or not promptMenuOpen())
    local viewOK=pad and uiAvailable and up and pitch>=12 and (state.unlocked or state.time>=2.4) and gameplayPrompt()
    local context=viewOK and state.unlocked and state.active and not state.landing
    local pressed=context and promptLabel~=nil and promptRendered and circle
    local wasStanding,wasUnlocked=state.standing,state.unlocked
    state=M.step(state,dt,true,up,pitch,rate,pressed,knock~=nil)
    local eligible=viewOK and state.unlocked and state.active and not state.landing
    if eligible then
        local family=I.pad_type and I.pad_type() or "xbox"
        promptPlayStation=family=="dualshock" or family=="dualsense"
        promptLabel=state.standing and "SIT DOWN" or "KNEE-KNOCKER"
        if promptRendered then
            for _,action in ipairs(CIRCLE_DRIVING) do pcall(native,"PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,action,false) end
        end
    else promptLabel=nil;promptRendered=false end
    if state.unlocked and not wasUnlocked then
        vise.log("Squeegeeta wheelie stance: 2.5s reached; automatic knee-knocker, Circle/B changes stance")
    elseif pressed and state.standing~=wasStanding then
        vise.log("Squeegeeta wheelie stance: Circle/B -> "..(state.standing and "knee-knocker" or "seated"))
    end
    if not state.active and not state.landing then reset();return end
    local root=boneFrame(p,"ROOT",f,false)
    if not root then reset();return end
    local brake=I.pad_connected() and I.pad_axis("LT") or 0
    local result=M.solve(rig,root,state.lean,knock,state.k,pitch,hands,brake)
    if not result then
        -- A grip jumped out of range; release rather than stretch a limb.
        reset();blockedBike=b;return
    end
    if state.lean<=0 and state.k<=0 then clearPose();publish(nil);return end
    local ok,err=P.set_many(p,result.bones,{weight=1,additive=false,ttl=130})
    if not ok then fail(err or "pose service rejected batch");return end
    poseHandle,poseSent=p,true
    if not loggedPose then vise.log("Squeegeeta wheelie stance: live rig accepted by VISE; contextual Circle/B after 2.5 seconds");loggedPose=true end
    -- A batch accepted by the service is not proof of visible movement.
    -- Sample native bone coordinates at settled endpoints once per lift.
    local settled=state.lean>=0.99 and not state.landing and ((state.k==1 and "knee-knocker") or (state.k==0 and "seated"))
    if settled and poseReadback~=settled then
        local actual=vec("PED::GET_PED_BONE_COORDS","h,i32,v3->v3",p,TAG.Head,0,0,0)
        if actual then
            local measured=sub(localPoint(f,actual),rig.ref.Head.p)
            vise.log(string.format("Squeegeeta wheelie stance readback %s: head target %.2f,%.2f,%.2f m; measured %.2f,%.2f,%.2f m",settled,result.head[1],result.head[2],result.head[3],measured[1],measured[2],measured[3]))
            poseReadback=settled
        end
    end
    if cameraEnabled and native("CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE","->b")==true then
        publish(worldVector(f,result.head),false)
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
        if not promptLabel or (menuOpen and menuOpen()) then return end
        local x,capY=D.width()-H.right,H.cap_top
        if not promptPlayStation then
            UI.hints({{"btn_b",promptLabel}},x,capY)
            promptRendered=true
            return
        end
        -- Native UI-kit shapes draw the PS Circle symbol (the installed kit
        -- only has Xbox lettered face buttons). Scale with its HUD metrics.
        local b=H.button;local y=capY-(H.cap_top-H.button_top)
        local ink,white={22,22,25,1},{249,249,249,1}
        D.shape("circle",x-b,y,b,b,ink)
        D.shape("circle",x-b+b*.10,y+b*.10,b*.80,b*.80,white)
        D.shape("circle",x-b+b*.25,y+b*.25,b*.50,b*.50,ink)
        local size=D.cap_size(H.cap,"heavy");local right=x-b-H.word_gap
        for _,dx in ipairs({-H.outline,H.outline}) do
            for _,dy in ipairs({-H.outline,H.outline}) do
                D.text(promptLabel,right+dx,capY+dy,{size=size,face="heavy",color=ink,align="right",capline=true,tracking=H.tracking})
            end
        end
        D.text(promptLabel,right,capY,{size=size,face="heavy",color=white,align="right",capline=true,tracking=H.tracking})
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
