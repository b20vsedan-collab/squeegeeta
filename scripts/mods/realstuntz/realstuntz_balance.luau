-- RealStuntz: how a wheelie behaves. Numbers in, turning rates out; nothing here touches the game,
-- so tests/balance.test.luau can ride it against a simulated bike.
-- Angles in degrees, speeds in m/s, times in seconds. Angle 0 is both wheels down, 90 is 12 o'clock.
local B = {}

-- The feel. Found by testing, then fixed: players do not get sliders for these.
B.DEFAULTS = {
    hold = 77,        -- where the stick held all the way back puts the bike
    lift = 95,        -- how fast the front may come up, degrees a second
    feather = 3,      -- what more or less gas adds to or takes off the angle
    sink = 14,        -- stick back without gas: how fast the front floats down
    drop = 5.0,       -- stick let go: how hard the bike falls back to the road
    brake = 110,      -- rear brake held: how fast it can push the front down
    loop_at = 86,     -- past this the bike goes over by itself
    surge_from = 2.8, -- speeding up by less than this (m/s per second) never tips it
    surge_gain = 7,   -- degrees further back for every m/s per second above that
    turn = 40,        -- steering with the wheel up, degrees a second
    lean = 11,        -- leaning with it
    soft = 0.35,      -- power taken off while the wheel is up
    fade_from = 45,   -- mph where the help starts to go ...
    fade_to = 65,     -- ... and where the bike is the game's alone
}

local LIFT_SPEED = 0.9  -- 2 mph
local THROWN_AT = 97
local MPH = 2.23694

local function clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end
local function smooth(x, lo, hi)
    local t = clamp((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)
end
B.clamp, B.smooth = clamp, smooth

function B.new()
    -- phase: "down", "up", "over" (past the balance point), "thrown"
    return { phase = "down", rate = 0, brake_time = 0, air_time = 0, rest = 0, up_time = 0, top = 0, strength = 0 }
end

function B.is_up(s) return s.phase == "up" or s.phase == "over" end

local function finish(s, phase)
    s.phase, s.rate, s.brake_time, s.air_time = phase, 0, 0, 0
end

-- i: angle (to the road), rate (degrees/s, as measured), speed, accel, back (1 back .. -1 forward),
--    steer (1 right .. -1 left), gas, brake, grounded, leaning (degrees to the right)
-- Returns what the bike should turn at, or nil to leave it to the game:
--    { pitch, yaw, lean, share, cut }   yaw to the left, lean to the right; `share` of the steering
--    that is ours; `cut` of the engine's power to take off.
function B.step(s, i, t, dt)
    local strength = 1 - smooth(i.speed * MPH, t.fade_from, math.max(t.fade_to, t.fade_from + 1))
    s.strength = strength
    s.rest = math.max(0, s.rest - dt)

    if s.phase == "thrown" then
        if i.angle < 20 and s.rest == 0 then finish(s, "down") end
        return nil
    end

    if s.phase == "down" then
        local asked = i.back > 0.35 and i.gas > 0.15 and i.brake < 0.1
        if not (asked and i.grounded and i.speed > LIFT_SPEED and strength > 0.05 and i.angle > -35 and i.angle < 80) then return nil end
        s.phase, s.rate, s.up_time, s.top = "up", math.max(0, i.rate), 0, 0
    end

    -- Both wheels off the road: a jump is the game's.
    s.air_time = i.grounded and 0 or s.air_time + dt
    if s.air_time > 0.25 then finish(s, "down") return nil end

    s.up_time += dt
    s.top = math.max(s.top, i.angle)
    local asked = i.back > 0.15 and i.gas > 0.08
    if i.angle < 2 and (s.rate < 0 or (s.up_time > 0.5 and not asked)) then finish(s, "down") return nil end

    local want, hurry = 0, 420
    if i.brake > 0.08 then
        -- The float is gone at once, and the longer it is held the harder the front comes down.
        s.brake_time += dt
        want = -(35 + t.brake * i.brake * smooth(s.brake_time, 0, 0.6))
        if i.angle < t.loop_at then s.phase = "up" end
    else
        s.brake_time = 0
        if i.angle > t.loop_at then s.phase = "over" end
        if s.phase == "over" and i.angle < t.loop_at - 4 then s.phase = "up" end
        if s.phase == "over" then
            -- Past the balance point its own weight takes it. Stick forward can still catch it early.
            if i.back < -0.25 and i.angle < t.loop_at + 5 then want = -60
            else want, hurry = 200, 57.3 * 5 * math.sin(math.rad(i.angle - t.loop_at + 14)) end
        elseif i.back < -0.25 then
            want = -130
        elseif i.back < 0.15 then
            -- Let go: it falls as a weight on a stick does, slowly at first near the top.
            want, hurry = -150, 57.3 * t.drop * math.sin(math.rad(math.max(8, 84 - i.angle)))
            if s.rate > 0 then hurry = 420 end
        elseif i.gas < 0.08 then
            want = -t.sink
        else
            local stick = smooth(i.back, 0.15, 0.9)
            local target = 25 + (t.hold - 25) * stick + t.feather * (i.gas * 2 - 1)
            -- A burst of gas with the stick back tips it over; steady gas never does.
            local surge = clamp((i.accel - t.surge_from) * t.surge_gain, 0, 16)
            target += surge * smooth(i.back, 0.7, 0.95) * smooth(i.angle, 60, 72)
            want = clamp(4 * (target - i.angle), -35, t.lift)
        end
    end
    s.rate += clamp(want - s.rate, -hurry * dt, hurry * dt)

    if i.angle > THROWN_AT then
        finish(s, "thrown")
        s.rest = 1.5
        return nil
    end
    if strength < 0.02 then return nil end

    local pitch = s.rate
    -- The game's own gravity may bring it down faster than we ask, never slower.
    if i.back < 0.15 and s.phase == "up" and i.brake <= 0.08 then pitch = math.min(pitch, math.max(i.rate, -200)) end
    pitch = i.rate + (pitch - i.rate) * strength
    local grip = math.deg(7 / math.max(i.speed, 1)) -- no tighter than the tyre would hold
    return {
        pitch = pitch,
        yaw = -i.steer * math.min(t.turn, grip),
        lean = clamp(6 * (i.steer * t.lean - i.leaning), -60, 60),
        share = smooth(i.angle, 6, 20) * strength,
        cut = t.soft * smooth(i.angle, 15, 40) * strength,
    }
end

return B
