-- RealStuntz: motorcycle wheelies for GTA VI's story mode, for VISE. Our own code throughout.
-- This file reads the bike and the pad, asks lib/realstuntz_balance (or lib/realstuntz_easy in Easy Mode) what the bike should do, and does it.
local VERSION = "0.12.0"
local B = require("realstuntz_balance")
local EASY = require("realstuntz_easy")
local UI = require("ui_kit")
local N, I = vise.native, vise.input
local DEG, RAD = math.deg, math.rad

local function call(name, sig, ...)
    local ok, a, b, c = pcall(N.call, name, sig, ...)
    if ok then return a, b, c end
    return nil
end

---- Settings -------------------------------------------------------------------------------------
local set = { on = true, log = true, rumble = true, easy = false, fov = 0, clutch_on = "L1 / LB" } -- fov: 0 leaves the view as it is
local tune = table.clone(B.DEFAULTS)
do
    local saved, feel = vise.storage.get("settings"), vise.storage.get("feel8") -- (8: the numbers of 0.11 were for another ride, and saved ones win over new defaults)
    if type(saved) == "table" then
        for k, v in pairs(set) do if type(saved[k]) == type(v) then set[k] = saved[k] end end
    end
    if type(feel) == "table" then
        for k in pairs(tune) do if type(feel[k]) == "number" then tune[k] = feel[k] end end
    end
end
local save_due
local function changed() save_due = 1 end

---- The ride -------------------------------------------------------------------------------------
local state = B.new()
local held_on              -- the rider who cannot be thrown off right now
local ped, bike, bike_ok   -- the player, the bike being ridden, whether it is a motorcycle
local last                 -- last tick's readings of the same bike
local clock_off = 0         -- how far the game's clock and VISE's came apart in one tick, ms (for the log)
local stood_aside = false
local shake_due = 0

local HORN = vise.joaat("INPUT_VEH_HORN")
local function actions(names)
    local list = {}
    for _, n in ipairs(names) do table.insert(list, vise.joaat("INPUT_" .. n)) end
    return list
end
-- With the wheel up L1 must not bring up the gun or the weapon wheel.
local BLOCK = actions({ "VEH_AIM", "VEH_CAR_AIM", "VEH_TOGGLE_HOLSTER", "TOGGLE_HOLSTER", "OPEN_WHEEL_MENU", "QUICK_EQUIP_ITEM" })
-- The clutch's button, and what the game does with it. L1 (the gun, the weapon wheel) is the clutch's all the time on a motorcycle, and the
-- game's again in a car or on foot (the owner's wish). The others' own job is off with the front up, and with both wheels down while on the gas.
local CLUTCHES = { "L1 / LB", "X / A", "R1 / RB", "Off" }
local CLUTCH = {
    ["X / A"] = { pad = "A", block = actions({ "VEH_HANDBRAKE", "VEH_HANDBRAKE_ALT", "VEH_PUSHBIKE_REAR_BRAKE", "VEH_JUMP", "JUMP", "VEH_TRAVERSAL", "VEH_DROP_PROJECTILE", "CONTEXT_A" }) },
    ["R1 / RB"] = { pad = "RB", block = actions({ "VEH_ATTACK", "VEH_CAR_ATTACK", "INTERACT_MIDDLE_FINGER" }) },
    ["L1 / LB"] = { pad = "LB", block = BLOCK, ours = true },
}
if set.clutch_on ~= "Off" and not CLUTCH[set.clutch_on] then set.clutch_on = "L1 / LB" end
local SPACE = { block = CLUTCH["X / A"].block } -- on a keyboard: the same brake
local ACCELERATE = vise.joaat("INPUT_VEH_ACCELERATE")

-- The game throws the rider off a bike that stands at about 80 degrees, which is inside the balance (five of nine wheelies on 0.5.1).
-- So it may not while the front is up there and has not gone over yet. Always given back.
local function hold_on(yes)
    if (held_on ~= nil) == yes then return end
    local who = yes and ped or held_on
    held_on = yes and who or nil
    if who and N.handle_valid(who) then call("PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", who, yes and 1 or 0) end
