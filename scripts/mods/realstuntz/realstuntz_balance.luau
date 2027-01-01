-- RealStuntz: how a wheelie behaves. Numbers in, turning rates out; nothing here touches the game,
-- so tests/balance.test.luau can ride it against a simulated bike.
-- Version 1 is meant to ride like Twelve O'Clock does with the wheel up. The behaviour and its strengths follow that mod
-- (the user asked for it on January 1); the code is our own.
-- Angles in degrees, speeds in m/s, times in seconds. Angle 0 is level, 90 is 12 o'clock. Turning is to the left, leaning to the right.
local B = {}

-- The feel. Found by testing, then fixed: players do not get sliders for these.
B.DEFAULTS = {
    height = 79,    -- where the stick all the way back holds it
    lift = 110,     -- how fast the front may come up, degrees a second
    sink = 17,      -- stick back, no gas: how fast it floats down
    drop = 320,     -- hands off: how hard it falls from high up, degrees a second per second
    brake = 90,     -- the rear brake: squeezed all the way, the front comes down at 1.5 times this
    turn = 55,      -- steering, degrees a second
    swerve = 98,    -- steering with the horn held
    lean = 10,      -- leaning into a turn
    soft = 1,       -- 1: the bike gains speed gently while the wheel is up, 0: as the game has it
    window = 18,    -- the balance: this many degrees up to 86 in which the front is nearly weightless
    still = 0.12,   -- the gas that just keeps it still at the top; more takes it up and over
    fade_from = 45, -- mph where the help starts to go; 20 later it is gone
}

