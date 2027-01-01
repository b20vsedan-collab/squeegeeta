-- Offline synthetic native/UI mock: run from repository root in Lua.
-- Intentionally removes coroutine to reproduce VISE 0.9.10 restrictions.
local M=assert(loadfile("scripts/mods/stuntzmode/wheelie_pose_math.luau"))()
local ref={}
local function p(n,x,y,z) ref[n]={p={x,y,z},q={0,0,0,1}} end
p("ROOT",0,0,0)
p("Pelvis",0,0,.24)
p("Spine_Root",0,0,.26)
for i=0,6 do p("Spine"..i,0,.021*(i+1),.27+.04*i) end
p("Neck0",0,.17,.55);p("Neck1",0,.19,.60);p("Neck2",0,.21,.64);p("Head",0,.24,.70)
for _,side in ipairs({"L","R"}) do
 local s=side=="L" and -1 or 1
 p(side.."_Clavicle",s*.03,.14,.52);p(side.."_UpperArm",s*.18,.16,.53)
 p(side.."_Forearm",s*.34,.28,.37);p(side.."_Hand",s*.30,.55,.36)
 p(side.."_Thigh",s*.11,0,.23);p(side.."_Calf",s*.23,.35,.13);p(side.."_Foot",s*.20,.07,-.20)
end
p("L_Toe0",-.20,.17,-.26)
for _,s in ipairs({"L","R"}) do ref[s.."_Thigh"].q=M.axisq(M.v(0,.2,1),math.rad(80)) end -- seated, as the helper bones read it
local gearNames={"BM_Head","PH_Head","PH_Hat","PH_Hat_loc","OH_Head","Ponytail_Root"}
local gearParents={BM_Head="Head",PH_Head="BM_Head",PH_Hat="BM_Head",PH_Hat_loc="PH_Hat",OH_Head="Head",Ponytail_Root="BM_Head"}
local gearLoc={BM_Head={p={0,0,0},q={0,0,0,1}},PH_Head={p={.089,.014,0},q={0,0,0,1}},
 PH_Hat={p={0,0,0},q={0,0,0,1}},PH_Hat_loc={p={.135,-.04,0},q={0,0,0,1}},OH_Head={p={0,0,0},q={0,0,0,1}},Ponytail_Root={p={.15,-.06,0},q={0,0,0,1}}}
for _,n in ipairs(gearNames) do ref[n]=M.worldof(ref[gearParents[n]],gearLoc[n]) end
local watchOffset={p={0,.245,.008},q={0,0,0,1}}
ref.Watch_Root=M.worldof(ref.L_Forearm,watchOffset)
local watchParked=false
local rear={0,-.42,.24}
local code=assert(io.open("scripts/mods/stuntzmode/wheelie_stance.luau")):read("*a")
local tags={}
for name,tag in code:match("local TAG=(%b{})"):gmatch("([%w_]+)=(%d+)") do tags[tonumber(tag)]=name end
math.atan2=math.atan
coroutine=nil -- match the installed VISE sandbox
local pitch=60
local bikeWorldZ=0
local activeRows={}
local airborne=false
local bikeAt,riderAt,riderReads=0,0,nil -- how far along the road; the rider is moved up to the bike after so many reads
local jumpAfter=nil -- the bike moves on by a frame after so many reads
local bikeModel,wrongFeet="cbr",false
local rootError=0
local standSignal=false
local onground,fp,pressed,brake=false,true,false,0
local squarePressed,trianglePressed,jumpOff=false,false,0
local labels={}
local function has(t) return labels[t]==true end
local menu,cinematic,connected,family=false,false,true,'dualshock'
local enabled=true
local hud,label,shapes=nil,nil,0
local storage={}
local pose,poseCount,cleared,lookBehind=0,0,0,0
local posed
local rootWritable=true
local probeCount=0
local vendorEnded=false
local rig=assert(M.prepare(ref))
local rootAccepted,standingBatches=0,0
local gearRepairs,attachmentUpdates,warmCount=0,0,0
local hatWorld=ref.PH_Hat_loc.p
local freezeHelper=true
local freezeHair=true
local mockBusy=false
local fingerPressed,lbDown,armed=false,false,false
crossPressed,stickPressed=false,false
quiet,sentLast,tricks=0,0,false
local blocked={}
local held,flip={},0 -- buttons the script holds down, and how far the game has the finger up
local camHeading=0
local axes={}
local buttonsDown=false
local kick,handbrake=0,0
local pretendNoGameplayFP=false
local failStandPrimary=false
local forceSolveFailure=false
local standFallbacks=0
local lowestWeight,lean=1,0 -- lean: how far the game itself leans the seated body into a turn, degrees
local realSolveStyles=M.solve_poses
M.solve_poses=function(...) if forceSolveFailure then return nil end;return realSolveStyles(...) end
local calibrationLines=0
local designPitch=78
local rejectPreferred=false
local slowPreferred=false
local legacyCalls=0
local realAdvance=M.advance_fit
M.advance_fit=function(job,budget)
    if failStandPrimary and job and (job.profile=="stand" or job.profile=="seat") then
        job.work=job.work+budget
        return true,nil
    end
    if slowPreferred and job and job.profile=="height" then
        job.work=job.work+budget
        return false,nil -- all attempted high candidates are unreachable
    end
    return realAdvance(job,budget)
end
local realBegin=M.begin_fit
M.begin_fit=function(r,rear,angle,hands,profile)
    if rejectPreferred and profile~="legacy" and profile~="stand" and profile~="stand-relaxed" then
        -- Reproduce today's live log: the preferred geometry yields zero
        -- candidates. It must not disable every subsequent stance.
        local job=realBegin(r,rear,angle,hands,profile)
        if job then job.candidates={} end
        return job
    end
    if profile=="legacy" then legacyCalls=legacyCalls+1 end
    if profile=="stand-relaxed" then standFallbacks=standFallbacks+1 end
    return realBegin(r,rear,angle,hands,profile)
end
local pedOrigin={.04,-.08,.12}
local drift={0,0,0}
local sharedAngle=0
local corruptRig=false
local stock=ref
local toeLocal=M.localof(ref.L_Foot,ref.L_Toe0)
-- The helper bones of the hips: set by the game for its own riding pose, and left there
-- when a pose moves the thigh (freezeCloth) or not. Their share here: .4 of the bend.
local freezeCloth=true
local rootTurns,rootTurned=true,false -- does the game take a turn of the hips
local function blendq(a,b,t)
 local s=a[1]*b[1]+a[2]*b[2]+a[3]*b[3]+a[4]*b[4]<0 and -1 or 1
 local o,n={},0;for i=1,4 do o[i]=a[i]*(1-t)+s*b[i]*t;n=n+o[i]*o[i] end;for i=1,4 do o[i]=o[i]/math.sqrt(n) end;return o
end
local clothSeated
local function clothLocal(out,s) return M.follow(s,rig.loc[s.."_Thigh"].q,clothSeated[s],M.localof(out.Pelvis,out[s.."_Thigh"]).q) end
local function extras(out)
 out.L_Toe0=M.worldof(out.L_Foot,toeLocal)
 out.R_Toe0=M.worldof(out.R_Foot,{p=M.v(toeLocal.p[1],toeLocal.p[2],-toeLocal.p[3]),q=toeLocal.q})
 if not clothSeated then
   clothSeated={}
   for _,s in ipairs({"L","R"}) do
     clothSeated[s]=M.axisq(M.v(0,.35,1),math.rad(30))
   end
 end
 for _,s in ipairs({"L","R"}) do
   local op=activeRows and activeRows["RB_"..s.."_Hip"]
   local q=op and {op.row.rot.x,op.row.rot.y,op.row.rot.z,op.row.rot.w} or (freezeCloth and clothSeated[s] or clothLocal(out,s))
   out["RB_"..s.."_Hip"]=M.worldof(out[s.."_Thigh"],{p=M.v(0,0,0),q=q})
 end
end
local function updateStock()
 local out={ROOT={p=M.add(ref.ROOT.p,drift),q=ref.ROOT.q}}
 for _,n in ipairs(M.names) do
   if n~="ROOT" then
     local l=rig.loc[n];local q=l.q
     
     if n=="Pelvis" or n=="Spine_Root" then q=M.qmul(q,M.axisq(M.v(1,0,0),math.rad(sharedAngle))) end
     if n=="Spine0" then q=M.qmul(M.axisq(M.v(0,1,0),math.rad(lean)),q) end
     -- What first person does: the left leg hangs, its bones as long as ever.
     if wrongFeet and n=="L_Thigh" then q=M.qmul(q,M.axisq(M.v(1,0,0),math.rad(-28))) end
     out[n]=M.worldof(out[M.parent[n]],{p=l.p,q=flipped(n,q)})
   end
 end
 extras(out)
 for _,n in ipairs(gearNames) do out[n]=M.worldof(out[gearParents[n]],gearLoc[n]) end
 out.Watch_Root=watchParked and {p={0,0,-.97},q={0,0,1,0}} or M.worldof(out.L_Forearm,watchOffset)
 stock=out
end
-- The game's own finger: the left arm goes up while its button is held, on the clip under any rows.
function flipped(n,q)
 local by=n=="L_UpperArm" and 70 or n=="L_Forearm" and 60
 return by and flip>0 and M.qmul(M.axisq(M.v(1,0,0),math.rad(by*flip)),q) or q
end
camEcho=false -- the game may answer with the place we moved its camera to
local gameCam=M.v(.01,.05,.80) -- the game's own first-person camera: fixed to the bike, not at her eyes
local function transform(x,y,z)
 local c,s=math.cos(math.rad(pitch)),math.sin(math.rad(pitch))
 return x,y*c-z*s+bikeAt,y*s+z*c+bikeWorldZ
end
local function riderY()
 if riderReads then riderReads=riderReads-1;if riderReads<0 then riderAt=bikeAt end end
 return riderAt-bikeAt
