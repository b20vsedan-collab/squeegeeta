-- Offline synthetic native/UI mock: run from repository root in Lua.
-- Intentionally removes coroutine to reproduce VISE 0.9.10 restrictions.
local M=assert(loadfile("scripts/mods/wheelie_pose_math.luau"))()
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
local rear={0,-.42,.24}
local code=assert(io.open("scripts/mods/wheelie_stance.luau")):read("*a")
local tags={}
for name,tag in code:match("local TAG=(%b{})"):gmatch("([%w_]+)=(%d+)") do tags[tonumber(tag)]=name end
math.atan2=math.atan
coroutine=nil -- match the installed VISE sandbox
local pitch=60
local onground,fp,pressed,brake=false,true,false,0
local menu,cinematic,connected,family=false,false,true,'dualshock'
local enabled=true
local hud,label,shapes=nil,nil,0
local storage={}
local pose,poseCount,cleared,lookBehind=0,0,0,0
local posed
local rootWritable=true
local activeRows={}
local rig=assert(M.prepare(ref))
local rootAccepted,standingBatches=0,0
local function transform(x,y,z)
 local c,s=math.cos(math.rad(pitch)),math.sin(math.rad(pitch))
 return x,y*c-z*s,y*s+z*c
end
local function call(n,sig,...)
 local h,b,x,y,z=...
 if n=="PLAYER::PLAYER_PED_ID" or n=="VEHICLE::GET_DRIVER_OF_VEHICLE" then return "ped" end
 if n=="PED::IS_PED_DEAD_OR_DYING" or n=="PED::IS_PED_RAGDOLL" or n=="ENTITY::IS_ENTITY_IN_WATER" or n=="ENTITY::IS_ENTITY_IN_AIR" then return false end
 if n=="CAMERA::IS_SCREEN_FADED_IN" then return true end
 if n=="CAMERA::IS_GAMEPLAY_CAM_RENDERING" then return not cinematic end
 if n=="CAMERA::IS_CINEMATIC_CAM_RENDERING" then return cinematic end
 if n=="CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE" then return fp end
 if n=="ENTITY::GET_ENTITY_FORWARD_VECTOR" then return transform(0,1,0) end
 if n=="VEHICLE::IS_VEHICLE_ON_ALL_WHEELS" then return onground end
 if n=="ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS" then
   if h=="ped" then return b,x,y end -- deliberately different ped entity basis
   return transform(b,x,y)
 end
 if n=="PED::GET_PED_BONE_INDEX" then return tags[b] and b or -1 end
 if n=="PED::GET_PED_BONE_COORDS" then local f=(posed or ref)[tags[b]]; local q=M.add(f.p,M.rotate(f.q,M.v(x,y,z)));return transform(table.unpack(q)) end
 if n=="ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME" then return (b=="seat_r" and 1) or (b=="seat_f" and 2) or -1 end
 if n=="ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE" then return transform(rear[1],rear[2]+(b==2 and .42 or 0),rear[3]) end
 if n=="VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS" then return 0 end
 if n=="PAD::DISABLE_CONTROL_ACTION" then assert(b=="INPUT_DUCK" or b=="INPUT_VEH_DUCK");lookBehind=lookBehind+1;return end
 error("unmocked "..n)
end
vise={native={call=call,handle_valid=function()return true end},input={pad_connected=function()return connected end,pad_type=function()return family end,pad_just_pressed=function(button)assert(button=="B");local p=pressed;pressed=false;return p end,pad_axis=function()return brake end},anim={pose={is_available=function()return true end,set_many=function(p,b,o)
 assert(p=="ped" and o.ttl==130 and o.additive==true)
 pose=b;poseCount=poseCount+1
 local count=#b
 assert(count==4 or count==5 or count==26,"unexpected pose channel count "..count)
 if count==26 then standingBatches=standingBatches+1 end
 for _,row in ipairs(b) do
     local n=row.bone:sub(6)
     assert(n~="Pelvis" and n~="Spine_Root","shared stand-in channel written")
     assert((row.pos~=nil)==(n=="ROOT"),"non-root translation or missing root position")
     if count<=5 then assert(n=="ROOT" or n:match("^Neck") or n=="Head","seated body changed") end
     activeRows[n]=row -- set_many MERGES
 end
 local out={}
 for _,n in ipairs(M.names) do
     local row=activeRows[n]
     if n=="ROOT" then
         local d=M.v(0,0,0)
         if row and rootWritable then
             -- Native root parent = ped entity basis, here world axes;
             -- reconstruct into bike coordinates.
             local c,s=math.cos(math.rad(pitch)),math.sin(math.rad(pitch))
             local a=row.pos
             d=M.v(a.x,a.y*c+a.z*s,-a.y*s+a.z*c)
             rootAccepted=rootAccepted+1
         end
         out[n]={p=M.add(ref.ROOT.p,d),q=ref.ROOT.q}
     else
         local l=rig.loc[n];local q=l.q
         if row and row.rot then
             local a=row.rot;q=M.qmul(q,{a.x,a.y,a.z,a.w})
         end
         out[n]=M.worldof(out[M.parent[n]],{p=l.p,q=q})
     end
 end
 local a,b=out.Head.q,ref.Head.q
 local similarity=math.abs(a[1]*b[1]+a[2]*b[2]+a[3]*b[3]+a[4]*b[4])
 assert(similarity>0.90,"head rotated away from sampled orientation")
 if count==4 then
   for _,n in ipairs(M.names) do
     if not n:match("^Neck") and n~="Head" then
       assert(M.length(M.sub(out[n].p,ref[n].p))<0.0001,"seated non-neck bone moved: "..n)
       for j=1,4 do assert(math.abs(out[n].q[j]-ref[n].q[j])<0.0001,"seated non-neck bone rotated: "..n) end
     end
   end
 end
 posed=out;return true
 end,clear_all=function()cleared=cleared+1;posed=nil;activeRows={};return true end}},storage={set=function(k,v)storage[k]=v;return true end,remove=function(k)storage[k]=nil;return true end},joaat=function(n)return n end,log=function(s)assert(not s:find("native riding unchanged",1,true),s);print(s) end}
