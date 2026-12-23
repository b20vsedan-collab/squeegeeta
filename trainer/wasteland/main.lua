-- Wasteland: story mode with the city emptied and the dead walking. Installed by the Squeegeeta Trainer only for a
-- Wasteland session (its own save copy); ViceMenu's settings for that session hold the weather (heavy fog) and turn
-- traffic, pedestrians, police, trains and boats off. This mod keeps them off every frame, spawns zombies round the
-- player (more and faster at night), gives the player a dog that fights them, and counts kills and days.
-- How a zombie is made (models, combat attributes, tasks, no ragdoll) follows Leonida Undead (MIT, ssyst3mfr), which
-- proved it in this game build.
local n, say = vh.native, vh.notify
local npc = require("npc")
local OWNER = "Wasteland"

-- The game's own ped models Leonida Undead uses for its zombies (64-bit model keys).
local ZOMBIES = {0xFBC06C02C6060292, 0x45AB7E764CE674A0, 0xCF33E8150110E5C8}
local PETS = {
  {"Rottweiler", 0x3CD15BC7AE86F886},
  {"Doberman", 0x72FA12A8666EFEF6},
  {"Pit bull", 0x93E7B25792C942F7},
  {"German shepherd", 0x1CFE14F55D98CE23},
  {"Malinois", 0x9358E3A84ADD3C63},
}
-- How many zombies at once near the player, by day and by night. The cap is what costs frames: every zombie near the
-- player is AI the game runs each frame.
local DENSITY = {{"Low", 6, 9, 12}, {"Normal", 10, 14, 18}, {"High", 14, 20, 26}} -- day, dusk, night
local RUNNERS = {day = 0.08, dusk = 0.2, night = 0.35}
-- (User: dusk, not pure night.) The clock is held at 19:00 unless the menu lets it run. With the clock held, a day
-- survived is 30 minutes alive.
local DUSK_HOUR, DAY_MS = 19, 30 * 60 * 1000
local TIMES = {"Dusk, held", "Clock runs"}
local SPAWN_NEAR, SPAWN_FAR, GONE_AT = 40, 65, 140
local ZOMBIE_HEALTH = 260
local GROUND_Z = vh.native_id("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD")
local DISABLE_ROAD_POPULATION = 0x577DA37A39233D5C -- (bool, bool), as Leonida Undead calls it

local cfg = {
  density = vh.store.get("density", 2),
  pet = vh.store.get("pet", 1),
  hud = vh.store.get("hud", true),
  zombies = vh.store.get("zombies", true),
  time = vh.store.get("time", 1),
}
local aliveSince
local kills = vh.store.get("kills", 0)
local days = vh.store.get("days", 0)
local zombies = {} -- {ped=, runner=, engaged=, nextTask=, born=, lastNear=, deadAt=}
local pet, petName, petDownAt
local lastHour

local function player()
  local me = n("PLAYER::PLAYER_PED_ID")
  if me and me ~= 0 then return me end
end
local function exists(e) return e and n("ENTITY::DOES_ENTITY_EXIST", e) end
local function dead(e) return n("PED::IS_PED_FATALLY_INJURED", e) or n("ENTITY::IS_ENTITY_DEAD", e) end
local function pos(e) return n("ENTITY::GET_ENTITY_COORDS", e, true) end
local function dist(a, b)
  local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
  return math.sqrt(x * x + y * y + z * z)
end
local function phase()
  if cfg.time == 1 then return "dusk" end
  local h = n("CLOCK::GET_CLOCK_HOURS")
  if h >= 21 or h < 6 then return "night" end
  if h >= 18 then return "dusk" end
  return "day"
end
local function holdClock()
  if cfg.time ~= 1 then return end
  if n("CLOCK::GET_CLOCK_HOURS") ~= DUSK_HOUR then n("CLOCK::SET_CLOCK_TIME", DUSK_HOUR, 0, 0, false) end
  n("CLOCK::PAUSE_CLOCK", true, false)