end
local lowFoot=false
-- First person: the game hangs each limb elsewhere on the body. "place": in the joint's own
-- place, which a row can take over; "after": on top of whatever the row says; "deaf": the
-- place in a row is ignored.
local gameHang=nil
local hangBy={L_Clavicle=M.v(.31,.2,-.3),R_Clavicle=M.v(.31,.2,-.3),L_Thigh=M.v(-.3,.3,.15),R_Thigh=M.v(-.3,.3,.15)}
local boneCoordCalls=0
local buttonSeen={}
local function call(n,sig,...)
 local h,b,x,y,z=...
 if n=="PAD::DISABLE_CONTROL_ACTION" then
  -- First and checked once a name: this, the test's own work, was half of what a tick was charged with.
  if not buttonSeen[b] then buttonSeen[b]=true;assert(b:match("^INPUT_") and not b:match("CAMERA") and not b:match("MENU") and not b:match("LOOK") and not b:match("FRONTEND"),b) end
   blocked[b]=true;if b=="INPUT_VEHICLE_MELEE" then kick=kick+1 elseif b=="INPUT_VEH_EXIT" then jumpOff=jumpOff+1 elseif b=="INPUT_VEH_HANDBRAKE" then handbrake=handbrake+1 end;lookBehind=lookBehind+1;return end
 if n=="PAD::SET_CONTROL_VALUE_NEXT_FRAME" then assert(sig=="i32,u32,f32->b" and h==0 and x==1);held[b]=true;return true end
 if n=="WEAPON::IS_PED_ARMED" then return armed end
 if n=="PLAYER::PLAYER_PED_ID" or n=="VEHICLE::GET_DRIVER_OF_VEHICLE" then return "ped" end
 if n=="PED::IS_PED_DEAD_OR_DYING" or n=="PED::IS_PED_RAGDOLL" or n=="ENTITY::IS_ENTITY_IN_WATER" then return false end
 if n=="ENTITY::IS_ENTITY_IN_AIR" then return airborne end
 if n=="ENTITY::GET_ENTITY_MODEL" then return h=="ped" and "rider" or bikeModel end
 if n=="CAMERA::IS_SCREEN_FADED_IN" then return true end
 if n=="CAMERA::IS_GAMEPLAY_CAM_RENDERING" then return not cinematic and not (fp and pretendNoGameplayFP) end
 if n=="CAMERA::IS_CINEMATIC_CAM_RENDERING" then return cinematic end
 if n=="CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE" then return fp end
 if n=="ENTITY::PROCESS_ENTITY_ATTACHMENTS" then assert(h=="ped" and sig=="h->");hatWorld=(posed or stock).PH_Hat_loc.p;attachmentUpdates=attachmentUpdates+1;return end
 if n=="ENTITY::GET_ENTITY_FORWARD_VECTOR" then local x,y,z=transform(0,1,0); return x,y-bikeAt,z-bikeWorldZ end
 if n=="VEHICLE::IS_VEHICLE_ON_ALL_WHEELS" then return onground end
 if n=="ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS" then
   if h=="ped" then local X,Y,Z=transform(table.unpack(pedOrigin));return b+X,x+Y+riderY(),y+Z end -- different origin/basis
   return transform(b,x,y)
 end
 if n=="PED::GET_PED_BONE_INDEX" then return tags[b] and b or -1 end
 if n=="PED::GET_PED_BONE_COORDS" then boneCoordCalls=boneCoordCalls+1;if jumpAfter then jumpAfter=jumpAfter-1;if jumpAfter<=0 then x=x+.45 end end;local f=(posed or stock)[tags[b]] or fingerAt(tags[b]); if corruptRig and posed and (tags[b]=="R_Foot" or tags[b]=="L_Hand") then x=x+.7 end; local q=M.add(f.p,M.rotate(f.q,M.v(x,y,z)));if lowFoot and tags[b]=="L_Foot" then q[3]=q[3]-.20 end;local X,Y,Z=transform(table.unpack(q));return X,Y+riderY(),Z end
 if n=="ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME" then return (b=="seat_r" and 1) or (b=="seat_f" and 2) or -1 end
 if n=="ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE" then return transform(rear[1],rear[2]+(b==2 and .42 or 0),rear[3]) end
 if n=="VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS" then return 0 end
 if n=="CAMERA::GET_GAMEPLAY_CAM_RELATIVE_HEADING" then return camHeading end
 if n=="CAMERA::GET_GAMEPLAY_CAM_COORD" then assert(fp,"the third-person camera is not the rider's view");
  local x,y,z=transform(table.unpack(gameCam))
  if camEcho and storage.sq_wheelie_view then local a,b,c=storage.sq_wheelie_view:match("^([^,]+),([^,]+),([^,]+),");x,y,z=x+tonumber(a),y+tonumber(b),z+tonumber(c) end
  return x,y,z end
 error("unmocked "..n)
