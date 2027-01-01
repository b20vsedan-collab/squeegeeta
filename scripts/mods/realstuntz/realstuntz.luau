-- RealStuntz: motorcycle wheelies for GTA VI's story mode, for VISE. Our own code throughout.
-- This file reads the bike and the pad, asks lib/realstuntz_balance what the bike should do, and does it.
local VERSION = "0.3.2"
local B = require("realstuntz_balance")
local UI = require("ui_kit")
local N, I = vise.native, vise.input
local DEG, RAD = math.deg, math.rad

local function call(name, sig, ...)
    local ok, a, b, c = pcall(N.call, name, sig, ...)
    if ok then return a, b, c end
    return nil
end

---- Settings -------------------------------------------------------------------------------------
local set = { on = true, log = true }
local tune = table.clone(B.DEFAULTS)
do
    local saved, feel = vise.storage.get("settings"), vise.storage.get("feel2") -- (2: the numbers of 0.1 mean something else)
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
local ped, bike, bike_ok   -- the player, the bike being ridden, whether it is a motorcycle
local light = false        -- a dirt bike
local last                 -- last tick's readings of the same bike
local accel, slope = 0, 0
local cut_now = 0
local clock_off = 0         -- how far the game's clock and VISE's came apart in one tick, ms (for the log)
local kept                 -- the speed a lift must not cost
local stood_aside = false
local LIGHT = { ["0x502184DCCEADEC47"] = "Sanchez" }

-- L1 is the clutch's later on, and with the wheel up it must not bring up the gun or the weapon wheel.
local BLOCK = {}
for _, n in ipairs({ "VEH_AIM", "VEH_CAR_AIM", "VEH_TOGGLE_HOLSTER", "TOGGLE_HOLSTER", "OPEN_WHEEL_MENU", "QUICK_EQUIP_ITEM" }) do
    table.insert(BLOCK, vise.joaat("INPUT_" .. n))
end

local function power(cut)
    if not bike or (math.abs(cut - cut_now) < 0.04 and not (cut == 0 and cut_now ~= 0)) then return end
    call("VEHICLE::SET_VEHICLE_CHEAT_POWER_INCREASE", "h,f32->", bike, -cut)
    cut_now = cut
end

local function let_go()
    power(0)
    state, last, kept, accel, slope = B.new(), nil, nil, 0, 0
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
    light = LIGHT[tostring(model)] ~= nil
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

local function controls()
    if I.pad_connected() then
        return { back = -I.pad_axis("LY"), steer = I.pad_axis("LX"), gas = I.pad_axis("RT"), brake = I.pad_axis("LT") }
    end
    local function key(k) return I.is_down(k) and 1 or 0 end
    return { back = key("CTRL") - key("SHIFT"), steer = key("D") - key("A"), gas = key("W"), brake = key("S") }
end

-- Turn the bike: pitch about its own right side, yaw about straight up, lean about the way ahead. (World axes, seen in the game.)
local function turn(v, b, o)
    local p, l = RAD(o.pitch), RAD(o.lean)
    call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", v, p * b.right[1] + l * b.ahead[1], p * b.right[2] + l * b.ahead[2], p * b.right[3] + RAD(o.yaw))
end

-- Turning the front up drags the rear tyre, which took 12 mph down to 1. For the first moment of a lift on the gas the bike
-- keeps the speed it came with. Something in the way (a far harder stop than that) ends it.
local function keep_speed(v, b, c, dt)
    if not kept or state.up_time > 0.8 or c.gas < 0.3 or c.brake > 0.08 or b.speed < 0.5 then kept = nil return end
    if b.speed >= kept then kept = b.speed return end
    if (kept - b.speed) / dt > 30 then kept = nil return end
    local k = kept / b.speed
    call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", v, b.vx * k, b.vy * k, b.climb)
end

