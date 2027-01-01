-- RealStuntz: motorcycle wheelies for GTA VI's story mode, for VISE. Our own code throughout.
-- This file reads the bike and the pad, asks lib/realstuntz_balance what the bike should do, and does it.
local VERSION = "0.1.0"
local B = require("realstuntz_balance")
local Camera = require("realstuntz_camera")
local UI = require("ui_kit")
local N, I = vise.native, vise.input
local DEG, RAD = math.deg, math.rad

local function call(name, sig, ...)
    local ok, a, b, c = pcall(N.call, name, sig, ...)
    if ok then return a, b, c end
    return nil
end

---- Settings -------------------------------------------------------------------------------------
local set = { on = true, first_person = false, fov = 75, log = true }
local tune = table.clone(B.DEFAULTS)
do
    local saved, feel = vise.storage.get("settings"), vise.storage.get("feel")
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
local bike, bike_ok, model_checked   -- the bike, whether it is a motorcycle, and its model
local last                           -- last tick's readings of the same bike
local accel, slope = 0, 0
local cut_now = 0
local stood_aside = false
-- SET_ENTITY_ANGULAR_VELOCITY is taken to want world axes, as in the earlier games. Measured while
-- riding: when the bike answers as if they were its own axes, we change over.
local axes = { own = false, done = false, asked = nil, n = 0 }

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
    state, last, accel, slope = B.new(), nil, 0, 0
    axes.asked = nil
end

local function find_bike(ped)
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
        speed = math.sqrt(vx * vx + vy * vy), climb = vz,
    }
end

local function around(a) return (a + 180) % 360 - 180 end

local function controls()
    if I.pad_connected() then
        return { back = -I.pad_axis("LY"), steer = I.pad_axis("LX"), gas = I.pad_axis("RT"), brake = I.pad_axis("LT"),
            rx = I.pad_axis("RX"), ry = I.pad_axis("RY") }
    end
    local function key(k) return I.is_down(k) and 1 or 0 end
    return { back = key("CTRL") - key("SHIFT"), steer = key("D") - key("A"), gas = key("W"), brake = key("S"), rx = 0, ry = 0 }
end

-- Turn the bike: pitch about its own right side, yaw about straight up, lean about the way ahead.
local function turn(v, b, pitch, yaw, lean)
    local w = { RAD(pitch) * b.right[1] + RAD(lean) * b.ahead[1], RAD(pitch) * b.right[2] + RAD(lean) * b.ahead[2], RAD(pitch) * b.right[3] + RAD(yaw) }
    axes.asked = { pitch, lean, DEG(w[1]), DEG(w[2]) } -- what we would see: by world axes, by its own
    if axes.own then
        local function along(a) return w[1] * a[1] + w[2] * a[2] + w[3] * a[3] end
        w = { along(b.right), along(b.front), along(b.up) }
    end
    call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", v, w[1], w[2], w[3])
end

-- Which of the two the bike's answer points along. Only the direction counts: tyres and weight may well
-- make it turn slower than asked.
local function check_axes(pitch, lean, angle)
    local a = axes.asked
    if axes.done or not a or angle > 45 or math.abs(a[1] - a[3]) + math.abs(a[2] - a[4]) < 25 then return end
    if axes.n == 0 then axes.world, axes.mine, axes.ww, axes.mm, axes.gg = 0, 0, 0, 0, 0 end
    axes.n += 1
    axes.world += a[1] * pitch + a[2] * lean
    axes.mine += a[3] * pitch + a[4] * lean
    axes.ww += a[1] ^ 2 + a[2] ^ 2
    axes.mm += a[3] ^ 2 + a[4] ^ 2
    axes.gg += pitch ^ 2 + lean ^ 2
    if axes.n < 5 or axes.gg / axes.n < 150 then return end
    local world = axes.world / math.sqrt(axes.ww * axes.gg + 1e-6)
    local own = axes.mine / math.sqrt(axes.mm * axes.gg + 1e-6)
    axes.n = 0
    if world > 0.8 or (own > 0.8 and world < 0.3) then
        axes.done, axes.own = true, world <= 0.8
        if axes.own then state = B.new() end -- start the lift again, the right way round
        vise.log(string.format("RealStuntz: turning by %s axes (fit: world %.2f, own %.2f)", axes.own and "the bike's own" or "world", world, own))
    end