end

---- The clutch ------------------------------------------------------------------------------------
-- Held in, the gas only revs the engine. Our plugin opens the game's own clutch for that (no native does); without it the game gets no gas
-- meanwhile, which rides the same and only sounds wrong. Let go, the revs pop the front up.
local clutch = { on = false, revs = 0, said = 0, plugin = false }
vise.events.on("realstuntz.clutch.here", function()
    if not clutch.plugin then vise.log("RealStuntz: the plugin answers, the clutch frees the engine") end
    clutch.plugin = true
end)
local function clutch_say(yes, dt)
    clutch.said -= dt
    if yes and clutch.said > 0 or not yes and not clutch.told then return end
    clutch.said, clutch.told = 0.1, yes
    vise.events.emit("realstuntz.clutch", yes and 1 or 0)
end
local function clutch_button()
    if set.easy or set.clutch_on == "Off" then return nil end
    return I.pad_connected() and CLUTCH[set.clutch_on] or SPACE
end
local function clutch_held(b) return not UI.busy() and (b.pad and I.pad_is_down(b.pad) or not b.pad and I.is_down("SPACE")) end
-- Takes the gas away from the ride while it is in, and returns the revs on the tick it is let go.
local function clutch_step(c, dt)
    local b = clutch_button()
    local held = b ~= nil and clutch_held(b)
    local pop
    if b and not b.ours and (B.is_up(state) or c.gas > 0.05 or clutch.on) then
        for _, action in ipairs(b.block) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
    end
    if b and held and (b.ours or clutch.on or c.gas > 0.05 or B.is_up(state)) then
        if not clutch.on then
            clutch.on, clutch.revs = true, 0.5 * c.gas
            if not clutch.plugin then vise.log("RealStuntz: clutch in, but the plugin has not answered: no gas for the engine, so it stays quiet") end
        end
        clutch.revs += (c.gas - clutch.revs) * (1 - math.exp(-dt / (c.gas > clutch.revs and 0.2 or 0.4)))
        if not clutch.plugin then call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, ACCELERATE, false) end
        c.gas = 0
    elseif clutch.on then
        clutch.on = false
        if b and not UI.busy() then pop = clutch.revs end
    end
    clutch_say(clutch.on, dt)
    return pop
end

---- The pad's motors ------------------------------------------------------------------------------
-- The game's own native for it was not felt at all on 0.10.0, so our plugin runs the motors, in any launcher. Where it reaches no pad (or is not
-- there) the native is asked all the same.
local pad = { reach = nil, said = false, due = 0, test = 0 }
vise.events.on("realstuntz.rumble.here", function(n) pad.reach = tonumber(n) or 0 end)
local function shake(level) -- 0 to 1
    if level <= 0 and not pad.said then return end
    pad.said = level > 0
    vise.events.emit("realstuntz.rumble", math.floor(100 * math.clamp(level, 0, 1)))
    if level > 0 and not ((pad.reach or 0) > 0) then
        call("PAD::SET_CONTROL_SHAKE", "i32,i32,i32->", 0, 250, math.floor(255 * math.clamp(level, 0, 1)))
    end
end
-- For the page: a second and a half from weak to all it has.
local function test_rumble()
    pad.test = 1.5
    vise.timer.after(1700, function()
        local how = (pad.reach or 0) > 0 and "by our plugin" or "by the game alone (our plugin reaches no pad)"
        vise.log("RealStuntz: rumble test, " .. how)
        pcall(UI.notify, "Rumble test, " .. how .. ".")
    end)
end
local function shake_test(dt)
    if pad.test <= 0 then return end
    pad.test -= dt
    pad.due -= dt
    if pad.test <= 0 then shake(0) elseif pad.due <= 0 then pad.due = 0.08 shake(1 - 0.7 * pad.test / 1.5) end
end

local function let_go()
    hold_on(false)
    clutch.on, clutch.pop = false, nil
    clutch_say(false, 0)
    shake(0)
    state, last = B.new(), nil