end
vise={events={emit=function(key,value) assert(key=="sq.wheelie.stand");standSignal=value end},native={call=call,handle_valid=function()return true end},input={pad_connected=function()return connected end,pad_type=function()return family end,pad_is_down=function(b)if b=="LB" then return lbDown or buttonsDown end;if b:find("^DPAD") then return dpad==b end;assert(b=="B" or b=="X" or b=="Y" or b=="RB" or b=="A" or b=="RS");return buttonsDown end,pad_just_pressed=function(button)if button=="RB" then local p=fingerPressed;fingerPressed=false;return p end;if button=="A" then local p=crossPressed;crossPressed=false;return p end;if button=="RS" then local p=stickPressed;stickPressed=false;return p end;if button=="X" then local p=squarePressed;squarePressed=false;return p end;if button=="Y" then local p=trianglePressed;trianglePressed=false;return p end;assert(button=="B");local p=pressed;pressed=false;return p end,pad_axis=function(n)if n=="LT" then return brake end;return axes[n] or 0 end},anim={pose={is_available=function()return true end,set_many=function(p,b,o)
 assert(p=="ped" and o.ttl==130 and o.weight>=0 and o.weight<=1)
 pose=b;poseCount=poseCount+1
 local count=#b
 if count==4 then mockBusy=true end -- working the body out a second time is the mock's cost, not the game's
 local gearOnly=gearLoc[b[1].bone]~=nil
 local seatedUpper=false
 local warm=count==1 and o.additive and b[1].bone=="SKEL_Head"
 if count==1 and not warm and not arm then probeCount=probeCount+1 end
 if warm then assert(onground and b[1].rot.w==1 and b[1].rot.x==0 and b[1].rot.y==0 and b[1].rot.z==0,"nonidentity warmup");warmCount=warmCount+1 end
 local arm=count==4 and b[1].bone:match("^SKEL_L_")~=nil or count==3 and (b[1].bone:match("^SKEL_[LR]_UpperArm")~=nil or b[1].bone=="SKEL_L_Thigh") or count==1 and b[1].bone=="Watch_Root"
 local back=count==9 and b[1].bone=="SKEL_Spine0" and b[9].bone=="SKEL_R_Clavicle"
 if back then mockBusy=true;backs=(backs or 0)+1 end
 if count==3 then mockBusy=true end
 assert(count==1 or arm or back or count==4 or (count>=18 and count<=45),"unexpected pose channel count "..count)
 assert(o.additive==warm,"mixed additive and absolute batches can corrupt the live rig")
 if count>=22 then standingBatches=standingBatches+1;end
 for _,row in ipairs(b) do if row.bone=="SKEL_Head" and not o.additive then lowestWeight=math.min(lowestWeight,o.weight) end end
 for _,row in ipairs(b) do
     local n=row.bone
     if n=="Watch_Root" then
         assert(not watchParked and row.pos and row.rot,"watch not worn or missing frame")
     elseif gearLoc[n] then
         assert(not o.additive and row.pos and (row.rot or n=="Ponytail_Root"),"gear restore must be original local frame")
         if n=="Ponytail_Root" then assert(not row.rot,"hair rotation must remain native") end
         gearRepairs=gearRepairs+1
     else
         n=n:match('^SKEL_(.+)') or n
         assert(n~="Pelvis" and n~="Spine_Root","shared stand-in channel written")
         local limb=n:match("^[LR]_") and not n:match("Toe") and rig.loc[n]
         assert((row.pos~=nil)==(n=="ROOT" or fp and limb~=nil and limb~=false),"non-root translation or missing root position ("..n..")")
         if count<=4 then assert(arm and n:match("^[LR]_") or n=="ROOT" or n:match("^Neck") or n=="Head","seated body changed") end
     end
     activeRows[n]={row=row,additive=o.additive,weight=o.weight} -- set_many MERGES
 end
 local out={}
 for _,n in ipairs(M.names) do
     local op=activeRows[n];local row=op and op.row
     if n=="ROOT" then
         local d=M.v(0,0,0)
         if row and rootWritable then
             -- Native root parent = ped entity basis, here world axes;
             -- reconstruct into bike coordinates.
             local c,s=math.cos(math.rad(pitch)),math.sin(math.rad(pitch))
             local a=row.pos
             local x,y,z=pedOrigin[1],pedOrigin[2]*c-pedOrigin[3]*s,pedOrigin[2]*s+pedOrigin[3]*c
             x,y,z=a.x+x+rootError,a.y+y,a.z+z
             d=M.mul(M.sub(M.v(x,y*c+z*s,-y*s+z*c),stock.ROOT.p),op.weight)
             rootAccepted=rootAccepted+1
         end
         local q=stock.ROOT.q
         if row and row.rot and rootTurns then
             local a=row.rot;rootTurned=true
             q=blendq(q,M.qmul(M.axisq(M.v(1,0,0),math.rad(-pitch)),{a.x,a.y,a.z,a.w}),op.weight)
         end
         out[n]={p=M.add(stock.ROOT.p,d),q=q}
     else
         local l=rig.loc[n];local q=l.q
         -- The bare riding clip under the rows looks down at the tank; the game itself
         -- lifts the head only on a body without them. Any weight under 1 shows it.
         if n=="Head" and activeRows.Spine0 then q=M.qmul(M.axisq(M.v(1,0,0),math.rad(-55)),q) end
         
     if n=="Pelvis" or n=="Spine_Root" then q=M.qmul(q,M.axisq(M.v(1,0,0),math.rad(sharedAngle))) end
     if n=="Spine0" then q=M.qmul(M.axisq(M.v(0,1,0),math.rad(lean)),q) end
         q=flipped(n,q)
         if row and row.rot then
             local a=row.rot;local rq={a.x,a.y,a.z,a.w}
             rq=op.additive and M.qmul(q,rq) or rq
             local sign=(q[1]*rq[1]+q[2]*rq[2]+q[3]*rq[3]+q[4]*rq[4])<0 and -1 or 1
             local blend={};local norm=0
             for i=1,4 do blend[i]=q[i]*(1-op.weight)+sign*rq[i]*op.weight;norm=norm+blend[i]*blend[i] end
             for i=1,4 do blend[i]=blend[i]/math.sqrt(norm) end
             q=blend
         end
         local at=l.p
         if fp and gameHang and hangBy[n] and activeRows.ROOT then at=M.add(at,hangBy[n]) end
         if fp and row and row.pos and gameHang~="deaf" then
             at=M.add(M.mul(at,1-op.weight),M.mul(M.v(row.pos.x,row.pos.y,row.pos.z),op.weight))
             if gameHang=="after" and hangBy[n] and activeRows.ROOT then at=M.add(at,hangBy[n]) end
         end
         out[n]=M.worldof(out[M.parent[n]],{p=at,q=q})
     end
 end
 extras(out)
 for _,n in ipairs(gearNames) do
   local op=activeRows[n]
   local l=gearLoc[n]
   if op then
     local a,q=op.row.pos,op.row.rot
     l={p={a.x,a.y,a.z},q=q and {q.x,q.y,q.z,q.w} or gearLoc[n].q}
   end
   out[n]=M.worldof(out[gearParents[n]],l)
   -- Reproduce a secondary head helper held in native position during pose.
   if freezeHelper and n=="BM_Head" and activeRows.ROOT and activeRows.Spine0 and not op then out[n]=stock[n] end
   if freezeHair and n=="Ponytail_Root" and activeRows.ROOT and activeRows.Spine0 and not op then out[n]={p=M.add(out[n].p,{0,.13,0}),q=out[n].q} end
 end
 local a,b=out.Head.q,stock.Head.q
 local similarity=math.abs(a[1]*b[1]+a[2]*b[2]+a[3]*b[3]+a[4]*b[4])
 assert(similarity>0.55,"head flipped away from sampled orientation")
 local watch=activeRows.Watch_Root
 if watch then
   local a,q=watch.row.pos,watch.row.rot
   out.Watch_Root=M.worldof(out.ROOT,{p={a.x,a.y,a.z},q={q.x,q.y,q.z,q.w}})
 else out.Watch_Root=stock.Watch_Root end
 if count==4 and not arm and not gearOnly and not activeRows.ROOT and not activeRows.L_Thigh and not activeRows.L_Hand then
   for _,n in ipairs(M.names) do
     if not n:match("^Neck") and n~="Head" then
       assert(M.length(M.sub(out[n].p,stock[n].p))<0.0001,"seated non-neck bone moved: "..n)
       for j=1,4 do assert(math.abs(out[n].q[j]-stock[n].q[j])<0.0001,"seated non-neck bone rotated: "..n) end
     end
   end
 end
 if seatedUpper then
   for _,n in ipairs({"ROOT","Pelvis","L_Thigh","R_Thigh","L_Calf","R_Calf","L_Foot","R_Foot"}) do assert(M.length(M.sub(out[n].p,stock[n].p))<.0001,"seated lower body overridden") end
   for _,n in ipairs({"L_Hand","R_Hand"}) do assert(M.length(M.sub(out[n].p,stock[n].p))<.006,"seated grip lost") end
 end
 posed=out
 -- Native attachment passes follow already-correct locators; only frozen
 -- helper recovery may require a one-time explicit refresh.
 if not freezeHelper or not activeRows.ROOT or activeRows.BM_Head then hatWorld=out.PH_Hat_loc.p end
 return true
 end,clear_all=function()cleared=cleared+1;posed=nil;activeRows={};return true end}},storage={set=function(k,v)storage[k]=v;return true end,remove=function(k)storage[k]=nil;return true end},joaat=function(n)return n end,log=function(s)assert(not lowFoot and pitch>=35 or not s:find("reference refreshed",1,true),"captured dangling launch foot");assert(not s:find("native riding unchanged",1,true),s);if s:find("SQ wheelie ref ",1,true) then assert(#s<230,"truncated calibration");calibrationLines=calibrationLines+1 end;print(s) end}
-- Fingers, curled round the grip: their own numbers, and their own batch.
do
 local take=vise.anim.pose.set_many
 fingerRows,fingerBatches={},0
 local bend,along=M.axisq(M.v(0,0,1),math.rad(-48)),M.arc(M.v(1,0,0),M.v(0,1,0))
 function fingerAt(n) local s,w,j=n:match("^(.)_Finger(%d)(%d)$");local f=(posed or stock)[s.."_Hand"];f={p=f.p,q=M.qmul(f.q,along)}
  for i=0,tonumber(j) do f={p=M.add(f.p,M.rotate(f.q,M.v(i==0 and .08 or .035,i==0 and (tonumber(w)-2)*.02 or 0,0))),q=M.qmul(f.q,bend)} end
  return f end
 -- As in the game: 41403 is the left thumb, 41323 the left first finger, 16763 the right little one.
 for i,first in ipairs({41403,41323,41307,41355,41339}) do for j=0,2 do tags[first+j]="L_Finger"..(i-1)..j;tags[first-24576+j]="R_Finger"..(i-1)..j end end
 vise.anim.pose.set_many=function(p,b,o)
  if not b[1].bone:match("_Finger") then return take(p,b,o) end
  assert(#b==15 and o.ttl==130 and not o.additive,"odd finger batch: "..#b)
  fingerBatches=fingerBatches+1;if fingerRows["SKEL_L_Finger00"] and b[1].bone:match("_L_") then fingerRows={} end
  for _,row in ipairs(b) do assert(not row.pos and math.abs(row.rot.w)<=1.0001);fingerRows[row.bone]=row.rot end
  return true end
end
-- Whatever moves his body (fingers wear nothing), in any pose, move or change between them: the clothes hear of it.
bodySent,unheard,bodyTicks=false,0,0
do local take=vise.anim.pose.set_many
 vise.anim.pose.set_many=function(p,b,o) if not o.additive and o.weight>.02 and #b>1 and not b[1].bone:match("_Finger") then bodySent=true end;return take(p,b,o) end
end
local oldRequire=require
require=function(n) if n=="wheelie_pose_math" then return M end;return oldRequire(n) end
local R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))()

local ui={hud=function(fn)hud=fn;return {} end,hints=function(rows)error("virtual XInput must not choose Xbox glyphs") end,
 draw={width=function()return 1920 end,shape=function(n)assert(n=="circle");shapes=shapes+1 end,cap_size=function()return 22 end,rect=function()end,text=function(s)label=s;labels[s]=true end},
 look={hints={right=40,cap_top=991,cap=17,button=30,button_top=985,word_gap=10,outline=1,tracking=1}}}
R.bind_ui(ui,function()return menu end)
local maxSteps=0
local shape=M.shape(ref,rear,nil,M.v(0,rear[2]+.42,rear[3]))
local ground=M.length(toeLocal.p)*.24+.012
local hold={L_Toe0=M.v(-.072,shape.step-.11,shape.pad+ground),R_Toe0=M.v(.072,shape.step-.11,shape.pad+ground),L_Hand=ref.L_Hand.p,R_Hand=ref.R_Hand.p}
local function step(n,dt)
    for i=1,n do
        flip=math.max(0,math.min(1,flip+(held.INPUT_INTERACT_MIDDLE_FINGER and 1 or -1)*(dt or 1/60)/.25));held={}
        if poseCount==sentLast and (flip>0 or tricks) then quiet=quiet+(dt or 1/60);if quiet>.13 then posed=nil;activeRows={} end else quiet=0 end;sentLast=poseCount -- the ttl of the rows
        updateStock()
        label=nil;labels={};hud()
        local count=0
        mockBusy=false
        debug.sethook(function() if not mockBusy then count=count+100 end end,"",100)
        gasHeld=R.tick(dt or 1/60,"bike","street",enabled,menu,not onground and not vendorEnded,true,designPitch)
        debug.sethook()
        maxSteps=math.max(maxSteps,count)
        if bodySent then bodyTicks=bodyTicks+1;unheard=storage.sq_wheelie_view and 0 or unheard+1;assert(unheard<3,"a pose the clothes do not hear of") end;bodySent=false
        -- Includes expensive mock-native bone reconstruction; retain headroom
        -- below VISE's 120k Luau budget. PUC Lua counts are a proxy, not VISE itself.
        assert(count<90000,"unbounded wheelie callback: "..count)
    end
end
-- A lift starts with five neck frames rather than the prior 28-bone
-- whole-body native capture. This is the actual synchronous native cost.
pitch=0;onground=true;step(15);assert(warmCount==1 and standingBatches==0 and not label and not storage.sq_wheelie_view,"grounded warmup not invisible or not one-shot")
posed=nil;activeRows={} -- native TTL expires the grounded identity
pitch=19;onground=false;step(1);assert(boneCoordCalls<=15,"wheel-up callback performs whole-body bone sampling")
step(70) -- slow first lift used to capture the launch clip at 19 degrees
pitch=60;lowFoot=true;step(10)
lowFoot=false;step(38);assert(poseCount==warmCount and storage.sq_wheelie_view:match(',r[01]%.%d%d,h[-%d%.]+,[-%d%.]+,d0%.0$') and not next(activeRows),"stock sitting overridden")
-- The game's own Circle on a bike is a kick: both buttons are the stances' from the wheel-up on.
assert(kick>=100 and handbrake==kick and jumpOff==kick,"the kick or the handbrake still answers Circle/Square before the prompts")
local a=storage.sq_wheelie_view
for i=1,60 do
    step(1)
end
assert(lookBehind>0 and has("KNEE-KNOCKER") and has("STAND UP") and has("SPREADER") and shapes>0,"both contextual prompts must unlock while seated")
assert(standFallbacks==0,"first lift incorrectly skipped primary stand fit")
assert(standingBatches==0 and rootAccepted==0,"automatic stance or root probe happened without a selection")
pressed=true
local outside=ref.L_Foot.p[1]
for frame=1,120 do
    step(1)
    if posed then outside=math.min(outside,posed.L_Foot.p[1]) end
end
assert(outside<math.min(ref.L_Foot.p[1],posed.L_Foot.p[1])-.035,"boot cut directly across pillion")
assert(has("SIT DOWN") and has("STAND UP") and storage.sq_wheelie_view~=a,"Circle knee selection failed")
assert(rootAccepted>0 and standingBatches>0)
assert(gearRepairs>0 and attachmentUpdates==1,"helper correction should refresh only once, not every tick")
assert(M.length(M.sub(hatWorld,posed.PH_Hat_loc.p))<.0001,"external hat not attached to posed locator")
assert(calibrationLines>=10,"calibration not stored in short log lines")
assert(activeRows.Ponytail_Root and not activeRows.Ponytail_Root.row.rot,"hair root repair missing or froze normal rotation")
assert(activeRows.Watch_Root and M.length(M.sub(posed.Watch_Root.p,M.worldof(posed.L_Forearm,watchOffset).p))<.003,"watch did not follow wrist")
assert(M.length(M.sub(posed.BM_Head.p,posed.Head.p))<.0001,"head helper stayed on stock pose")
assert(M.length(M.sub(posed.L_Calf.p,M.v(rear[1]-.045,shape.step+.125,shape.seat-.003)))<.012,"left knee not down on the seat")
assert(posed.Pelvis.p[3]-ref.Pelvis.p[3]>.08,"hips did not rise")
for _,n in ipairs({"R_Foot","L_Hand","R_Hand"}) do assert(M.length(M.sub(posed[n].p,ref[n].p))<.001,n.." contact lost") end
local knee=posed.L_Calf.p
local ankle=posed.L_Foot.p
local toe=posed.L_Toe0.p
local function worldHeight(p) local _,_,z=transform(table.unpack(p));return z end
assert(worldHeight(ankle)<worldHeight(knee)+.02 and worldHeight(ankle)>worldHeight(knee)-.35,"ankle not alongside tail")
local _,ky=transform(table.unpack(knee));local _,ay=transform(table.unpack(ankle))
assert(ky-ay<.50,"left ankle extends too far rearward in world space")
assert(worldHeight(posed.Head.p)-worldHeight(ref.Head.p)>.24,"head remains crouched at actual 60 degree pitch")
assert(worldHeight(toe)<worldHeight(ankle)+.02,"boot should not point up")
-- Reproduce the live issue: native root drifts by ~10 cm and the shared
-- pelvis/spine rotate as the stock wheelie clip changes. Unlike additive
-- pose deltas, absolute targets must still hit the knee and grip contacts.
drift={.06,.05,-.06};sharedAngle=8
step(12)
assert(has("SIT DOWN"),"native clip drift canceled stance")
assert(M.length(M.sub(posed.L_Calf.p,knee))<.006,"knee drifted")
for _,n in ipairs({"R_Foot","L_Hand","R_Hand"}) do assert(M.length(M.sub(posed[n].p,ref[n].p))<.006,n.." clip drift lost contact") end
drift={0,0,0};sharedAngle=0;step(12)
-- Higher wheelie pitch does not turn the folded calf into a toe drag.
pitch=78;step(18)
assert(has("SIT DOWN") and M.length(M.sub(posed.L_Calf.p,knee))<.006)
assert(worldHeight(posed.L_Foot.p)>worldHeight(posed.L_Calf.p)-.38)
assert(worldHeight(posed.L_Toe0.p)<worldHeight(posed.L_Foot.p)+.025)
assert(worldHeight(posed.Head.p)-worldHeight(ref.Head.p)>.30,"head not rising in world space at 78 degrees")
assert(worldHeight(posed.Pelvis.p)-worldHeight(ref.Pelvis.p)>.08,"hip not rising in world space")
local forward=M.v(0,math.cos(math.rad(pitch)),-math.sin(math.rad(pitch)))
local face=M.rotate(posed.Head.q,M.unit(M.v(.055267,.278055,-.000191)))
assert(M.dot(face,forward)>.75,"head not facing the world horizon")
pitch=60;step(18)
local b=storage.sq_wheelie_view
assert(b:match(",@%d+,r[%d%.]+,h[%d%.-]+,[%d%.-]+,d[%d%.]+$"),"camera heartbeat missing")
-- In first person the view ends up at her eyes, wherever the game's camera sits.
fp=true;step(120,1/60)
do
    local x,y,z=storage.sq_wheelie_view:match("^([^,]+),([^,]+),([^,]+),")
    local cx,cy,cz=transform(table.unpack(gameCam))
    local h=posed.Head
    local ex,ey,ez=transform(table.unpack(M.add(h.p,M.rotate(h.q,M.add(M.mul(M.unit(M.v(.055267,.278055,-.000191)),.12),M.v(.09,0,0))))))
    local dx,dy,dz=cx+x-ex,cy+y-ey,cz+z-ez
    assert(math.abs(dx)<.03 and math.abs(dy)<.05 and dz>.05 and dz<.25,string.format("first-person view not at the rider's eyes: %.2f %.2f %.2f",dx,dy,dz))
end
b=storage.sq_wheelie_view
step(22)
assert(storage.sq_wheelie_view~=b,"stationary pose did not refresh renderer mailbox")
squarePressed=true
local previousHead=posed.Head.p
local beforeClear=cleared
for i=1,65 do
    step(1)
    assert(M.length(M.sub(posed.Head.p,previousHead))<.045,"direct stance transition snapped head")
    previousHead=posed.Head.p
end
assert(cleared==beforeClear and has("SIT DOWN") and has("FLAMINGO") and has("KNEE-KNOCKER"),"Square did not blend directly to stand")
for _,n in ipairs({"L_Toe0","R_Toe0","L_Hand","R_Hand"}) do assert(M.length(M.sub(posed[n].p,hold[n]))<.006,n.." contact lost in stand") end
assert(worldHeight(posed.Head.p)-worldHeight(ref.Head.p)>.2,"stand not raised")
-- The body follows the bike's actual world-space movement; a brief bump
-- changes the relative root by a bounded amount, without breaking contacts.
assert(standSignal,"standing camera signal missing")
rootError=.025;step(55)
for _,n in ipairs({"L_Toe0","R_Toe0"}) do assert(M.length(M.sub(posed[n].p,hold[n]))<.003,"persistent peg drift") end
rootError=0;step(55)
local stable=M.v(table.unpack(posed.ROOT.p))
bikeWorldZ=.035;step(1)
local amount=M.length(M.sub(posed.ROOT.p,stable))
assert(amount>.001 and amount<.025,"body bob didn't react to bike bounce or was exaggerated")
for _,n in ipairs({"L_Toe0","R_Toe0","L_Hand","R_Hand"}) do assert(M.length(M.sub(posed[n].p,hold[n]))<.006,n.." contact lost over bump") end
bikeWorldZ=0;step(45)
assert(M.length(M.sub(posed.ROOT.p,stable))<.008,"body bob did not settle") -- the idle sway itself is a few mm
-- Plumb: degrees the chest and the hips lean ahead of upright in the WORLD.
local function plumb(from,to)
 local _,y,z=transform(table.unpack(posed[from].p));local _,Y,Z=transform(table.unpack(posed[to].p))
 return math.deg(math.atan(Y-y,Z-z))
end
for i=1,30 do pitch=60-i*.4;step(1) end
step(60);local lowChest,lowHips=plumb("Spine0","Head"),plumb("R_Foot","R_Thigh");local lowHead=posed.Head.p
for i=1,60 do pitch=48+i*.4;step(1) end
step(60)
-- Fixed to the bike they would both tip back by the 24 degrees it rose.
assert(has("SIT DOWN") and math.abs(plumb("Spine0","Head")-lowChest)<14 and math.abs(plumb("R_Foot","R_Thigh")-lowHips)<19,"body did not stay plumb as the bike rose")
assert(M.length(M.sub(posed.Head.p,lowHead))>.02,"head/upper body locked as pitch changed")
for _,n in ipairs({"L_Toe0","R_Toe0","L_Hand","R_Hand"}) do assert(M.length(M.sub(posed[n].p,hold[n]))<.006,n.." reactive contact lost") end
assert(M.length(M.sub(posed.Watch_Root.p,M.worldof(posed.L_Forearm,watchOffset).p))<.003,"watch motion lost")
for i=1,30 do pitch=72-i*.4;step(1) end;step(45)


squarePressed=true;step(65);pressed=true;step(65);assert(has("SIT DOWN") and has("STAND UP") and M.length(M.sub(posed.L_Calf.p,knee))<.006,"direct stand->knee failed")
pressed=true
local previousRoot=posed.ROOT.p
for i=1,65 do
    step(1)
    assert(M.length(M.sub((posed or stock).ROOT.p,previousRoot))<.045,"seat transition root snapped")
    previousRoot=(posed or stock).ROOT.p
end
assert(has("KNEE-KNOCKER") and has("STAND UP") and not next(activeRows) and storage.sq_wheelie_view:match(',r1%.00,h'),"same stance button did not ease to native seated")
assert(lowestWeight>.999,"a pose was blended with the bare riding clip: the head bows")
-- Up from the seat and back down, pose to pose: the head turns evenly, also where the
-- rows begin and end, and nothing jumps when they are let go.
for _,hz in ipairs({30,60,120}) do for _,turning in ipairs({0,14,-14}) do lean=turning;step(2);for _,way in ipairs({{"knee"},{"stand"},{"knee","stand"},{"stand","flamingo"}}) do
    local last,turned,moved=stock,0,0
    local function follow(n) for i=1,n do step(1,1/hz);local now=posed or stock
        turned=math.max(turned,M.angle(now.Head.q,last.Head.q)*hz)
        for _,bone in ipairs({"ROOT","Head","Spine6","L_UpperArm","R_UpperArm","L_Foot","R_Foot","L_Calf","R_Calf"}) do moved=math.max(moved,M.length(M.sub(now[bone].p,last[bone].p))*hz) end
        last=now end end
    local function press(what) if what=="knee" then pressed=true elseif what=="flamingo" then stickPressed=true else squarePressed=true end end
    for _,what in ipairs(way) do press(what);follow(hz) end
    press(way[#way]=="flamingo" and "stand" or way[#way]);follow(math.floor(hz*1.5))
    assert(not next(activeRows),"not seated again after "..table.concat(way," and "))
    if os.getenv("SHOW") then print(string.format("%3d Hz, leaning %3d, seated > %-12s > seated: head turns %.0f deg/s, fastest joint %.1f m/s",hz,turning,table.concat(way," > "),turned,moved)) end
    assert(turned<300,"the head twitches in a change: "..math.floor(turned).." deg/s")
    assert(moved<7,"something jumps in a change: "..moved)
end end end
lean=0;step(2)
assert(not standSignal,"standing camera tilt leaked into stock seated")
family="xbox";step(3);assert(has("KNEE-KNOCKER") and has("STAND UP"))
squarePressed=true;step(65);assert(has("SIT DOWN") and has("FLAMINGO"),"Xbox X stand unavailable")
local disabled=lookBehind;cinematic=true;pressed=true;step(3);assert(not label and lookBehind>disabled,"a cinematic view let the kick through")
cinematic=false;step(3);assert(has("SIT DOWN"))
fp=false;step(2);assert(storage.sq_wheelie_view and has("SIT DOWN"),"pose mailbox must survive a camera mode switch; viewport independently gates FP")
fp=true;step(20);assert(storage.sq_wheelie_view)
-- Disable while standing: stock animation and camera displacement are released.
local beforeOff=poseCount
enabled=false;step(2)
assert(not posed and not storage.sq_wheelie_view and not label and poseCount==beforeOff)
step(90);assert(not posed and poseCount==beforeOff and not label)
enabled=true;step(20);assert(poseCount==beforeOff and not next(activeRows),"seated should have no override after enable")
pitch=9;onground=true;step(40);assert(cleared>0 and not storage.sq_wheelie_view and not label)
disabled=lookBehind;pressed=true;step(10);assert(lookBehind==disabled and not label)
pressed=false -- the mock keeps an unread press, a real one lasts a tick
-- Reuse the same controller after landing at the actual live test framerate.
pitch=60;onground=false;step(3,1/30)
pitch=5;onground=true;step(15,1/30)
pitch=60;onground=false;family="dualshock";step(20,1/30)
assert(not label,"unlocked before the wheel settled")
step(34,1/30)
;assert(has("KNEE-KNOCKER") and has("STAND UP"),"manual stance prompts not reached at 30 Hz")
pressed=true;step(45,1/30);assert(has("SIT DOWN"))
-- A clean landing keeps the poses: the next lift has them without another
-- search, also for a button pressed in the first moment.
pitch=9;onground=true;step(30,1/30);assert(not label,"prompts on the ground")
local given=kick;step(3,1/30);assert(kick==given,"buttons not given back on the ground")
pitch=60;onground=false;step(12,1/30);boneCoordCalls=0;pressed=true;step(3,1/30);assert(not next(activeRows) and boneCoordCalls<30,"kept poses were fitted again")
step(45,1/30);assert(has("SIT DOWN") and M.length(M.sub(posed.L_Calf.p,M.v(rear[1]-.045,shape.step+.125,shape.seat-.003)))<.012,"early Circle was lost")
-- The head goes where the camera looks and never just stands still.
local function facing() local f=M.rotate(posed.Head.q,M.unit(M.v(.055267,.278055,-.000191)));return f[1] end
fp=false;camHeading=-45;step(60,1/30);assert(facing()>.35,"head does not follow the camera to the right")
camHeading=45;step(60,1/30);assert(facing()<-.35,"head does not follow the camera to the left")
camHeading=0;step(60,1/30);local low,high=9,-9
for i=1,90 do step(1,1/30);low=math.min(low,facing());high=math.max(high,facing()) end
assert(high-low>.02 and math.abs(high+low)<.3,"head is locked or wanders")
fp=true;step(10,1/30)
for _,n in ipairs({"R_Foot","L_Hand","R_Hand"}) do assert(M.length(M.sub(posed[n].p,ref[n].p))<.006,n.." let go while moving") end
-- Circle held through the landing must not become a kick on the ground.
buttonsDown=true;pitch=9;onground=true;step(30,1/30);given=kick;step(5,1/30);assert(kick==given+5,"a held Circle kicks at the landing")
buttonsDown=false;step(2,1/30);given=kick;step(5,1/30);assert(kick==given,"kick stays blocked on the ground")
pitch=60;onground=false;step(50,1/30);pressed=true;step(45,1/30);assert(has("SIT DOWN"))
-- One-frame touchdown and immediate next wheelie used to leave landing
-- latched. New lift must rearm without requiring a longer ground wait.
local probesBefore=probeCount
pitch=9;onground=true;step(1,1/30)
pitch=60;onground=false;step(90,1/30)
assert(has("KNEE-KNOCKER") and has("STAND UP"),"rapid touchdown did not rearm stance prompts")
squarePressed=true;step(45,1/30);assert(has("SIT DOWN"))
assert(probeCount==probesBefore,"repeat wheelie bounced through another probe")
vendorEnded=true;step(25,1/30)
assert(not label and not next(activeRows) and not storage.sq_wheelie_view,"vendor cancellation left active pose")
vendorEnded=false
pitch=9;onground=true;step(24,1/30);assert(not label)
freezeHelper=false;freezeHair=false;watchParked=true;local prevRefresh=attachmentUpdates;pitch=60;onground=false;step(90,1/30);squarePressed=true;step(55,1/30);assert(has("SIT DOWN") and attachmentUpdates==prevRefresh+1 and not activeRows.Watch_Root,"one settled attachment update or parked watch guard failed")
pitch=9;onground=true;step(24,1/30);freezeHelper=true;freezeHair=true;watchParked=false
-- Simulate the actual VISE shared-channel behavior: the ROOT row may
-- be accepted but ignored. No body overrides or misleading prompt may follow.
R.reset() -- new mount, require fresh capability check
rootWritable=false;fp=false
local prev=standingBatches
pitch=60;onground=false
step(90,1/30);pressed=true;step(60,1/30)
assert(standingBatches-prev<40 and not activeRows.ROOT,"a body that cannot be moved kept a distorted stance")
assert(not posed and not next(activeRows),"failed root should release all pose rows")
prev=standingBatches;fp=true;step(20,1/30)
assert(storage.sq_wheelie_view and storage.sq_wheelie_view:match("^%-?0%.00000,%-?0%.00000,%-?0%.00000,.*r1%.00,h"),"seated in first person the view leaves the game's place")
assert(storage.sq_wheelie_view,"seated in first person the horizon is held too")
-- Failure must affect one lift only. After touching down, the next lift
-- with a writable channel must automatically stand again.
pitch=9;onground=true;step(1,1/30)
rootWritable=true;pitch=60;onground=false;step(90,1/30);pressed=true;step(50,1/30)
assert(standingBatches>prev and has("SIT DOWN"),"failed lift prevented next automatic stance")
-- Live regression: preferred seat target fails, but the proven
-- fit at the sampled wheel-up angle still automatically activates.
pitch=9;onground=true;step(5,1/30)
R.reset() -- forget the kept poses
pitch=60;onground=false;rejectPreferred=true
local previous=standingBatches
step(100,1/30);pressed=true;step(40,1/30)
assert(legacyCalls>0 and standingBatches>previous and has("SIT DOWN"),"preferred fit rejection suppressed legacy stance")
assert(M.length(M.sub(posed.L_Calf.p,M.add(rear,M.v(-.07,.015,.07))))<.006,"fallback knee misses seat")
-- A nonempty but unworkable preferred search must also yield promptly.
pitch=9;onground=true;step(5,1/30)
R.reset() -- forget the kept poses
pitch=60;onground=false;rejectPreferred=false;slowPreferred=true
previous=standingBatches
-- 19 ticks more than it had: those are the spreader's, which used to lose every turn here.
step(139,1/30);pressed=true;step(40,1/30)
assert(standingBatches>previous and has("SIT DOWN") and has("STAND UP") and has("SPREADER"),"unreachable preferred search starved another pose")
-- FP native rendering flag can be false and the preferred stand fit
-- can fail. The reduced-lift fallback must still unlock Square.
pitch=9;onground=true;step(30,1/30)
R.reset() -- forget the kept poses
pitch=60;onground=false;pretendNoGameplayFP=true;fp=true;failStandPrimary=true;slowPreferred=false
step(110,1/30);assert(has("STAND UP") and standFallbacks>0,"FP or rejected stand fit hid Square")
squarePressed=true;step(60,1/30);assert(has("SIT DOWN"),"FP Square did not select stand")
local prior=posed.ROOT.p
forceSolveFailure=true
for i=1,22 do
    step(1,1/60)
    assert(M.length(M.sub((posed or stock).ROOT.p,prior))<.049,"transient solve failure snapped root")
    prior=(posed or stock).ROOT.p
end
forceSolveFailure=false
local limit=activeRows.ROOT.weight
for i=1,65 do
 step(1)
 local weight=activeRows.ROOT and activeRows.ROOT.weight or 0
 assert(weight<=limit+.0001,"pose regained weight during failed return")
 limit=weight
end
assert(has("STAND UP"),"failed live frame did not rearm stand")
squarePressed=true;step(80)
assert(activeRows.ROOT and activeRows.ROOT.weight>.99)
-- The bike moving on by a frame between two reads is not a mismatch, however often.
for i=1,60 do jumpAfter=6+i%9;step(1) end;jumpAfter=nil;step(2)
assert(next(activeRows) and has("SIT DOWN"),"a frame's travel between two reads sat the rider down")
-- In first person, and for a second after the view was switched, a body that is off is
-- no reason to give the pose up; seen from outside it is, but the buttons stay.
corruptRig=true;step(30);assert(next(activeRows) and has("SIT DOWN"),"first person lost the pose and its buttons")
corruptRig=false;fp=false;corruptRig=true;step(20);assert(next(activeRows),"the switch of view sat the rider down")
corruptRig=false;step(90);assert(next(activeRows));corruptRig=true;step(5)
assert(not next(activeRows),"gross mismatch did not release")
corruptRig=false;step(15);assert(not next(activeRows) and has("STAND UP"),"corrupt stance reactivated or its buttons gone")
for i=1,2 do squarePressed=true;step(80);assert(has("SIT DOWN") and next(activeRows),"no second try");corruptRig=true;step(5);corruptRig=false end
step(15);assert(not next(activeRows) and not label,"a body that is always off is offered for ever")
-- A fresh ride for what the user asked for after seeing Batch 198 in the game.
R.reset();pitch=9;onground=true;connected=true;fp=false;step(30,1/30)
local function hairBehind()
 local p=math.rad(pitch);local fw=M.v(0,math.cos(p),-math.sin(p))
 return -M.dot(M.sub(M.add(posed.Head.p,M.rotate(posed.Head.q,M.v(.1549,-.0604,0))),posed.Neck0.p),fw)
end
failStandPrimary=false;pretendNoGameplayFP=false
pitch=60;onground=false;step(110,1/30);assert(has("SPREADER"),"Triangle's pose not offered")
trianglePressed=true;step(60,1/30)
assert(has("SIT DOWN") and has("KNEE-KNOCKER") and has("STAND UP"),"Triangle did not select the spreader")
for _,n in ipairs({"L","R"}) do
 local sign=n=="L" and -1 or 1
 assert(posed[n.."_Foot"].p[1]*sign>.40 and worldHeight(posed[n.."_Foot"].p)>worldHeight(posed.Pelvis.p)+.35,"legs not up and apart")
 assert(M.length(M.sub(posed[n.."_Hand"].p,ref[n.."_Hand"].p))<.006,"spreader let go of the bars")
end
assert(posed.Pelvis.p[2]<shape.tank[1]-.05 and posed.Pelvis.p[2]>shape.tank[1]-.25 and posed.Pelvis.p[3]>shape.seat+.10 and posed.Pelvis.p[3]<shape.tank[2]+.12,"not sat against the back of the tank")
assert(activeRows.RB_L_Hip and activeRows.RB_R_Hip and M.angle(M.localof(posed.L_Thigh,posed.RB_L_Hip).q,clothLocal(posed,"L"))<1,"frozen cloth helpers not carried with the thigh");assert(hairBehind()>.005,"hair falls past the throat (spreader)")
squarePressed=true;step(60,1/30);assert(hairBehind()>.005,"hair falls past the throat (stand)")
pressed=true;step(60,1/30);assert(hairBehind()>.005,"hair falls past the throat (knee)")
trianglePressed=true;local before=posed.L_Calf.p
local pace=0
for i=1,150 do step(1);local d=M.length(M.sub(posed.L_Calf.p,before));assert(d<.21 and math.abs(d-pace)<.12,"knee flicks from knee-knocker to spreader");pace=d;before=posed.L_Calf.p end
assert(posed.L_Foot.p[1]<-.40,"knee-knocker to spreader did not arrive")
-- Triangle is also how one jumps off: never with the wheel up, nor while it is held at the landing.
local jumps=jumpOff;step(5,1/30);assert(jumpOff==jumps+5,"Triangle jumps off in a wheelie")
buttonsDown=true;pitch=9;onground=true;step(30,1/30);jumps=jumpOff;step(5,1/30);assert(jumpOff==jumps+5,"held Triangle jumps off at the landing")
buttonsDown=false;step(3,1/30);jumps=jumpOff;step(5,1/30);assert(jumpOff==jumps,"cannot get off the bike on the ground")
-- The same bike again, as another entity or after a menu: no new measurement.
enabled=false;step(3,1/30);enabled=true;pitch=60;onground=false;boneCoordCalls=0;step(33,1/30)
assert(has("SPREADER") and has("STAND UP") and has("KNEE-KNOCKER") and boneCoordCalls<60,"known bike measured again: "..boneCoordCalls)
-- The nose dips, is caught before the wheel touches: the buttons must come back.
pitch=20;step(12,1/30);for i=1,8 do pitch=20-i;step(1,1/30) end;assert(not label,"no landing begun")
pitch=60;step(75,1/30);assert(has("STAND UP"),"a caught wheelie left the buttons dead")
-- First person holds one boot lower on every bike, for good: still offered, and the
-- guess is not kept once the feet can be seen level.
pitch=9;onground=true;step(30,1/30);R.reset();bikeModel="other";fp=true;wrongFeet=true
pitch=60;onground=false;step(95,1/30);assert(has("STAND UP") and has("KNEE-KNOCKER") and has("SPREADER"),"no toggles when a wheelie starts in first person")
squarePressed=true;step(60,1/30);assert(has("SIT DOWN"))
for _,n in ipairs({"L_Toe0","R_Toe0"}) do assert(math.abs(posed[n].p[2]-hold[n][2])<.01,"first-person stand off the seat") end
local _,_,level=storage.sq_wheelie_view:match("^([^,]+),([^,]+),([^,]+),");assert(storage.sq_wheelie_view:match(",r1%.00,h"),"horizon share missing")
-- Steady: over a bobbing, turning ride her eyes in the world move far less than the bike.
wrongFeet=false
-- As the player shows it: read a little later, eased in two stages of .06 s.
local shown,first,late=nil,nil,{}
local lo,hi,clo,chi,jerk,last,lastV=9,-9,9,-9,0,nil,nil
for i=1,480 do
 local t=i/60
 pitch=60+4*math.sin(t*2.2)+1.2*math.sin(t*7);step(1,1/60)
 local _,_,z=storage.sq_wheelie_view:match("^([^,]+),([^,]+),([^,]+),")
 late[#late+1]=tonumber(z);local to=late[math.max(1,#late-2)]
 local part=1-math.exp(-1/60/.06)
 first=first and first+(to-first)*part or to;shown=shown and shown+(first-shown)*part or to
 local _,_,c=transform(table.unpack(gameCam))
 local e=c+shown
 if i>150 then
  lo,hi,clo,chi=math.min(lo,e),math.max(hi,e),math.min(clo,c),math.max(chi,c)
  local V=last and e-last;if V and lastV then jerk=math.max(jerk,math.abs(V-lastV)) end;lastV=V
 end
 last=e
end
print(string.format("first person over a rocking bike: eyes move %.3f m, the game's own camera %.3f m; worst change of speed %.4f m/frame",hi-lo,chi-clo,jerk))
assert(hi-lo<.5*(chi-clo) and jerk<.004,"first person is not steadier than the game's camera")
-- The hips turn with the pose once the game was seen to take it; a game that doesn't is
-- found out and every contact holds all the same.
local function hipBend(s) local a=M.unit(M.sub(posed[s.."_Foot"].p,posed[s.."_Thigh"].p));local u=M.rotate(posed.ROOT.q,M.v(0,0,1))
 return math.deg(math.atan(u[2],u[3])+math.atan(a[2],-a[3])) end
assert(rootTurned,"hips never turned")
for _,takes in ipairs({true,false}) do
 rootTurns=takes;R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))()
 R.bind_ui(ui,function()return menu end)
 fp=false;posed=nil;activeRows={};pitch=9;onground=true;step(30);pitch=60;onground=false;step(130);squarePressed=true;step(60)
 for i=1,150 do step(1);if i>20 then for _,n in ipairs({"L_Toe0","R_Toe0","L_Hand","R_Hand"}) do local e=M.length(M.sub(posed[n].p,hold[n]));assert(e<.03,n.." slipped while the hips turned "..e) end end end
 for _,s in ipairs({"L","R"}) do local b=hipBend(s);assert(takes==(b>-8),"standing hip bent "..b) end
 trianglePressed=true;local last;for i=1,150 do step(1);if last then assert(M.length(M.sub(posed.ROOT.p,last))<.06) end;last=posed.ROOT.p end
 local b=hipBend("L");assert(not takes or b<108,"spread hip bent "..b)
 for _,n in ipairs({"L_Hand","R_Hand"}) do assert(M.length(M.sub(posed[n].p,hold[n]))<.006,"spreader let go of the bars") end
end
rootTurns=true
-- A hop in the middle of a pose, and seated, in first person: pose and view stay.
local function eyes() local x,y,z=storage.sq_wheelie_view:match("^([^,]+),([^,]+),([^,]+),");return M.v(tonumber(x),tonumber(y),tonumber(z)) end
R.reset();fp=true;pitch=9;onground=true;step(30);pitch=60;onground=false;step(150)
for _,posing in ipairs({false,true}) do
 if posing then squarePressed=true;step(90);assert(has("SIT DOWN")) end
 local was=eyes()
 airborne=true;step(18);airborne=false
 for i=1,40 do assert(storage.sq_wheelie_view and M.length(M.sub(eyes(),was))<.08,"the view fell in a hop");step(1) end
 assert(not posing or has("SIT DOWN"),"a hop sat the rider down")
end
-- Cut short and up again at once: the view waits. Not up again: it goes back.
do if not has("SIT DOWN") then squarePressed=true end;step(120);assert(has("SIT DOWN"));local was=eyes();pitch=89.5;step(3);pitch=60
 local jump=0
 for i=1,60 do step(1);assert(storage.sq_wheelie_view,"no view between two lifts "..i);local e=eyes();jump=math.max(jump,M.length(M.sub(e,was)));was=e;if os.getenv("SHOW") then print(i,storage.sq_wheelie_view) end end
 assert(jump<.40 and M.length(was)<.01,"the view did not ease down to the seat: "..jump)
 pitch=4;onground=true;step(90);assert(not storage.sq_wheelie_view,"the view stayed after the landing") end
-- First person holds the body a little askew: the knee landed 3 to 5 cm beside its spot in
-- every candidate and there was no knee-knocker. The hips go over by as much instead.
(function()
 local real,from,askew=M.solve,{},nil
 M.solve=function(...)
  local pose=real(...);local k=select(4,...)
  if pose and askew and type(k)=="table" and k.kind=="knee" and k.knee then
   from[k]=from[k] or k.shift
   -- The thigh hangs on the hip: the knee goes over with it.
   if select(5,...)==1 then pose.world.L_Calf.p=M.add(M.add(k.knee,askew),M.sub(k.shift,from[k])) end
  end
  return pose
 end
 local function fits(off)
  askew=off;from={}
  local r=assert(M.prepare(ref));r.shape=M.shape(r.ref,rear,nil,M.v(0,-.29,.37))
  local job=M.begin_fit(r,rear,78,{L=ref.L_Hand,R=ref.R_Hand},"height")
  for i=1,1500 do local done,k=M.advance_fit(job,1);if done then return k,i,from[k] end end
 end
 local plain,n0=fits(nil);local k,n,was=fits(M.v(.035,.02,0))
 if os.getenv("SHOW") then print("askew body: fit after",n0,n) end
 M.solve=real
 assert(plain,"no knee-knocker at all");assert(k,"a body seated askew has no knee-knocker")
 assert(n<n0+16,"too long a search")
end)();
-- First person: a knee-knocker that does not fit must not keep the other two waiting, on
-- whatever tick the wheelie starts.
(function()
 local real=M.advance_fit
 for late=0,2 do
  R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))();R.bind_ui(ui,function()return menu end)
  M.advance_fit=function(job,n) if job.profile=="height" or job.profile=="legacy" or job.profile=="middle" then job.work=job.work+1;return false,nil end return real(job,n) end
  fp=true;posed=nil;activeRows={};pitch=0;onground=true;step(60,1/30);pitch=9;step(20+late,1/30);pitch=60;onground=false
  local seen for i=1,150 do step(1,1/30);if has("STAND UP") and has("SPREADER") then seen=i/30;break end end
  if os.getenv("SHOW") then print("first person, no knee fits: the other two after",seen) end
  assert(seen and seen<3.4,"in first person one pose waits for another that does not fit")
 end
 M.advance_fit=real
end)();
-- The view of a pose follows the way ridden; the right stick takes it.
(function()
 R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))();R.bind_ui(ui,function()return menu end)
 fp=true;posed=nil;activeRows={};bikeAt,riderAt=0,0;pitch=0;onground=true;step(120)
 local function go(n) for i=1,n do bikeAt=bikeAt+.2;riderAt=bikeAt;step(1) end end
 local function way() local x,y=storage.sq_wheelie_view:match(",h([%d%.-]+),([%d%.-]+),d");return tonumber(x),tonumber(y) end
 pitch=9;go(20);pitch=60;onground=false;go(200)
 local x,y=way();assert(math.abs(x)+math.abs(y)<.01,"seated the view is the game's")
 assert(storage.sq_wheelie_view:match(",d0%.0$"),"seated the look is lowered")
 squarePressed=true;go(150);x,y=way();assert(math.abs(x)<.01 and y>.97,"the view does not follow the road")
 local function down() return tonumber(storage.sq_wheelie_view:match(",d([%d%.]+)$")) end
 assert(math.abs(down()-32)<.3,"a pose does not look down at the bike")
 axes.RX=.8;go(40);x,y=way();assert(y<.05,"the right stick does not have the view")
 axes.RX=0;go(200);x,y=way();assert(y>.97,"the view does not come back to the road")
 step(60);x,y=way();assert(y<.4,"standing still there is no road to follow")
 -- The eyes of the knee-knocker are at the same place over the bike whether the game answers
 -- with its own camera or with ours, and stay there over ten seconds of road.
 local function at() local x,y,z=storage.sq_wheelie_view:match("^([^,]+),([^,]+),([^,]+),");return M.v(tonumber(x),tonumber(y),tonumber(z)) end
 squarePressed=true;go(150);pressed=true;go(150);assert(has("SIT DOWN") and has("STAND UP"),"no knee-knocker to hold the view in")
 local was=at();pressed=true;go(150);assert(has("KNEE-KNOCKER"))
 camEcho=true;pressed=true;go(150);local other,most=M.length(M.sub(at(),was)),0
 for i=1,60 do go(10);most=math.max(most,M.length(M.sub(at(),was))) end
 camEcho=false
 if os.getenv("SHOW") then print("view off by",other,"creeps by",most) end
 assert(other<.02 and most<.02,"the view of a pose creeps after our own camera")
 bikeAt,riderAt=0,0
