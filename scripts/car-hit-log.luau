-- What hits the car: written to vise.log ([hits]) whenever the car you drive loses engine or body health, with the speed just
-- before and after, and for the CR-X the shop parts on it. It only reads. Ctrl+F9, stood on an empty flat road, runs the
-- drop test: the CR-X and the game's own cars, one after another, let fall from the same heights in front of you.
local CRX = "2C2AED8CDC208C27"
local PARTS = {
    {0x046856DB,"bonnet_01"}, {0xEA408FF9,"bonnet_02"}, {0x67BAE903,"canards_01"}, {0x78812D63,"canards_10"}, {0xDD611D7F,"canards_27"},
    {0xD584913F,"bumf_offr_04"}, {0x90D2CA3B,"bumf_offr_04a"}, {0x85584332,"bumr_offr_01"}, {0xB1859966,"bumr_offr_02"},
    {0x302FB02D,"diffuser_08"}, {0x3DBE22F7,"diffuser_21"}, {0x2911BD0B,"diffuser_25"}, {0xAA4A1D00,"bumper_f_001"}, {0xC3F85F87,"bumper_f_002"},
    {0x0F05305E,"bumper_f_003"}, {0x4CBCC960,"bumper_r_001"}, {0xA94B2862,"bumper_r_002"}, {0xD075D6F9,"bumper_r_003"}, {0x753A3CA5,"exhaust_07"},
    {0x08024C86,"exhaust_11"}, {0x11A33E75,"exhaust_36"}, {0xEB112889,"skirt_01"}, {0x1A493352,"skirt_04"}, {0xF3106DDB,"skirt_11"},
    {0xF34CCC31,"skirt_15"}, {0x5CCB3D22,"skirt_16"}, {0x81F5A1C7,"splitter_02"}, {0xCE82C05E,"splitter_24"}, {0xBC9C6687,"splitter_33"},
    {0xF174F60B,"spoiler_01"}, {0x1210300B,"spoiler_04"}, {0x126CD224,"spoiler_17"}, {0xA2CB8656,"spoiler_20"}, {0x6DAE3231,"spoiler_39"},
    {0x019B0575,"towing_06"},
}
local function call(name, sig, ...)
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if ok then return a, b, c end
    return nil
end
local function valid(h)
    if type(h) ~= "string" then return false end
    local ok, yes = pcall(vise.native.handle_valid, h)
    return ok and yes == true
end
local function log(s) vise.log("[hits] " .. s) end
local function num(x) return type(x) == "number" and x or 0 end
local function model(v) return (string.gsub(string.upper(tostring(call("ENTITY::GET_ENTITY_MODEL", "h->u64", v))), "^0X", "")) end
local function health(v)
    return call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", v), call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", v)