end

local function find_bike()
    local v = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if not v or not N.handle_valid(v) or call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", v, -1) ~= ped then return nil end
    return v
end

local function is_motorcycle(v)
    local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", v)
    if model == nil then return false end
    local yes = call("VEHICLE::IS_THIS_MODEL_A_BIKE", "u64->b", model) == true
        and call("VEHICLE::IS_THIS_MODEL_A_BICYCLE", "u64->b", model) ~= true
        and call("VEHICLE::IS_THIS_MODEL_A_QUADBIKE", "u64->b", model) ~= true
    vise.log(string.format("RealStuntz: %s model %s, mass %s", yes and "motorcycle," or "not a motorcycle,",
        tostring(model), tostring(call("ENTITY::_GET_ENTITY_MASS", "h->f32", v))))
    return yes
end

local function point(v, x, y, z)
    local a, b, c = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, x, y, z)
    return type(a) == "number" and { a, b, c } or nil
end

-- Where the bike points, from points 10 m out (one metre is too coarse this far from the map's middle).
-- Heading, lean and wheelie are taken apart so that the angle keeps counting past 12 o'clock.
local function read(v)
    local o, x, y = point(v, 0, 0, 0), point(v, 10, 0, 0), point(v, 0, 10, 0)
    if not (o and x and y) then return nil end
    local r = { (x[1] - o[1]) / 10, (x[2] - o[2]) / 10, (x[3] - o[3]) / 10 }
    local f = { (y[1] - o[1]) / 10, (y[2] - o[2]) / 10, (y[3] - o[3]) / 10 }
    local flat = math.sqrt(r[1] ^ 2 + r[2] ^ 2)
    if flat < 0.3 or math.abs(r[1] ^ 2 + r[2] ^ 2 + r[3] ^ 2 - 1) > 0.05 then return nil end -- on its side
    local ahead = { -r[2] / flat, r[1] / flat }
    local u = { r[2] * f[3] - r[3] * f[2], r[3] * f[1] - r[1] * f[3], r[1] * f[2] - r[2] * f[1] }
    local vx, vy, vz = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", v, false)
    if type(vx) ~= "number" then return nil end
    return {
        right = r, front = f, up = u, ahead = ahead,
        pitch = DEG(math.atan2(f[3], f[1] * ahead[1] + f[2] * ahead[2])),
        heading = DEG(math.atan2(-ahead[1], ahead[2])),
        leaning = -DEG(math.asin(math.clamp(r[3], -1, 1))),
        speed = math.sqrt(vx * vx + vy * vy), vx = vx, vy = vy, climb = vz,
    }
end

-- A key is all or nothing, and all the gas loops: held it builds up in about half a second, so tapping it is half gas.
local key_gas = 0
local function gas_key(dt)
    key_gas = I.is_down("W") and math.min(1, math.max(0.4, key_gas + 1.2 * dt)) or math.max(0, key_gas - 8 * dt)
end

local function controls()
    if I.pad_connected() then
        return { back = -I.pad_axis("LY"), steer = I.pad_axis("LX"), gas = I.pad_axis("RT"), brake = I.pad_axis("LT") }
    end
    local function key(k) return I.is_down(k) and 1 or 0 end
    return { back = key("CTRL") - key("SHIFT"), steer = key("D") - key("A"), gas = set.easy and key("W") or key_gas, brake = key("S") }
end

-- Turn the bike: the front about level sideways, turning about straight up, leaning about the way ahead. (World axes, seen in the game.)
local function turn(v, b, o)
    local p, l = RAD(o.pitch), RAD(o.lean)
    local ax, ay = b.ahead[1], b.ahead[2]
    call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", v, p * ay + l * ax, -p * ax + l * ay, RAD(o.yaw))
end

-- How fast and which way it travels, when the ride asks for that.
local function travel(v, b, limit, swing)
    if not limit and not swing then return end
    local k, a = limit and limit / b.speed or 1, RAD(swing or 0)
    local c, d = math.cos(a) * k, math.sin(a) * k
    call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", v, b.vx * c - b.vy * d, b.vx * d + b.vy * c, b.climb)
end

---- Ride log: kept in memory while the front is up, written a line a tick once it is down -----------
local rows, queue, log_due = {}, {}, 0
local function ride_log(b, angle, c, i, was_up, dt)
    if not set.log then return end
    local up = B.is_up(state)
    if up and not was_up then
        rows, log_due, clock_off = {}, 0, 0
        vise.perf.reset()
        table.insert(queue, string.format("RS start %.0f mph%s", b.speed * 2.23694, set.easy and ", easy" or ""))
    end
    if up then
        log_due -= dt
        if log_due > 0 then return end
        log_due = 0.03 -- every frame up to 30 a second: how turning and leaning mix is worked out from this
        -- time | angle aim rate told made-up | turning told and done, lean rate told and done, pull made up for | mph | stick gas brake steer | lean heading slip | ground swerve, how hard the gas pushes it over, revs with the clutch in, the engine's real revs a minute
        local o = state.told
        table.insert(rows, string.format("%.2f|%.0f %.0f %.0f %.0f %.0f|%.0f %.0f %.0f %.0f %.1f|%.1f|%.2f %.2f %.2f %.2f|%.1f %.1f %.0f|%d%s %.2f %.2f %.0f", state.up_time, angle, state.aim, i.rate,
            o and o.pitch or i.rate, state.front or 0, o and o.yaw or i.turn, i.turn, o and o.lean or i.lean_rate, i.lean_rate, state.trim or 0, b.speed * 2.23694,
            c.back, c.gas, c.brake, c.steer, b.leaning, b.heading, i.slip, i.grounded and 1 or 0, state.swerving and "s" or "", state.over or 0, clutch.on and clutch.revs or 0, tonumber(call("VEHICLE::GET_VEHICLE_ENVEFF_SCALE", "h->f32", bike)) or -1)) -- (the name is wrong: it gives the engine's revs)
    end
end
local function log_end(why)
    if #rows == 0 then return end
    -- (The last 15 seconds: how it ended is what has to be seen.)
    for n = math.max(1, #rows - 449), #rows, 3 do table.insert(queue, "RS| " .. table.concat(rows, " ; ", n, math.min(n + 2, #rows))) end
    rows = {}
    local ok, p = pcall(vise.perf.stats)
    local cost = {}
    if ok and type(p) == "table" then
        for _, s in ipairs(p.scripts or {}) do table.insert(cost, string.format("%s %.2f (most %.1f)", s.name, s.avg_ms, s.max_ms)) end
    end
    table.insert(queue, string.format("RS end %s after %.1f s, top %.0f, clocks up to %.0f ms apart. ms a frame: %s", why, state.up_time, state.top, clock_off, table.concat(cost, ", ")))
end

---- First person: the game's own view, asked for the way the game does. Works under any launcher. -----
local function first_person()
    local on = call("CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE", "->b") == true
    call("CAMERA::_SET_VIEW_MODE_FIRST_PERSON", "b->", not on)
    vise.log("RealStuntz: first person asked " .. (on and "off" or "on"))
    vise.timer.after(1000, function()
        vise.log("RealStuntz: a second later the game says first person is " .. (call("CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE", "->b") == true and "on" or "off"))
    end)
end

---- Add-ons: lib/realstuntz_addon.luau, when there is one, runs in here beside the ride (the StuntzMode poses) -----------
-- It is a table with: tick(dt, now) -> nothing, or { gas = 0..1 } to hold the front as with that gas (a clutch held in);
-- rows(UI) -> rows for a tab of its own; reset(). `now`: bike, riding, up, phase, angle, slope, speed, time, hold, menu.
local addon, addon_gas
do
    local ok, a = pcall(require, "realstuntz_addon")
    if ok and type(a) == "table" and type(a.tick) == "function" then addon = a end
end
local function addon_tick(dt)
    if not addon then return end
    local up = B.is_up(state)
    local ok, r = pcall(addon.tick, dt, { bike = bike, riding = bike_ok == true and bike ~= nil, up = up, phase = state.phase,
        angle = last and last.pitch or 0, slope = up and state.base or 0, speed = last and last.speed or 0, time = up and state.up_time or 0,
        hold = set.easy and EASY.DEFAULTS.height or tune.height, menu = UI.busy() })
    if not ok then vise.log("RealStuntz: the add-on failed and is off: " .. tostring(r)) addon, addon_gas = nil, nil return end
    addon_gas = type(r) == "table" and type(r.gas) == "number" and r.gas or nil
end

local function ride(dt)
    local v = find_bike()
    if v ~= bike then
        log_end("off the bike")
        let_go()
        bike, bike_ok = v, v ~= nil and is_motorcycle(v)
    end
    if not bike or not bike_ok then return end
    local c = controls()
    if UI.busy() then c.back, c.gas, c.brake, c.steer = 0, 0, 0, 0 end
    if addon_gas and B.is_up(state) and not (clutch.on or clutch_button() == CLUTCH["L1 / LB"]) then -- (the add-on's clutch is on L1 too: ours is the one that counts)
        -- The clutch is held in: the front stays where it is. In the realistic ride a steady gas would take it over.
        c.gas = set.easy and addon_gas or math.min(addon_gas, B.still(last and last.pitch or 0, tune, last and last.speed * 2.23694 or 0))
    end
    local gas = c.gas -- as the trigger has it, for the log
    clutch.pop = clutch_step(c, dt) or clutch.pop -- (kept until a tick in which the bike could be read)
    -- Both wheels down and nobody asking for a wheelie: nothing to work out.
    if state.phase == "down" and c.back < 0.3 and not clutch.on and not clutch.pop then last = nil return end

    local b = read(bike)
    if not b then log_end("on its side") let_go() return end
    -- The bike moves by the game's clock. VISE's time between ticks can differ from it, and turning rates worked out with that jump about.
    b.clock = call("MISC::GET_GAME_TIMER", "->i32")
    if type(b.clock) ~= "number" then return end
    if not last then
        last = b
        return
    end
    local step = (b.clock - last.clock) / 1000
    if step == 0 then return end
    if step < 0 or step > 0.2 then last = b return end
    if B.is_up(state) then clock_off = math.max(clock_off, math.abs(step - dt) * 1000) end
    dt = step
    local i = { angle = b.pitch, rate = B.around(b.pitch - last.pitch) / dt, turn = B.around(b.heading - last.heading) / dt,
        lean_rate = (b.leaning - last.leaning) / dt, leaning = b.leaning, speed = b.speed,
        slip = b.speed > 1 and B.around(DEG(math.atan2(-b.vx, b.vy)) - b.heading) or 0,
        back = c.back, steer = c.steer, gas = c.gas, brake = c.brake, clutch = clutch.on, revving = clutch.on and gas > 0.1, pop = clutch.pop, climb = b.climb,
        swerve = B.is_up(state) and call("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, HORN) == true,
        grounded = call("ENTITY::IS_ENTITY_IN_AIR", "h->b", bike) ~= true }
    last = b
    if clutch.pop then vise.log(string.format("RealStuntz: clutch let go at %.2f revs, %.0f mph, front at %.0f", clutch.pop, b.speed * 2.23694, b.pitch)) end
    clutch.pop = nil
    local was_up = B.is_up(state)
    local out
    if set.easy then out = EASY.step(state, i, EASY.DEFAULTS, dt) else out = B.step(state, i, tune, dt) end
    local up = B.is_up(state)
    hold_on(up and not set.easy and b.pitch > 55 and b.pitch < 99) -- (up to where the rear brake can still save it)
    if out then turn(bike, b, out) end
    if up then travel(bike, b, state.limit, out and out.swing) end
    if up and b.pitch > 12 and I.pad_connected() then
        for _, action in ipairs(BLOCK) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
    end
    -- The pad is the rider's gut: nothing below the balance point, then harder and harder, and all it has at the edge: tap the rear brake or it loops.
    shake_due -= dt
    if shake_due <= 0 and pad.test <= 0 then
        shake_due = 0.08
        local d = up and set.rumble and not set.easy and I.pad_connected() and B.danger(state, b.pitch) or 0
        shake(d > 0.02 and 0.25 + 0.75 * d or 0)
    end
    c.gas = gas
    ride_log(b, b.pitch, c, i, was_up, dt)
    if was_up and not up then log_end(state.why) end
end

---- For other mods (the StuntzMode poses) ---------------------------------------------------------
vise.exports.provide("realstuntz.state", function()
    local up = B.is_up(state)
    return { version = VERSION, easy = set.easy, riding = bike ~= nil and bike_ok == true, up = up, phase = state.phase,
        angle = last and last.pitch or 0, speed = last and last.speed or 0, time = up and state.up_time or 0 }
end)

local function set_easy(v)
    log_end("easy mode changed")
    let_go()
    set.easy = v == true
    changed()
end
vise.exports.provide("realstuntz.set_easy", set_easy)

---- First person width -----------------------------------------------------------------------------
-- No native sets the game's own view and scripts cannot write memory. Our small VISE plugin (plugins/realstuntz_fov.asi) can, in any
-- launcher: it is told how wide with the event "realstuntz.fov", and lets go by itself when it stops hearing from us.
local WIDTHS = { "Game's Own" }
for w = 80, 130, 5 do table.insert(WIDTHS, tostring(w)) end
local function fov_at() return set.fov >= 80 and math.clamp(math.round((set.fov - 75) / 5) + 1, 2, #WIDTHS) or 1 end
local fov_plugin, fov_said, fov_due, fov_repeat = false, 0, 0, 0
vise.events.on("realstuntz.fov.here", function() fov_plugin = true end)

local function pick_fov(w)
    set.fov, fov_due = w, 0
    changed()
    if w == 0 or fov_plugin then return end
    vise.events.emit("realstuntz.fov.hello")
    vise.timer.after(1000, function()
        if fov_plugin then return end
        vise.log("RealStuntz: first person FOV: realstuntz_fov.asi does not answer. It belongs in VISE's plugins folder; if it is there, this log says above why not")
        pcall(UI.notify, "First Person FOV: realstuntz_fov.asi is missing or did not start. vise.log says why.")
    end)
end

local function fov_tick(dt)
    fov_due -= dt
    fov_repeat -= dt
    if fov_due > 0 or (set.fov == 0 and fov_said == 0) then return end
    fov_due = 0.1
    -- In any vehicle, cars too (the owner likes it there), in the game's first person, and not in one of its film cameras.
    local v = set.fov > 0 and ped and N.available() and call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    local w = v and N.handle_valid(v) and call("CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE", "->b") == true
        and call("CAMERA::IS_CINEMATIC_CAM_RENDERING", "->b") ~= true and set.fov or 0
    if w == fov_said and (w == 0 or fov_repeat > 0) then return end
    fov_said, fov_repeat = w, 0.5
    vise.events.emit("realstuntz.fov", w)
end
-- For other mods: the same as picking it on our page. 0 is the game's own.
vise.exports.provide("realstuntz.set_fov", function(w)
    if type(w) ~= "number" or (w ~= 0 and not (w >= 80 and w <= 130)) then return false end
    pick_fov(w)
    return true
end)

---- Settings page: F3, or RealStuntz on the Mods page ----------------------------------------------
local page, sliders
local function slider(key, label, lo, hi, step, desc, format)
    return UI.slider(label, { id = key, min = lo, max = hi, step = step, value = tune[key], format = format or "%d", desc = desc },
        function(v) tune[key] = v changed() end)
end
sliders = {
    UI.action("Put the Feel Back", function()
        tune = table.clone(B.DEFAULTS)
        for k, v in pairs(tune) do pcall(function() page:list():set_value(k, v) end) end
        changed()
    end, { desc = "Every slider on this tab back to how the mod comes." }),
    UI.header("Up"),
    slider("height", "Top Height", 50, 82, 1, "Where half the gas or more takes it. From there on it is balance."),
    slider("power", "Power-Up", 20, 90, 2, "The engine alone, on full gas at low speed: how fast the front comes up, degrees a second."),
    slider("lift", "Clutch-Up", 40, 115, 5, "Letting go of the clutch: how fast the front comes up, degrees a second."),
    UI.header("Speed"),
    slider("drive", "Chase", 0, 15, 1, "How much speed holding it up low down gains, mph a second. Evenly less the higher it is, a little of it left where the balance starts."),
    slider("roll", "Roll", 0, 5, 0.2, "Behind the balance point without gas: how much speed it loses, mph a second. Twice as much at 25 mph, a quarter of it at the balance point, less than half with the clutch in.", "%.1f"),
    UI.header("Balance"),
    slider("window", "Window", 6, 24, 2, "Degrees below 86 in which the bike slows down and nothing drives it."),
    slider("point", "Balance Point", 58, 78, 1, "Where the forks are level with the ground. Below it you chase, above it the bike rolls and slows down, and any gas soon takes it over."),
    slider("edge", "Loop Edge", 76, 88, 1, "Off the gas: from above this it goes over unless you tap the rear brake, from below it it comes back."),
    slider("tip", "Tips Over", 0.5, 5, 0.1, "Past the balance point: how fast it goes over. Higher is harder.", "%.1f"),
    slider("sink", "Comes Back", 0, 12, 1, "Off the gas at the balance point: degrees a second the front comes back down. Less above it, more and more below it."),
    slider("steady", "Balance Gas", 0.06, 0.5, 0.02, "Gas up to this settles at the top when slow, half as much again at speed. More takes it over. Lower is harder.", "%.2f"),
    UI.header("Clutch"),
    slider("pop", "Clutch Pop", 30, 90, 2, "How high a clutch-up on half to four fifths of the gas goes, up to 35 mph. On full gas it is thrown up and over, whatever this says."),
    UI.header("Down"),
    slider("fall", "Fall", 40, 250, 10, "Off the gas: how hard the front falls when slow. The faster you go, the less of it."),
    slider("brake", "Brake", 20, 150, 10, "The rear brake (LT): how fast a full squeeze brings the front down. A light one only settles it."),
    UI.header("Steering"),
    slider("turn", "Turning", 0, 85, 5, "Steering with the front up."),
    slider("swerve", "Swerve", 0, 150, 5, "Steering with the horn held. 0 is off."),
    slider("lean", "Leaning", 0, 20, 1, "Leaning into a turn."),
    slider("fade_from", "Help Fades From (mph)", 25, 90, 5, "From here the help goes, and 20 mph on it is gone."),
}
page = UI.page({ title = "RealStuntz", tabs = {
    { name = "Ride", rows = {
        UI.toggle("RealStuntz", set.on, function(v) set.on = v changed() end, { desc = "Stick back and gas to lift, then the gas holds it. Turn Twelve O'Clock off first: only one of them can have the bike." }),
        UI.toggle("Easy Mode", set.easy, set_easy, { desc = "Rides like Twelve O'Clock: the stick sets the height and it never loops. Off is the realistic ride, and the Testing sliders are for that one." }),
        UI.choice("Clutch", CLUTCHES, table.find(CLUTCHES, set.clutch_on) or 1, function(v) set.clutch_on = v changed() end,
            { desc = "Hold it and the gas only revs the engine while the bike rolls. Let go with the revs up and the front pops up. At the top it cuts a loop. On L1 the gun and the weapon wheel are off while you sit on a motorcycle, never in a car. Space on a keyboard. Not in Easy Mode." }),
        UI.toggle("Rumble", set.rumble, function(v) set.rumble = v changed() end, { desc = "The pad shakes harder the closer the front is to going over. All it has: tap the rear brake or it loops." }),
        UI.action("Test Rumble", test_rumble, { desc = "Shakes the pad for a second and a half, from weak to all it has, and says how." }),
        UI.action("First Person", first_person, { desc = "The game's own first person, on and off. Also on **F4**." }),
        UI.choice("First Person FOV", WIDTHS, fov_at(), function(v) pick_fov(tonumber(v) or 0) end,
            { desc = "How wide first person is in cars, on bikes and in everything else you ride. Game's Own leaves it to the game, or to your launcher." }),
    } },
    { name = "Testing", rows = sliders },
    { name = "Log", rows = {
        UI.toggle("Ride Log", set.log, function(v) set.log = v changed() end, { desc = "Writes every wheelie to **vise.log**: stick, gas, angle and speed." }),
        UI.info("Version", VERSION),
    } },
} })
UI.mods_key = nil -- F7 is taken in some launchers. F3 opens ours, RB + D-pad Down the Mods page.
if addon and type(addon.rows) == "function" then
    local ok, rows = pcall(addon.rows, UI)
    if ok and type(rows) == "table" then page:add_tab({ name = addon.name or "Poses", rows = rows }) end
end
UI.register("RealStuntz", page, { desc = "Motorcycle wheelies." })
UI.open_with(page, { key = "F3" })

---- Every tick ------------------------------------------------------------------------------------
local look_due, mods_due = 0, 0
-- Two mods turning one bike fight each other: while Twelve O'Clock is loaded we leave the bike alone.
local function other_mod()
    local found = false
    for _, name in ipairs(UI.mods()) do
        if string.find(string.lower(name), "twelve", 1, true) then found = true end
    end
    if found and not stood_aside then
        vise.log("RealStuntz: Twelve O'Clock is on, so RealStuntz leaves the bike alone")
        pcall(UI.notify, "Turn Twelve O'Clock off to ride with RealStuntz.")
    end
    stood_aside = found
end

local function off()
    if not bike then return end
    log_end("off")
    let_go()
    bike = nil
end

vise.on_tick(function(dt)
    UI.tick(dt)
    gas_key(dt)
    if save_due then
        save_due -= dt
        if save_due <= 0 then
            save_due = nil
            vise.storage.set("settings", set)
            vise.storage.set("feel8", tune)
        end
    end
    if I.just_pressed("F4") and not UI.busy() and N.available() then first_person() end
    fov_tick(dt)
    shake_test(dt)
    addon_tick(dt)
    local up = B.is_up(state)
    if #queue > 0 and not up then vise.log(table.remove(queue, 1)) end
    look_due -= dt
    mods_due -= dt
    local b = bike and bike_ok and clutch_button() or nil
    if b and b.ours then
        for _, action in ipairs(b.block) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
    end
    if not up then
        -- On foot, in a car: a look four times a second is all it costs.
        if look_due > 0 and not (bike and bike_ok) then return end
        if look_due > 0 and state.phase == "down" and not clutch.on and not clutch.pop then
            local c = controls()
            if c.back < 0.3 and c.gas <= 0.05 and not (b and b.ours and clutch_held(b)) then last = nil return end
        end
    end
    if look_due <= 0 then
        look_due = 0.25
        if mods_due <= 0 then mods_due = 10 other_mod() end
        ped = N.available() and set.on and not stood_aside and call("PLAYER::GET_PLAYER_PED", "i32->h", 0) or nil
        if ped and bike_ok and not clutch.plugin then vise.events.emit("realstuntz.clutch.hello") end -- (asked until it answers)
        if ped and bike_ok and set.rumble and pad.reach == nil then vise.events.emit("realstuntz.rumble", 0) end -- (has it look for the pad before it is needed)
        if ped and (not N.handle_valid(ped) or call("ENTITY::IS_ENTITY_DEAD", "h->b", ped) == true) then ped = nil end
    end
    if not ped then off() return end
    if dt > 0 and dt < 0.2 then ride(dt) else last = nil end
end)

vise.on_unload(function()
    hold_on(false)
    if addon and type(addon.reset) == "function" then pcall(addon.reset) end
end)

vise.log("RealStuntz " .. VERSION .. " | ready")