end)()
-- First person: arms and legs stay on the body wherever the game hangs them, in every pose.
for _,how in ipairs({"place","after","deaf"}) do
 R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))();R.bind_ui(ui,function()return menu end)
 fp=true;gameHang=how;posed=nil;activeRows={};pitch=0;onground=true;step(120);pitch=9;step(20);pitch=60;onground=false;step(140)
 for _,which in ipairs({"square","circle","triangle"}) do
  if which=="square" then squarePressed=true elseif which=="circle" then pressed=true else trianglePressed=true end
  step(320);assert(has("SIT DOWN"),how..": no pose in first person")
  local worst=0
  for _,b in ipairs({"L_Clavicle","R_Clavicle","L_Thigh","R_Thigh"}) do
   worst=math.max(worst,M.length(M.sub(M.localof(posed[M.parent[b]],posed[b]).p,rig.loc[b].p))) end
  print(string.format("joints, game's own place %s, %s: off by %.3f m",how,which,worst))
  assert(how=="deaf" or worst<.05,"a limb hangs beside the body in first person")
 end
end
gameHang=nil
(function()
local HZ=tonumber(os.getenv("JUMP_HZ") or "") -- one rate alone, to run them side by side
-- The jump into the spreader, from each pose: down, up off both pegs at once, down on the
-- tank. Hands on the bars all the way, no part flicks, there in under .7 s.
for _,hz in ipairs(HZ and {HZ} or {30,60,120}) do for _,from in ipairs({"seated","stand","knee"}) do for _,at in ipairs({45,60,78}) do
 R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))();R.bind_ui(ui,function()return menu end)
 fp=false;posed=nil;activeRows={};pitch=0;onground=true;step(120);pitch=9;step(20);pitch=60;onground=false;step(140);pitch=at;step(60)
 if from=="stand" then squarePressed=true elseif from=="knee" then pressed=true end
 step(110)
 local start=(posed or stock);local low,high,arrived,fast,near=9,-9,nil,0,9
 local h0,last=worldHeight(start.Pelvis.p),start
 local leftL,leftR;local track={}
 trianglePressed=true
 for i=1,hz*2 do
  step(1,1/hz);local b=posed or stock
  local h=worldHeight(b.Pelvis.p)-h0
  if not leftL then low=math.min(low,h) end;high=math.max(high,h)
  for _,n in ipairs({"Pelvis","Head","L_Foot","R_Foot","L_Calf","R_Calf"}) do local v=M.length(M.sub(b[n].p,last[n].p))*hz;if v>fast then fast=v end end
  for _,n in ipairs({"L_Hand","R_Hand"}) do assert(M.length(M.sub(b[n].p,hold[n]))<.03 or (from=="seated" and i<hz*.3),"let go of the bars in the jump") end
  if not leftL and M.length(M.sub(b.L_Foot.p,start.L_Foot.p))>.08 then leftL=i/hz end
  if not leftR and M.length(M.sub(b.R_Foot.p,start.R_Foot.p))>.08 then leftR=i/hz end
  last=b
  track[i]=b
 end
 local settled=worldHeight(last.Pelvis.p)-h0
 local legs
 for i=#track,1,-1 do local far=0 -- the boots where they stay: they swing up after he has landed
  for _,n in ipairs({"L_Foot","R_Foot"}) do far=math.max(far,M.length(M.sub(track[i][n].p,last[n].p))) end
  if far>.10 then legs=(i+1)/hz;break end end
 for i=#track,1,-1 do local far=0 -- on the tank
  for _,n in ipairs({"Pelvis"}) do far=math.max(far,M.length(M.sub(track[i][n].p,last[n].p))) end
  if far>.06 then arrived=(i+1)/hz;break end end
 if os.getenv("SHOW") then print(string.format("jump %3d Hz from %-6s at %d: loads %.3f, top %.3f, ends %.3f, boots leave %.2f/%.2f s, there after %.2f s, fastest %.1f m/s",hz,from,at,low,high,settled,leftL or -1,leftR or -1,arrived or -1,fast)) end
 assert(arrived and arrived<.7,"the jump into the spreader takes too long")
 assert(legs and legs>arrived+.05 and legs<1.2,"the legs do not swing up after the landing: "..tostring(legs))
 assert(math.abs(leftL-leftR)<=.05,"the boots do not leave together")
 assert(high>math.max(0,settled)+.03,"no jump into the spreader")
 assert(from=="seated" or low<-.03,"no loading before the jump")
 assert(fast<14,"flicks on the way into the spreader")