end

---- Ride log: one line for every wheelie, and ten readings a second while it is up ----------------
local log = { rows = {}, due = 0, was = false }
local function write_rows()
    if #log.rows > 0 then vise.log("RS| " .. table.concat(log.rows, " ; ")) end
    log.rows = {}
end
local function ride_log(b, angle, rate, c, grounded, dt)
    local up = B.is_up(state)
    if not set.log then return end
    if up and not log.was then
        log.time, log.due = 0, 0
        vise.log(string.format("RS start %.0f mph", b.speed * 2.23694))
    end
    if up then
        log.time += dt
        log.due -= dt
        if log.due <= 0 then
            log.due = 0.1
            -- time phase angle rate asked mph accel stick gas brake steer lean ground
            table.insert(log.rows, string.format("%.1f %s %.0f %.0f %.0f %.0f %.1f %.2f %.2f %.2f %.2f %.0f %d", log.time, state.phase:sub(1, 1),
                angle, rate, state.rate, b.speed * 2.23694, accel, c.back, c.gas, c.brake, c.steer, b.leaning, grounded and 1 or 0))
            if #log.rows >= 10 then write_rows() end
        end
    elseif log.was then
        write_rows()
        vise.log(string.format("RS end %s after %.1f s, top %.0f, %.0f mph", state.phase, log.time, log.top or 0, b.speed * 2.23694))
    end
    log.top = up and state.top or nil
    log.was = up
end

