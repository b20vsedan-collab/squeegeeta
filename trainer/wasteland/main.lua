-- Wasteland: story mode with the city emptied and the dead walking. Installed by the Squeegeeta Trainer only for a
-- Wasteland session (its own save copy); ViceMenu's settings for that session hold the weather (heavy fog) and turn
-- traffic, pedestrians, police, trains and boats off. This mod keeps them off every frame, spawns zombies round the
-- player, gives the player a dog that fights them, and counts kills and days.
-- (0.3, user: breaks between waves to move between zones, loot, safehouses.) The dead come in hordes: a calm of 3
-- minutes (a few stragglers; supply crates appear on the map), a warning, then a horde of 4. Safehouses (the place the
-- session starts, and up to 2 more claimed from the menu) keep them away and heal you. WastelandCore.asi (C++) holds
-- the criminal profile so killing them doesn't make you a psycho.
-- How a zombie is made (models, combat attributes, tasks, no ragdoll) follows Leonida Undead (MIT, ssyst3mfr), which
-- proved it in this game build.
local n, say = vh.native, vh.notify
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
local CALM_MS, HORDE_MS, WARN_MS, STRAGGLERS = 180000, 240000, 30000, 3
local SAFE_R, SAFE_SPAWN_R, SAFE_MAX = 25, 70, 3
local CRATES = {
  {kind = "ammo", model = "prop_am_ammo_crate_01a", label = "Search the ammo crate", colour = "yellow"},
  {kind = "medical", model = "prop_am_box_cardboard_medical_01a", label = "Search the medical box", colour = "green"},
}
local CRATES_PER_CALM, CRATES_MAX, CRATE_NEAR, CRATE_FAR = 3, 6, 70, 190
-- Weapons a crate can hold (hashes from ViceMenu's weapon list).
local FINDS = {
  {"Machete", 0xED6E6008}, {"Baseball Bat", 0x29E48687}, {"Pistol", 0x7F0243FE}, {"Girardi Verro Shotgun", 0x218CBD7D},
  {"Vom Feuer VF5 SMG", 0x9B877501}, {"Assault Rifle", 0xA13BCF8E},
}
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
local hordes = vh.store.get("hordes", 0)
local cycle = {phase = "calm", endsAt = 0, warned = false}
local safehouses = vh.store.get("safehouses", {}) -- {{x=, y=, z=}, ...}
local safeMarkers = {}
local crates = {} -- {obj=, marker=, kind=, at=, label=}
local prompt, promptCrate
local inSafe = false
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

-- (0.4, user: cars driving at the start killed it.) The multipliers above stop new traffic, not the cars and people
-- already in the world when the save loads. Lua can't list them, so a grid of points out to 160 m is swept with the
-- game's "closest" queries: a vehicle with someone at the wheel (not the player's) goes with its driver, a person
-- who isn't the player, the dog or a zombie (those are mission entities) goes. Parked cars stay as wrecks.
local pet, petName
local SWEEP = {{0, 0}}
for _, r in ipairs({35, 70, 105, 140, 160}) do
  for k = 0, 7 do SWEEP[#SWEEP + 1] = {math.cos(k * math.pi / 4) * r, math.sin(k * math.pi / 4) * r} end
end
local sweepAt, swept = 1, {cars = 0, people = 0, since = 0}
local function sweepPoint(me, mine, c, off)
  local at = {x = c.x + off[1], y = c.y + off[2], z = c.z}
  local okV, v = pcall(n, "VEHICLE::GET_CLOSEST_VEHICLE", at, 30.0, 0, 70) -- 70: ViceMenu's and Kerosene's flags
  if okV and not v then okV, v = pcall(n, "VEHICLE::GET_CLOSEST_VEHICLE", at, 30.0, 0, 0) end
  if okV and v and v ~= mine and not n("ENTITY::IS_ENTITY_A_MISSION_ENTITY", v) then
    local driver = n("VEHICLE::GET_PED_IN_VEHICLE_SEAT", v, -1)
    if (driver and driver ~= me) or n("ENTITY::GET_ENTITY_SPEED", v) > 1.0 then
      if driver and driver ~= me then vh.delete_entity(driver) end
      if vh.delete_entity(v) then swept.cars = swept.cars + 1 end
    end
  end
  local out = vh.buffer(16)
  local okP, found = pcall(n, "PED::GET_CLOSEST_PED", at, 30.0, true, true, out, false, false, false, false) -- as ViceMenu
  if okP and found then
    local p = out:entity(0)
    if p and p ~= me and not (pet and p == pet) and not n("ENTITY::IS_ENTITY_A_MISSION_ENTITY", p) and not n("PED::IS_PED_A_PLAYER", p)
      and n("PED::IS_PED_HUMAN", p) and not n("PED::IS_PED_IN_ANY_VEHICLE", p, false, false, false) then
      if vh.delete_entity(p) then swept.people = swept.people + 1 end
    end
  end
end
local function sweep(me, points)
  local c = pos(me)
  local mine = n("PED::GET_VEHICLE_PED_IS_USING", me, false)
  for _ = 1, points do
    sweepPoint(me, mine, c, SWEEP[sweepAt])
    sweepAt = sweepAt % #SWEEP + 1
  end
  local now = vh.ticks()
  if now - swept.since > 30000 and (swept.cars > 0 or swept.people > 0) then
    vh.log(string.format("Wasteland: cleared %d moving cars and %d people", swept.cars, swept.people))
    swept.cars, swept.people, swept.since = 0, 0, now
  end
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
    local clear = true
    for _, h in ipairs(safehouses) do if dist(h, {x = x, y = y, z = gz or c.z}) < SAFE_SPAWN_R then clear = false end end
    if clear and gz and math.abs(gz - c.z) < 10 then at = {x = x, y = y, z = gz + 0.2} break end
  end
  if not at then return end
  local heading = math.atan(at.x - c.x, c.y - at.y) -- facing the player, radians (as Leonida Undead)
  local p = vh.spawn_ped(ZOMBIES[math.random(#ZOMBIES)], at, heading)
  if not p then return end
  vh.entity_owner(p, OWNER)
  me = player()
  if not me then return vh.delete_entity(p) end
  local runner = math.random() < RUNNERS[phase()] + (cycle.phase == "horde" and 0.1 or 0)
  setupZombie(p, me, runner)
  local now = vh.ticks()
  zombies[#zombies + 1] = {ped = p, runner = runner, engaged = runner, nextTask = now + 2500, born = now, lastNear = now}
end

-- The dog, kept the way Vice Living keeps its pets (pets.cpp): on the player's side and shielded from their shots,
-- deaf to the world's events so it keeps its orders, tuned to fight rather than flee, riding along hidden in the
-- player's car (this game won't seat an animal) and out beside them again, brought back when it falls behind. It
-- can't be hurt. (0.4 used ViceHook's npc library: left standing when the player drove off, it turned on them.)
local petTask, petTarget, petTaskAt, petCar = nil, nil, 0, nil
local function besideMe(me)
  return n("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", me, {x = 0.8, y = -1.4, z = 0})
end
local function setUpPet(p, me)
  n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", p, true, true)
  n("ENTITY::SET_ENTITY_INVINCIBLE", p, true)
  n("ENTITY::SET_ENTITY_CAN_BE_DAMAGED", p, false)
  n("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", p, true)
  n("PED::SET_PED_KEEP_TASK", p, true)
  local side = n("PED::GET_PED_RELATIONSHIP_GROUP_HASH", me)
  n("ENTITY::SET_ENTITY_CAN_BE_DAMAGED_BY_RELATIONSHIP_GROUP", p, false, side)
  n("PED::SET_PED_RELATIONSHIP_GROUP_HASH", p, side)
  pcall(n, "FLOCK::SET_ANIMAL_TUNING_BOOL_PARAM", p, 44, false) -- doesn't bolt when alarmed
  pcall(n, "FLOCK::SET_ANIMAL_TUNING_BOOL_PARAM", p, 32, true)  -- never retreats from melee
  pcall(n, "FLOCK::SET_ANIMAL_TUNING_FLOAT_PARAM", p, 74, 1.0)  -- fights rather than flees
  n("PED::SET_PED_CONFIG_FLAG", p, 154, true)                    -- takes the player's threats as its own
  n("PED::SET_PED_FLEE_ATTRIBUTES", p, 0, false)
end
local function spawnPet()
  if pet then vh.delete_entity(pet) end
  pet, petTask, petCar = nil, nil, nil
  local me = player()
  if not me then return end
  local choice = PETS[cfg.pet] or PETS[1]
  local p = vh.spawn_ped(choice[2], besideMe(me), n("ENTITY::GET_ENTITY_HEADING", me))
  if not p then return say("No " .. choice[1] .. ": the game refused the model.") end
  me = player()
  if not me then return vh.delete_entity(p) end
  vh.entity_owner(p, OWNER)
  setUpPet(p, me)
  pet, petName = p, choice[1]
end
local function petTo(where)
  n("ENTITY::SET_ENTITY_COORDS", pet, where, false, false, false, false, -1.0)
  petTask = nil
end

-- The dog goes for the nearest zombie close to the player, else follows at heel.
local function updatePet(me, mePos)
  if not pet then return end
  if not exists(pet) then pet = nil return vh.after(2000, spawnPet) end
  local now = vh.ticks()
  local car = n("PED::GET_VEHICLE_PED_IS_USING", me, false)
  if car then -- ride along, out of sight
    if petTask == "car" and petCar == car then return end
    if petTask == "car" then n("ENTITY::DETACH_ENTITY", pet, false, false) end
    n("TASK::CLEAR_PED_TASKS_IMMEDIATELY", pet, false, false)
    n("ENTITY::SET_ENTITY_VISIBLE", pet, false)
    n("ENTITY::SET_ENTITY_COLLISION", pet, false, false, false)
    n("ENTITY::ATTACH_ENTITY_TO_ENTITY", pet, car, 0, {x = 0, y = 0, z = 0.3}, {x = 0, y = 0, z = 0}, false, false, false, false, 2)
    petTask, petCar = "car", car
    return
  end
  if petTask == "car" then -- out with the player
    n("ENTITY::DETACH_ENTITY", pet, false, false)
    n("ENTITY::SET_ENTITY_COLLISION", pet, true, true, false)
    n("ENTITY::SET_ENTITY_VISIBLE", pet, true)
    petTo(besideMe(me))
    petCar = nil
  end
  local d = dist(pos(pet), mePos)
  if d > 35 then return petTo(besideMe(me)) end -- fell behind, or stuck
  local best, bestD
  for _, z in ipairs(zombies) do
    if not z.deadAt and z.ped then
      local zd = dist(pos(z.ped), mePos)
      if zd < 14 and (not bestD or zd < bestD) then best, bestD = z, zd end
    end
  end
  if best then
    if petTask ~= "fight" or petTarget ~= best.ped or now - petTaskAt > 6000 then
      n("TASK::TASK_COMBAT_PED", pet, best.ped, 0, 0, 0, 0)
      petTask, petTarget, petTaskAt = "fight", best.ped, now
    end
    return
  end
  if petTask ~= "follow" or now - petTaskAt > 8000 then
    n("TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY", pet, me, {x = 0.8, y = -1.4, z = 0}, d > 8 and 3.0 or 2.0, -1, 0.75,
      true, false, false, false, false)
    petTask, petTarget, petTaskAt = "follow", nil, now
  end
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
        local zp = pos(z.ped)
        local d = dist(zp, mePos)
        if d < 25 then z.lastNear = now end
        local atSafe = false
        for _, h in ipairs(safehouses) do if dist(h, zp) < SAFE_R then atSafe = true end end
        if atSafe and cycle.phase == "calm" then
          removeZombie(z) -- the barricades hold, until a horde breaks through
          z.deadAt = now
        elseif d > GONE_AT or (now - z.born > 60000 and now - z.lastNear > 45000) then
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

-- Safehouses: markers on the map; none spawn within 70 m; inside one you heal, and in a calm no zombie gets in.
local function showSafehouses()
  for _, m in ipairs(safeMarkers) do vh.marker_remove(m) end
  safeMarkers = {}
  for _, h in ipairs(safehouses) do
    local m = vh.marker_add(h, "safehouse")
    if m then safeMarkers[#safeMarkers + 1] = m end
  end
end
local function claimSafehouse(at, quiet)
  if #safehouses >= SAFE_MAX then return say("You hold " .. SAFE_MAX .. " safehouses already: give one up first.") end
  safehouses[#safehouses + 1] = {x = at.x, y = at.y, z = at.z}
  vh.store.set("safehouses", safehouses)
  showSafehouses()
  if not quiet then say("Safehouse " .. #safehouses .. " barricaded: safe in a calm, and you heal inside. A horde can break in.") end
end
local function updateSafe(me, mePos)
  local was = inSafe
  inSafe = false
  for _, h in ipairs(safehouses) do if dist(h, mePos) < SAFE_R then inSafe = true end end
  if inSafe then
    local hp, max = n("ENTITY::GET_ENTITY_HEALTH", me), n("ENTITY::GET_ENTITY_MAX_HEALTH", me, false)
    if hp < max then n("ENTITY::SET_ENTITY_HEALTH", me, math.min(max, hp + 4), nil, false, false) end
  end
  if inSafe ~= was then vh.hud.toast(inSafe and "Safehouse: you heal here." or "You left the safehouse.") end
end

-- Supply crates, placed in each calm away from the player.
local function removeCrate(c)
  if c.obj then vh.delete_entity(c.obj) end
  if c.marker then vh.marker_remove(c.marker) end
  c.obj, c.marker = nil, nil
end
local function placeCrate(me)
  local c = pos(me)
  for _ = 1, 12 do
    local a = math.random() * 2 * math.pi
    local d = CRATE_NEAR + math.random() * (CRATE_FAR - CRATE_NEAR)
    local x, y = c.x + math.cos(a) * d, c.y + math.sin(a) * d
    local gz = groundAt(x, y, c.z + 30.0)
    if gz and math.abs(gz - c.z) < 15 then
      local kind = CRATES[math.random() < 0.6 and 1 or 2]
      local at = {x = x, y = y, z = gz}
      local key = vh.find_model(kind.model)
      local obj = key and vh.spawn_object(key, at)
      if obj then
        vh.entity_owner(obj, OWNER)
        n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", obj, true, true)
        pcall(n, "OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY", obj, false, false)
        n("ENTITY::FREEZE_ENTITY_POSITION", obj, true)
      end
      local marker = vh.marker_add(at, "objective")
      if marker then vh.marker_colour(marker, kind.colour) end
      if #crates >= CRATES_MAX then removeCrate(table.remove(crates, 1)) end
      crates[#crates + 1] = {obj = obj, marker = marker, kind = kind.kind, at = at, label = kind.label}
      return
    end
  end
end
local function loot(c)
  local me = player()
  if not me then return end
  if c.kind == "medical" then
    n("ENTITY::SET_ENTITY_HEALTH", me, n("ENTITY::GET_ENTITY_MAX_HEALTH", me, false), nil, false, false)
    say("Bandages and painkillers: patched up.")
  else
    local found = {}
    for _, w in ipairs(vh.ped_ammo(me) or {}) do
      local add = math.max(w.magazine_size or 0, 10) * 2
      if vh.ped_ammo_set(me, w.weapon, w.rounds, math.min(100000, w.total + add)) then found[#found + 1] = "ammo" end
    end
    if math.random() < 0.35 then
      local f = FINDS[math.random(#FINDS)]
      if vh.give_weapon(me, f[2]) then found[#found + 1] = f[1] end
    end
    say(#found > 0 and ("Found: " .. (found[#found] == "ammo" and "ammo for your guns" or found[#found] .. " and ammo")) or "The crate was picked clean.")
  end
end

-- The cycle: calm (move, loot), a warning, a horde.
local function setPhase(name, ms)
  cycle.phase, cycle.endsAt, cycle.warned = name, vh.ticks() + ms, false
end
local function updateCycle(me, mePos)
  local now = vh.ticks()
  if cycle.endsAt == 0 then setPhase("calm", CALM_MS) end
  if cycle.phase == "calm" then
    if not cycle.warned and cycle.endsAt - now <= WARN_MS then
      cycle.warned = true
      vh.hud.subtitle("The horde is coming. 30 seconds. Get to a safehouse or find high ground.", 6)
    end
    if now >= cycle.endsAt then
      setPhase("horde", HORDE_MS)
      vh.hud.toast("Horde " .. (hordes + 1) .. "!", 4)
    end
  elseif now >= cycle.endsAt then
    hordes = hordes + 1
    vh.store.set("hordes", hordes)
    setPhase("calm", CALM_MS)
    -- The fog swallows the ones that aren't on you; supplies turn up.
    for _, z in ipairs(zombies) do
      if z.ped and not z.deadAt and dist(pos(z.ped), mePos) > 30 then removeZombie(z) z.deadAt = now end
    end
    for _ = 1, CRATES_PER_CALM do placeCrate(me) end
    say("Horde " .. hordes .. " survived. Supplies on the map (yellow: ammo, green: medical).")
  end
end

vh.every(500, function()
  local me = player()
  if not me or dead(me) then return end
  local mePos = pos(me)
  holdWorldOften(me)
  sweep(me, 12)
  holdClock()
  updateCycle(me, mePos)
  updateSafe(me, mePos)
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
  if cycle.phase == "calm" then cap = math.min(cap, STRAGGLERS) end
  if aliveCount() >= cap then return end
  spawning = true
  local ok, err = pcall(spawnZombie, me)
  spawning = false
  if not ok then vh.log("Wasteland: spawn failed: " .. tostring(err)) end
end)

local function clock(ms)
  local s = math.max(0, ms // 1000)
  return string.format("%d:%02d", s // 60, s % 60)
end
local startSweeps, playerSince = 0, nil
vh.on_frame(function()
  holdWorldThisFrame()
  -- The first 120 frames from 1 s after the player is there sweep the whole grid each frame (the "closest" queries
  -- fault while the world is still loading, Kerosene found): the traffic is gone as the picture comes up.
  if startSweeps < 120 then
    local me = player()
    if me then
      playerSince = playerSince or vh.ticks()
      if vh.ticks() - playerSince > 1000 then startSweeps = startSweeps + 1 sweep(me, #SWEEP) end
    end
  end
  -- A crate within reach: E (A on the pad) searches it.
  local me = player()
  local near
  if me then
    local mePos = pos(me)
    for _, c in ipairs(crates) do if dist(c.at, mePos) < 2.5 then near = c end end
  end
  if near ~= promptCrate then
    if prompt then vh.hud.clear(prompt, "prompt") end
    prompt, promptCrate = near and vh.hud.prompt(near.label), near
  end
  if prompt and vh.hud.pressed(prompt) then
    local c = promptCrate
    vh.hud.clear(prompt, "prompt")
    prompt, promptCrate = nil, nil
    for i, x in ipairs(crates) do if x == c then table.remove(crates, i) break end end
    removeCrate(c)
    vh.after(0, function() loot(c) end)
  end
  if not cfg.hud then return end
  local left = cycle.endsAt - vh.ticks()
  local wave = cycle.phase == "horde" and string.format("HORDE %d  %s LEFT", hordes + 1, clock(left))
    or string.format("CALM  HORDE %d IN %s", hordes + 1, clock(left))
  vh.draw.text(string.format("%s  |  DAY %d  |  KILLS %d  |  NEAR %d%s", wave, days, kills, aliveCount(), inSafe and "  |  SAFE" or ""),
    0.5, 0.012, 0.02, cycle.phase == "horde" and 0xFFFF7060 or 0xFFD8D8D8, 1) -- top centre, off the health bar
end)

-- After a death: the ones round the old body go, the dog comes back.
vh.on("player_spawned", function()
  clearZombies()
  startSweeps, playerSince = 0, nil
  aliveSince = vh.ticks()
  setPhase("calm", CALM_MS) -- a calm to get back on your feet
  vh.after(3000, spawnPet)
end)

vh.on_unload(function()
  clearZombies()
  if pet then vh.delete_entity(pet) end
  for _, c in ipairs(crates) do removeCrate(c) end
  for _, m in ipairs(safeMarkers) do vh.marker_remove(m) end
  if prompt then vh.hud.clear(prompt, "prompt") end
  n("CLOCK::PAUSE_CLOCK", false, false)
end)
vh.after(5000, function()
  -- Where the session starts (your save's safehouse, usually) is your first safehouse.
  local me = player()
  if #safehouses == 0 and me then claimSafehouse(pos(me), true) end
  showSafehouses()
  if me then for _ = 1, CRATES_PER_CALM do placeCrate(me) end end
  spawnPet()
  say("Wasteland. The city is gone quiet. Horde " .. (hordes + 1) .. " comes in 3 minutes: supplies are on the map.")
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
menu:action("Make this place a safehouse", function()
  local me = player()
  if me then claimSafehouse(pos(me)) end
end)
menu:action("Give up the nearest safehouse", function()
  local me = player()
  if not me or #safehouses == 0 then return say("No safehouse to give up.") end
  local mePos, best, bestD = pos(me), 1, nil
  for i, h in ipairs(safehouses) do
    local d = dist(h, mePos)
    if not bestD or d < bestD then best, bestD = i, d end
  end
  table.remove(safehouses, best)
  vh.store.set("safehouses", safehouses)
  showSafehouses()
  say("Safehouse given up.")
end)
menu:action("Skip to the next horde", function() setPhase("calm", WARN_MS + 1000) end)
menu:toggle("Day and kill counter", cfg.hud, function(on) cfg.hud = on vh.store.set("hud", on) end)
menu:action("Reset days, hordes and kills", function()
  days, kills, hordes = 0, 0, 0
  vh.store.set("days", 0) vh.store.set("kills", 0) vh.store.set("hordes", 0)
end)
