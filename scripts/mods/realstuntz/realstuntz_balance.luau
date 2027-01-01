-- RealStuntz: how a wheelie behaves. Numbers in, turning rates out; nothing here touches the game,
-- so tests/balance.test.luau can ride it against a simulated bike.
-- Angles in degrees, speeds in m/s, times in seconds. Angle 0 is both wheels down, 90 is 12 o'clock.
local B = {}

-- The feel. Found by testing, then fixed: players do not get sliders for these.
B.DEFAULTS = {
    hold = 66,        -- the balance point: where the stick held all the way back puts the bike (11 o'clock is 60)
    lift = 90,        -- how fast the front may come up, degrees a second
    feather = 3,      -- what more or less gas adds to or takes off the angle
    sink = 14,        -- stick back without gas, away from the balance point: how fast the front floats down
    drop = 5.0,       -- stick let go: how hard the bike falls back to the road
    brake = 110,      -- rear brake held: how fast it can push the front down
    loop_at = 79,     -- past this the bike goes over by itself (the ZX-6R's tail is on the road soon after)
    surge_from = 4.0, -- speeding up by less than this (m/s per second) never tips it
    surge_gain = 6,   -- degrees further back for every m/s per second above that
    turn = 40,        -- steering with the wheel up, degrees a second
    lean = 11,        -- leaning with it
    soft = 0.35,      -- power taken off while the wheel is up
    fade_from = 45,   -- mph where the help starts to go ...
    fade_to = 65,     -- ... and where the bike is the game's alone
}

local LIFT_SPEED = 0.9  -- 2 mph
local CATCH = 18        -- this far under the balance point it still catches itself
local CATCH_SPEED = 2.2 -- and above 5 mph: slower, it falls
local THROWN_AT = 97
local MPH = 2.23694

local function clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end
local function around(a) return (a + 180) % 360 - 180 end
local function smooth(x, lo, hi)
    local t = clamp((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)
end
B.around = around

function B.new()
    -- phase: "down", "up", "over" (past the balance point), "thrown"
    return { phase = "down", rate = 0, brake_time = 0, air_time = 0, rest = 0, up_time = 0, top = 0,
        pull = { pitch = 0 }, told = nil }
end

function B.is_up(s) return s.phase == "up" or s.phase == "over" end

-- The game pulls at the bike too: the front down by up to 80 degrees a second. What it took off the last thing we told
-- the bike is added to the next, so that the bike does what was meant. Not for the heading: with the front high it answers
-- the other way round (log of 0.2), and making up for that sent the bike off to either side.
-- Every few frames it is one hard tug (50 more for a single frame). Answering those is what made 0.2 bob, so the middle one
-- of the last three counts, slowly near the balance point (not when nearly stopped: it floats down there). Speeding up holds the front up: that is known at once, not felt after.
local PUSH = 6 -- degrees a second less pull for every m/s per second
local function push(i) return PUSH * clamp(i.accel, -2, 10) end
local function middle(a, b, c) return math.max(math.min(a, b), math.min(math.max(a, b), c)) end
local function feel_pull(s, i, dt)
    local t = s.told
    if not t then return end
    local p = s.pull
    local now = clamp(t.pitch - i.rate, -60, 130) + push(i)
    local felt = middle(now, p.a or now, p.b or now)
    p.a, p.b = now, p.a
    p.pitch += (felt - p.pitch) * (1 - math.exp(-dt / (0.1 + 0.3 * smooth(i.angle, 54, 62) * smooth(i.speed, CATCH_SPEED - 1, CATCH_SPEED + 1))))
end

local function finish(s, phase)
    s.phase, s.rate, s.brake_time, s.air_time, s.told = phase, 0, 0, 0, nil
    s.pull.pitch, s.pull.a, s.pull.b = 0, nil, nil
end

-- i: angle (to the road), rate, yaw, lean_rate (degrees/s, as measured), leaning (degrees, to the right),
--    speed, accel, back (1 back .. -1 forward), steer (1 right .. -1 left), gas, brake, grounded,
--    light (a dirt bike: no weight or power to sit at the balance point, it wants the gas bounced)
-- Returns what the bike should turn at, or nil to leave it to the game: { pitch, yaw, lean, cut }
--    yaw to the left, lean to the right; `cut` of the engine's power to take off.
function B.step(s, i, t, dt)
    local strength = 1 - smooth(i.speed * MPH, t.fade_from, math.max(t.fade_to, t.fade_from + 1))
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

    feel_pull(s, i, dt)
    s.up_time += dt
    s.top = math.max(s.top, i.angle)
    local asked = i.back > 0.15 and i.gas > 0.08
    if i.angle < 2 and (s.rate < 0 or (s.up_time > 0.5 and not asked)) then finish(s, "down") return nil end

    local want, hurry, exact = 0, 420, true -- exact: make up for the game's pull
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
            want, exact = -130, false
        elseif i.back < 0.15 then
            -- Let go: it falls as a weight on a stick does, slowly at first near the top.
            want, hurry = -150, 57.3 * t.drop * math.sin(math.rad(math.max(8, 84 - i.angle)))
            if s.rate > 0 then hurry = 420 end
            exact = false
        else
            local target = 25 + (t.hold - 25) * smooth(i.back, 0.15, 0.9)
            if i.gas >= 0.08 then
                target += t.feather * (i.gas * 2 - 1)
                -- A burst of gas with the stick back tips it over; steady gas never does.
                local surge = clamp((i.accel - t.surge_from) * t.surge_gain, 0, 20)
                target += surge * smooth(i.back, 0.7, 0.95) * smooth(i.angle, t.hold - 14, t.hold - 2)
                want = clamp(4 * (target - i.angle), -35, t.lift)
            else
                -- No gas: at the balance point it sits there while it rolls out. Lower, or nearly stopped, it floats down.
                local caught = if i.light then 0 else smooth(i.angle, t.hold - CATCH - 4, t.hold - CATCH + 2) * smooth(i.speed, CATCH_SPEED - 1, CATCH_SPEED + 1)
                want = -t.sink + (clamp(3 * (target - 1 - i.angle), -t.sink, 20) + t.sink) * caught
            end
        end
    end
    s.rate += clamp(want - s.rate, -hurry * dt, hurry * dt)

    if i.angle > THROWN_AT then
        finish(s, "thrown")
        s.rest = 1.5
        return nil
    end
    if strength < 0.02 then s.told = nil return nil end

    local pitch = s.rate + (if exact then s.pull.pitch - (if s.told then push(i) else 0) else 0)
    -- Let go, the game's own gravity may bring it down faster than we ask, never slower.
    if not exact then pitch = math.min(pitch, math.max(i.rate, -200)) end

    local yaw = -i.steer * math.min(t.turn, math.deg(7 / math.max(i.speed, 1))) -- no tighter than the tyre would hold
    local lean = clamp(6 * (i.steer * t.lean - i.leaning), -60, 60)
    -- Near the top the bike does a third of the turning it is told, and turns away from the side it is told to lean to (logs of
    -- 0.2 and 0.3.0). So there: more turning, and little leaning back against the stick until it is well over.
    local high = smooth(i.angle, 42, 58)
    yaw *= 1 + 0.6 * high
    local side = if i.steer > 0.15 then 1 elseif i.steer < -0.15 then -1 else 0
    if side ~= 0 and lean * side < 0 then
        local over = (i.leaning - i.steer * t.lean) * side
        lean *= 1 - high * (1 - smooth(over, 2, 10))
    end
    local share = smooth(i.angle, 6, 20) * strength
    local told = {
        pitch = i.rate + (pitch - i.rate) * strength,
        yaw = i.yaw + (yaw - i.yaw) * share,
        lean = i.lean_rate + (lean - i.lean_rate) * share,
        cut = t.soft * smooth(i.angle, 15, 40) * strength,
    }
    s.told = told
    return told
end

return B