---- Ride log: kept in memory while the front is up, written a line a tick once it is down -----------
local rows, queue, log_due = {}, {}, 0
local function ride_log(b, angle, c, i, was_up, dt)
    if not set.log then return end
    local up = B.is_up(state)
    if up and not was_up then
        rows, log_due, clock_off = {}, 0, 0
        vise.perf.reset()
        table.insert(queue, string.format("RS start %.0f mph%s", b.speed * 2.23694, light and ", dirt bike" or ""))
    end
    if up then
        log_due -= dt
        if log_due > 0 then return end
        log_due = 0.03 -- every frame up to 30 a second: how turning and leaning mix is worked out from this
        -- time phase angle rate | pull of the game, yaw told and done, lean rate told and done | mph accel | stick gas brake steer | lean, heading, way it rolls | ground
        local course = b.speed > 2 and B.around(DEG(math.atan2(-b.vx, b.vy)) - b.heading) or 0
        table.insert(rows, string.format("%.2f %s %.0f %.0f|%.0f %.0f %.0f %.0f %.0f|%.0f %.1f|%.2f %.2f %.2f %.2f|%.1f %.1f %.0f|%d", state.up_time, state.phase:sub(1, 1), angle, i.rate,
            state.pull.pitch, state.told and state.told.yaw or 0, i.yaw, state.told and state.told.lean or 0, i.lean_rate, b.speed * 2.23694, accel, c.back, c.gas, c.brake, c.steer, b.leaning, b.heading, course, i.grounded and 1 or 0))
    end
end
local function log_end(why)
    if #rows == 0 then return end
    for n = 1, math.min(#rows, 450), 3 do table.insert(queue, "RS| " .. table.concat(rows, " ; ", n, math.min(n + 2, #rows))) end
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
        angle = last and last.pitch - slope or 0, slope = slope, speed = last and last.speed or 0, time = up and state.up_time or 0,
        hold = tune.hold, menu = UI.busy() })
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
    if addon_gas and B.is_up(state) then c.gas = addon_gas end
    -- Both wheels down and nobody asking for a wheelie: nothing to work out.
    if state.phase == "down" and c.back < 0.3 then last = nil return end

    local b = read(bike)
    if not b then log_end("on its side") let_go() return end
    -- The bike moves by the game's clock. VISE's time between ticks can differ from it, and turning rates worked out with that jump about.
    b.clock = call("MISC::GET_GAME_TIMER", "->i32")
    if type(b.clock) ~= "number" then return end
    if not last then
        last, accel = b, 0
        slope = b.speed > 3 and math.clamp(DEG(math.atan2(b.climb, b.speed)), -35, 35) or 0
        return
    end
    local step = (b.clock - last.clock) / 1000
    if step == 0 then return end
    if step < 0 or step > 0.2 then last, state.told = b, nil return end
    if B.is_up(state) then clock_off = math.max(clock_off, math.abs(step - dt) * 1000) end
    dt = step
    accel += ((b.speed - last.speed) / dt - accel) * (1 - math.exp(-dt / 0.12))
    local hill = b.speed > 3 and math.clamp(DEG(math.atan2(b.climb, b.speed)), -35, 35) or 0
    slope += (hill - slope) * (1 - math.exp(-dt / 0.25))
    local angle = b.pitch - slope
    local i = { angle = angle, rate = B.around(b.pitch - last.pitch) / dt, yaw = B.around(b.heading - last.heading) / dt,
        lean_rate = (b.leaning - last.leaning) / dt, leaning = b.leaning, speed = b.speed, accel = accel,
        back = c.back, steer = c.steer, gas = c.gas, brake = c.brake, light = light,
        grounded = call("ENTITY::IS_ENTITY_IN_AIR", "h->b", bike) ~= true }
    last = b
    local was = state.phase
    local was_up = B.is_up(state)
    local out = B.step(state, i, tune, dt)
    local up = B.is_up(state)
    if up and not was_up then kept = b.speed end
    if out then
        keep_speed(bike, b, c, dt)
        turn(bike, b, out)
    end
    power(out and out.cut or 0)
    if state.phase == "thrown" and was ~= "thrown" then call("PED::KNOCK_PED_OFF_VEHICLE", "h->", ped) end
    if up and angle > 12 and I.pad_connected() then
        for _, action in ipairs(BLOCK) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
    end
    ride_log(b, angle, c, i, was_up, dt)
    if was_up and not up then log_end(state.phase) end
