-- The names of the Cars tab's own models and of their shop parts (NAMES, written above by the launcher: text key, words and,
-- for a part, the number of the car it is for). A part's text is the game's for every car ("Simple Splitter"), so it changes
-- only while the player is with that car, and goes back with another. A shop loads its texts late: tried until they take.
local clock, look, again, said = 0, 0, 0, false
local car = ""

local function call(name: string, sig: string, ...): any
    local ok, res = pcall(vise.native.call, name, sig, ...)
    return if ok then res else nil
end

local function find_car()
    local me = call("PLAYER::PLAYER_PED_ID", "->h")
    if type(me) ~= "string" or not vise.native.handle_valid(me) then return end
    local veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
    if type(veh) ~= "string" or not vise.native.handle_valid(veh) then return end -- (on foot, or the shop's camera: still the last one)
    local m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
    if type(m) == "string" then car = (string.gsub(string.upper(m), "^0X", "")) end
end

vise.on_tick(function(dt)
    clock += dt
    if clock < look then return end
    look = clock + 0.25
    local all = clock >= again
    if all then again = clock + 10 end
    find_car()
    local labels, texts, wanted = 0, 0, 0
    for _, n in ipairs(NAMES) do
        if not n[3] or n[3] == car then
            wanted += 1
            if all or not n.on then
                if all or not n.tried then
                    local ok, res = pcall(vise.gameui.text_override, n[1], n[2])
                    if ok and res ~= false then texts += 1 end
                    n.tried = true
                end
                local on = call("VISE::_SET_TEXT_LABEL", "u32,str->b", n[1], n[2]) == true
                if on and not n.on and n[3] then vise.log("[squeegta] shop name set: " .. n[2]) end
                n.on = on or n.on
            end
            if n.on then labels += 1 end
        elseif n.on or n.tried then
            call("VISE::_CLEAR_TEXT_LABEL", "u32->b", n[1])
            pcall(vise.gameui.text_clear, n[1])
            n.on, n.tried = false, false
        end
    end
    if not said then vise.log("[squeegta] car names: " .. labels .. " and " .. texts .. " of " .. wanted .. " set") end
    said = true
end)