end end end
end)()
-- First person at speed: the game brings the rider up to the bike late, and not always at
-- the same moment of our tick. The pose is drawn with both of one frame.
do
 local function ride(late,first)
  R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))();R.bind_ui(ui,function()return menu end)
  fp=first;posed=nil;activeRows={};bikeAt,riderAt,riderReads=0,0,nil;pitch=0;onground=true;step(120)
  local n=0
  local function go(count) for i=1,count do n=n+1
   riderAt=bikeAt;bikeAt=bikeAt+.34+.07*math.sin(n*2.1)
   if not late then riderAt=bikeAt end
   riderReads=late and (n%3==0 and n%37 or 1000) or nil
   step(1) end end
  pitch=9;go(20);pitch=60;onground=false;go(140);squarePressed=true;go(110)
  assert(posed and has("SIT DOWN"),"no pose at speed in first person")
  local worst,most,last=0,0,nil
  for i=1,90 do go(1)
   for _,b in ipairs({"L_Hand","R_Hand","L_Toe0","R_Toe0"}) do worst=math.max(worst,M.length(M.sub(posed[b].p,hold[b]))) end
   if last then most=math.max(most,M.length(M.sub(posed.ROOT.p,last))) end;last=posed.ROOT.p end
  bikeAt,riderAt,riderReads=0,0,nil
  return worst,most
 end
 for _,c in ipairs({{true,true},{true,false},{false,true},{false,false}}) do
  local worst,most=ride(c[1],c[2])
  print(string.format("at speed, rider %s, first person %s: hands and boots off by %.3f m, body moves %.3f m a frame at most",c[1] and "late" or "with the bike",tostring(c[2]),worst,most))
  assert(os.getenv("SHOW") or worst<.02 and most<.01,"the pose slid along the bike at speed")
 end