end

---- For other mods (the StuntzMode poses) ---------------------------------------------------------
vise.exports.provide("realstuntz.state", function()
    local up = B.is_up(state)
    return { version = VERSION, riding = bike ~= nil and bike_ok == true, up = up, phase = state.phase,
        angle = last and last.pitch - slope or 0, speed = last and last.speed or 0, time = up and state.up_time or 0 }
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
    slider("hold", "Balance Point", 45, 80, 1, "The balance point, where the stick held all the way back takes it. 60 is 11 o'clock."),
    slider("lift", "Lift Speed", 30, 180, 5, "How fast the front comes up."),
    slider("feather", "Gas Feathering", 0, 10, 1, "How much the gas moves the front while it is up."),
    slider("soft", "Softer Power", 0, 0.8, 0.05, "Engine power taken off while the front is up.", "%.2f"),
    UI.header("Down"),
    slider("sink", "Float", 5, 60, 1, "Stick back, no gas, below the balance point: how fast the front sinks."),
    slider("drop", "Drop", 1, 12, 0.5, "Stick let go: how hard the front falls.", "%.1f"),
    slider("brake", "Rear Brake", 30, 240, 10, "How hard the rear brake pulls the front down."),
    UI.header("Looping"),
    slider("loop_at", "Point of No Return", 65, 95, 1, "Past this the bike goes over by itself."),
    slider("surge_from", "Burst Needed", 1, 9, 0.1, "How hard you must speed up before it tips you. Lower loops sooner.", "%.1f"),
    slider("surge_gain", "Burst Strength", 0, 20, 1, "How far a burst of gas tips it."),
    UI.header("Steering"),
    slider("turn", "Turning", 0, 90, 5, "Steering with the front up."),
    slider("lean", "Leaning", 0, 25, 1, "Leaning with the front up."),
    slider("fade_from", "Help Fades From (mph)", 20, 120, 5, "From here the help goes, and 20 mph on it is gone."),
}
page = UI.page({ title = "RealStuntz", tabs = {
    { name = "Ride", rows = {
        UI.toggle("RealStuntz", set.on, function(v) set.on = v changed() end, { desc = "Stick back and gas to lift. Turn Twelve O'Clock off first: only one of them can have the bike." }),
        UI.action("First Person", first_person, { desc = "The game's own first person, on and off. Also on **F4**." }),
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
    if save_due then
        save_due -= dt
        if save_due <= 0 then
            save_due = nil
            vise.storage.set("settings", set)
            vise.storage.set("feel2", tune)
        end
    end
    if I.just_pressed("F4") and not UI.busy() and N.available() then first_person() end
    addon_tick(dt)
    local up = B.is_up(state)
    if #queue > 0 and not up then vise.log(table.remove(queue, 1)) end
    look_due -= dt
    mods_due -= dt
    if not up then
        -- On foot, in a car: a look four times a second is all it costs.
        if look_due > 0 and not (bike and bike_ok) then return end
        if look_due > 0 and state.phase == "down" and controls().back < 0.3 then last = nil return end
    end
    if look_due <= 0 then
        look_due = 0.25
        if mods_due <= 0 then mods_due = 10 other_mod() end
        ped = N.available() and set.on and not stood_aside and call("PLAYER::GET_PLAYER_PED", "i32->h", 0) or nil
        if ped and (not N.handle_valid(ped) or call("ENTITY::IS_ENTITY_DEAD", "h->b", ped) == true) then ped = nil end
    end
    if not ped then off() return end
    if dt > 0 and dt < 0.2 then ride(dt) else last, state.told = nil, nil end
end)

vise.on_unload(function(reason)
    if addon and type(addon.reset) == "function" then pcall(addon.reset) end
    if reason ~= "shutdown" then power(0) end
end)

vise.log("RealStuntz " .. VERSION .. " | ready")
