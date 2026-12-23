-- Wasteland: story mode with the city emptied and the dead walking. Installed by the Squeegeeta Trainer only for a
-- Wasteland session (its own save copy); ViceMenu's settings for that session hold the weather (heavy fog) and turn
-- traffic, pedestrians, police, trains and boats off. This mod keeps them off every frame, spawns zombies round the
-- player, rotates the weather between heavy fog and a lighter gloom, gives the player a dog that fights them, and counts kills and days.
-- (0.3, user: breaks between waves to move between zones, loot, safehouses.) The dead come in hordes: a calm of 3
-- minutes (a few stragglers; supply crates appear on the map), a warning, then a horde of 4. Safehouses (the place the
-- session starts, and up to 2 more claimed from the menu) keep them away and heal you. WastelandCore.asi (C++) holds
-- the criminal profile so killing them doesn't make you a psycho.
-- How a zombie is made (models, combat attributes, tasks, no ragdoll) follows Leonida Undead (MIT, ssyst3mfr), which
-- proved it in this game build.
-- (0.23, user: no status pop-ups.) Statuses go to the log only; the story's opening, its radio lines and the end of
-- a run are the only words on screen.
local n = vh.native
local function say(text) vh.log("Wasteland: " .. tostring(text)) end
local OWNER = "Wasteland"
local updateFuel, useJerryCan, fuelOf, addJerry, alarmed, alarmActive, setTank -- fuel and car alarms (below)
local run, currentGoal -- the run and its current goal (below)
local pushing = false -- holding a goal: they come close and fast
local placeCrate -- supply crates (below)
local hudFrame -- the HUD (below)
local clearGoalProps -- goal props (below)
local doneFlashUntil = 0 -- 'DONE' over the bar after a goal
local alarmUntil = 0 -- a car alarm or gunfire: a horde's push until then
local inRun -- a run (free or story), not endless (below)
local runThreat, refill, equipKit, steadyAgain -- the run's pressure, the ammo refill, the kits, car hits (below)
local ZOMBIE_HEALTH, CALM_MS, HORDE_MS, CRATES_PER_CALM -- set below, then by the launcher's settings.txt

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
local DENSITY = {{"Low", 10, 14, 18}, {"Normal", 16, 22, 28}, {"High", 22, 30, 38}} -- day, dusk, night (0.19: more)
local RUNNERS = {day = 0.1, dusk = 0.22, night = 0.35}
-- (User: dusk, not pure night.) The clock is held at 19:00 unless the menu lets it run. With the clock held, a day
-- survived is 30 minutes alive.
local DUSK_HOUR, DAY_MS = 19, 30 * 60 * 1000
local TIMES = {"Dusk, held", "Clock runs"}
local SPAWN_NEAR, SPAWN_FAR, GONE_AT = 30, 55, 140 -- (0.20) closer: you see them
ZOMBIE_HEALTH = 260
CALM_MS, HORDE_MS = 180000, 240000
local WARN_MS, STRAGGLERS = 30000, 6
local SAFE_R, SAFE_SPAWN_R, SAFE_MAX = 25, 70, 3
local CRATES = {
  {kind = "ammo", model = "prop_am_ammo_crate_01a", label = "Search the ammo crate", colour = "yellow"},
  {kind = "medical", model = "prop_am_box_cardboard_medical_01a", label = "Search the medical box", colour = "green"},
}
CRATES_PER_CALM = 3
local CRATES_MAX, CRATE_NEAR, CRATE_FAR = 14, 70, 190
-- Weapons a crate can hold (hashes from ViceMenu's weapon list).
local FINDS = {
  {"Machete", 0xED6E6008}, {"Baseball Bat", 0x29E48687}, {"Pistol", 0x7F0243FE}, {"Girardi Verro Shotgun", 0x218CBD7D},
  {"Vom Feuer VF5 SMG", 0x9B877501}, {"Assault Rifle", 0xA13BCF8E},
}
local GROUND_Z = vh.native_id("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD")

local cfg = {
  density = vh.store.get("density", 2),
  pet = vh.store.get("pet", 1),
  hud = vh.store.get("hud", true),
  zombies = vh.store.get("zombies", true),
  time = vh.store.get("time", 1),
  weather = vh.store.get("weather", 1),
  voices = true, kit = 0, freeAim = true, startCar = 0, startAmmo = 0, rewards = true, runMode = 1, startAt = 0, endAt = 0, goals = 4, newRun = false,
}
inRun = function() return cfg.runMode >= 1 end
-- (0.8, user: the Wasteland launcher's own settings.) Its Wasteland tab writes settings.txt here (key=number per line);
-- what it sets wins at the start of a session, and the F3 menu changes things for that session.
do
  local t = {}
  for k, v in (vh.read_file("settings.txt") or ""):gmatch("(%w+)=(%-?%d+)") do t[k] = tonumber(v) end
  local function pick(key, lo, hi) local v = t[key] if v and v >= lo and v <= hi then return v end end
  cfg.density = pick("density", 1, 3) or cfg.density
  cfg.time = pick("time", 1, 2) or cfg.time
  cfg.weather = pick("weather", 1, 3) or cfg.weather
  cfg.pet = pick("pet", 1, 5) or cfg.pet
  if t.voices then cfg.voices = t.voices == 1 end
  cfg.kit = pick("kit", 0, 4) or 0
  cfg.start = pick("start", 0, 1) or 0
  cfg.godStart = pick("godStart", 0, 1) == 1
  cfg.runMode = pick("runMode", 0, 2) or 2 -- (0.20) 2 story (the default), 1 free run, 0 endless
  cfg.startAt = pick("startAt", 0, 6) or 0
  cfg.goals = pick("goals", 2, 6) or 4
  cfg.legs = pick("legs", 1, 3) or 2
  cfg.newRun = pick("newRun", 0, 1) == 1
  cfg.startCar = pick("startCar", 0, 5) or 0
  cfg.startAmmo = pick("startAmmo", 0, 2) or 0
  cfg.rewards = pick("rewards", 0, 1) ~= 0
  cfg.freeAim = pick("freeAim", 0, 1) ~= 0
  CALM_MS = (pick("calm", 1, 15) or 3) * 60000
  HORDE_MS = (pick("horde", 1, 15) or 4) * 60000
  CRATES_PER_CALM = pick("crates", 0, 8) or CRATES_PER_CALM
  ZOMBIE_HEALTH = ({200, 260, 400})[pick("toughness", 1, 3) or 2]
  if t.reset == 1 then
    vh.store.set("days", 0) vh.store.set("kills", 0) vh.store.set("hordes", 0) vh.store.delete("safehouses")
  end
end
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
local ui = {open = false} -- the pause menu's state (filled in with the menu, below)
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
  for _, z in ipairs(zombies) do if not z.deadAt and not z.idle then c = c + 1 end end -- hunters (lurkers apart)
  return c
end

-- The world: the launcher has the engine make no people or cars (crowds and traffic 0); this keeps police, trains and
-- boats off and the player unwanted, twice a second.
local function holdWorldOften(me)
  n("VEHICLE::SET_RANDOM_TRAINS", false)
  n("VEHICLE::SET_RANDOM_BOATS", false)
  n("PED::SET_CREATE_RANDOM_COPS", false)
  n("PLAYER::SET_MAX_WANTED_LEVEL", 0)
  n("PLAYER::CLEAR_PLAYER_WANTED_LEVEL", me)
  n("PLAYER::SET_POLICE_IGNORE_PLAYER", me, true)
end

-- (0.6, user: rotate between the dead-city fog and a lighter, still gloomy look for skyline shots, not so gradually
-- that it goes unnoticed.) ViceMenu's hold is off for Wasteland sessions; this holds the weather instead, with the call
-- ViceMenu uses (set at once and kept: tried in game by ViceHook), so a change is quick. Heavy fog 12 minutes, then
-- 8 minutes of mist, fog or drizzle, round again.
local LOOKS = {
  {name = "dead city", ms = 12 * 60000, weathers = {"am_fog"}},
  {name = "skyline", ms = 8 * 60000, weathers = {"am_misty_au", "fog", "am_drizzle"}},
}
local WEATHER_MODES = {"Rotate", "Heavy fog only", "Lighter only"}
local look, lookUntil, weatherNow = 1, 0, nil
local function holdWeather()
  local now, mode = vh.ticks(), cfg.weather or 1
  if mode == 1 then
    if now >= lookUntil then
      local first = lookUntil == 0
      if not first then look = look % #LOOKS + 1 end
      lookUntil = now + LOOKS[look].ms
      local w = LOOKS[look].weathers
      weatherNow = w[math.random(#w)]
      if not first then say(look == 2 and "The fog lifts a little." or "The fog rolls back in.", 4) end
    end
  else
    local want = mode == 2 and 1 or 2
    if look ~= want or not weatherNow then
      look = want
      local w = LOOKS[look].weathers
      weatherNow = w[math.random(#w)]
    end
  end
  pcall(n, "MISC::SET_WEATHER_TYPE", vh.joaat(weatherNow), true, true, true, 0.0, true, false)
end

local function groundAt(x, y, fromZ)
  local z, normal = vh.buffer(16), vh.buffer(32)
  local ok, found = pcall(n, GROUND_Z, {x = x, y = y, z = fromZ}, z, normal)
  if ok and found then return z:f32(0) end
end

-- (0.7, user: they act like people.) Voices: our own groans and yells (tools\make_sounds.py), played from each
-- zombie, a yell more often up close. ViceHook plays at most 16 sounds per mod: 10 for voices.
local GROANS, YELLS, MAX_VOICES = 12, 5, 10
local voices = {}
local function voicesPlaying()
  local keep = {}
  for _, v in ipairs(voices) do if vh.audio.playing(v.id) then keep[#keep + 1] = v end end
  voices = keep
  return #voices
end
local function speak(z, d, now)
  if not cfg.voices or now < (z.nextVoice or 0) or d > 40 or voicesPlaying() >= MAX_VOICES then return end
  local yell = d < 5 and math.random() < 0.4
  local file = yell and string.format("yell%d.wav", math.random(YELLS)) or string.format("groan%02d.wav", math.random(GROANS))
  local ok, id = pcall(vh.audio.play_at, file, pos(z.ped), yell and 30 or 38, {volume = yell and 1.0 or 0.85})
  if ok and id then voices[#voices + 1] = {id = id, z = z} end
  z.nextVoice = now + math.random(2500, 7000) * (z.runner and 0.6 or 1)
end
local function moveVoices()
  for _, v in ipairs(voices) do
    if v.z.ped and vh.audio.playing(v.id) then vh.audio.move(v.id, pos(v.z.ped)) end
  end
end

-- How a zombie moves: walkers slowed to a shamble (the rate is held every frame), runners a little quick. GTA VI has no
-- GTA V walk styles; its "emotional presets" may hold an injured or drunk gait, but their names aren't known, so the
-- first zombie tries a few and ViceHook.log says which the game takes (then every zombie gets it).
local GAITS = {"injuredextreme", "drunkextreme", "semiconscious", "injuredmedium", "drunkmedium", "dazed", "sick", "exhausted"}
local gait, gaitTried = nil, false
local function tryGaits(p)
  gaitTried = true
  vh.after(0, function()
    for _, name in ipairs(GAITS) do
      for _, key in ipairs({name, "ep_" .. name, "emotional_preset_" .. name}) do
        local h = vh.joaat(key)
        pcall(n, "PED::_REQUEST_PED_EMOTIONAL_PRESET", p, h)
        vh.wait(150)
        local ok, loaded = pcall(n, "PED::_HAS_PED_EMOTIONAL_PRESET_LOADED", p, h)
        if ok and loaded then
          gait = h
          vh.log("Wasteland: gait preset found: " .. key)
          return
        end
      end
    end
    vh.log("Wasteland: none of the gait presets loaded (names unknown in this build)")
  end)
end
local function applyGait(p)
  if gait then pcall(n, "PED::_PED_EMOTIONAL_PRESET_LOCO_MOTION", p, gait, nil, -1, 0) end
end

local function removeZombie(z)
  if z.ped then vh.delete_entity(z.ped) end
  z.ped = nil
end
local function clearZombies()
  for _, z in ipairs(zombies) do removeZombie(z) end
  zombies = {}
end

-- (0.17, user: some should run, varying difficulty.) Each zombie has a pace: a shambler walks (at 65-90 % of a walk),
-- a jogger jogs, a runner runs straight at you; runners more often at dusk and night, in hordes and later in a run.
local function pickPace(extra)
  local r = math.random()
  local run = math.min(0.6, RUNNERS[phase()] + extra)
  if r < run then return "run", 1.1 + math.random() * 0.15 end -- (0.21, user: still slow to chase)
  if r < run + 0.45 then return "jog", 1.0 + math.random() * 0.1 end
  return "walk", 0.85 + math.random() * 0.15
end
local function chase(p, me, pace)
  if pace == "run" then n("TASK::TASK_COMBAT_PED", p, me, 0, 0, 0, 0)
  else n("TASK::TASK_GO_TO_ENTITY", p, me, -1, 1.5, pace == "jog" and 2.0 or 1.0) end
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

-- (0.11, user: hordes already around that can be drawn.) Lurkers: packs of 3 to 5 standing and shuffling about in
-- the fog 55 to 110 m out, always, calm or horde. They come for you when you get within 20 m, shoot within 60 m of
-- them, or hurt one; then they are ordinary hunters. Kept apart from the wave count.
local LURK = {16, 24, 32} -- by the Zombies setting (0.19: more again, a zombie land)
local function lurkerCount()
  local c = 0
  for _, z in ipairs(zombies) do if z.idle and not z.deadAt then c = c + 1 end end
  return c
end
local function wake(z, me, now)
  z.idle = false
  z.engaged = z.runner
  z.nextTask = now + 500
  chase(z.ped, me, z.pace or (z.runner and "run" or "walk"))
end

local spawning = false
local function spawnZombie(me)
  local c = pos(me)
  local at
  local near, far = SPAWN_NEAR, SPAWN_FAR
  if pushing then near, far = 25, 40 end -- (0.17) at a goal they come from close
  for _ = 1, 10 do
    local a = math.random() * 2 * math.pi
    local d = near + math.random() * (far - near)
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
  local pace, rate = pickPace((cycle.phase == "horde" and 0.1 or 0) + runThreat().runners + (pushing and 0.25 or 0))
  local runner = pace == "run"
  setupZombie(p, me, runner)
  if pace == "jog" then chase(p, me, "jog") end
  if not gaitTried then tryGaits(p) else applyGait(p) end
  local now = vh.ticks()
  zombies[#zombies + 1] = {ped = p, runner = runner, pace = pace, rate = rate, engaged = runner, nextTask = now + 2500, born = now, lastNear = now}
end

-- The dog, kept the way Vice Living keeps its pets (pets.cpp): on the player's side and shielded from their shots,
-- deaf to the world's events so it keeps its orders, tuned to fight rather than flee, riding along hidden in the
-- player's car (this game won't seat an animal) and out beside them again, brought back when it falls behind. It
-- can't be hurt. (0.4 used ViceHook's npc library: left standing when the player drove off, it turned on them.)
local packCenter
local function spawnPack(me)
  local c = pos(me)
  local center
  for _ = 1, 8 do
    local a = math.random() * 2 * math.pi
    local d = 45 + math.random() * 85
    local x, y = c.x + math.cos(a) * d, c.y + math.sin(a) * d
    local gz = groundAt(x, y, c.z + 25.0)
    local clear = true
    for _, h in ipairs(safehouses) do if gz and dist(h, {x = x, y = y, z = gz}) < SAFE_SPAWN_R then clear = false end end
    if clear and gz and math.abs(gz - c.z) < 10 then center = {x = x, y = y, z = gz} break end
  end
  if not center then return end
  -- (0.14) One zombie a tick: a pack builds over a few ticks round the same spot.
  if packCenter and vh.ticks() - packCenter.at < 12000 and packCenter.left > 0 then
    center = packCenter
  else
    packCenter = {x = center.x, y = center.y, z = center.z, at = vh.ticks(), left = math.random(4, 7)}
  end
  packCenter.left = packCenter.left - 1
  for _ = 1, 1 do
    local at = {x = center.x + (math.random() * 2 - 1) * 5, y = center.y + (math.random() * 2 - 1) * 5, z = center.z + 0.2}
    local p = vh.spawn_ped(ZOMBIES[math.random(#ZOMBIES)], at, math.random() * 2 * math.pi)
    if p then
      vh.entity_owner(p, OWNER)
      me = player()
      if not me then return vh.delete_entity(p) end
      local pace, rate = pickPace(0)
      setupZombie(p, me, pace == "run")
      applyGait(p)
      n("TASK::TASK_WANDER_IN_AREA", p, center, 7.0, 2.0, 6.0, false) -- stands about, shuffles
      local now = vh.ticks()
      zombies[#zombies + 1] = {ped = p, idle = true, runner = pace == "run", pace = pace, rate = rate, engaged = false, nextTask = now, born = now, lastNear = now,
        hp = n("ENTITY::GET_ENTITY_HEALTH", p)}
    end
  end
end

local pet, petName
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
  -- (0.21, user: the dog straggles, then appears in front) it runs at heel faster, and is only brought back 70 m
  -- behind, to 4 m behind you
  n("PED::SET_PED_MOVE_RATE_OVERRIDE", pet, 1.25)
  if d > 70 then return petTo(n("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", me, {x = 0.5, y = -4.0, z = 0})) end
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
  if petTask ~= "follow" or now - petTaskAt > (d > 5 and 2500 or 8000) then
    n("TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY", pet, me, {x = 0.8, y = -1.4, z = 0}, d > 5 and 3.0 or 2.0, -1, 0.75,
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
        -- (0.19, user: not enough loot) about one in eight carried something
        if math.random() < 0.125 then
          local at = pos(z.ped)
          vh.after(0, function() local p2 = player() if p2 then placeCrate(p2, nil, at) end end)
        end
      else
        local zp = pos(z.ped)
        local d = dist(zp, mePos)
        if d < 25 then z.lastNear = now end
        speak(z, d, now)
        if z.idle then
          z.lastNear = now
          local hurt = n("ENTITY::GET_ENTITY_HEALTH", z.ped) < (z.hp or 0)
          if d < 20 or hurt or (d < 60 and n("PED::IS_PED_SHOOTING", me)) then
            -- the whole pack comes
            for _, o in ipairs(zombies) do
              if o.idle and o.ped and not o.deadAt and dist(pos(o.ped), zp) < 15 then wake(o, me, now) end
            end
            pcall(vh.audio.play_at, string.format("yell%d.wav", math.random(YELLS)), zp, 40, {volume = 1.0})
          elseif d > 220 then
            removeZombie(z)
            z.deadAt = now
          end
          goto continue
        end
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
            chase(z.ped, me, z.pace == "jog" and "jog" or "walk")
            z.nextTask = now + 5000
          end
        end
      end
    end
    ::continue::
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
  if inSafe and not was then say("Safehouse: you heal here.", 3) end
end

-- Supply crates, placed in each calm away from the player.
local function removeCrate(c)
  if c.obj then vh.delete_entity(c.obj) end
  if c.marker then vh.marker_remove(c.marker) end
  c.obj, c.marker = nil, nil
end
placeCrate = function(me, toward, around)
  local c = around or pos(me)
  for _ = 1, 12 do
    local a = toward and (toward + (math.random() * 2 - 1) * 0.87) or math.random() * 2 * math.pi
    local d = around and (2 + math.random() * 10) or toward and (60 + math.random() * 120) or (CRATE_NEAR + math.random() * (CRATE_FAR - CRATE_NEAR))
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
      local marker = vh.marker_add(at, "friendly") -- (goals are "objective": kept apart on the map)
      if marker then vh.marker_colour(marker, kind.colour) end
      if #crates >= CRATES_MAX then removeCrate(table.remove(crates, 1)) end
      crates[#crates + 1] = {obj = obj, marker = marker, kind = kind.kind, at = at, label = kind.label}
      return
    end
  end
end
-- (0.16, user: more loot, a reason to stop on the way.) Crates kept ahead of the player, toward the goal: up to 4
-- within 350 m, placed 90-220 m out within 50 degrees of the way to the goal; ones left 450 m behind go.
local lootAt = 0
local function lootAhead(me, mePos)
  local now = vh.ticks()
  if now - lootAt < 2500 then return end
  lootAt = now
  local keep, near = {}, 0
  for _, c in ipairs(crates) do
    local d = dist(c.at, mePos)
    if d > 450 then removeCrate(c) else keep[#keep + 1] = c if d < 350 then near = near + 1 end end
  end
  crates = keep
  if near >= 7 then return end
  local g = run and not run.won and currentGoal()
  local toward = g and math.atan(g.y - mePos.y, g.x - mePos.x) or nil
  placeCrate(me, toward)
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
    if math.random() < 0.5 then
      -- (0.20) by how far the run has come: melee and the odd pistol early, rifles late
      local stage = (run and not run.won) and run.at or 3
      local pool = stage <= 1 and {FINDS[1], FINDS[2], FINDS[1], FINDS[3]} or stage == 2 and {FINDS[1], FINDS[3], FINDS[3], FINDS[4]}
        or stage == 3 and {FINDS[3], FINDS[4], FINDS[5]} or {FINDS[4], FINDS[5], FINDS[6]}
      local f = pool[math.random(#pool)]
      if vh.give_weapon(me, f[2]) then found[#found + 1] = f[1] end
    end
    if math.random() < 0.5 then addJerry(1) say("A jerry can, too.") end
    say(#found > 0 and ("Found: " .. (found[#found] == "ammo" and "ammo for your guns" or found[#found] .. " and ammo")) or "The crate was picked clean.")
  end
end

-- ===================================================================================================================
-- (0.9, user: a purpose: get from a chosen start to an end, through goals that must be done in order, with the hordes
-- growing to a frenzy at the end.) A run: a start town (the launcher's Wasteland tab, or random), an evacuation point,
-- and 2-6 goals spaced along the way at real places (places.lua: the map's gas stations, shops, points of interest and
-- properties). Only the current goal is on the map; the evacuation point shows once every goal is done. A goal is
-- done by holding its ground: stay within reach while the clock runs (leaving pauses it), and the noise brings a horde.
-- Each goal done raises the threat: more of them, more runners, shorter calms. The evacuation is the last stand.
-- The run is kept between sessions; F3 > Run or the launcher starts a new one.
local PLACES = require("places")
local STARTS = {
  {"Vice Beach", 1804, 725}, {"Hamlet", -2762, -3392}, {"Belville", -971, 3301},
  {"Port Gellhorn", -6330, 4108}, {"Grassrivers", -4733, -2424}, {"Kalaga", -3158, 6921},
}
local TASKS = {
  gas = {"Fuel up the vehicle left at the service station in %s", 25, 35}, shop = {"Scavenge supplies in %s", 25, 35},
  poi = {"Hold out in %s and signal for rescue", 75, 45}, property = {"Clear and hold a building in %s", 60, 45},
}
local GOAL_KINDS = {"gas", "shop", "poi", "shop", "gas", "property"}

-- (0.20, user: start weak and get stronger; a story with goals in it; not boring off the jump.) The Story run: a bat,
-- then five steps, each a place of its kind at the end of its leg, told by radio. Rewards make you stronger faster
-- than the dead get worse.
local GUN = {bat = 0x29E48687, machete = 0xED6E6008, pistol = 0x7F0243FE, shotgun = 0x218CBD7D, smg = 0x9B877501, rifle = 0xA13BCF8E}
local STORY = {
  {kinds = {"shop", "property"}, leg = {150, 250}, hold = 15, reach = 30, verb = "SEARCHING THE SHOP", text = "Arm yourself: search the shop in %s",
    reward = {GUN.pistol, GUN.machete}, said = "A pistol and a machete. Better.",
    radio = "...repeat, this is the Leonida Guard. Evacuation in progress. Survivors, head for the marked point..."},
  {kinds = {"gas"}, leg = {200, 350}, hold = 25, reach = 35, verb = "FUELLING", text = "Find wheels: fuel the vehicle at the service station in %s",
    reward = {}, jerry = 2, said = "Two jerry cans, too. Keep them for later.",
    radio = "...the evacuation can't wait for anyone it doesn't hear from. Find a radio and call in..."},
  {kinds = {"poi", "property"}, leg = {600, 900}, hold = 60, reach = 45, verb = "TRANSMITTING...", text = "Call for help: hold the radio mast in %s while it transmits",
    reward = {GUN.shotgun}, said = "They heard you. The evacuation is waiting. A shotgun was racked by the mast.",
    radio = "...Guard to caller: we have you. The survivors at the evacuation need medicine. Bring what you can..."},
  {kinds = {"shop"}, leg = {400, 700}, hold = 30, reach = 35, verb = "GATHERING MEDICINE", text = "Medicine for the survivors: scavenge the pharmacy in %s",
    reward = {GUN.smg}, heal = true, said = "Medicine, and a VF5 under the counter.",
    radio = "...Guard to caller: the evacuation point is on your map. Everything out there heard you. Move."},
}
local STORY_EVAC_LEG = {400, 700}
-- (0.13, user: like an extraction shooter: in the run you have your stuff; out, you made it or you didn't; no going
-- back.) A run lasts one session: a new one at every load, none kept; dying ends it (a new one starts); the stats
-- (days, kills, hordes) are the run's own. Lifetime counts only: runsWon, runsLost.
run = nil -- {start=, finish=, goals={{kind=, place=, x=, y=}...}, at=, held=, won=}
local runMarker, holding, lastObjective = nil, false, ""
local function d2(a, b) local x, y = a.x - b.x, a.y - b.y return math.sqrt(x * x + y * y) end

runThreat = function()
  if not inRun() or not run or run.won then return {level = 0, mul = 1, runners = 0, horde = false} end
  local level = run.at - 1
  if run.at > #run.goals then return {level = level, mul = 2.2, runners = 0.45, horde = true} end -- the last stand
  return {level = level, mul = 1 + 0.3 * level, runners = 0.06 * level, horde = holding or (alarmActive and alarmActive())}
end

-- (0.16, user: shorter, not three hours a run.) A run is a chain: from the start, legs of 350-550, 450-800 or
-- 800-1300 m (the Wasteland tab), turning a little each time, each goal the nearest place of its kind to the leg's
-- end; the evacuation is one leg past the last goal, at the nearest point of interest, property or town to it.
local LEGS = {{200, 350}, {300, 500}, {500, 900}} -- (0.19, user: too much running)
local EXITS = {"a helicopter", "a boat", "an armoured convoy", "the last bus out"}
local function nearestOf(kinds, target, avoid, minFrom, prev)
  local best, bestD, bestKind
  for _, kind in ipairs(kinds) do
    for _, pl in ipairs(PLACES[kind]) do
      local at = {x = pl[3], y = pl[4]}
      if not avoid[pl[1]] and d2(at, prev) > minFrom then
        local dd = d2(at, target)
        if not bestD or dd < bestD then best, bestD, bestKind = pl, dd, kind end
      end
    end
  end
  return best, bestKind
end
local function newRun()
  clearGoalProps()
  local s = cfg.startAt > 0 and cfg.startAt or math.random(#STARTS)
  local st = {x = STARTS[s][2], y = STARTS[s][3]}
  if cfg.runMode == 2 then
    local heading = math.random() * 2 * math.pi
    local goals, used, prev = {}, {}, st
    for k = 1, #STORY + 1 do
      local step = STORY[k]
      local leg = step and step.leg or STORY_EVAC_LEG
      heading = heading + (math.random() * 2 - 1) * 0.7
      local d = leg[1] + math.random() * (leg[2] - leg[1])
      local target = {x = prev.x + math.cos(heading) * d, y = prev.y + math.sin(heading) * d}
      local pl, kind = nearestOf(step and step.kinds or {"poi", "property", "town"}, target, used, leg[1] * 0.6, prev)
      if pl then
        used[pl[1]] = true
        local g = {kind = kind, place = pl[1], area = pl[2] ~= "" and pl[2] or pl[1], x = pl[3], y = pl[4], step = step}
        if not step then g.evac, g.exit = true, EXITS[math.random(#EXITS)] end
        goals[#goals + 1] = g
        heading = math.atan(pl[4] - prev.y, pl[3] - prev.x)
        prev = {x = pl[3], y = pl[4]}
      end
    end
    local evac = table.remove(goals)
    run = {start = s, evac = evac, goals = goals, at = 1, held = 0, won = false, kills0 = 0, story = true}
    kills, days, hordes = 0, 0, 0
    vh.store.set("kills", 0) vh.store.set("days", 0) vh.store.set("hordes", 0)
    return true
  end
  local leg = LEGS[cfg.legs] or LEGS[2]
  local heading = math.random() * 2 * math.pi
  local goals, used, prev = {}, {}, st
  for k = 1, cfg.goals + 1 do
    heading = heading + (math.random() * 2 - 1) * 0.7
    local d = leg[1] + math.random() * (leg[2] - leg[1])
    local target = {x = prev.x + math.cos(heading) * d, y = prev.y + math.sin(heading) * d}
    local kinds = k <= cfg.goals and {GOAL_KINDS[(k - 1) % #GOAL_KINDS + 1]} or {"poi", "property", "town"}
    local pl, kind = nearestOf(kinds, target, used, leg[1] * 0.6, prev)
    if pl then
      used[pl[1]] = true
      local g = {kind = kind, place = pl[1], area = pl[2] ~= "" and pl[2] or pl[1], x = pl[3], y = pl[4]}
      if k > cfg.goals then g.evac, g.exit = true, EXITS[math.random(#EXITS)] end
      goals[#goals + 1] = g
      heading = math.atan(pl[4] - prev.y, pl[3] - prev.x) -- on from where the chain actually went
      prev = {x = pl[3], y = pl[4]}
    end
  end
  local evac = table.remove(goals) -- the last is the evacuation
  run = {start = s, evac = evac, goals = goals, at = 1, held = 0, won = false, kills0 = 0}
  kills, days, hordes = 0, 0, 0
  vh.store.set("kills", 0) vh.store.set("days", 0) vh.store.set("hordes", 0)
  return true
end

-- (0.10, user: a starting loadout without the trainer; things at the goals that help: rare cars, dirt bikes.) Each
-- goal done leaves a vehicle beside you, rarer as the run goes on (the last goal's is the prize), and a weapon.
local START_CARS = {{"Dirt bike", "sanchez"}, {"Quad", "blazer4"}, {"Rusty pickup", "rebel"}, {"Off-roader", "kamacho"}, {"Wastelander", "wastelander"}}
local REWARD_TIERS = {
  {{"Sanchez dirt bike", "sanchez"}, {"Manchez dirt bike", "manchez"}, {"Enduro bike", "enduro"}, {"Blazer quad", "blazer4"}, {"Verus quad", "verus"}},
  {{"Bandito buggy", "bandito"}, {"Outlaw off-roader", "outlaw"}, {"Wastelander", "wastelander"}, {"Dominator buggy", "dominatorbuggy"}},
  {{"Police riot van (armoured)", "riot"}, {"Stockade security truck (armoured)", "stockade"}, {"Patriot", "patriot3"}, {"Ridgway", "ridgway"}, {"Zombie bobber", "zombieb"}},
  {{"Military APC (armoured)", "apc"}, {"Zorrusso hypercar", "zorrusso"}, {"Emerus hypercar", "emerus"}, {"Thrax hypercar", "thrax"}},
}
local REWARD_GUNS = {{"Pistol", 0x7F0243FE}, {"Girardi Verro Shotgun", 0x218CBD7D}, {"Vom Feuer VF5 SMG", 0x9B877501}, {"Assault Rifle", 0xA13BCF8E}}
local function spawnBeside(model, label, ahead)
  local me = player()
  local key = me and vh.find_model(model)
  if not key then return nil end
  local at = n("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", me, {x = 3.5, y = ahead or 6.0, z = 0})
  local car = vh.spawn_vehicle(key, at, n("ENTITY::GET_ENTITY_HEADING", me))
  if not car then return nil end
  n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", car, true, true) -- yours: the stray-traffic check leaves it
  vh.entity_owner(car, OWNER)
  local m = vh.marker_add_for and vh.marker_add_for(car, "friendly")
  if m then vh.marker_colour(m, "light_blue") vh.after(90000, function() vh.marker_remove(m) end) end
  return car
end
local function giveReward(goalIndex, total, noCar)
  local tier = math.min(4, math.max(1, math.ceil(goalIndex * 4 / math.max(1, total))))
  local pickList = REWARD_TIERS[tier]
  local car = pickList[math.random(#pickList)]
  local gun = REWARD_GUNS[math.min(#REWARD_GUNS, tier)]
  vh.after(0, function()
    local got = not noCar and goalIndex >= total and spawnBeside(car[2], car[1]) -- a car only as the last goal's prize
    local me = player()
    local armed = me and vh.give_weapon(me, gun[2])
    if me then refill(me) end
    local function a(x) return (x:match("^[AEIOUaeiou]") and "an " or "a ") .. x end
    if got then say(string.format("Left here for you: %s%s.", a(car[1]), armed and (" and " .. a(gun[1])) or ""))
    elseif armed then say("Found here: " .. a(gun[1]) .. ".") end
  end)
end

-- Put the player at x, y on the ground. (0.11, user: spawned in the air and splatted.) Held still above the spot,
-- invincible, while the game is asked to load the ground there; placed once the ground is found twice in a row, and
-- kept invincible for 8 s after, so a short drop can't kill.
local function placeAt(x, y)
  local me = player()
  if not me then return end
  n("ENTITY::SET_ENTITY_INVINCIBLE", me, true)
  n("ENTITY::SET_ENTITY_COORDS", me, {x = x, y = y, z = 150.0}, false, false, false, false, -1.0)
  n("ENTITY::FREEZE_ENTITY_POSITION", me, true)
  local spot, last
  for _ = 1, 160 do -- up to 24 s
    pcall(n, "STREAMING::REQUEST_COLLISION_AT_COORD", {x = x, y = y, z = 30.0})
    vh.wait(150)
    local gz = groundAt(x, y, 1000.0)
    if gz and last and math.abs(gz - last) < 0.5 then spot = {x = x, y = y, z = gz + 0.6} break end
    last = gz
  end
  if spot then n("ENTITY::SET_ENTITY_COORDS", me, spot, false, false, false, false, -1.0)
  else vh.log("Wasteland: no ground found at the start after 24 s: let down where it stands") end
  vh.wait(500)
  n("ENTITY::FREEZE_ENTITY_POSITION", me, false)
  vh.after(8000, function()
    local p = player()
    if p and not ui.invincible then n("ENTITY::SET_ENTITY_INVINCIBLE", p, false) end
  end)
  return spot
end

local function goalText(g)
  if not g then return "" end
  if g.step then return string.format(g.step.text, g.area) end
  if g.evac then return string.format("Hold the evacuation point in %s until %s comes", g.area, g.exit) end
  return string.format(TASKS[g.kind][1], g.area)
end
currentGoal = function()
  if not run or run.won then return nil end
  if run.at <= #run.goals then return run.goals[run.at] end
  return run.evac
end
local function goalVerb(g)
  if g.evac then return "HOLDING THE EVACUATION POINT" end
  if g.step and g.step.verb then return g.step.verb end
  return ({gas = "FUELLING", shop = "SCAVENGING", poi = "HOLDING OUT", property = "CLEARING THE BUILDING"})[g.kind] or "HOLDING"
end
local function goalHold(g) return g.evac and 180 or g.step and g.step.hold or TASKS[g.kind][2] end
local function goalReach(g) return g.evac and 60 or g.step and g.step.reach or TASKS[g.kind][3] end
local function showGoal()
  if runMarker then vh.marker_remove(runMarker) runMarker = nil end
  local g = currentGoal()
  if not g then return end
  runMarker = vh.marker_add({x = g.x, y = g.y, z = 0.0}, "objective")
  if runMarker then vh.marker_colour(runMarker, g.evac and "green" or "gold") end
end

local function startRun(place)
  newRun()
  safehouses = {}
  vh.store.set("safehouses", safehouses)
  showGoal()
  local s = STARTS[run.start]
  vh.after(0, function()
    local at = place and placeAt(s[2], s[3])
    local me = player()
    if me then claimSafehouse(at or pos(me), true) end
    if run.story then
      -- The Story run starts with a bat and nothing else.
      if me then
        for _, class in ipairs({3, 2, 1, 4, 0, 5}) do pcall(n, "_UNNAMED::_REMOVE_PED_WEAPONS_OF_TYPE", me, class, 0) vh.wait(0) end
        vh.give_weapon(me, GUN.bat)
      end
      vh.hud.hint("Static. Then a voice: \"...anyone still out there, the Leonida Guard is evacuating. Get armed, get " ..
        "moving, and get to us.\" You have a bat. There's a shop close by.", "DAY ZERO", 12)
      return
    end
    -- The starting loadout: what you carried is left behind (with a kit chosen), the kit, ammo, a vehicle.
    if cfg.kit > 0 and me then
      for _, class in ipairs({3, 2, 1, 4, 0, 5}) do pcall(n, "_UNNAMED::_REMOVE_PED_WEAPONS_OF_TYPE", me, class, 0) vh.wait(0) end
      equipKit(cfg.kit)
    end
    if me and cfg.startAmmo >= 1 then refill(me) end
    if cfg.startAmmo == 2 then ui.infinite = true end
    if cfg.startCar > 0 then spawnBeside(START_CARS[cfg.startCar][2], START_CARS[cfg.startCar][1]) end
    addJerry(2)
    local total, prev = 0, {x = s[2], y = s[3]}
    for _, g in ipairs(run.goals) do total = total + d2(prev, g) prev = g end
    total = total + d2(prev, run.evac)
    say(string.format("A run from %s: %d goals, then out by %s. About %.1f km. The first goal is marked.", s[1], #run.goals, run.evac.exit, total / 1000))
  end)
end

-- (0.17, user: a gas-station goal sent me to an EV charger; the vehicle should already be there.) The map data can't
-- tell a gas station from a charger, so the goal is the vehicle: within 200 m of a station goal, the vehicle is placed
-- at it, out of fuel; holding the goal fuels it and it is yours (rarer as the run goes on). Other goals give a weapon.
local function placeGoalCar(g)
  g.carPlaced = true
  local tier = run.story and 1 or math.min(4, math.max(1, math.ceil(run.at * 4 / math.max(1, #run.goals))))
  local pickList = REWARD_TIERS[tier]
  local pick = pickList[math.random(#pickList)]
  vh.after(0, function()
    local key = vh.find_model(pick[2])
    local gz = groundAt(g.x, g.y, 500.0)
    if not key or not gz then g.carPlaced = false return end
    local car = vh.spawn_vehicle(key, {x = g.x, y = g.y, z = gz + 0.5}, math.random() * 2 * math.pi)
    if not car then return end
    n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", car, true, true)
    vh.entity_owner(car, OWNER)
    setTank(car, 0)
    g.car, g.carName = car, pick[1]
    local m = vh.marker_add_for and vh.marker_add_for(car, "friendly")
    if m then vh.marker_colour(m, "light_blue") g.carMarker = m end
    say((pick[1]:match("^[AEIOU]") and "An " or "A ") .. pick[1] .. " is at the station, dry.", 4)
  end)
end

-- (0.21e, user: put a prop there so it's obvious where to go.) Within 150 m, props that say what the goal is are set on
-- the ground at it, once (they cost nothing per frame), with a work light; the HUD adds a soft coloured glow there.
-- They go a minute after the goal is done, and all of them with the run.
local GOAL_PROPS = {
  shop = {{"prop_am_ammo_crate_01a", 0, 0}, {"prop_am_ammo_box_03a", 1.2, 0.4}, {"prop_am_worklight_01a", -1.4, 0.6}},
  property = {{"prop_am_ammo_crate_02a", 0, 0}, {"prop_am_worklight_01a", -1.4, 0.6}},
  gas = {{"prop_am_jerrycan_01a", 2.6, 0}, {"prop_am_jerrycan_01a", 2.9, 0.5}, {"prop_am_worklight_01a", -2.5, 1.5}},
  poi = {{"prop_am_antenna_radio_01a", 0, 0}, {"prop_am_floodlight_01a", 2.0, 1.0}},
  medicine = {{"prop_am_com_station_firstaid_01a", 0, 0}, {"prop_am_com_bag_firstaid_01a", 1.0, 0.3}, {"prop_am_worklight_01a", -1.4, 0.6}},
  evac = {{"prop_am_barrier_hut_01a", 0, 0}, {"prop_am_floodlight_01a", 4, 2}, {"prop_am_floodlight_01a", -4, -2},
    {"prop_am_ped_flare_01a", 2, -3}, {"prop_am_ped_flare_01a", -2, 3}, {"prop_am_barrier_concrete_01a", 6, 0}},
}
local goalProps = {}
clearGoalProps = function(list)
  for _, o in ipairs(list or goalProps) do pcall(vh.delete_entity, o) end
  if not list then goalProps = {} end
end
local function placeGoalProps(g, mePos)
  g.propsPlaced = true
  local set = g.evac and GOAL_PROPS.evac or (g.step and g.step.heal) and GOAL_PROPS.medicine
    or (g.step and g.step.verb == "TRANSMITTING...") and GOAL_PROPS.poi or GOAL_PROPS[g.kind] or GOAL_PROPS.shop
  vh.after(0, function()
    -- from just above you, so a roof or awning over the spot isn't taken for the ground
    local gz = groundAt(g.x, g.y, mePos.z + 4.0) or groundAt(g.x, g.y, 500.0)
    if not gz then g.propsPlaced = false return end
    g.gz = gz
    g.props = {}
    for _, pr in ipairs(set) do
      local key = vh.find_model(pr[1])
      local obj = key and vh.spawn_object(key, {x = g.x + pr[2], y = g.y + pr[3], z = gz})
      if obj then
        vh.entity_owner(obj, OWNER)
        n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", obj, true, true)
        pcall(n, "OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY", obj, false, false)
        n("ENTITY::FREEZE_ENTITY_POSITION", obj, true)
        g.props[#g.props + 1] = obj
        goalProps[#goalProps + 1] = obj
      end
      vh.wait(0)
    end
  end)
end

local function updateRun(me, mePos)
  if not inRun() or not run or run.won then holding = false pushing = false return end
  local g = currentGoal()
  if g and g.kind == "gas" and not g.carPlaced and d2(mePos, g) < 200 then placeGoalCar(g) end
  if g and not g.propsPlaced and d2(mePos, g) < 150 then placeGoalProps(g, mePos) end
  local dist2 = d2(mePos, g)
  local reach, hold = goalReach(g), goalHold(g)
  local was = holding
  holding = dist2 < reach
  pushing = holding
  if holding then
    if not was then say(g.evac and "The last stand. Hold on." or "You're there: stay in the area. They hear you.", 4) end
    if not g.lootDone then -- supplies about the goal
      g.lootDone = true
      vh.after(0, function() local p2 = player() if p2 then for _ = 1, 3 do placeCrate(p2, nil, {x = g.x, y = g.y, z = mePos.z}) end end end)
    end
    run.held = run.held + 0.5
    if run.held >= hold then
      run.held = 0
      run.at = run.at + 1
      doneFlashUntil = vh.ticks() + 2000
      if g.props then local list = g.props vh.after(60000, function() clearGoalProps(list) end) end
      holding = false
      local me2 = player()
      if me2 then
        n("ENTITY::SET_ENTITY_HEALTH", me2, n("ENTITY::GET_ENTITY_MAX_HEALTH", me2, false), nil, false, false)
        refill(me2)
      end
      local doneGoal = run.goals[run.at - 1]
      if doneGoal and doneGoal.car then
        setTank(doneGoal.car, 100)
        if doneGoal.carMarker then vh.marker_remove(doneGoal.carMarker) end
        say("Fuelled: the " .. doneGoal.carName .. " is yours.")
      end
      if doneGoal and doneGoal.step then
        local st, me3 = doneGoal.step, player()
        if me3 then
          for _, w in ipairs(st.reward or {}) do vh.give_weapon(me3, w) end
          refill(me3)
          if st.heal then n("ENTITY::SET_ENTITY_HEALTH", me3, n("ENTITY::GET_ENTITY_MAX_HEALTH", me3, false), nil, false, false) end
        end
        if st.jerry then addJerry(st.jerry) end
        if st.said then say(st.said) end
        if st.radio then vh.after(6000, function() vh.hud.subtitle("RADIO: " .. st.radio, 9) end) end
      elseif cfg.rewards and run.at <= #run.goals + 1 then giveReward(run.at - 1, #run.goals, doneGoal and doneGoal.kind == "gas") end
      local done = run.goals[run.at - 1]
      if done and done.kind == "gas" and not done.step then addJerry(2) say("Two jerry cans filled. F3 > Loadout to use one.") end
      if run.at == 2 and not pet then -- (user) the dog: found at the first goal, as it gets harder
        vh.after(1500, function() spawnPet() say("A dog has been waiting here. It follows you now.") end)
      end
      if run.at > #run.goals + 1 then
        run.won = true
        vh.store.set("runsWon", vh.store.get("runsWon", 0) + 1)
        vh.hud.hint(string.format("Out of %s by %s. %d killed on the way.", run.evac.area, run.evac.exit, kills - (run.kills0 or 0)),
          "EVACUATED", 15)
        cfg.zombies = false
        clearZombies()
      elseif run.at > #run.goals then
        say("Every goal done. The evacuation point is on your map. They are all coming now.")
      else
        say(string.format("Goal %d of %d done: healed and resupplied. Next is on your map. They are getting worse.", run.at - 1, #run.goals))
        CALM_MS = math.max(60000, CALM_MS - 20000)
      end
      showGoal()
    end
  end
  -- (0.16, user: the goal line at the bottom all the time is annoying.) A new goal is said once; the panel at the top
  -- right keeps it, with the distance and an arrow.
  local cur = currentGoal()
  local text = cur and goalText(cur) or ""
  if text ~= lastObjective then
    lastObjective = text
    if text ~= "" then say((cur.evac and "Last: " or string.format("Goal %d of %d: ", run.at, #run.goals)) .. text, 6) end
  end
end

-- (0.14, user: cars at hand plus a key cloner make it easy; most found cars should be empty or nearly.) The game has
-- no fuel a mod can read, so the mod keeps its own: when the player gets into a vehicle, its tank is decided once
-- (yours: the starting vehicle and rewards, full; found ones (0.15, user): 80 % empty, 17 % 1-6 %, 3 % 15-25 %). Burns 1 %
-- per 60 m; at empty the engine dies and won't start. Jerry cans (supply crates, fuel goals) add 40 % (F3 > Loadout).
local tanks = {} -- vehicle -> fuel 0..100
local fuelCar, fuelLast, jerry = nil, nil, 0
local function tankOf(car)
  if tanks[car] == nil then
    if vh.entity_owner(car) == OWNER then tanks[car] = 100
    else
      local r = math.random()
      tanks[car] = r < 0.80 and 0 or r < 0.97 and math.random(1, 6) or math.random(15, 25)
    end
  end
  return tanks[car]
end
local function stall(car)
  n("VEHICLE::SET_VEHICLE_ENGINE_ON", car, false, true, true)
  n("VEHICLE::SET_VEHICLE_UNDRIVEABLE", car, true)
end
alarmed = function(car)
  local me = player()
  if not me then return end
  local cp, now = pos(car), vh.ticks()
  alarmUntil = now + 45000
  for _, z in ipairs(zombies) do
    if z.idle and z.ped and not z.deadAt and dist(pos(z.ped), cp) < 150 then wake(z, me, now) end
  end
  say("The alarm carries. They're coming.", 4)
end
alarmActive = function() return vh.ticks() < alarmUntil end
-- (0.18, user: bicycles are leg-powered: they just work.) No fuel for these (ViceMenu's bicycles group, less the
-- mobility scooter and the two that look electric).
local PEDAL = {aphid = true, bmx = true, cruiser = true, crusher = true, lombike = true, nimbe = true, scorcher = true,
  tribike = true, wheelchair = true}
local pedalOf = {}
local function isPedal(car)
  if pedalOf[car] == nil then
    local name = vh.model_name(vh.model_key(car))
    pedalOf[car] = name ~= nil and PEDAL[name] == true
  end
  return pedalOf[car]
end
updateFuel = function(me, mePos)
  local car = n("PED::GET_VEHICLE_PED_IS_USING", me, false)
  if not car or isPedal(car) then fuelCar, fuelLast = nil, nil return end
  local f = tankOf(car)
  if car ~= fuelCar then
    fuelCar, fuelLast = car, mePos
    -- (0.15, user: a car alarm should draw a horde.) A car not yours with its alarm going: every pack within 150 m
    -- comes, and the spawner runs as in a horde for 45 s.
    if vh.entity_owner(car) ~= OWNER then
      vh.after(1500, function()
        local ok, ringing = pcall(n, "VEHICLE::IS_VEHICLE_ALARM_ACTIVATED", car)
        if ok and ringing then alarmed(car) end
      end)
    end
    if f <= 0 then stall(car) say("Empty tank. It won't start.", 3) end
    return
  end
  if f > 0 then
    tanks[car] = math.max(0, f - dist(mePos, fuelLast) / 60)
    if tanks[car] <= 0 then stall(car) say("Out of fuel.", 3) end
  else stall(car) end
  fuelLast = mePos
end
fuelOf = function() return fuelCar and tanks[fuelCar] end
setTank = function(car, v)
  tanks[car] = v
  if v > 0 then n("VEHICLE::SET_VEHICLE_UNDRIVEABLE", car, false) else stall(car) end
end
addJerry = function(k) jerry = jerry + k end
useJerryCan = function()
  local me = player()
  local car = me and n("PED::GET_VEHICLE_PED_IS_USING", me, false)
  if not car then return say("Get in a vehicle first.") end
  if jerry < 1 then return say("No jerry cans.") end
  jerry = jerry - 1
  tanks[car] = math.min(100, tankOf(car) + 40)
  n("VEHICLE::SET_VEHICLE_UNDRIVEABLE", car, false)
  say(string.format("Refuelled: %d %%. %d jerry can%s left.", math.floor(tanks[car]), jerry, jerry == 1 and "" or "s"))
end

-- (0.13, user: free aim, no lock-on even when firing without aiming.) The game's targeting mode, held: 3 is free aim
-- in GTA V's numbering (SET_PLAYER_TARGETING_MODE); GTA VI's isn't documented, so ViceHook.log says what was set.
-- (0.15) Set once (at load, after a respawn, after the menu): set every 10 s it stalled the game ~200 ms each time
-- (play logs: the freezes began with 0.13, about every 8 s).
local aimSet = false
local function holdAim()
  if not cfg.freeAim or aimSet then return end
  aimSet = true
  vh.log("Wasteland: targeting mode 3 (free aim) set")
  pcall(n, "PLAYER::SET_PLAYER_TARGETING_MODE", 3, true)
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
      say("The horde is coming. 30 seconds. Get to a safehouse or find high ground.", 6)
      pcall(vh.audio.play, "siren.wav", {volume = 0.7})
    end
    if now >= cycle.endsAt then
      setPhase("horde", HORDE_MS)
      say("Horde " .. (hordes + 1) .. "!", 4)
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

-- (0.14, user: hitching hard: ~200 ms frames every 2-3 s.) Each part of the loop is timed; one over 15 ms is named in
-- ViceHook.log (at most once a minute each), so a stall points at its cause.
local slowSaid = {}
local function timed(name, fn, ...)
  local t0 = vh.ticks()
  fn(...)
  local took = vh.ticks() - t0
  if took > 15 and vh.ticks() - (slowSaid[name] or -60000) > 60000 then
    slowSaid[name] = vh.ticks()
    vh.log(string.format("Wasteland: slow: %s took %d ms", name, took))
  end
end

vh.every(500, function()
  if ui.open then return end
  local me = player()
  if not me or dead(me) then return end
  local mePos = pos(me)
  timed("holdWorldOften", holdWorldOften, me)
  timed("holdWeather", holdWeather)
  timed("holdClock", holdClock)
  timed("updateCycle", updateCycle, me, mePos)
  timed("updateSafe", updateSafe, me, mePos)
  timed("updateZombies", updateZombies, me, mePos)
  timed("steadyAgain", steadyAgain)
  timed("moveVoices", moveVoices)
  timed("updatePet", updatePet, me, mePos)
  timed("updateDay", updateDay)
  timed("updateRun", updateRun, me, mePos)
  timed("lootAhead", lootAhead, me, mePos)
  timed("holdAim", holdAim)
  timed("updateFuel", updateFuel, me, mePos)
end)

-- Lurking packs kept round the player (a zombie every 1.2 s while short).
vh.every(1200, function()
  if spawning or not cfg.zombies or ui.open then return end
  local me = player()
  if not me or dead(me) or lurkerCount() >= (LURK[cfg.density] or 10) then return end
  spawning = true
  local ok, err = pcall(timed, "spawnPack", spawnPack, me)
  spawning = false
  if not ok then vh.log("Wasteland: pack failed: " .. tostring(err)) end
end)

vh.every(1200, function()
  if spawning or not cfg.zombies or ui.open then return end
  local me = player()
  if not me or dead(me) then return end
  local d = DENSITY[cfg.density] or DENSITY[2]
  local cap = ({day = d[2], dusk = d[3], night = d[4]})[phase()]
  local threat = runThreat()
  if threat.horde or cycle.phase == "horde" then cap = math.floor(cap * threat.mul + 0.5)
  else cap = math.min(cap, STRAGGLERS + threat.level) end
  cap = math.min(cap, ({26, 40, 56})[cfg.density] or 40) -- what the CPU can carry
  if aliveCount() >= cap then return end
  spawning = true
  local ok, err = pcall(timed, "spawnZombie", spawnZombie, me)
  if ok and pushing and aliveCount() < cap then ok, err = pcall(spawnZombie, me) end -- twice as fast at a goal
  spawning = false
  if not ok then vh.log("Wasteland: spawn failed: " .. tostring(err)) end
end)

local function clock(ms)
  local s = math.max(0, ms // 1000)
  return string.format("%d:%02d", s // 60, s % 60)
end
-- (0.12, user: hit with a car they don't fall, they ride on the hood.) Zombies can't ragdoll (so body shots don't
-- knock them down), which stops a car too. A zombie touching the player's moving vehicle gets its ragdoll back for
-- 2.5 s, is thrown off the car by the speed of the hit, and takes damage by it (about 50 km/h throws, faster kills).
-- Checked only while the player drives, and only for zombies within 8 m.
local function rams(me)
  local car = n("PED::GET_VEHICLE_PED_IS_USING", me, false)
  if not car then return end
  local speed = n("ENTITY::GET_ENTITY_SPEED", car)
  if speed < 4 then return end
  local cp = pos(car)
  for _, z in ipairs(zombies) do
    if z.ped and not z.deadAt and not z.hitUntil then
      local zp = pos(z.ped)
      if dist(zp, cp) < 8 and n("ENTITY::IS_ENTITY_TOUCHING_ENTITY", car, z.ped) then
        local now = vh.ticks()
        z.hitUntil = now + 2500
        n("PED::SET_PED_CAN_RAGDOLL", z.ped, true)
        n("PED::CLEAR_RAGDOLL_BLOCKING_FLAGS", z.ped, 0x7FFFFFFF)
        local dx, dy = zp.x - cp.x, zp.y - cp.y
        local len = math.max(0.1, math.sqrt(dx * dx + dy * dy))
        local push = math.min(40, speed * 1.6)
        pcall(n, "ENTITY::APPLY_FORCE_TO_ENTITY", z.ped, 1, {x = dx / len * push, y = dy / len * push, z = push * 0.35},
          {x = 0, y = 0, z = 0}, 0, false, false, true, false, true)
        n("PED::APPLY_DAMAGE_TO_PED", z.ped, math.floor(speed * 12), 0, me, false, 0)
        if z.idle then wake(z, me, now) end
      end
    end
  end
end
steadyAgain = function()
  local now = vh.ticks()
  for _, z in ipairs(zombies) do
    if z.hitUntil and now >= z.hitUntil then
      z.hitUntil = nil
      if z.ped and not z.deadAt and exists(z.ped) and not dead(z.ped) then
        n("PED::SET_PED_CAN_RAGDOLL", z.ped, false)
        n("PED::SET_RAGDOLL_BLOCKING_FLAGS", z.ped, 0x7FFFFFFF)
        z.nextTask = 0 -- back after the player
      end
    end
  end
end

-- (0.17, user: shooting or noise should draw the packs that haven't noticed you.) A shot wakes every pack within
-- 120 m (one check a frame, acted on at most every 1.5 s), and the spawner pushes as in a horde for 20 s.
local lastNoise = 0
local function noise(me)
  local now = vh.ticks()
  if now - lastNoise < 1500 or not n("PED::IS_PED_SHOOTING", me) then return end
  lastNoise = now
  local mp = pos(me)
  for _, z in ipairs(zombies) do
    if z.idle and z.ped and not z.deadAt and dist(pos(z.ped), mp) < 120 then wake(z, me, now) end
  end
  if alarmUntil then alarmUntil = math.max(alarmUntil, now + 20000) end
end

-- (0.21d) The HUD: the panel at the top left, recorded into a layer twice a second and drawn each frame (no flicker);
-- the arrow and the goal bar are live. Nothing is drawn in the world (it looked bad and cost frames).
local H = {layer = nil, at = 0} -- the HUD's state
local PW, PY = 0.24, 0.015
local PX = 0.5 - PW / 2 -- (0.23, user: centred at the top)
function H.record(g, mePos)
  local WHITE, SOFT, RED, BG = 0xFFFFFFFF, 0xC8C8C8FF, 0xFF6A5AFF, 0x0C0D10B0
  local layer = vh.layer_begin(H.layer)
  if not layer then return end
  H.layer = layer
  local y = PY + 0.008
  local h = 0.034 + (g and 0.048 or 0) + (fuelOf() and 0.022 or 0)
  vh.draw.rect(PX, PY, PW, h, BG)
  vh.draw.rect(PX, PY, 0.003, h, cycle.phase == "horde" and RED or 0x7A7A7AFF)
  if g then
    local dm = d2(mePos, g)
    vh.draw.text(g.evac and "EVACUATION" or string.format("GOAL %d / %d", run.at, #run.goals), PX + 0.012, y, 0.019, RED, 0)
    vh.draw.text(dm >= 1000 and string.format("%.1f km", dm / 1000) or string.format("%d m", math.floor(dm / 10) * 10), PX + PW - 0.03, y, 0.019, WHITE, 2)
    y = y + 0.024
    local what = goalText(g)
    if #what > 46 then what = what:sub(1, 44) .. ".." end
    vh.draw.text(what, PX + 0.012, y, 0.016, SOFT, 0)
    y = y + 0.024
  end
  local left = cycle.endsAt - vh.ticks()
  local clockText = cycle.phase == "horde" and ("HORDE  " .. clock(left)) or ("HORDE IN  " .. clock(left))
  vh.draw.text(string.format("%s     %d KILLED%s", clockText, kills, inSafe and "     SAFE" or ""), PX + 0.012, y, 0.017,
    cycle.phase == "horde" and RED or WHITE, 0)
  y = y + 0.022
  local fuel = fuelOf()
  if fuel then
    vh.draw.text(string.format("FUEL %d%%     JERRY CANS %d", math.floor(fuel + 0.5), jerry), PX + 0.012, y, 0.017, fuel < 10 and RED or SOFT, 0)
  end
  vh.layer_end()
end
hudFrame = function()
  local me2 = player()
  if not me2 then return end
  local mePos2 = pos(me2)
  local g = inRun() and run and not run.won and currentGoal()
  local now = vh.ticks()
  if now - H.at >= 500 or not H.layer then H.at = now H.record(g, mePos2) end
  if H.layer then vh.draw.layer(H.layer) end
  if not g then return end
  -- the arrow, live: the goal's direction against the camera's
  local dx, dy = g.x - mePos2.x, g.y - mePos2.y
  local ok, rot = pcall(n, "CAM::GET_GAMEPLAY_CAM_ROT", 2)
  if ok and rot then
    local rel = math.atan(-dx, dy) - rot.z
    local cx, cy, r = PX + PW - 0.015, PY + 0.019, 0.009
    local fx, fy, px, py, k = -math.sin(rel), -math.cos(rel), math.cos(rel), -math.sin(rel), 0.5625
    vh.draw.poly({cx + fx * r * k, cy + fy * r,
      cx - fx * r * 0.6 * k + px * r * 0.55 * k, cy - fy * r * 0.6 + py * r * 0.55,
      cx - fx * r * 0.6 * k - px * r * 0.55 * k, cy - fy * r * 0.6 - py * r * 0.55}, 0xFFFFFFFF)
  end
  -- (0.21d, user: the world marks look bad and cost frames; it just needs to be obvious what to do there.) No world
  -- drawing: arriving says what to do, and holding shows a big bar at the bottom centre (red when you step out).
  local dm = math.sqrt(dx * dx + dy * dy)
  local reach = goalReach(g)
  if g.gz and dm < 200 then -- a soft glow at the props, seen through the fog
    if g.evac then n("GRAPHICS::DRAW_LIGHT_WITH_RANGE", {x = g.x, y = g.y, z = g.gz + 2.5}, 90, 255, 120, 10.0, 6.0)
    else n("GRAPHICS::DRAW_LIGHT_WITH_RANGE", {x = g.x, y = g.y, z = g.gz + 2.5}, 255, 190, 70, 8.0, 6.0) end
  end
  if dm < reach * 1.6 or (run.held or 0) > 0 then
    local hold = goalHold(g)
    local part = math.min(1, (run.held or 0) / hold)
    local inside = dm < reach
    local BX, BW, BY = 0.32, 0.36, 0.80
    vh.draw.rect(BX - 0.01, BY - 0.045, BW + 0.02, 0.085, 0x0C0D10C0)
    vh.draw.text(inside and goalVerb(g) or "PAUSED: get back in the area", 0.5, BY - 0.038, 0.022, inside and 0xFFFFFFFF or 0xFF6A5AFF, 1)
    vh.draw.rect(BX, BY, BW, 0.014, 0xFFFFFF30)
    vh.draw.rect(BX, BY, BW * part, 0.014, inside and 0xF2C14EFF or 0xFF6A5AFF)
    vh.draw.text(string.format("%d s", math.max(0, math.ceil(hold - (run.held or 0)))), 0.5, BY + 0.02, 0.016, 0xC8C8C8FF, 1)
  end
  if doneFlashUntil > vh.ticks() then
    vh.draw.text("DONE", 0.5, 0.74, 0.04, 0xF2C14EFF, 1)
  end
end

local menuFrame -- the pause menu, below
vh.on_frame(function()
  if menuFrame and menuFrame() then return end
  local driver = player()
  if driver then rams(driver) noise(driver) end
  for _, z in ipairs(zombies) do
    if z.ped and not z.deadAt then n("PED::SET_PED_MOVE_RATE_OVERRIDE", z.ped, z.rate or (z.runner and 1.1 or 0.78)) end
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
  hudFrame()
end)

-- After a death: the ones round the old body go, the dog comes back.
vh.on("player_spawned", function()
  aimSet = false
  if inRun() and run and not run.won and vh.ticks() > 60000 then
    vh.store.set("runsLost", vh.store.get("runsLost", 0) + 1)
    vh.hud.hint(string.format("The run is lost. %d killed, %d of %d goals.", kills, run.at - 1, #run.goals), "YOU DIED", 8)
    if pet then vh.delete_entity(pet) pet = nil end
    vh.after(6000, function() clearZombies() startRun(true) end)
  end
  clearZombies()
  aliveSince = vh.ticks()
  setPhase("calm", CALM_MS) -- a calm to get back on your feet
  if not inRun() then vh.after(3000, spawnPet) end -- in a run, the dog is earned at the first goal
end)

vh.on_unload(function()
  ui.close()
  for _, v in ipairs(voices) do vh.audio.stop(v.id) end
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
  if inRun() then
    startRun(true)
  else
    if #safehouses == 0 and me then claimSafehouse(pos(me), true) end
    if inRun() then showGoal() end
  end
  showSafehouses()
  if me then for _ = 1, CRATES_PER_CALM do placeCrate(me) end end
  if not inRun() then spawnPet() end -- in a run, the dog is the first goal's
  say("Wasteland. The city is gone quiet. Horde " .. (hordes + 1) .. " comes in " .. (CALM_MS // 60000) .. " minutes: supplies are on the map.")
end)

-- ===================================================================================================================
-- (0.7, user: a pause menu like a shooter's, with the options that make sense here.) F3, or hold View on a pad: the
-- world stops (time scale 0), the game behind is blurred, and the game gets no input. LB/RB or Q/E change the tab,
-- up/down the row, left/right a choice, A/Enter does it, B/Backspace or F3 closes. Timers (horde, weather) stand still
-- while it is open.
do -- (0.21) the pause menu's own names, kept out of the file's 200 top-level locals
local KITS = {
  {"Survivor", {0xED6E6008, 0x7F0243FE}},             -- machete, pistol
  {"Scavenger", {0x29E48687, 0x218CBD7D}},            -- baseball bat, Verro shotgun
  {"Soldier", {0x4969611C, 0x7F0243FE, 0xA13BCF8E}},  -- combat knife, pistol, assault rifle
  {"Rampage", {0xED6E6008, 0x9B877501, 0x218CBD7D}},  -- machete, VF5 SMG, Verro shotgun
}
local CARS = {
  {"Rusty pickup", "rebel"}, {"Off-roader", "kamacho"}, {"SUV", "granger"}, {"Jeep", "mesa"},
  {"Ambulance", "ambulance"}, {"Fire truck", "firetruk2"}, {"Dirt bike", "manchez"}, {"Enduro bike", "enduro"},
}
ui.tab, ui.row, ui.kit, ui.car, ui.infinite, ui.invincible, ui.openedAt = 1, 1, 1, 1, false, false, 0
refill = function(me)
  for _, w in ipairs(vh.ped_ammo(me) or {}) do
    local full = math.max(w.magazine_size or 0, 10) * 12
    vh.ped_ammo_set(me, w.weapon, math.min(w.magazine_size or w.rounds, full), full)
  end
end
equipKit = function(i)
  local me = player()
  if not me then return end
  for _, w in ipairs(KITS[i][2]) do vh.give_weapon(me, w) end
  refill(me)
  say(KITS[i][1] .. " kit equipped.")
end
local function bringCar(i)
  local me = player()
  local key = me and vh.find_model(CARS[i][2])
  if not key then return say("No " .. CARS[i][1] .. " in this game's list.") end
  local at = n("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", me, {x = 0, y = 6, z = 0})
  local car = vh.spawn_vehicle(key, at, n("ENTITY::GET_ENTITY_HEADING", me))
  if not car then return say("The game refused the " .. CARS[i][1] .. ".") end
  n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", car, true, true) -- so the street sweep leaves it
  vh.entity_owner(car, OWNER)
  if player() == me then n("PED::SET_PED_INTO_VEHICLE", me, car, -1) end
end
local KIT_TEXT = {"Machete and pistol.", "Baseball bat and Verro shotgun.", "Combat knife, pistol and assault rifle.", "Machete, VF5 SMG and Verro shotgun."}
local function names(list) local t = {} for i, x in ipairs(list) do t[i] = x[1] end return t end
local function cycleIndex(i, d, count) return (i - 1 + d) % count + 1 end

-- Each row: label, value (text shown at the right, or nil), go(dir): dir 0 is A/Enter, -1/1 is left/right.
local TABS = {
  {"RUN", function()
    if not inRun() then
      return {{"Endless survival", nil, nil, "Runs are off in the launcher's Wasteland tab."},
        {"Start a run here and now", nil, function(d) if d == 0 then cfg.runMode = 1 ui.close() startRun(false) end end, "Starts from where you stand."}}
    end
    local g = currentGoal()
    local rows = {}
    if run and not run.won then
      rows[#rows + 1] = {"From", STARTS[run.start][1]}
      rows[#rows + 1] = {"Out by", run.evac.exit .. ", " .. run.evac.area}
      rows[#rows + 1] = {g.evac and "Now" or string.format("Goal %d of %d", run.at, #run.goals), nil, nil, goalText(g)}
      local me = player()
      if me then rows[#rows + 1] = {"Distance", string.format("%.1f km", d2(pos(me), g) / 1000)} end
      rows[#rows + 1] = {"Threat", string.format("%d of %d", run.at - 1, #run.goals + 1)}
    else
      rows[#rows + 1] = {"Runs", string.format("%d out, %d lost", vh.store.get("runsWon", 0), vh.store.get("runsLost", 0))}
    end
    rows[#rows + 1] = {"Give up and start a new run", nil, function(d)
      if d ~= 0 then return end
      if run and not run.won then vh.store.set("runsLost", vh.store.get("runsLost", 0) + 1) end
      ui.close() cfg.zombies = true startRun(true)
    end, "This run counts as lost. A new start, end and goals."}
    return rows
  end},
  {"LOADOUT", function()
    local rows = {
      {"Kit", KITS[ui.kit][1], function(d) if d ~= 0 then ui.kit = cycleIndex(ui.kit, d, #KITS) else vh.after(0, function() equipKit(ui.kit) end) end end,
        KIT_TEXT[ui.kit] .. " Left/right to choose, select to equip (with full ammo)."},
      {"Use a jerry can (" .. jerry .. ")", nil, function(d) if d == 0 then useJerryCan() end end, "Adds 40 % to the vehicle you are in."},
      {"Refill all ammo", nil, function(d) if d == 0 then local me = player() if me then refill(me) say("Ammo full.") end end end},
      {"Infinite ammo", ui.infinite and "ON" or "OFF", function() ui.infinite = not ui.infinite end, "Every gun you carry kept full."},
    }
    for _, f in ipairs(FINDS) do
      rows[#rows + 1] = {"Take: " .. f[1], nil, function(d) if d == 0 then vh.after(0, function()
        local me = player()
        if me and vh.give_weapon(me, f[2]) then refill(me) say(f[1] .. " taken.") end
      end) end end}
    end
    return rows
  end},
  {"VEHICLE", function()
    return {
      {"Vehicle", CARS[ui.car][1], function(d) if d ~= 0 then ui.car = cycleIndex(ui.car, d, #CARS) else ui.close() vh.after(0, function() bringCar(ui.car) end) end end,
        "Left/right to choose, select to have it in front of you with you at the wheel."},
      {"Repair my vehicle", nil, function(d)
        local me = player()
        local car = me and n("PED::GET_VEHICLE_PED_IS_USING", me, false)
        if d == 0 and car then n("VEHICLE::SET_VEHICLE_FIXED", car) n("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", car, 1000.0) say("Repaired.") end
      end},
    }
  end},
  {"CHARACTER", function()
    return {
      {"Heal", nil, function(d)
        local me = player()
        if d == 0 and me then n("ENTITY::SET_ENTITY_HEALTH", me, n("ENTITY::GET_ENTITY_MAX_HEALTH", me, false), nil, false, false) say("Healed.") end
      end},
      {"Invincible", ui.invincible and "ON" or "OFF", function()
        ui.invincible = not ui.invincible
        local me = player()
        if me then n("ENTITY::SET_ENTITY_INVINCIBLE", me, ui.invincible) end
      end},
    }
  end},
  {"DOG", function()
    return {
      {"Breed", PETS[cfg.pet][1], function(d)
        if d ~= 0 then cfg.pet = cycleIndex(cfg.pet, d, #PETS) vh.store.set("pet", cfg.pet) else vh.after(0, spawnPet) end
      end},
      {"Call your dog", nil, function(d) if d == 0 then vh.after(0, spawnPet) end end},
    }
  end},
  {"WORLD", function()
    return {
      {"Weather", WEATHER_MODES[cfg.weather], function(d)
        cfg.weather = cycleIndex(cfg.weather, d == 0 and 1 or d, #WEATHER_MODES) vh.store.set("weather", cfg.weather) lookUntil, weatherNow = 0, nil
      end},
      {"Time", TIMES[cfg.time], function(d)
        cfg.time = cycleIndex(cfg.time, d == 0 and 1 or d, #TIMES) vh.store.set("time", cfg.time)
        if cfg.time ~= 1 then n("CLOCK::PAUSE_CLOCK", false, false) end
      end},
      {"Zombies", DENSITY[cfg.density][1], function(d)
        cfg.density = cycleIndex(cfg.density, d == 0 and 1 or d, #DENSITY) vh.store.set("density", cfg.density)
      end},
      {"Zombies on", cfg.zombies and "ON" or "OFF", function()
        cfg.zombies = not cfg.zombies vh.store.set("zombies", cfg.zombies)
        if not cfg.zombies then clearZombies() end
      end},
      {"Skip to the next horde", nil, function(d) if d == 0 then setPhase("calm", WARN_MS + 1000) ui.close() end end, "The siren sounds and the horde comes 30 seconds later."},
    }
  end},
  {"SAFEHOUSES", function()
    local rows = {
      {"Make this place a safehouse", nil, function(d) local me = player() if d == 0 and me then claimSafehouse(pos(me)) end end},
    }
    for i, h in ipairs(safehouses) do
      rows[#rows + 1] = {"Go to safehouse " .. i, nil, function(d)
        local me = player()
        if d == 0 and me then
          ui.close()
          n("ENTITY::SET_ENTITY_COORDS", me, {x = h.x, y = h.y, z = h.z}, false, false, false, false, -1.0)
        end
      end}
    end
    if #safehouses > 0 then
      rows[#rows + 1] = {"Give up the nearest", nil, function(d)
        local me = player()
        if d ~= 0 or not me then return end
        local mePos, best, bestD = pos(me), 1, nil
        for i, h in ipairs(safehouses) do local hd = dist(h, mePos) if not bestD or hd < bestD then best, bestD = i, hd end end
        table.remove(safehouses, best) vh.store.set("safehouses", safehouses) showSafehouses()
        ui.row = 1
      end}
    end
    return rows
  end},
  {"STATS", function()
    return {
      {"Days survived", tostring(days)}, {"Hordes survived", tostring(hordes)}, {"Zombies killed", tostring(kills)},
      {"Reset", nil, function(d) if d == 0 then days, kills, hordes = 0, 0, 0 vh.store.set("days", 0) vh.store.set("kills", 0) vh.store.set("hordes", 0) end end},
    }
  end},
}

local function shiftTimers(ms) -- what the menu kept still
  if cycle.endsAt > 0 then cycle.endsAt = cycle.endsAt + ms end
  if lookUntil > 0 then lookUntil = lookUntil + ms end
  if aliveSince then aliveSince = aliveSince + ms end
end
function ui.close()
  if not ui.open then return end
  ui.open = false
  n("MISC::SET_TIME_SCALE", 1.0)
  aimSet = false
  shiftTimers(vh.ticks() - ui.openedAt)
end
local function openMenu()
  if ui.open or not player() then return end
  ui.open, ui.openedAt, ui.row = true, vh.ticks(), 1
  n("MISC::SET_TIME_SCALE", 0.0)
end

local padWas, backSince = {}, nil
local function padEdge(p, b) local now = p and p[b] local was = padWas[b] return now and not was end
local function key(k) return vh.key_pressed(k) end

menuFrame = function()
  local p = vh.pad()
  -- Open: F3, View held 0.6 s, or LB + RB + d-pad down (not right: RB + right opens ViceMenu, LB + right the camera).
  if not ui.open then
    if p and p.back then backSince = backSince or vh.ticks() else backSince = nil end
    local combo = p and p.lb and p.rb and padEdge(p, "down")
    if key("F3") or combo or (backSince and vh.ticks() - backSince > 600) then backSince = nil openMenu() end
    padWas = p or {}
    return false
  end
  vh.block_input("keyboard") vh.block_input("pad") vh.block_input("mouse")
  n("MISC::SET_TIME_SCALE", 0.0)
  local rows = TABS[ui.tab][2]()
  if ui.row > #rows then ui.row = #rows end
  local function act(dir) local r = rows[ui.row] if r and r[3] then r[3](dir) end end
  if key("E") or padEdge(p, "rb") then ui.tab, ui.row = cycleIndex(ui.tab, 1, #TABS), 1 end
  if key("Q") or padEdge(p, "lb") then ui.tab, ui.row = cycleIndex(ui.tab, -1, #TABS), 1 end
  if key("DOWN") or padEdge(p, "down") then ui.row = cycleIndex(ui.row, 1, #rows) end
  if key("UP") or padEdge(p, "up") then ui.row = cycleIndex(ui.row, -1, #rows) end
  if key("RIGHT") or padEdge(p, "right") then act(1) end
  if key("LEFT") or padEdge(p, "left") then act(-1) end
  if key("ENTER") or padEdge(p, "a") then act(0) end
  if key("BACK") or key("F3") or padEdge(p, "b") or padEdge(p, "start") then ui.close() end
  padWas = p or {}
  if not ui.open then return true end

  -- Draw (colours are 0xRRGGBBAA): a solid dark panel over the blurred game, white text, the chosen tab and row as
  -- solid red bars, a help line for the row, and the buttons for the controller when one is in use.
  local WHITE, SOFT, DIM, RED, PANEL, ROW = 0xFFFFFFFF, 0xD0D0D0FF, 0x8C8C8CFF, 0xC8352AFF, 0x0C0D10EB, 0xFFFFFF14
  local X, W = 0.06, 0.5
  vh.draw.blur(0, 0, 1, 1, 0.01, 0x00000066)
  vh.draw.rect(X - 0.02, 0.05, W + 0.04, 0.9, PANEL)
  vh.draw.rect(X - 0.02, 0.05, 0.006, 0.9, RED)
  vh.draw.text("WASTELAND", X, 0.075, 0.05, WHITE, 0)
  vh.draw.text(string.format("PAUSED  -  HORDE %d  -  DAY %d  -  %d KILLED", hordes + 1, days, kills), X, 0.14, 0.02, SOFT, 0)
  -- Tabs: two rows of up to four, wide enough to read.
  local tw, th = W / 4, 0.042
  for i, t in ipairs(TABS) do
    local col, line = (i - 1) % 4, (i - 1) // 4
    local tx, ty = X + col * tw, 0.185 + line * (th + 0.008)
    vh.draw.rect(tx + 0.002, ty, tw - 0.004, th, i == ui.tab and RED or ROW)
    vh.draw.text(t[1], tx + tw / 2, ty + 0.009, 0.019, i == ui.tab and WHITE or SOFT, 1)
  end
  local top = 0.185 + 2 * (th + 0.008) + 0.012
  for i, r in ipairs(rows) do
    local y = top + (i - 1) * 0.052
    local sel = i == ui.row
    vh.draw.rect(X, y, W, 0.046, sel and RED or ROW)
    vh.draw.text(r[1], X + 0.014, y + 0.01, 0.024, (sel or r[3]) and WHITE or SOFT, 0)
    if r[2] then vh.draw.text((r[3] and "<  " or "") .. r[2] .. (r[3] and "  >" or ""), X + W - 0.014, y + 0.01, 0.024, WHITE, 2) end
  end
  local cur = rows[ui.row]
  if cur and cur[4] then vh.draw.text(cur[4], X, 0.84, 0.019, SOFT, 0) end
  local onPad = p ~= nil and (p.kind == "xbox" or p.kind == "playstation")
  local hint = onPad and "LB / RB  tab      D-pad  move and change      A  select      B  back to the game"
    or "Q / E  tab      Arrows  move and change      Enter  select      Backspace or F3  back to the game"
  vh.draw.text(hint, X, 0.9, 0.018, SOFT, 0)
  return true
end

end

-- Infinite ammo and invincibility kept up.
vh.every(1000, function()
  local me = player()
  if not me then return end
  if ui.infinite then refill(me) end
  if ui.invincible then n("ENTITY::SET_ENTITY_INVINCIBLE", me, true) end
end)

-- The launcher's starting kit, place and invincibility, once the player is there.
if cfg.kit > 0 and not inRun() then vh.after(7000, function() equipKit(cfg.kit) end) end
if cfg.godStart then ui.invincible = true end
if cfg.start == 1 then
  vh.after(4500, function()
    local me, h = player(), safehouses[1]
    if me and h then n("ENTITY::SET_ENTITY_COORDS", me, {x = h.x, y = h.y, z = h.z}, false, false, false, false, -1.0) end
  end)
end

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
menu:choice("Weather", WEATHER_MODES, cfg.weather, function(i)
  cfg.weather = i
  vh.store.set("weather", i)
  lookUntil, weatherNow = 0, nil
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