end
local function fitted(v, id)
    if id ~= CRX then return "" end
    local on = {}
    for _, p in ipairs(PARTS) do
        if call("VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE", "h,u32->b", v, p[1]) == true then on[#on + 1] = p[2] end
    end
    return " parts: " .. (#on > 0 and table.concat(on, " ") or "none")
end

-- ---------------------------------------------------------------- the car you drive
local mine, id, last, open = nil, "", nil, nil
local function watch(dt)
    local me = call("PLAYER::PLAYER_PED_ID", "->h")
    local v = valid(me) and call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false) or nil
    if not valid(v) then mine, last, open = nil, nil, nil return end
    if v ~= mine then
        mine, last, open, id = v, nil, nil, model(v)
        local e, b = health(v)
        log(string.format("driving %s engine %.3f body %.3f%s", id, num(e), num(b), fitted(v, id)))
    end
    local e, b = health(v)
    if type(e) ~= "number" or type(b) ~= "number" then return end
    local x, y, z = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", v, 0)
    x, y, z = num(x), num(y), num(z)
    local now = { e = e, b = b, x = x, y = y, z = z, s = math.sqrt(x * x + y * y) }
    if last then
        if open then
            open.t = open.t + dt
            open.e, open.b = math.min(open.e, e), math.min(open.b, b)
            if open.t > 0.5 then
                log(string.format("hit %s engine %.3f -> %.3f body %.3f -> %.3f speed %.1f -> %.1f m/s up %.2f -> %.2f turn %.2f wheels %s%s", id,
                    open.e0, open.e, open.b0, open.b, open.s0, open.s1, open.z0, open.z1, open.d, tostring(open.w), fitted(v, id)))
                open = nil
            end
        elseif last.e - e > 0.02 or last.b - b > 0.02 then
            open = { t = 0, e0 = last.e, b0 = last.b, e = e, b = b, s0 = last.s, s1 = now.s, z0 = last.z, z1 = z,
                d = math.sqrt((x - last.x) ^ 2 + (y - last.y) ^ 2), w = call("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", "h->b", v) }
        end
    end
    last = now
end

-- ---------------------------------------------------------------- the drop test
local CARS = { "blista2", "elegy", "jugular", "sugoi", "blista2", "blista2" }
local DROPS = { { 0.15, 0 }, { 0.35, 0 }, { 0.35, 9 }, { 0.70, 0 }, { 0.70, 9 } }   -- metres up, metres a second forward
local test
local function key(name) return vise.mm3_64(name) end
local function remove(v)
    if valid(v) then call("ENTITY::DELETE_ENTITY", "buf->", buffer.fromstring(v)) end
end
local function step(dt)
    local t = test
    if not t then return end
    t.t = t.t + dt
    if t.at == "ask" then
        t.n = t.n + 1
        local name = CARS[t.n]
        if not name then log("drop test done") test = nil return end
        t.name, t.t = name, 0
        if call("STREAMING::IS_MODEL_VALID", "u64->b", key(name)) == false then log("drop test: no " .. name) return end
        call("STREAMING::REQUEST_MODEL", "u64->", key(name))
        t.at = "load"
    elseif t.at == "load" then
        if call("STREAMING::HAS_MODEL_LOADED", "u64->b", key(t.name)) == true then
            -- (One already standing there may be the player's own: never touched, the test ends.)
            if valid(call("VEHICLE::GET_CLOSEST_VEHICLE", "v3,f32,u64,i32->h", t.x, t.y, t.z, 8.0, key(t.name), 70)) then
                log("drop test: a " .. t.name .. " already stands there, stopped. Try an empty road.") test = nil return
            end
            call("VISE::_CREATE_VEHICLE", "u64,v3,f32->i32", key(t.name), t.x, t.y, t.z + 0.3, t.h)
            t.at, t.t = "find", 0
        elseif t.t > 12 then log("drop test: " .. t.name .. " did not load") t.at = "ask" end
    elseif t.at == "find" then
        local v = call("VEHICLE::GET_CLOSEST_VEHICLE", "v3,f32,u64,i32->h", t.x, t.y, t.z, 5.0, key(t.name), 70)
        if valid(v) then
            t.v = v
            call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", v, true, true)
            call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", key(t.name))
            call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
            t.at, t.t, t.d, t.res = "rest", 0, 0, {}
        elseif t.t > 6 then log("drop test: " .. t.name .. " did not appear") t.at = "ask" end
    elseif t.at == "gone" then
        if t.t > 1 then t.at = "ask" end
    elseif not valid(t.v) then
        log("drop test: " .. t.name .. " went away") t.at = "ask"
    elseif t.at == "rest" then
        if t.t < 1.5 then return end
        local x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", t.v, true)
        if type(z) ~= "number" then t.at = "ask" remove(t.v) return end
        t.rx, t.ry, t.rz, t.at = x, y, z, "drop"
        t.fit = fitted(t.v, model(t.v))
    elseif t.at == "drop" then
        t.d = t.d + 1
        local d = DROPS[t.d]
        if not d then
            log(string.format("drop %s %s%s", t.name, table.concat(t.res, " | "), t.fit))
            remove(t.v) t.at, t.t = "gone", 0
            return
        end
        call("VEHICLE::SET_VEHICLE_FIXED", "h->", t.v)
        call("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", "h,f32->", t.v, 1.0)
        call("VEHICLE::SET_VEHICLE_BODY_HEALTH", "h,f32->", t.v, 1.0)
        call("ENTITY::SET_ENTITY_HEADING", "h,f32->", t.v, t.h)
        call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", t.v, t.rx, t.ry, t.rz + d[1], false, false, false, 0.0)
        call("VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", t.v, d[2] + 0.0, false)
        t.e, t.b, t.at, t.t = 1, 1, "fall", 0
    elseif t.at == "fall" then
        local e, b = health(t.v)
        if type(e) == "number" and type(b) == "number" and t.t > 0.1 then t.e, t.b = math.min(t.e, e), math.min(t.b, b) end
        if t.t > 2.0 then
            local d = DROPS[t.d]
            t.res[#t.res + 1] = string.format("%.2fm %dm/s engine %.3f body %.3f", d[1], d[2], t.e, t.b)
            t.at = "drop"
        end
    end
end
local function start()
    local me = call("PLAYER::PLAYER_PED_ID", "->h")
    if not valid(me) then return end
    local x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", me, 0.0, 9.0, 0.0)
    local h = call("ENTITY::GET_ENTITY_HEADING", "h->f32", me)
    if type(z) ~= "number" or type(h) ~= "number" then return end
    test = { at = "ask", t = 0, n = 0, x = x, y = y, z = z, h = h }
    log("drop test starts")
end

vise.on_tick(function(dt)
    if vise.input.just_pressed("F9") and vise.input.is_down("CTRL") and not test then start() end
    watch(dt)
    step(dt)
end)
vise.on_unload(function() if test then remove(test.v) end end)
log("ready")