local MPH = 2.23694
local FADE = 20
local LOW = 28          -- the angle a light pull gives
local SETTLE = 0.04     -- measured rates are evened out over this
local GONE_OVER = 104
local WINDOW_TOP = 86
local TIPS = 90         -- the loop point: from here it falls over backwards and nothing brings it back (no brake save, the owner's wish)
local WILD = 420        -- turning faster than this is a crash, not a wheelie

local function clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end
local function between(x, lo, hi) return clamp((x - lo) / (hi - lo), 0, 1) end
local function smooth(x, lo, hi)
    local t = between(x, lo, hi)
    return t * t * (3 - 2 * t)
end
function B.around(a) return (a + 180) % 360 - 180 end

function B.new()
    return { phase = "down", up_time = 0, top = 0, base = 0, why = "" }
end
function B.is_up(s) return s.phase == "up" end

local function finish(s, why)
    s.phase, s.why, s.told = "down", why, nil
    return nil
end

-- A rate the bike should have, and what it takes on this bike, against this much pull, to really get it.
-- `learn` is how quickly the missing part is made up for, `most` how much of it there can be.
local function reach(s, key, want, have, learn, most, dt)
    s[key] = clamp((s[key] or 0) + (want - have) * learn * dt, -most, most)
    return s[key]
end

-- Where the front should be for these hands, and how fast it may go there on the way down.
local function aim_for(s, i, t, hands)
    local aim, down = s.base, 45
    if hands.pull > 0 then aim = LOW + (t.height - LOW) * hands.pull end
    if i.gas < 0.05 then aim, down = s.base, t.sink
    else
        aim -= 3 * (1 - between(i.gas, 0.05, 0.6)) -- light gas sits a little lower
        if hands.pull == 0 then down = 28 end
    end
    -- The thumb pushed to a side cannot pull back as far. That is steering: the height stays.
    if math.abs(i.steer) > 0.4 and s.up_time > 0.35 then
        s.kept = s.kept or s.aim
        if i.gas < 0.05 and not s.swerving then s.kept = math.max(s.base, s.kept - 5 * hands.dt) end
        aim = math.max(aim, s.kept)
    else s.kept = nil end
    if i.brake > 0.05 then aim, down = s.base, math.max(down, 20 + t.brake * i.brake) end
    if s.dropping then aim, down = s.base, 170 end
    aim = s.base + (aim - s.base) * smooth(i.speed * MPH, 0.4, 1.8)                  -- nearly stopped it comes down
    local highest = 82 - 60 * smooth(i.speed * MPH, t.fade_from, t.fade_from + 16)   -- and is low by the time the help ends
    return clamp(aim, s.base, math.max(s.base, highest)), down
end

-- The gas that keeps the front where it is, the less the higher it is: nearly all of it low down, next to none at the top.
function B.still(angle, t)
    if angle > 79 then return t.still * (1 - between(angle, 79, WINDOW_TOP)) end
    return 0.95 - (0.95 - t.still) * between(angle, 15, 79) ^ 2
end
-- How hard more gas than that pushes it up and over, 0 to 1. Gas and height decide, the stick has no part in it (the owner's wish).
-- A little too much is a slow drift that can be caught, a lot is a loop.
function B.push(angle, gas, t)
    local still = B.still(angle, t)
    return clamp((gas - still) / (1.05 - still), 0, 1) ^ 1.5
end
-- How near the loop is, 0 to 1, for the rumble: where the front will be in a moment counts, so a fast one warns sooner.
function B.danger(s, angle)
    if s.phase ~= "up" then return 0 end
    return between(angle + 0.12 * math.max(0, s.rate), 78, TIPS) ^ 1.3
end

-- i: angle, rate, turn, lean_rate (degrees/s, as measured), leaning, speed, back (1 back .. -1 forward), steer (1 right .. -1 left),
--    gas, brake, swerve (its button is held), grounded, slip (how far to the left of where it points it travels, degrees)
-- Returns what the bike should turn at, or nil to leave it to the game: { pitch, yaw, lean, limit, swing }
--    limit: the speed it may have now, or nil; swing: degrees to turn the way it travels by, now
function B.step(s, i, t, dt)
    local mph = i.speed * MPH
    if s.phase == "down" then
        if i.back < 0.22 or i.gas < 0.06 or i.brake > 0.3 or not i.grounded or mph < 1.5 or mph > t.fade_from
            or i.angle < -12 or i.angle > 40 or math.abs(i.leaning) > 30 then return nil end
        local trim = s.trim -- the same bike pulls the same way the next time
        table.clear(s)
        s.trim, s.straight = trim or 0, 0
        s.phase, s.why, s.up_time, s.air_time, s.top, s.base, s.aim, s.speed, s.came = "up", "", 0, 0, i.angle, i.angle, i.angle, i.speed, i.speed
        s.rate, s.turning, s.leaning, s.ask, s.fall, s.over = 0, 0, 0, 0, 0, 0
        return nil
    end

    s.up_time += dt
    s.top = math.max(s.top, i.angle)
    if math.abs(i.rate) > WILD or math.abs(i.turn) > WILD then return finish(s, "crash") end
    if i.angle > GONE_OVER then return finish(s, "looped") end
    if i.angle < 60 and math.abs(i.leaning) > 48 then return finish(s, "fell over") end
    local gone = t.fade_from + FADE
    if mph >= gone and (i.angle < 40 or mph > gone + 15) then return finish(s, "too fast") end
    s.air_time = i.grounded and 0 or s.air_time + dt
    if s.air_time > 0.25 then return finish(s, "jump") end

    local even = 1 - math.exp(-dt / SETTLE)
    s.rate += (i.rate - s.rate) * even
    s.turning += (i.turn - s.turning) * even
    s.leaning += (i.lean_rate - s.leaning) * even

    local hands = { pull = between(i.back, 0.12, 0.92), dt = dt }
    local sideways = math.abs(i.steer)
    if i.back < (sideways > 0.6 and -0.6 or -0.25) then s.dropping = true end
    s.swerving = i.swerve and t.swerve > 0 and i.angle > 17 and (s.swerving or sideways > 0.35) or false
    local rise = i.angle - s.base
    if s.dropping and i.angle < math.max(35, s.base + 12) then return finish(s, "pushed down") end
    if s.up_time > 0.35 and (rise < -10 or rise < 7 and (hands.pull == 0 or i.gas < 0.05)) then return finish(s, "down") end

    local aim, down = aim_for(s, i, t, hands)
    -- It moves there evenly and never far from the bike, so that nothing is stored up behind a bump.
    s.aim = clamp(s.aim + clamp(aim - s.aim, -down * dt, t.lift * dt), i.angle - 16, i.angle + 22)

    -- Hands off: it falls like a weight, and low down it is the game's own fall.
    local free = hands.pull == 0 and i.gas < 0.05 and sideways < 0.4 and not s.swerving and not s.dropping
    if free then
        s.fall = math.min(150, s.fall + t.drop * math.max(0.35, math.cos(math.rad(i.angle))) * dt)
        s.aim = i.angle
        s.front = (s.front or 0) * math.exp(-dt / 0.1)
    else s.fall = 0 end

    local over = s.dropping and 0 or (1 - smooth(i.brake, 0.05, 0.4)) * B.push(i.angle, i.gas, t) * (i.angle > 40 and 1 or 1 - smooth(mph, t.fade_from, gone))
    s.over += (over - s.over) * (1 - math.exp(-dt / (over > s.over and 0.25 or 0.06))) -- builds up, so that a blip does nothing, and is gone at once off the gas

    -- In the window the front is balanced: the stick's height no longer holds it, only the gas moves it, and off the gas it drifts.
    local low = WINDOW_TOP - t.window
    local float = (s.dropping or i.brake > 0.05 or hands.pull == 0 and sideways < 0.4) and 0
        or smooth(i.angle, low - 6, low) * smooth(mph, 1, 4) * (1 - smooth(mph, t.fade_from, t.fade_from + 16))
    s.aim += (i.angle - s.aim) * float

    local help = i.angle > 40 and 1 or 0.9 * (1 - smooth(mph, t.fade_from, gone))
    local out = { pitch = s.rate, yaw = s.turning, lean = s.leaning }
    if i.grounded and help > 0 and not (free and i.angle < 45) then
        -- The front.
        local go = free and -s.fall or clamp(3.6 * (s.aim - i.angle), s.dropping and -150 or -80, t.lift)
        -- The gas takes over from the stick: the more it pushes, the less the stick's height counts.
        local push = math.min(1, 4 * s.over)
        go = math.max(go, go * (1 - push) + 95 * s.over * push)
        if float > 0 then
            local drift = -(1.5 + (t.sink - 1.5) * (1 - smooth(i.angle, low - 8, low + 4))) * (1 - between(i.gas, 0, math.max(0.01, B.still(i.angle, t))))
            go += (drift + 95 * s.over - go) * float
        end
        -- The rear brake goes by how hard it is squeezed, and the stick held back does not work against it.
        local braking = i.brake > 0.05 and not s.dropping
        if braking then go = math.max(-1.5 * t.brake * i.brake ^ 1.4, 3.6 * (s.base - i.angle) - 20) + 95 * s.over end
        local more, off = nil, i.gas < 0.05 and hands.pull > 0
        -- Coming up it has weight: off the gas it coasts on and slows down, so a blip from lower down carries it into the window.
        if s.go and s.go > 0 and i.brake < 0.05 and not s.dropping and not free then
            local on = s.go - (330 + (i.gas < 0.05 and 500 or 0) * between(i.angle, 80, 88)) * dt
            go = math.max(go, on)
            if on == go or off then more = 0.5 * math.max(0, go - s.rate) end -- (the game pulls 40 degrees a second harder as soon as the gas is gone)
        end
        if i.angle > TIPS then go = math.max(go, 30 + 3 * (i.angle - TIPS))
        elseif i.gas < 0.05 and i.angle > WINDOW_TOP and go <= 0 then go = -14 end -- off the gas in time: the engine brakes it back
        -- What was learned at one speed is half a matter of that speed: without taking that along, the front is pushed down as soon as it slows.
        local ease = (more or off or braking) and 1 or float
        if s.go and not free then s.front = (s.front or 0) - 0.5 * (go - s.go) * ease end
        s.go = go
        local told = clamp((more or 0) + 1.5 * go + reach(s, "front", go, s.rate, 5, 110, dt), -200, 190)
        out.pitch += (told - out.pitch) * smooth(s.up_time, 0, 0.09) * help

        -- Steering and leaning come in as the wheel comes up.
        local share = smooth(rise, 9, 21) * help
        local stick = mph < 2 and 0 or math.sign(i.steer) * between(sideways, 0.15, 1)
        stick *= 0.65 + 0.35 * math.abs(stick) -- fine in the middle
        local quick = smooth(mph, 18, 43)
        local ask, lean = -stick * t.turn * (1 - 0.25 * quick), t.lean * (1 - 0.3 * quick)
        if s.swerving then ask, lean = -stick * t.swerve * (1 - 0.2 * quick), t.lean + 14 - 6 * quick end
        local yaw
        if stick == 0 then
            -- In the middle its turning is only calmed down. Turning it back to some heading makes it worse (0.2).
            s.ask = 0
            s.bend = (s.bend or 0) * math.exp(-dt / 0.12)
            yaw = 0.5 * s.turning
            -- The game keeps turning it left by about 2 degrees a second (0.4.0), and calming alone never takes that away.
            -- So it learns what it takes, slowly, never much (it takes about 7), and not from a turn that is still running out.
            s.straight += dt
            if s.straight > 0.4 and math.abs(s.turning) < 20 then s.trim = clamp(s.trim - 4 * s.turning * share * dt, -12, 12) end
            yaw += s.trim
        else
            s.straight = 0
            if ask * s.ask < 0 then s.ask, s.bend = 0, 0 end -- the stick went across
            s.ask = s.swerving and ask or s.ask + (ask - s.ask) * (1 - math.exp(-dt / 0.42))
            yaw = s.ask * (s.swerving and 1.8 or 1.15) + reach(s, "bend", s.ask, s.turning, (s.swerving and 16 or 4) * share, s.swerving and 140 or 60, dt)
        end
        local most = s.swerving and 137 or 86
        out.yaw = clamp(out.yaw + (yaw - out.yaw) * share, s.swerving and -270 or -170, s.swerving and 270 or 170)
        out.lean = clamp(out.lean + (clamp(5 * (lean * stick - i.leaning), -most, most) - out.lean) * share, -most, most)

        -- A swerve moves the bike too: at speed the tyres hardly let it turn, so the way it travels comes round with the nose.
        if s.swerving and mph > 4 and math.abs(i.slip) < 60 then
            local grip = math.deg(17 / i.speed)
            local by = clamp(s.ask, -grip, grip) * dt
            if i.slip * s.ask <= 0 then by -= 0.6 * clamp(i.slip, -t.swerve * dt, t.swerve * dt) -- the nose is ahead: catch up
            else by *= between(26 - math.abs(i.slip), 0, 11) end
            out.swing = by * smooth(rise, 9, 21)
        end
        out.share = share
    else out = nil end

    -- Gaining speed gently keeps it slow enough to play with. It never slows the bike down.
    local limit = s.speed + (1 + 3.4 * i.gas * i.gas) * dt
    if t.soft > 0 and mph > 9 and i.grounded and i.speed > limit and rise > 9 then
        local cut = math.min(1 - limit / i.speed, 0.03) * smooth(rise, 9, 21) * help * t.soft
        s.limit = i.speed * (1 - cut)
    else s.limit = nil end
    -- Coming up drags the rear tyre (12 mph went to 1 in the first test): for that moment it keeps the speed it came with.
    -- Far harder a stop than that is something in the way.
    if s.came and (s.up_time > 0.8 or i.gas < 0.3 or i.brake > 0.08 or i.speed < 0.5 or (s.came - i.speed) / dt > 30) then s.came = nil end
    if s.came then
        if i.speed < s.came then s.limit = s.came else s.came = s.limit or i.speed end
    end
    s.speed = s.limit or i.speed
    s.told = out
    return out
end

return B