end
-- Clothes that the game itself moves with the pose are left alone.
R.reset();freezeCloth=false;pitch=9;onground=true;step(30);pitch=60;onground=false;step(130);squarePressed=true;step(150)
assert(has("SIT DOWN") and not activeRows.RB_L_Hip,"helpers taken from the game although it moves them")
-- R1: the game's own finger, its button held for the player; over sitting, knee and standing, both views.
for _,view in ipairs({false,true}) do
 R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))();R.bind_ui(ui,function()return menu end)
 fp=view;gameHang=nil;posed=nil;activeRows={};armed=false;pitch=0;onground=true;step(120);pitch=9;step(20);pitch=60;onground=false;step(200)
 assert(has("FLIP OFF") and has("R1") and not next(held),"no prompt for the finger, or it is up by itself")
 local function now() return next(activeRows) and posed or stock end
 local function up(o) return M.angle(M.localof(o.L_Clavicle,o.L_UpperArm).q,rig.loc.L_UpperArm.q) end
 for _,what in ipairs({"seated","knee","stand"}) do
  if what=="knee" then pressed=true elseif what=="stand" then squarePressed=true end
  step(120)
  local base,last,fast=now(),now(),0
  local function follow(n) for i=1,n do step(1);local o=now();for _,b in ipairs({"L_Hand","L_Forearm"}) do fast=math.max(fast,M.length(M.sub(o[b].p,last[b].p))*60) end;last=o end end
  fingerPressed=true;follow(150)
  assert(has("HAND DOWN") and held.INPUT_INTERACT_MIDDLE_FINGER and held.INPUT_VEH_ATTACK,what..": the button is not kept down")
  assert(up(now())>66,what..": the game's arm does not show, "..up(now()))
  if what=="seated" then assert(not next(activeRows),"rows over the game's own seated animation") end
  assert(M.length(M.sub(now().R_Hand.p,base.R_Hand.p))<.03 and M.length(M.sub(now().Head.p,base.Head.p))<.03,what..": more than the arm moved")
  assert(M.length(M.sub(now().Watch_Root.p,M.worldof(now().L_Forearm,watchOffset).p))<.02,what..": the watch left the wrist")
  fingerPressed=true;follow(90)
  assert(not next(held) and M.length(M.sub(now().L_Hand.p,base.L_Hand.p))<.03,what..": hand not back on the grip")
  assert(what=="seated" or fast<10,what..": the arm jumps, "..fast)
  if what~="seated" then if what=="knee" then pressed=true else squarePressed=true end;step(90) end
 end
 -- Kept from one pose to the next; down for the spreader, the landing; armed never shoots.
 fingerPressed=true;step(60);squarePressed=true;step(90);assert(held.INPUT_INTERACT_MIDDLE_FINGER and up(now())>66,"lost on the way up")
 squarePressed=true;step(90);pressed=true;step(90);assert(held.INPUT_INTERACT_MIDDLE_FINGER and has("HAND DOWN"),"lost between poses")
 trianglePressed=true;step(120);assert(not next(held) and not has("HAND DOWN") and not has("FLIP OFF"),"finger in the spreader")
 trianglePressed=true;step(90);
 -- L1 is a move's while the wheel is up: no gun, and R1 stays the finger with it held.
 lbDown=true;blocked={};step(2);assert(blocked.INPUT_OPEN_WHEEL_MENU and blocked.INPUT_TOGGLE_HOLSTER and blocked.INPUT_QUICK_EQUIP_ITEM,"L1 opens the weapon wheel");assert(blocked.INPUT_VEH_AIM and blocked.INPUT_VEH_CAR_AIM and blocked.INPUT_VEH_TOGGLE_HOLSTER and blocked.INPUT_VEH_ATTACK,"L1 still draws the gun")
 fingerPressed=true;step(5);assert(has("HAND DOWN") and held.INPUT_INTERACT_MIDDLE_FINGER,"no finger with L1 held");fingerPressed=true;step(40);lbDown=false
 armed=true;fingerPressed=true;step(40);assert(held.INPUT_INTERACT_MIDDLE_FINGER and not held.INPUT_VEH_ATTACK,"armed: it would shoot")
 -- Rev bomb: L1 held is the clutch, sitting, on the knee and standing; not in the spreader.
 armed=false;if has("HAND DOWN") then fingerPressed=true;step(60) end
 local function clutch(want,what) local was,n=nil,0
  lbDown=true;step(2);assert((storage.sq_wheelie_clutch~=nil)==want and (gasHeld==.5)==want,what..": clutch")
  for _=1,60 do step(1);if want and storage.sq_wheelie_clutch~=was then was=storage.sq_wheelie_clutch;n=n+1 end end
  assert(not want or n>=3,what..": the clutch's word runs out")
  lbDown=false;step(1);assert(not storage.sq_wheelie_clutch and not gasHeld,what..": clutch stays in")
  assert(has("REV BOMB")==want,what..": prompt") end
 clutch(true,"sitting");lbDown=true;dpad="DPAD_RIGHT";step(3);assert(not storage.sq_wheelie_clutch,"the crew's button opens the clutch");dpad=nil;lbDown=false
 pressed=true;step(90);clutch(true,"knee");squarePressed=true;step(90);clutch(true,"standing");trianglePressed=true;step(120);clutch(false,"spreader");trianglePressed=true;step(90)
 lbDown=true;step(5);assert(storage.sq_wheelie_clutch);armed=true
 pitch=2;onground=true;step(60);assert(not next(held),"button held after the landing");assert(not storage.sq_wheelie_clutch and not gasHeld,"clutch in after the landing");lbDown=false
 blocked={};step(5);assert(not blocked.INPUT_VEH_AIM and not blocked.INPUT_OPEN_WHEEL_MENU,"no gun on the ground")
