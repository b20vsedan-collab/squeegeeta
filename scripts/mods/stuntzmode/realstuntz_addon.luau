-- StuntzMode on RealStuntz: plugs the poses into RealStuntz's place for an add-on (its README says what goes in and out).
-- The launcher puts this in VISE's scripts\lib with both on, and fills in the two values below.
local pose = require("wheelie_stance")
local BIKES, CAMERA = "__SQ_BIKES__", "__SQ_CAMERA__" == "true"
local on = vise.storage.get("stances") ~= false
local menu = false
if pose.bikes then pose.bikes(BIKES) end

local A = { name = "StuntzMode" }
function A.tick(dt, now)
    menu = now.menu == true
    -- (RealStuntz rides motorcycles only, and the poses ask no more than that.)
    local gas = pose.tick(dt, now.riding and now.bike or nil, now.riding and "street" or nil, on and vise.native.available(), menu, now.up, CAMERA, now.hold)
    return gas and { gas = gas } or nil
end
function A.rows(UI)
    pose.bind_ui(UI, function() return menu end)
    return { UI.toggle("StuntzMode", on, function(v)
        on = v
        vise.storage.set("stances", v)
    end, { desc = "With the wheel up: Circle/B knee-knocker, Square/X stand on the back seat, Triangle/Y spreader. Again to sit down. R1/RB: middle finger. Cross/A: one hand off. R3: both hands off, sitting; standing, it is the flamingo. L1/LB held: clutch in, rev it with the gas and the wheel stays up." }) }
end
function A.reset() pose.reset() end
vise.log("StuntzMode: ready")
return A
