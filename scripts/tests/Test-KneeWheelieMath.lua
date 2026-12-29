local rad, deg = math.rad, math.deg
assert(not sq_game_camera_allowed(false, true, false, true, true, 0, 0.35), "close third person cannot write camera")
assert(not sq_game_camera_allowed(nil, true, false, true, true, 0, 0.35), "unknown mode fails closed")
assert(not sq_game_camera_allowed(true, true, true, true, true, 0, 0.35), "F7 transition blocks writes")
assert(not sq_game_camera_allowed(true, false, false, true, true, 0, 0.35), "faded screen blocks writes")
assert(sq_game_camera_allowed(true, true, false, true, false, 0, 0.35), "first person allowed")
assert(sq_game_camera_allowed(true, true, false, false, true, 0.2, 0.35), "brief first-person distance grace")
assert(not sq_game_camera_allowed(true, true, false, false, true, 0.4, 0.35), "distance grace expires")
print("PASS: first-person gate, close third person, F7, fade and distance grace")
local function near(a, b, tolerance, name)
    assert(math.abs(a-b) <= tolerance, name .. ": " .. tostring(a) .. " vs " .. tostring(b))
end
local function step(latched, mix, pitch, grounded, air, dt, starting)
    local on, weight, base = sq_wheelie_frame(latched, mix, rad(pitch), grounded, air, dt, starting)
    return on, weight, deg(base)
end
for _, fps in ipairs({30, 60, 120}) do
    local dt = 1/fps
    local state, mix, base = false, 0, 0
    for i = 1, fps do
        state, mix, base = step(state, mix, 20, true, false, dt, false)
    end
    near(base, 20, 0.00001, "normal uphill")
    for i = 1, fps do
        local pitch = 75 * i/fps
        state, mix, base = step(state, mix, pitch, false, false, dt, false)
    end
    assert(state and mix > 0.99, "wheelie reached full blend")
    near(base, 4, 1.0, "horizon after rising")
    for i = 1, fps do
        state, mix, base = step(state, mix, 75, false, false, dt, false)
    end
    near(base, 4, 0.01, "held wheelie")
    local prev_base = base
    for i = 1, fps do
        local pitch = 75 * (1-i/fps)
        state, mix, base = step(state, mix, pitch, i == fps, false, dt, false)
        assert(math.abs(base - prev_base) < 8, "smooth landing")
        prev_base = base
    end
    for i = 1, fps do
        state, mix, base = step(state, mix, 6, true, false, dt, false)
    end
    near(base, 6, 0.00001, "returns to normal")
    assert(not state and mix == 0, "released")
    print("PASS: "..fps.." FPS lift, hold, land, normal hill")
end
local state, mix, base = step(false, 0, 70, false, false, 1/60, true)
assert(state and mix == 1)
near(base, 4, .00001, "F7 in an existing wheelie")
state, mix, base = step(false, 0, 50, false, true, 1/60, false)
assert(not state and mix == 0)
near(base, 50, .00001, "does not newly engage on a jump")
state, mix, base = step(false, 0, 65, nil, false, 1/60, true)
assert(not state and mix == 0)
near(base, 65, .00001, "unknown wheel contact fails closed")
near(sq_wheelie_look_delta(rad(3),rad(3),rad(4),rad(50),rad(46)),0,1e-8,"bike rise isn't manual look")
near(sq_wheelie_look_delta(rad(8),rad(3),rad(14),rad(50),rad(46)),rad(5),1e-8,"manual movement beyond bike rise")
near(sq_wheelie_look_delta(rad(-4),rad(3),rad(0),rad(50),rad(46)),rad(-4),1e-8,"manual look opposite bike rise")
near(sq_wheelie_look_delta(rad(46),0,rad(50),rad(50),rad(46)),0,1e-8,"native camera reset isn't manual look")
print("PASS: F7 mid-wheelie, jump, missing contact, inherited pitch and mouse look")