end
-- X: one hander, R3: no hander, on his feet the flamingo; from the user's clips, both views.
tricks=true
for _,view in ipairs({false,true}) do
 R=assert(loadfile("scripts/mods/stuntzmode/wheelie_stance.luau"))();R.bind_ui(ui,function()return menu end)
 fp=view;gameHang=nil;posed=nil;activeRows={};armed=false;pitch=0;onground=true;step(120);pitch=9;step(20);pitch=60;onground=false;step(200)
 local up,ahead=M.v(0,math.sin(math.rad(60)),math.cos(math.rad(60))),M.v(0,math.cos(math.rad(60)),-math.sin(math.rad(60)))
 local function now() return next(activeRows) and posed or stock end
 local function off(o,b) return M.length(M.sub(o[b].p,ref[b].p)) end
 local function rel(o,a,b,d) return M.dot(M.sub(o[b].p,o[a].p),d) end
 local fast,where,last=0,"",now()
 local function follow(n,each) for i=1,n do step(1);local o=now();for _,b in ipairs({"ROOT","Head","L_Hand","R_Hand","L_Forearm","R_Forearm","L_Calf","R_Calf","L_Foot","R_Foot"}) do
   local s=M.length(M.sub(o[b].p,last[b].p))*60;if s>fast then fast,where=s,b.." "..i end end;last=o;if each then each(o) end end end
 assert(has("ONE HANDER") and has("NO HANDER") and has("FLIP OFF"),"no prompts for the hands")
 -- Seated: the boot goes under the peg before the hand lets go, and the hand is back before the boot.
 crossPressed=true;local boot,hand
 local n=0;follow(400,function(o) n=n+1;if off(o,"L_Foot")>.12 and not boot then boot=n end;if off(o,"L_Hand")>.03 and not hand then hand=n end
  if hand and n>hand+30 then local h=M.hook(rig);local d=M.length(M.sub(o.L_Foot.p,h.p));assert(d<.02 and M.angle(o.L_Foot.q,h.q)<4 and h.p[3]<ref.L_Foot.p[3]-.03,string.format("the boot does not hold him: %.3f from the peg's hook, %.3f from the peg",d,off(o,"L_Foot"))) end
  assert(off(o,"R_Hand")<.02 and off(o,"R_Foot")<.02 and off(o,"ROOT")<.01 and M.angle(o.Head.q,ref.Head.q)<5,string.format("more than his arm, leg and back moved: hand %.3f foot %.3f root %.3f head %.1f at %d",off(o,"R_Hand"),off(o,"R_Foot"),off(o,"ROOT"),M.angle(o.Head.q,ref.Head.q),n)) end)
 assert(boot and hand and boot<hand and has("GRAB THE BARS"),"hand off before the boot holds: "..tostring(boot).." "..tostring(hand))
 assert((backs or 0)>200,"his back stays still")
 -- A loose shirt follows only while the player's program hears of the pose, in either view.
 local function heard(what) follow(60,function() assert(storage.sq_wheelie_view,"the clothes do not hear of the "..what) end);if not view then assert(storage.sq_wheelie_view:match("^%-?0%.00000,%-?0%.00000,%-?0%.00000,.*r0%.00,h"),"a view asked for in third person") end end
 heard("one hander")
 local out,low=0,0;follow(420,function(o) out=math.max(out,-(o.L_Hand.p[1]-o.L_UpperArm.p[1]));low=math.min(low,rel(o,"L_UpperArm","L_Hand",up))
  assert(M.length(M.sub(o.Watch_Root.p,M.worldof(o.L_Forearm,watchOffset).p))<.06,"the watch left the wrist") end)
 local arm=M.length(rig.loc.L_Forearm.p)+M.length(rig.loc.L_Hand.p)
 local function curl() local r=fingerRows.SKEL_L_Finger21;return r and math.deg(2*math.acos(math.min(1,math.abs(r.w)))) or -1 end
 assert(fingerBatches>300 and curl()<35,"the hand stays a fist: "..curl())
 assert(out>.9*arm and low<-.9*arm,"no point or no hang: "..out.." "..low)
 crossPressed=true;local back,down;n=0
 follow(120,function(o) n=n+1;if off(o,"L_Hand")<.01 and not back then back=n end;if off(o,"L_Foot")<.02 and not down then down=n end end)
 assert(back and down and back<=down and not next(activeRows),"boot back before the hand")
 assert(view or not storage.sq_wheelie_view,"still told of a pose with both hands on")
 print(string.format("one hander seated: boot down after %.2f s, hand off after %.2f s; back on after %.2f, boot after %.2f",boot/60,hand/60,back/60,down/60))
 -- Both hands.
 stickPressed=true;follow(150);local o=now();assert(off(o,"L_Hand")>.2 and off(o,"R_Hand")>.2 and rel(o,"R_UpperArm","R_Hand",up)>.7*arm and -(o.L_Hand.p[1]-o.L_UpperArm.p[1])>.8*arm,"not a no hander")
 heard("no hander")
 -- Standing up from it: hands and boot first.
 squarePressed=true;follow(200);assert(has("SIT DOWN") and has("FLAMINGO") and not has("NO HANDER") and has("ONE HANDER"),"no way up from the no hander")
 local feet={L=now().L_Foot.p,R=now().R_Foot.p}
 -- Circle on his feet: down on the knee and up again, without the seat; from the flamingo too.
 pressed=true;follow(120);assert(has("SIT DOWN") and has("STAND UP") and has("KNEE-KNOCKER")==false and next(activeRows),"no way from standing to the knee")
 squarePressed=true;follow(150);assert(has("FLAMINGO") and M.length(M.sub(now().R_Foot.p,feet.R))<.03,"not up again")
 stickPressed=true;follow(150);pressed=true;follow(200);assert(has("STAND UP") and not has("FOOT DOWN") and next(activeRows),"no way from the flamingo to the knee")
 squarePressed=true;follow(150);assert(has("FLAMINGO") and M.length(M.sub(now().R_Foot.p,feet.R))<.03,"not up again after the flamingo")
 -- One hand on his feet: the flex, both boots stay.
 crossPressed=true;local flex=0;follow(200,function(o) if rel(o,"L_UpperArm","L_Hand",up)>.45*arm and rel(o,"L_Forearm","L_Hand",M.v(1,0,0))>.05 then flex=flex+1 end;assert(M.length(M.sub(o.L_Foot.p,feet.L))<.03,"a boot slipped") end)
 assert(flex>40,"he does not flex: "..flex)
 crossPressed=true;follow(60);assert(off(now(),"L_Hand")<.02)
 -- The flamingo: left boot stays, the right leg goes back, out and across; then back down.
 stickPressed=true;local far,wide,across=0,-9,9
 follow(330,function(o) far=math.max(far,-rel(o,"R_Thigh","R_Foot",ahead));wide=math.max(wide,o.R_Foot.p[1]);across=math.min(across,o.R_Foot.p[1])
  assert(M.length(M.sub(o.L_Foot.p,feet.L))<.03 and off(o,"L_Hand")<.02 and off(o,"R_Hand")<.02,"he lost his footing") end)
 local leg=M.length(rig.loc.R_Calf.p)+M.length(rig.loc.R_Foot.p)
 assert(has("FOOT DOWN") and far>.75*leg and wide>.35 and across<-.12,string.format("no swing: back %.2f of %.2f, out %.2f, across %.2f",far,leg,wide,across))
 print(string.format("flamingo: back %.2f m, out %.2f m, across %.2f m",far,wide,across))
 stickPressed=true;follow(60);assert(has("FLAMINGO") and M.length(M.sub(now().R_Foot.p,feet.R))<.03,"foot not back on the seat")
 -- Out of it straight to the seat, with a hand off as well.
 stickPressed=true;follow(150);crossPressed=true;follow(120);squarePressed=true;follow(120);assert(not next(activeRows) and has("ONE HANDER"),"did not sit down from the flamingo")
 pressed=true;follow(100);crossPressed=true;follow(120);assert(has("GRAB THE BARS") and off(now(),"L_Hand")>.2,"no one hander on the knee")
 trianglePressed=true;follow(150);assert(not has("ONE HANDER") and not has("GRAB THE BARS"),"one hander in the spreader")
 trianglePressed=true;follow(100)
 print(string.format("fastest joint %.1f m/s (%s), first person %s",fast,where,tostring(view)))
 assert(fast<14,"something jumps: "..fast.." "..where)
 crossPressed=true;follow(100);pitch=2;onground=true;step(60);assert(not next(activeRows),"hand off after the landing")
end
print("Maximum mocked callback instructions: "..maxSteps)
assert(bodyTicks>5000,"poses not watched: "..bodyTicks)
print("PASS: stock seated without overrides, watch follows wrist, PS glyphs with virtual XInput, FP stand fallback, smooth direct and seated transitions, transient solver failures, hair anchor (native rotation), camera heartbeat, contacts, bob, warmup, rearm and disable")

