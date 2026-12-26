-- The people in the player's own cars, at the height of that car's seats. The game sits them by its clips, made for the car
-- the model replaces, whatever the model's own seat says: in a lower car their heads stood out of the roof. This moves their
-- whole skeleton by the car's own measure (CARS, written above by the launcher: model number, metres) while they sit in it.
-- It looks at what each try did to the head, keeps the way that works, and says so in vise.log.
local HEAD = 21030
local WAYS = { { 0, "z", 1 }, { "skel_root", "z", 1 }, { "skel_pelvis", "z", 1 }, { "skel_pelvis", "x", 1 }, { "skel_pelvis", "x", -1 }, { "skel_pelvis", "y", 1 }, { "skel_pelvis", "y", -1 } }
local way, proven, off = 1, false, false
local people = {} -- by handle: how far down now, since when settled, where the head was
local others, next_others, next_error = {}, 0, 0
local clock = 0

local function call(name: string, sig: string, ...): (any, any, any)
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if not ok then return nil end
    return a, b, c
end

local function model_of(veh: string): string
    local m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
    if type(m) == "string" then return (string.gsub(string.upper(m), "^0X", "")) end
    return ""
end

-- The pose service's ways of naming a person: the handle itself, or its first half as a number.
local function pose(ped: string, amount: number): (boolean, string)
    local w = WAYS[way]
    local pos = { x = 0, y = 0, z = 0 }
    pos[w[2]] = amount * w[3]
    local opts = { pos = pos, additive = true, ttl = 300 }
    local ok, res, err = pcall(vise.anim.pose.set, ped, w[1], opts)
    if ok and res == true then return true, "" end
    local b = buffer.fromstring(ped)
    local ok2, res2, err2 = pcall(vise.anim.pose.set, string.format("0x%08x%08x", buffer.readu32(b, 4), buffer.readu32(b, 0)), w[1], opts)
    if ok2 and res2 == true then return true, "" end
    return false, tostring(if ok then err else res) .. " / " .. tostring(if ok2 then err2 else res2)
end

-- The head's place in the car: across, along, up.
local function head_in(veh: string, ped: string): (number?, number?, number?)
    local x, y, z = call("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", ped, HEAD, 0.0, 0.0, 0.0)
    if type(x) ~= "number" then return nil end
    return call("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", veh, x, y, z)
end

local function nearby(ped: string): { string }
    local out = {}
    local cell = buffer.create(64)
    if call("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", ped, cell, -1) == false then return out end
    local addr = buffer.readu32(cell, 4) * 4294967296 + buffer.readu32(cell, 0)
    if addr < 0x10000 then return out end
    local ok, head = pcall(vise.memory.read, addr, 0x30)
    if not ok or not head then return out end
    local n = buffer.readu32(head, 0x10)
    if buffer.readu32(head, 0x14) ~= 0 or n == 0 or n > 512 then return out end
    local ok2, items = pcall(vise.memory.read, addr + 0x28, n * 16)
    if not ok2 or not items then return out end
    for i = 0, n - 1 do
        local h = buffer.readstring(items, i * 16, 16)
        if vise.native.handle_valid(h) then table.insert(out, h) end
    end
    return out
end

local function seat(ped: string, veh: string, drop: number, dt: number)
    local p = people[ped]
    if not p then
        p = { at = 0, still = 0 }
        people[ped] = p
    end
    local x, y, z = head_in(veh, ped)
    if type(x) ~= "number" or type(z) ~= "number" then return end
    -- (Getting in and out as the game has it: only a head that stays in its place over a seat.)
    local inside = math.abs(x) < 0.65 and z > 0.2 and z < 1.4
    p.still = if inside and p.x and math.abs(x - p.x) < 0.02 then p.still + dt else (if inside and p.at ~= 0 then p.still else 0)
    p.x = x
    if inside and p.still > 0.4 and p.at == 0 then p.before = z end
    local goal = if inside and p.still > 0.4 then drop else 0
    local step = 0.25 * dt
    p.at = if math.abs(goal - p.at) <= step then goal else p.at + (if goal > p.at then step else -step)
    if p.at ~= 0 then
        local ok, why = pose(ped, p.at)
        if not ok then
            if clock > next_error then
                next_error = clock + 30
                vise.log("[squeegta] seats: way " .. way .. " refused: " .. why)
            end
            way += 1
            p.at, p.still = 0, 0
        end
    end
    if p.at == drop and goal == drop and not proven and p.before then
        p.held = (p.held or 0) + dt
        if p.held > 0.5 then
            local moved = z - p.before
            proven = moved < drop * 0.6 and moved > drop * 1.5
            vise.log(string.format("[squeegta] seats: way %d: the head from %.2f to %.2f m over the car's middle (asked %.2f): %s", way, p.before, z, drop, if proven then "works" else "trying the next"))
            p.held = nil
            if not proven then
                pcall(vise.anim.pose.clear, ped)
                way += 1
                p.at, p.still = 0, 0
            end
        end
    end
    if way > #WAYS then
        off = true
        pcall(vise.anim.pose.clear_all)
        vise.log("[squeegta] seats: no way moved them; left as the game has them.")
    end
end

vise.on_tick(function(dt)
    if off then return end
    clock += dt
    local me = call("PLAYER::PLAYER_PED_ID", "->h")
    if type(me) ~= "string" or not vise.native.handle_valid(me) then return end
    local veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
    local drop = if type(veh) == "string" and vise.native.handle_valid(veh) then CARS[model_of(veh)] else nil
    if not drop then
        if next(people) then people, others = {}, {} end
        return
    end
    seat(me, veh, drop, dt)
    if clock > next_others and proven then
        next_others = clock + 1
        others = {}
        for _, h in ipairs(nearby(me)) do
            if h ~= me and call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", h, false) == veh then table.insert(others, h) end
        end
    end
    for _, h in ipairs(others) do
        if not off and vise.native.handle_valid(h) then seat(h, veh, drop, dt) end
    end
end)
vise.log("[squeegta] seats: ready")