end
local function aliveCount()
  local c = 0
  for _, z in ipairs(zombies) do if not z.deadAt then c = c + 1 end end
  return c
end

-- The world: nobody else on the streets, no traffic, no police. Parked cars stay (abandoned).
local function holdWorldThisFrame()
  n("PED::SET_PED_DENSITY_MULTIPLIER_THIS_FRAME", 0.0)
  n("PED::_SET_AMBIENT_PED_DENSITY_MULTIPLIER_THIS_FRAME", 0.0)
  n("PED::SET_SCENARIO_PED_DENSITY_MULTIPLIER_THIS_FRAME", 0.0)
  n("VEHICLE::SET_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", 0.0)
  n("VEHICLE::SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", 0.0)
end
local function holdWorldOften(me)
  n("VEHICLE::SET_RANDOM_TRAINS", false)
  n("VEHICLE::SET_RANDOM_BOATS", false)
  n("PED::SET_CREATE_RANDOM_COPS", false)
  n("PLAYER::SET_MAX_WANTED_LEVEL", 0)
  n("PLAYER::CLEAR_PLAYER_WANTED_LEVEL", me)
  n("PLAYER::SET_POLICE_IGNORE_PLAYER", me, true)
  pcall(n, DISABLE_ROAD_POPULATION, true, true)
end

local function groundAt(x, y, fromZ)
  local z, normal = vh.buffer(16), vh.buffer(32)
  local ok, found = pcall(n, GROUND_Z, {x = x, y = y, z = fromZ}, z, normal)
  if ok and found then return z:f32(0) end
end

local function removeZombie(z)
  if z.ped then vh.delete_entity(z.ped) end
  z.ped = nil
end
local function clearZombies()
  for _, z in ipairs(zombies) do removeZombie(z) end
  zombies = {}
end

local function setupZombie(p, me, runner)
  n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", p, true, true)
  n("ENTITY::SET_ENTITY_VISIBLE", p, true)
  n("ENTITY::SET_ENTITY_MAX_HEALTH", p, ZOMBIE_HEALTH)
  n("ENTITY::SET_ENTITY_HEALTH", p, ZOMBIE_HEALTH, nil, false, false)
  -- They don't fall over from a body shot or a bump; the head and enough lead put them down.
  n("PED::SET_PED_CAN_RAGDOLL", p, false)
  n("PED::SET_PED_CAN_RAGDOLL_FROM_PLAYER_IMPACT", p, false)
  n("PED::SET_RAGDOLL_BLOCKING_FLAGS", p, 0x7FFFFFFF)
  n("PED::DISABLE_PED_INJURED_ON_GROUND_BEHAVIOUR", p)
  n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", p, true)
  n("PED::SET_PED_KEEP_TASK", p, true)
  n("PED::SET_PED_COMBAT_ATTRIBUTES", p, 7, true)  -- always fight
  n("PED::SET_PED_COMBAT_ATTRIBUTES", p, 23, true) -- fight armed peds while unarmed
  n("PED::SET_PED_COMBAT_ATTRIBUTES", p, 43, true) -- never flee from combat
  n("PED::SET_PED_COMBAT_ATTRIBUTES", p, 8, false) -- not always flee
  n("PED::SET_PED_FLEE_ATTRIBUTES", p, 0, false)
  n("AUDIO::STOP_PED_SPEAKING", p, true)
  if runner then n("TASK::TASK_COMBAT_PED", p, me, 0, 0, 0, 0)
  else n("TASK::TASK_GO_TO_ENTITY", p, me, -1, 1.5, 1.0) end
end

