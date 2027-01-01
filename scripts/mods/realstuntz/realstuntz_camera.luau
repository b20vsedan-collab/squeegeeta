-- RealStuntz: first person with a field of view of its own and a horizon that stays level in a wheelie.
-- A script camera, so it does not need any launcher's first person.
local C = {}
local N = vise.native
local HEAD = 21030
local ORDER = 2
local cam, looked, look_x, look_y = nil, 99, 0, 0

local function call(name, sig, ...) return pcall(N.call, name, sig, ...) end

function C.active() return cam ~= nil end

function C.stop()
    if not cam then return end
    call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
    call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, false)
    call("CAMERA::DESTROY_CAM", "i32,b->", cam, false)
    cam = nil
end

local function start(ped, fov)
    local ok, x, y, z = call("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", ped, HEAD, 0, 0, 0)
    if not ok then return false end
    local made, id = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32",
        vise.joaat("DEFAULT_SCRIPTED_CAMERA"), x, y, z, 0, 0, 0, fov, true, ORDER)
    if not made or type(id) ~= "number" or id == 0 then
        vise.log("RealStuntz camera: could not be made (" .. tostring(id) .. ")")
        return false
    end
    cam, looked, look_x, look_y = id, 99, 0, 0
    call("CAMERA::SET_CAM_NEAR_CLIP", "i32,f32->", cam, 0.05)
    call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
    call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
    vise.log("RealStuntz camera: on")
    return true
end

-- b: ahead (level, along the bike), slope and leaning (degrees), rx / ry the right stick
function C.update(ped, b, o, dt)
    if not cam and not start(ped, o.fov) then return false end
    if math.abs(b.rx) > 0.12 or math.abs(b.ry) > 0.12 then looked = 0 else looked += dt end
    if looked > 1 then
        local k = math.exp(-dt / 0.25)
        look_x, look_y = look_x * k, look_y * k
    else
        look_x = math.clamp(look_x - b.rx * 130 * dt, -110, 110)
        look_y = math.clamp(look_y + b.ry * 90 * dt, -45, 50)
    end
    call("CAMERA::ATTACH_CAM_TO_PED_BONE", "i32,h,i32,v3,b->", cam, ped, HEAD, b.ahead[1] * 0.16, b.ahead[2] * 0.16, 0.10, false)
    local heading = math.atan2(-b.ahead[1], b.ahead[2])
    call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", cam,
        math.rad(b.slope - 5 + look_y), math.rad(b.leaning * 0.5), heading + math.rad(look_x), ORDER, false)
    call("CAMERA::SET_CAM_FOV", "i32,f32->", cam, o.fov)
    return true
end

return C
