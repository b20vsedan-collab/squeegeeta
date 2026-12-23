local n, say = vh.native, vh.notify
local menu = vh.page("Squeegeeta")
local road = vh.page("Road book")
local dash = vh.page("Driving instruments")
local opts={}
for k,v in (vh.read_file("startup.txt") or ""):gmatch("(%w+)=(%d+)") do opts[k]=tonumber(v) end
local warp,clean,repair,wanted=opts.warp==1,opts.clean==1,opts.repair==1,opts.wantedLoop==1
local hud,clock=opts.hud==1,opts.clock==1
local slot,undo=math.min(6,1+(opts.slot or 0)),nil
local function player()
  local me = n("PLAYER::PLAYER_PED_ID")
  if me and me ~= 0 then return me end
end
local function vehicle(me)
  if me then
    local v = n("PED::GET_VEHICLE_PED_IS_USING",me,false)
    if v and v ~= 0 then return v end
  end
end
local function mover()
  local me = player()
  return vehicle(me) or me
end
local function position(e)
  local p = n("ENTITY::GET_ENTITY_COORDS",e,true)
  return {x=p.x,y=p.y,z=p.z,h=n("ENTITY::GET_ENTITY_HEADING",e)}
end
local function go(s)
  local e = mover()
  if not e or not s then return say("No destination or player") end
  if n("ENTITY::GET_ENTITY_SPEED",e) > 1 then return say("Stop before travelling") end
  undo = position(e)
  n("ENTITY::SET_ENTITY_COORDS",e,{x=s.x,y=s.y,z=s.z},false,false,false,false,-1.0)
  n("ENTITY::SET_ENTITY_HEADING",e,s.h)
end
local function service(car,fix,wash)
  if fix then
    n("VEHICLE::SET_VEHICLE_FIXED",car)
    n("VEHICLE::SET_VEHICLE_ENGINE_HEALTH",car,1000.0)
  end
  if wash then n("VEHICLE::SET_VEHICLE_DIRT_LEVEL",car,0.0) end
end
menu:link("Road book",road)
menu:link("Driving instruments",dash)
menu:action("Pit stop - repair and wash",function()
  local car = vehicle(player())
  if not car then return say("Enter a vehicle first") end
  service(car,true,true)
end)
menu:toggle("Auto repair",repair,function(on) repair=on end)
menu:toggle("Keep clean",clean,function(on) clean=on end)
menu:toggle("Clear wanted level repeatedly",wanted,function(on) wanted=on end)
local cars = {"banshee","ambulance","rhode"}
local modelIndex=math.min(#cars,1+(opts.model or 0))
local model=cars[modelIndex]
menu:choice("Quick spawn model",cars,modelIndex,function(i) model=cars[i] end)
menu:toggle("Enter after spawning",warp,function(on) warp=on end)
menu:action("Spawn ahead",function()
  local me,key = player(),vh.find_model(model)
  if not me or not key then return say("Player or model unavailable") end
  local at = n("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS",me,{x=0,y=7,z=0})
  local car = vh.spawn_vehicle(key,at,n("ENTITY::GET_ENTITY_HEADING",me))
  if not car or car==0 then return say("Spawn failed") end
  if warp and player()==me then n("PED::SET_PED_INTO_VEHICLE",me,car,-1) end
end)
road:choice("Location",{"Highway start","Downtown","Garage","Beach","Stunt spot","Custom"},slot,function(i) slot=i end)
road:action("Save or replace location",function()
  local e=mover()
  if e then vh.store.set("spot"..slot,position(e)) say("Location saved") end
end)
road:action("Return with vehicle",function() go(vh.store.get("spot"..slot)) end)
road:action("Undo last jump",function() go(undo) end)
road:action("Forget location",function() vh.store.delete("spot"..slot) end)
local rows,started,nextSample,nextService,armed,run,best,previous
local function reset() armed,run,previous=nil,nil,nil end
local function flush()
  if rows then
    vh.write_file("last-drive.csv",table.concat(rows,"\n").."\n")
    rows=nil
    say("Saved last-drive.csv")
  end
end
dash:toggle("Speed HUD",hud,function(on) hud=on end)
dash:toggle("Time 0-60 mph",clock,function(on) clock=on reset() end)
dash:action("Reset personal best",function() best=nil vh.store.delete("best") reset() end)
local function beginDrive()
  started=vh.ticks()
  nextSample=started
  rows={"elapsed_ms,mph,x,y,z,over_70"}
end
if opts.recording==1 then beginDrive() end
dash:toggle("Record drive (10 Hz)",opts.recording==1,function(on)
  if on then beginDrive() else flush() end
end)
vh.on_unload(flush)
vh.on_frame(function()
  if not (repair or clean or wanted or hud or clock or rows) then return end
  local now=vh.ticks()
  if rows and now-started>=600000 then
    vh.write_file("drive-"..started..".csv",table.concat(rows,"\n").."\n")
    beginDrive()
  end
  local me=player()
  local car=vehicle(me)
  if me and now >= (nextService or 0) then
    nextService=now+1000
    if wanted then n("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",me) end
    if car and (repair or clean) then service(car,repair,clean) end
  end
  if not car then reset() return end
  if not (clock or hud or (rows and now>=nextSample)) then return end
  local mph=n("ENTITY::GET_ENTITY_SPEED",car)*2.236936
  if clock then
    if previous~=car then reset() previous=car end
    if mph<0.5 then armed=true run=nil
    elseif armed then run=now armed=false end
    if run and mph>=60 then
      local t=(now-run)/1000
      run=nil
      best=best or vh.store.get("best",9999)
      if t>0 and t<best then best=t vh.store.set("best",t) end
      say(string.format("0-60 %.2fs | best %.2fs",t,best))
    end
  end
  if hud then vh.draw.text(string.format("%03d MPH%s",math.floor(mph+0.5),rows and "  REC" or ""),0.94,0.84,0.028,0xFFFFFFFF,2) end
  if rows and now>=nextSample then
    nextSample=now+100
    local p=n("ENTITY::GET_ENTITY_COORDS",car,true)
    rows[#rows+1]=string.format("%d,%.2f,%.2f,%.2f,%.2f,%d",now-started,mph,p.x,p.y,p.z,mph>70 and 1 or 0)
  end
end)