local function ride(ped, dt)
    local v = find_bike(ped)
    if v ~= bike then
        let_go()
        bike, bike_ok, model_checked = v, false, false
    end
    if not bike then return nil end
    if not model_checked then bike_ok, model_checked = is_motorcycle(bike), true end
    if not bike_ok then return nil end
    local b = read(bike)
    if not b then let_go() return nil end
    if not last then last = b return b end

    local rate = around(b.pitch - last.pitch) / dt
    local yaw = around(b.heading - last.heading) / dt
    local lean = (b.leaning - last.leaning) / dt
    accel += ((b.speed - last.speed) / dt - accel) * (1 - math.exp(-dt / 0.12))
    local hill = b.speed > 3 and math.clamp(DEG(math.atan2(b.climb, b.speed)), -35, 35) or 0
    slope += (hill - slope) * (1 - math.exp(-dt / 0.25))
    b.slope = slope
    last = b
    check_axes(rate, lean, b.pitch - slope)
    axes.asked = nil

    local c = controls()
    b.rx, b.ry = c.rx, c.ry
    if UI.busy() then c.back, c.gas, c.brake, c.steer = 0, 0, 0, 0 end
    local grounded = call("ENTITY::IS_ENTITY_IN_AIR", "h->b", bike) ~= true
    local angle = b.pitch - slope
    local was = state.phase
    local out = B.step(state, { angle = angle, rate = rate, speed = b.speed, accel = accel, back = c.back, steer = c.steer, gas = c.gas,
        brake = c.brake, grounded = grounded, leaning = b.leaning }, tune, dt)
    if out then
        local k = out.share
        turn(bike, b, out.pitch, yaw + (out.yaw - yaw) * k, lean + (out.lean - lean) * k)
    end
    power(out and out.cut or 0)
    if state.phase == "thrown" and was ~= "thrown" then call("PED::KNOCK_PED_OFF_VEHICLE", "h->", ped) end
    if B.is_up(state) and angle > 12 and I.pad_connected() then
        for _, action in ipairs(BLOCK) do call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false) end
    end
    ride_log(b, angle, rate, c, grounded, dt)
    return b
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
    slider("hold", "Full Stick Angle", 60, 84, 1, "How high the stick held all the way back takes it. 90 is 12 o'clock."),
    slider("lift", "Lift Speed", 30, 180, 5, "How fast the front comes up."),
    slider("feather", "Gas Feathering", 0, 10, 1, "How much the gas moves the front while it is up."),
    slider("soft", "Softer Power", 0, 0.8, 0.05, "Engine power taken off while the front is up.", "%.2f"),
    UI.header("Down"),
    slider("sink", "Float", 5, 60, 1, "Stick back, no gas: how fast the front sinks."),
    slider("drop", "Drop", 1, 12, 0.5, "Stick let go: how hard the front falls.", "%.1f"),
    slider("brake", "Rear Brake", 30, 240, 10, "How hard the rear brake pulls the front down."),
    UI.header("Looping"),
    slider("loop_at", "Point of No Return", 80, 95, 1, "Past this the bike goes over by itself."),
    slider("surge_from", "Burst Needed", 1, 6, 0.1, "How hard you must speed up before it tips you. Lower loops sooner.", "%.1f"),
    slider("surge_gain", "Burst Strength", 0, 20, 1, "How far a burst of gas tips it."),
    UI.header("Steering"),
    slider("turn", "Turning", 0, 90, 5, "Steering with the front up."),
    slider("lean", "Leaning", 0, 25, 1, "Leaning with the front up."),
    slider("fade_from", "Help Fades From (mph)", 20, 120, 5, "From here the help goes, and 20 mph on it is gone."),
}
page = UI.page({ title = "RealStuntz", tabs = {
    { name = "Ride", rows = {
        UI.toggle("RealStuntz", set.on, function(v) set.on = v changed() end, { desc = "Stick back and gas to lift. Turn Twelve O'Clock off first: only one of them can have the bike." }),
        UI.header("First Person"),
        UI.toggle("First Person", set.first_person, function(v) set.first_person = v changed() end, { id = "first_person", desc = "On a motorcycle. Also on **F4**." }),
        UI.slider("Field of View", { min = 50, max = 110, step = 5, value = set.fov, format = "%d", desc = "First person only." }, function(v) set.fov = v changed() end),
    } },
    { name = "Testing", rows = sliders },
    { name = "Log", rows = {
        UI.toggle("Ride Log", set.log, function(v) set.log = v changed() end, { desc = "Writes every wheelie to **vise.log**: stick, gas, angle and speed." }),
        UI.info("Version", VERSION),
    } },
} })
UI.register("RealStuntz", page, { desc = "Motorcycle wheelies." })
UI.open_with(page, { key = "F3" })

---- Every tick ------------------------------------------------------------------------------------
local look_due = 0
-- Two mods turning one bike fight each other: while Twelve O'Clock is loaded we leave the bike alone.
local function other_mod(dt)
    look_due -= dt
    if look_due > 0 then return end
    look_due = 2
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

vise.on_tick(function(dt)
    UI.tick(dt)
    if save_due then
        save_due -= dt
        if save_due <= 0 then
            save_due = nil
            vise.storage.set("settings", set)
            vise.storage.set("feel", tune)
        end
    end
    if not N.available() then return end
    other_mod(dt)
    if I.just_pressed("F4") and not UI.busy() then
        set.first_person = not set.first_person
        changed()
    end
    local ped = call("PLAYER::GET_PLAYER_PED", "i32->h", 0)
    local b
    if dt > 0 and dt < 0.2 and set.on and not stood_aside and ped and N.handle_valid(ped) and call("ENTITY::IS_ENTITY_DEAD", "h->b", ped) ~= true then
        b = ride(ped, dt)
    elseif bike then
        let_go()
        bike = nil
    end
    local cutscene = call("CAMERA::IS_CINEMATIC_CAM_RENDERING", "->b") == true
    if b and b.rx and set.first_person and not cutscene and state.phase ~= "thrown" then
        if not Camera.update(ped, b, set, dt) then set.first_person = false end
    else
        Camera.stop()
    end
end)

vise.on_unload(function(reason)
    if reason == "shutdown" then return end
    power(0)
    Camera.stop()
end)

vise.log("RealStuntz " .. VERSION .. " | ready")