local oldRequire=require
require=function(n) if n=="wheelie_pose_math" then return M end;return oldRequire(n) end
local R=assert(loadfile("scripts/mods/wheelie_stance.luau"))()

R.bind_ui({hud=function(fn)hud=fn;return {} end,hints=function(rows)assert(rows[1][1]=="btn_b");label=rows[1][2] end,
 draw={width=function()return 1920 end,shape=function(n)assert(n=="circle");shapes=shapes+1 end,cap_size=function()return 22 end,text=function(s)label=s end},
 look={hints={right=40,cap_top=991,cap=17,button=30,button_top=985,word_gap=10,outline=1,tracking=1}}},function()return menu end)
local maxSteps=0
local function step(n,dt)
    for i=1,n do
        label=nil;hud()
        local count=0
        debug.sethook(function() count=count+100 end,"",100)
        R.tick(dt or 1/60,"bike","street",enabled,menu,not onground,true)
        debug.sethook()
        maxSteps=math.max(maxSteps,count)
        -- Includes expensive mock-native bone reconstruction; retain headroom
        -- below VISE's 120k Luau budget. PUC Lua counts are a proxy, not VISE itself.
        assert(count<90000,"unbounded wheelie callback: "..count)
    end
end
step(119); pressed=true;step(1);assert(poseCount>110 and lookBehind==0 and not label and storage.sq_wheelie_view)
local a=storage.sq_wheelie_view
step(90);assert(lookBehind>0 and storage.sq_wheelie_view~=a and label=="SIT DOWN" and shapes>0)
assert(rootAccepted>0 and standingBatches>0)
assert(M.length(M.sub(posed.L_Calf.p,M.add(rear,M.v(-.07,0,.06))))<.006,"left knee misses rear seat")
assert(posed.Pelvis.p[3]-ref.Pelvis.p[3]>.08,"hips did not rise")
for _,n in ipairs({"R_Foot","L_Hand","R_Hand"}) do assert(M.length(M.sub(posed[n].p,ref[n].p))<.001,n.." contact lost") end
local b=storage.sq_wheelie_view
pressed=true;step(45);assert(storage.sq_wheelie_view~=b and label=="KNEE-KNOCKER")
family="xbox";step(3);assert(label=="KNEE-KNOCKER")
pressed=true;step(45);assert(label=="SIT DOWN")
local disabled=lookBehind;cinematic=true;pressed=true;step(3);assert(not label and lookBehind==disabled)
cinematic=false;step(3);assert(label=="SIT DOWN")
fp=false;step(2);assert(not storage.sq_wheelie_view and label=="SIT DOWN")
fp=true;step(20);assert(storage.sq_wheelie_view)
-- Disable while standing: stock animation and camera displacement are released.
local beforeOff=poseCount
enabled=false;step(2)
assert(not posed and not storage.sq_wheelie_view and not label and poseCount==beforeOff)
step(90);assert(not posed and poseCount==beforeOff and not label)
enabled=true;step(20);assert(poseCount>beforeOff)
pitch=9;onground=true;step(40);assert(cleared>0 and not storage.sq_wheelie_view and not label)
disabled=lookBehind;pressed=true;step(10);assert(lookBehind==disabled and not label)
-- Reuse the same controller after landing at the actual live test framerate.
pitch=60;onground=false;family="dualshock";step(74,1/30)
assert(not label,"unlocked before 2.5 s")
step(7,1/30);assert(label=="SIT DOWN","auto stance not reached at 30 Hz")
pitch=9;onground=true;step(24,1/30);assert(not label)
-- Simulate the actual VISE shared-channel behavior: the ROOT row may
-- be accepted but ignored. No body overrides or misleading prompt may follow.
rootWritable=false
local prev=standingBatches
pitch=60;onground=false
step(150,1/30)
assert(standingBatches==prev and not label and #pose==4,"shared root produced a distorted stance")
assert(M.length(M.sub(posed.L_Foot.p,ref.L_Foot.p))<.0001)
assert(storage.sq_wheelie_view,"seated camera should still work")
print("Maximum mocked callback instructions: "..maxSteps)
print("PASS: native seated pose unchanged, writable and shared-root branches, correct root basis, knee/brake/grip contacts, Circle/B, camera, landing")
