-- The names of the Cars tab's own models and of their shop parts (NAMES, written above by the launcher: text key, words and,
-- for a part, the number of the car it is for). A part's text is the game's for every car ("Simple Splitter"), so it changes
-- only while the player is with that car, and goes back with another. A shop loads its texts late: tried until they take.
local clock, look, again, said = 0, 0, 0, false
local car = ""

-- A row with an item's number instead of a text key ({ false, words, car, item }): the shop's text key of that part, asked of the
-- game's item list. Only a text known to be a mirror's is taken, so a wrong answer never renames something else.
local MIRRORS = {}
for _, k in ipairs({ 0x66732EEF, 0x00E59EF7, 0x047836EC, 0x066A584F, 0x1A22FFC0, 0x544C99A9, 0x581C1241, 0x67ECF184,
    0x7CBD17E0, 0x7D00780D, 0x87C6F196, 0xCE5E5C42, 0xD2CB538F, 0xE3889254, 0xEA6C9907 }) do MIRRORS[k] = true end

local function call(name: string, sig: string, ...): any
    local ok, res = pcall(vise.native.call, name, sig, ...)
    return if ok then res else nil
end

local function item_text(item: number): any
    local function ask(what: string, sig: string, ...): number
        return tonumber(call("ITEMDATABASE::_ITEMDATABASE_LOCALIZATION_GET_" .. what, sig, item, 0, ...)) or 0
    end
    local seen = ""
    for t = 0, math.min(ask("NUM_LABEL_TYPES", "u32,u32->u32"), 16) - 1 do
        local kind = ask("TYPE", "u32,u32,u32->u32", t)
        for v = 0, math.min(ask("NUM_VALUES", "u32,u32,u32->u32", kind), 8) - 1 do
            local key = ask("VALUE", "u32,u32,u32,u32->u32", kind, v)
            if MIRRORS[key] then return key, seen end
            seen ..= string.format(" %08X=%08X", kind, key)
        end
    end
    return nil, seen
end

local function find_car()
    local me = call("PLAYER::PLAYER_PED_ID", "->h")
    if type(me) ~= "string" or not vise.native.handle_valid(me) then return end
    local veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
    if type(veh) ~= "string" or not vise.native.handle_valid(veh) then return end -- (on foot, or the shop's camera: still the last one)
    local m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
    if type(m) == "string" then car = (string.gsub(string.upper(m), "^0X", "")) end
end

-- One name, put in place; `again_too`: also when it is there already (a shop loads its texts late and over ours).
local function put(n: any, again_too: boolean)
    if not n[3] or n[3] == car then
        if not n[1] and again_too then
            local key, seen = item_text(n[4])
            n[1] = key or false
            if key or not n.told then
                vise.log(string.format("[squeegta] shop part %08X (%s): ", n[4], n[2]) .. (if key then string.format("text %08X", key) else "no text of its own found," .. seen))
            end
            n.told = true
        end
        if n[1] and (again_too or not n.on) then
            if again_too or not n.tried then
                local ok, res = pcall(vise.gameui.text_override, n[1], n[2])
                n.text = ok and res ~= false
                n.tried = true
            end
            local on = call("VISE::_SET_TEXT_LABEL", "u32,str->b", n[1], n[2]) == true
            if on and not n.on and n[3] then vise.log("[squeegta] shop name set: " .. n[2]) end
            n.on = on or n.on
        end
    elseif n.on or n.tried then
        call("VISE::_CLEAR_TEXT_LABEL", "u32->b", n[1])
        pcall(vise.gameui.text_clear, n[1])
        n.on, n.tried = false, false
    end
end

-- Every 10 seconds all of them again, ONE A FRAME: each takes about a millisecond, and all 29 at once stopped the game for 28 ms.
local at = 0
vise.on_tick(function(dt)
    clock += dt
    if at > 0 then
        put(NAMES[at], true)
        at += 1
        if at <= #NAMES then return end
        at = 0
        if not said then
            local labels, texts, wanted = 0, 0, 0
            for _, n in ipairs(NAMES) do
                if not n[3] or n[3] == car then wanted += 1 end
                if n.on then labels += 1 end
                if n.text then texts += 1 end
            end
            vise.log("[squeegta] car names: " .. labels .. " and " .. texts .. " of " .. wanted .. " set")
            said = true
        end
        return
    end
    if clock < look then return end
    look = clock + 0.25
    find_car()
    if clock >= again and #NAMES > 0 then again, at = clock + 10, 1 return end
    for _, n in ipairs(NAMES) do put(n, false) end
end)