local spawning = false
local function spawnZombie(me)
  local c = pos(me)
  local at
  for _ = 1, 10 do
    local a = math.random() * 2 * math.pi
    local d = SPAWN_NEAR + math.random() * (SPAWN_FAR - SPAWN_NEAR)
    local x, y = c.x + math.cos(a) * d, c.y + math.sin(a) * d
    local gz = groundAt(x, y, c.z + 25.0)
    -- Same level as the player (not a roof, not under a bridge).
    if gz and math.abs(gz - c.z) < 10 then at = {x = x, y = y, z = gz + 0.2} break end
  end
  if not at then return end
  local heading = math.atan(at.x - c.x, c.y - at.y) -- facing the player, radians (as Leonida Undead)
  local p = vh.spawn_ped(ZOMBIES[math.random(#ZOMBIES)], at, heading)
  if not p then return end
  vh.entity_owner(p, OWNER)
  me = player()
  if not me then return vh.delete_entity(p) end
  local runner = math.random() < RUNNERS[phase()]
  setupZombie(p, me, runner)
  local now = vh.ticks()
  zombies[#zombies + 1] = {ped = p, runner = runner, engaged = runner, nextTask = now + 2500, born = now, lastNear = now}
end

local function spawnPet()
  if pet then pet:remove() end
  pet, petDownAt = nil, nil
  local me = player()
  if not me then return end
  local choice = PETS[cfg.pet] or PETS[1]
  local at = n("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", me, {x = 1.5, y = -1.5, z = 0})
  local why
  pet, why = npc.spawn(choice[2], at, {
    name = "pet", side = "friend",
    on_death = function()
      pet, petDownAt = nil, vh.ticks()
      say(choice[1] .. " is down. Another finds you in 2 minutes.")
    end,
  })
  if not pet then return say("No pet: " .. tostring(why)) end
  vh.entity_owner(pet.ped, OWNER)
  petName = choice[1]
  pet:follow("player")
end

-- The pet goes for the nearest zombie close to the player, then comes back to heel.
local function updatePet(me, mePos)
  if not pet then
    if petDownAt and vh.ticks() - petDownAt > 120000 then spawnPet() end
    return
  end
  if not pet:alive() then return end
  local order = pet:order()
  if order == "fight" then return end
  local best, bestD
  for _, z in ipairs(zombies) do
    if not z.deadAt and z.ped then
      local d = dist(pos(z.ped), mePos)
      if d < 14 and (not bestD or d < bestD) then best, bestD = z, d end
    end
  end
  if best then pet:fight(best.ped)
  elseif order ~= "follow" then pet:follow("player") end
  local pp = pet:pos()
  if pp and dist(pp, mePos) > 80 then spawnPet() end -- lost (left behind in a car, say)
end

local function updateZombies(me, mePos)
  local now = vh.ticks()
  for _, z in ipairs(zombies) do
    if z.ped and not z.deadAt then
      if not exists(z.ped) then
        z.deadAt, z.ped = now, nil
      elseif dead(z.ped) then
        z.deadAt = now
        kills = kills + 1
        vh.store.set("kills", kills)
      else
        local d = dist(pos(z.ped), mePos)
        if d < 25 then z.lastNear = now end
        if d > GONE_AT or (now - z.born > 60000 and now - z.lastNear > 45000) then
          removeZombie(z) -- too far, or stuck: another comes
          z.deadAt = now
        elseif not z.engaged and d < 7 then
          n("TASK::TASK_COMBAT_PED", z.ped, me, 0, 0, 0, 0)
          z.engaged, z.nextTask = true, now + 2500
        elseif now >= z.nextTask then
          if z.engaged then
            if not n("PED::IS_PED_IN_COMBAT", z.ped, me) then n("TASK::TASK_COMBAT_PED", z.ped, me, 0, 0, 0, 0) end
            z.nextTask = now + 2500
          else
            n("TASK::TASK_GO_TO_ENTITY", z.ped, me, -1, 1.5, 1.0)
            z.nextTask = now + 5000
          end
        end
      end
    end
  end
  -- Bodies stay 8 s.
  local keep = {}
  for _, z in ipairs(zombies) do
    if z.deadAt and now - z.deadAt > 8000 then removeZombie(z)
    else keep[#keep + 1] = z end
  end
  zombies = keep
end

-- Days: with the clock held, each 30 minutes alive; with it running, each dawn (6:00).
local function updateDay()
  local now = vh.ticks()
  if cfg.time == 1 then
    aliveSince = aliveSince or now
    if now - aliveSince >= DAY_MS then
      aliveSince = now
      days = days + 1
      vh.store.set("days", days)
      say("Day " .. days .. " survived.")
    end
    return
  end
  local h = n("CLOCK::GET_CLOCK_HOURS")
  if lastHour and lastHour == 5 and h == 6 then
    days = days + 1
    vh.store.set("days", days)
    say("Dawn. Day " .. days .. " survived.")
  elseif lastHour and lastHour == 20 and h == 21 then
    say("Night falls. They are faster in the dark.")
  end
  lastHour = h
end

vh.every(500, function()
  local me = player()
  if not me or dead(me) then return end
  local mePos = pos(me)
  holdWorldOften(me)
  holdClock()
  updateZombies(me, mePos)
  updatePet(me, mePos)
  updateDay()
end)

vh.every(1200, function()
  if spawning or not cfg.zombies then return end
  local me = player()
  if not me or dead(me) then return end
  local d = DENSITY[cfg.density] or DENSITY[2]
  local cap = ({day = d[2], dusk = d[3], night = d[4]})[phase()]
  if aliveCount() >= cap then return end
  spawning = true
  local ok, err = pcall(spawnZombie, me)
  spawning = false
  if not ok then vh.log("Wasteland: spawn failed: " .. tostring(err)) end
end)

vh.on_frame(function()
  holdWorldThisFrame()
  if not cfg.hud then return end
  vh.draw.text(string.format("DAY %d  |  KILLS %d  |  NEAR %d  |  %s", days, kills, aliveCount(), phase():upper()),
    0.02, 0.03, 0.022, 0xFFD8D8D8, 0)
end)

-- After a death: the ones round the old body go, the dog comes back.
vh.on("player_spawned", function()
  clearZombies()
  aliveSince = vh.ticks()
  vh.after(3000, spawnPet)
end)

vh.on_unload(function()
  clearZombies()
  n("CLOCK::PAUSE_CLOCK", false, false)
end)
vh.after(5000, function()
  spawnPet()
  say("Wasteland. The city is gone quiet. Day " .. days .. ", " .. kills .. " killed.")
end)

-- F4 > Lua mods > Wasteland
local menu = vh.page("Wasteland")
local names = {}
for i, p in ipairs(PETS) do names[i] = p[1] end
-- (A spawn waits for the game, which only a timer's function may do: so from the menu, through vh.after.)
menu:choice("Pet", names, cfg.pet, function(i) cfg.pet = i vh.store.set("pet", i) vh.after(0, spawnPet) end)
menu:action("Call your pet", function() vh.after(0, spawnPet) end)
local levels = {}
for i, d in ipairs(DENSITY) do levels[i] = d[1] .. " (" .. d[2] .. " day, " .. d[3] .. " dusk, " .. d[4] .. " night)" end
menu:choice("Time", TIMES, cfg.time, function(i)
  cfg.time = i
  vh.store.set("time", i)
  if i ~= 1 then n("CLOCK::PAUSE_CLOCK", false, false) end
end)
menu:choice("Zombies", levels, cfg.density, function(i) cfg.density = i vh.store.set("density", i) end)
menu:toggle("Zombies on", cfg.zombies, function(on)
  cfg.zombies = on
  vh.store.set("zombies", on)
  if not on then clearZombies() end
end)
menu:toggle("Day and kill counter", cfg.hud, function(on) cfg.hud = on vh.store.set("hud", on) end)
menu:action("Reset days and kills", function()
  days, kills = 0, 0
  vh.store.set("days", 0) vh.store.set("kills", 0)
end)
