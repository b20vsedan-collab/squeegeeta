-- RealStuntz: how a wheelie behaves. Numbers in, turning rates out; nothing here touches the game,
-- so tests/balance.test.luau can ride it against a simulated bike.
-- This is the realistic ride. The stick starts a wheelie; once the wheel is up the gas alone decides how high it is, and without gas it
-- falls, the slower the harder (the owner's wish). Below the balance the engine holds it up, so there it always gains speed (the chase); in
-- the balance it rolls on at the speed it came with, and gas and brake choose the speed. Easy Mode, which rides like Twelve O'Clock, is realstuntz_easy.
-- The clutch: in, nothing of the engine gets to the wheel, so it only rolls and a loop that began is cut; let go with revs up, it pops the front up.
-- Angles in degrees, speeds in m/s, times in seconds. Angle 0 is level, 90 is 12 o'clock. Turning is to the left, leaning to the right.
local B = {}

-- The feel. Found by testing, then fixed: players do not get sliders for these.
B.DEFAULTS = {
    height = 79,    -- where the gas takes it by itself; from there on it is balance
    lift = 95,      -- the clutch-up: how fast the front comes up, degrees a second
    power = 36,     -- the power-up, the engine alone: the same on full gas at 10 to 25 mph. Half of it from a stop, less at speed (the owner: nothing but the clutch is quick)
    fall = 125,     -- off the gas: how much faster the front falls nearly stopped than at speed, degrees a second
    brake = 90,     -- the rear brake: squeezed all the way, the front comes down at 1.5 times this
    turn = 55,      -- steering, degrees a second
    swerve = 98,    -- steering with the horn held
    lean = 10,      -- leaning into a turn
    drive = 8,      -- the chase: what holding it up low down adds to its speed, mph a second; evenly less the higher, to a seventh where the balance starts
    roll = 2.8,     -- what it loses rolling behind the balance point without gas, mph a second, nearly stopped; twice that at 25 mph. A quarter of it at the point (B.coast)
    sink = 4,       -- off the gas at the balance point: how fast the front comes back, degrees a second. Less above it, more below it
    point = 66,     -- the balance point: the forks level with the ground (the owner's mark; they are raked by 24 degrees). Here it weighs nothing. Below it is the chase, above it it rolls and slows down
    edge = 86,      -- just short of 12 o'clock, which is as far as it goes: over this it loops unless the rear brake is tapped, off the gas too. With gas that is far lower
    tip = 2.1,      -- how hard it tips over past that: degrees a second for every degree
    window = 20,    -- the balance: this many degrees up to 86 in which the front is light
    steady = 0.24,  -- gas up to this settles in the balance when rolling slowly, half as much again at speed; more takes it up and over
    pop = 68,       -- the clutch-up on half to four fifths of the gas: how high it goes, degrees. On full gas it is thrown over
    fade_from = 75, -- mph where the help starts to go; 20 later it is gone
}

local MPH = 2.23694
local FADE = 20
local START = 60        -- mph up to which the gas can still lift it
local SETTLE = 0.04     -- measured rates are evened out over this
local GONE_OVER = 104
local WINDOW_TOP = 86
local WILD_POP = 150   -- the clutch-up on full gas: degrees a second, and it does not stop by itself
local FULL = 0.9        -- all of the gas: what a power-up takes, and what makes a clutch-up wild
local SLAM = 45         -- half past nine: below this it drops
-- Too much gas: how fast that takes it over, degrees a second. A little is slow, all of it is not.
local function pushes(gas) return 60 + 35 * gas * gas end
local TIPS = 90         -- from here the gas counts no more: only the rear brake brings it back
local SAVED = 99        -- up to here a hard squeeze of the rear brake still brings it back, the further over the harder to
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

-- How fast the front falls off the gas, degrees a second: like a stone when nearly stopped, slowly at speed or while the engine still turns fast.
function B.falling(mph, revs, t)
    return (18 + t.fall * (1 - between(mph, 2, 40)) ^ 1.5) * (1 - 0.4 * revs)
end

-- And from where: just out of the balance hardly any weight pulls it down, low down all of it does. So there is time to catch it with the
-- gas, which is a chase again. Nearly stopped it drops from anywhere.
function B.weight(angle, mph)
    local w = 0.3 + 0.7 * between(72 - angle, 0, 40)
    return w + (1 - w) * (1 - between(mph, 4, 12))
end

-- What it loses rolling, mph a second. Standing up it is how a rider slows down from speed (the owner's rule): the faster and the higher the
-- more. Gas in the balance holds the front, not the speed: it saves two thirds of it, so feathering keeps it rolling. With the clutch in the engine does not drag: it rolls on.
function B.coast(angle, gas, t, mph, clutch)
    local low = WINDOW_TOP - t.window
    local all = t.roll * (1 + mph / 25) * (0.25 + 0.75 * between(angle, low + 2, WINDOW_TOP - 2)) -- (real riders lose 4 to 7 mph a second up there from 30 mph, the brake helping)
    if clutch then return 0.45 * all end -- (only its own momentum: no engine, so no drag of it either)
    return all * (1 - between(gas, 0, 0.1) * (1 - 0.35 * between(angle, low, low + 6)))
end

-- How its speed changes while the front is up, m/s per second. Below the balance it is the chase: most low down, evenly less up to where the
-- balance starts, a seventh of it there (real riders gain 1.5 to 2 mph a second at 55 to 62 degrees). A little further in nothing drives it any more, whatever the gas: it rolls (the owner's rule).
function B.gain(angle, gas, t, mph, clutch)
    local low = WINDOW_TOP - t.window
    local into = between(angle, low, low + 6)
    if gas < 0.03 then return -B.coast(angle, 0, t, mph or 20, clutch) / MPH end -- (off the gas nothing ever drives it, wherever the front is: the owner's rule)
    local chasing = (1 - 0.86 * between(angle, 0, low)) * (1 - into) * between(gas, 0.03, 0.08) -- (low down little gas holds it, so little counts in full)
    local holds = 0.1 + 0.2 * between(angle, 0, low) -- the gas that goes into holding it up gives no speed of its own
    return (t.drive * chasing - B.coast(angle, gas, t, mph or 20, clutch)) / MPH + (1.8 * math.max(0, gas - holds) + 1.5 * gas * gas) * (1 - into)
end

-- Where the gas holds the front: a little gas a little up, half of it or more right up to the top.
local function aim_for(s, i, t)
    if s.dropping or i.brake > 0.05 then return s.base end
    local aim = s.base + (t.height - s.base) * between(i.gas, 0.03, 0.35) ^ 0.5
    aim = s.base + (aim - s.base) * smooth(i.speed * MPH, 0.4, 1.8)                  -- nearly stopped it comes down
    local highest = 82 - 60 * smooth(i.speed * MPH, t.fade_from, t.fade_from + 16)   -- and is low by the time the help ends
    return clamp(aim, s.base, math.max(s.base, highest))
end

-- The gas that keeps the front where it is, the less the higher it is: nearly all of it low down, little at the top. The faster it
-- rolls the more it takes, as a higher gear pulls less on the front: a steady light gas must not loop it just by gaining speed (0.6.0 did).
function B.still(angle, t, mph)
    local most = t.steady * (1 + 0.5 * between(mph, 10, 40))
    if angle > 70 then return most * (1 - 0.85 * between(angle, 70, 82)) end -- ("that deep any little touch on the throttle should loop")
    return 0.95 - (0.95 - most) * between(angle, 10, 60) ^ 0.8 -- (up to 0.10.0 it took 0.65 of the gas to chase at 58 degrees: the owner wants to barely touch it)
end
-- How hard more gas than that pushes it up and over, 0 to 1. Gas and height decide, the stick has no part in it (the owner's wish).
-- A little too much is a slow drift that can be caught, a lot is a loop.
function B.push(angle, gas, t, mph)
    local still = B.still(angle, t, mph)
    return clamp((gas - still) / (1.05 - still), 0, 1) ^ (2 - 0.5 * between(angle, 70, 84))
end
-- What the clutch gives when it is let go, 0 to 1, by the revs (0 to 1) and the speed: little revs are a hop. Up to 35 mph it is all there,
-- from 60 it is hard, and at 100 it is over (the owner's numbers).
function B.kick(revs, mph)
    return (between(revs, 0.15, 0.45) ^ 1.5 * 0.9 + 0.1 * between(revs, 0.45, 0.85)) * (1 - between(mph, 35, 100))
end
-- The teeter totter: which way the front goes by itself from the balance point up, degrees a second. Around the point it weighs nothing and hardly
-- moves. Behind it, off the gas, it rolls back slowly while the bike slows down; close to 12 o'clock its weight wins and only the rear brake helps.
-- With gas that is soon past the balance point. With the clutch in nothing drags it back, so it hangs the longest.
function B.teeter(angle, t, gas, clutch)
    local on = between(gas or 0, 0.04, 0.2)
    local edge = t.edge - (t.edge - t.point - 9) * on
    if angle > edge then return 0.5 + t.tip * (1 + 0.3 * on) * (angle - edge) end
    local back = 0.8 + (t.sink - 0.8) * between(angle, t.point + 4, t.point + 9)
    return -back * between(edge - angle, 0, 4) * (clutch and 0.5 or 1)
end
-- Off the gas and below the balance point: how fast it falls, degrees a second. It starts as slowly as it rolled back and gathers way, down to half
-- past nine: until there is time to catch it. From there it slams down (the owner's rule). Nearly stopped there is no such mercy.
function B.gentle(angle, mph, t)
    local down = math.max(0, t.point - 4 - angle)
    return t.sink + 0.7 * down + 0.025 * down * down + 6 * math.max(0, SLAM - angle) + 200 * (1 - between(mph, 3, 7))
end
-- What the engine alone can do for the front, a share: little from a stop, all of it at low speed in a low gear, less the faster.
function B.pull(mph) return (0.45 + 0.55 * between(mph, 2, 10)) * (1 - 0.6 * between(mph, 25, 60)) end
-- How near the loop is, 0 to 1, for the rumble: where the front will be in a moment counts, so a fast one warns sooner.
function B.danger(s, angle)
    if s.phase ~= "up" then return 0 end
    return between(angle + 0.12 * math.max(0, s.rate), 71, 85)
end

-- i: angle, rate, turn, lean_rate (degrees/s, as measured), leaning, speed, back (1 back .. -1 forward), steer (1 right .. -1 left),
--    clutch (it is held in; gas is 0 then, as none of it gets to the wheel), revving (but the engine gets some), pop (the revs it was let go at, on that one tick),
--    gas, brake, swerve (its button is held), grounded, slip (how far to the left of where it points it travels, degrees)
-- Returns what the bike should turn at, or nil to leave it to the game: { pitch, yaw, lean, limit, swing }
--    limit: the speed it may have now, or nil; swing: degrees to turn the way it travels by, now
function B.step(s, i, t, dt)
    local mph = i.speed * MPH
    if s.phase == "down" then
        local popped = i.pop and B.kick(i.pop, mph) > 0.03 and mph < t.fade_from + FADE
        if not popped and (i.back < 0.22 or i.gas < FULL or mph > math.min(START, t.fade_from)) or i.brake > 0.3 or not i.grounded or mph < 1.5 and not popped
            or i.angle < -12 or i.angle > 40 or math.abs(i.leaning) > 30 then return nil end
        local trim = s.trim -- the same bike pulls the same way the next time
        table.clear(s)
        s.trim, s.straight = trim or 0, 0
        s.phase, s.why, s.up_time, s.air_time, s.top, s.base, s.aim, s.speed, s.came = "up", "", 0, 0, i.angle, i.angle, i.angle, i.speed, i.speed
        s.rate, s.turning, s.leaning, s.ask, s.fall, s.over, s.revs = 0, 0, 0, 0, 0, 0, i.gas
        s.risen = popped == true
        if not popped then return nil end
    end
    -- The clutch let go: a height to go to, less on top of where it is the higher it is already.
    if i.pop then
        local revs = i.pop
        -- Up and sinking, the engine taking hold again is enough to catch it, with no gas at all: that is how a slow one is kept up. Not at the
        -- very top, and not by tapping.
        if i.angle > 40 and (s.clutched or 0) > 0.2 and mph > 4 then revs = math.max(revs, 0.42 * (1 - between(i.angle, 76, 82))) end
        local kick = B.kick(revs, mph)
        if kick > 0.03 then
            s.pop, s.pop_time, s.kick, s.risen = i.angle + t.pop * kick * (1 - 0.65 * between(i.angle, 0, 70)), 0, kick, true
            if i.angle > 30 then s.pop = math.min(s.pop, math.max(i.angle + 4, t.point + 6)) end -- (up there it catches it)
            s.wild = i.gas >= FULL and kick > 0.55
            s.calm = not s.wild and i.angle < 30 and 1.3 or 0
        end
    end
    if s.wild then
        -- All of the gas and the clutch let go: it is thrown up and does not stop by itself. Off the gas in time it only carries on a way.
        if i.gas < FULL - 0.1 or i.clutch or i.brake > 0.05 or s.dropping or i.angle > 84 then s.wild, s.pop, s.fling = false, nil, true end
    elseif s.pop then
        s.pop_time += dt
        if i.clutch or i.brake > 0.05 or s.dropping or s.pop_time > 1.2 or i.angle > s.pop - 3 and s.rate < 20 then s.pop = nil end
    end
    s.calm = math.max(0, (s.calm or 0) - dt)

    s.clutched = i.clutch and (s.clutched or 0) + dt or 0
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

    s.revs += (i.gas - s.revs) * (1 - math.exp(-dt / (i.gas > s.revs and 0.15 or 0.8))) -- the engine, as far as the gas tells
    s.aim = aim_for(s, i, t)
    -- The engine alone only lifts it on all of the gas. Once it is up in the chase a little is enough, also after a dip.
    s.risen = s.risen or i.angle > SLAM
    if not s.risen and i.gas < FULL then s.aim = s.base end
    local still = B.still(i.angle, t, mph)
    -- (With the clutch in the engine neither holds the front nor drags it down.)
    local fall = B.falling(mph, i.clutch and 0.5 or s.revs, t) * B.weight(i.angle, mph) * (1 - between(i.gas, 0, still))
    local gentle = math.min(150, B.gentle(i.angle, mph, t)) * (1 - between(i.gas, 0, still))
    fall = i.angle > SLAM and math.min(fall, gentle) or math.max(fall, gentle)

    local over = s.dropping and 0 or (1 - smooth(i.brake, 0.05, 0.4)) * B.push(i.angle, i.gas, t, mph) * (i.angle > 40 and 1 or 1 - smooth(mph, t.fade_from, gone))
    if s.calm > 0 and i.gas < FULL then over *= between(0.4 - s.calm, 0, 0.4) end -- (a clutch-up on part of the gas settles in the balance before that gas can take it over)
    s.over += (over - s.over) * (1 - math.exp(-dt / (over > s.over and 0.3 - 0.06 * i.gas or 0.06))) -- builds up, so that a blip does nothing, and is gone at once off the gas

    -- In the window the front is balanced: the stick's height no longer holds it, only the gas moves it, and off the gas it drifts.
    local low = WINDOW_TOP - t.window
    local float = (s.dropping or i.brake > 0.05) and 0
        or smooth(i.angle, low - 7, low - 2) * smooth(mph, 1, 4) * (1 - smooth(mph, t.fade_from, t.fade_from + 16))

    local help = i.angle > 40 and 1 or 0.9 * (1 - smooth(mph, t.fade_from, gone))
    local out = { pitch = s.rate, yaw = s.turning, lean = s.leaning }
    if i.grounded and help > 0 then
        -- The front: up to where the gas holds it, or falling, which takes a moment to get going.
        local go = 3.6 * math.min(22, s.aim - i.angle)
        if go > 0 then
            -- Off the ground it comes quickly; higher up, and once it has been up, only a lot of gas is quick: a little more is a chase.
            local quick = 0.35 + 0.65 * between(i.gas, 0.1, 0.9)
            go, s.fall = math.min(go, t.power * B.pull(mph) * quick), 0
        else
            s.fall += ((s.dropping and 170 or fall) - s.fall) * (1 - math.exp(-dt / (s.dropping and 0.05 or 0.3)))
            go = math.max(go, -s.fall)
        end
        -- More gas than keeps it still pushes it on and over.
        local push = math.min(1, 4 * s.over)
        go = math.max(go, go * (1 - push) + pushes(i.gas) * s.over * push)
        if float > 0 then
            -- Weightless only while it rolls: at walking pace there is nothing to balance on.
            local rolls = smooth(mph, 2, 6)
            local hang = smooth(i.angle, low - 8, low - 3) * rolls
            -- Off the gas it goes the way the teeter totter goes: gas takes it up to the balance point and past it, a tap of the brake back.
            local back = 0.8 * t.sink
            local free = B.teeter(i.angle, t, i.gas, i.clutch)
            if free < 0 then free *= (1 - between(i.gas, 0, still)) end
            local drift = -s.fall + (free + s.fall) * hang
            -- A light gas has its own height up here too, and it comes back to that from above and below.
            local own = t.point - 6 + 6 * math.min(1, i.gas / B.still(t.point, t, mph))
            drift += (clamp((i.angle < own and 2 or 0.8) * (own - i.angle), -back, 12) - drift) * rolls * between(i.gas, 0.03, 0.1)
                * (1 - between(i.gas - still, 0, 0.08) * between(i.angle - own, -1, 1)) -- (below it more gas lifts it as well: up to 0.7.1 it hardly did)
            if free > 0 then drift = math.max(drift, free) end -- (a light gas does not hold it back above the balance point)
            go += (drift + pushes(i.gas) * s.over - go) * float
        end
        if s.wild then go, s.fall = math.max(go, WILD_POP * math.min(1, 0.4 + 4 * s.up_time)), 0
        elseif s.pop then go, s.fall = math.max(go, math.min(1.1 * t.lift, 4 * math.max(0, s.pop - i.angle) + 8, math.sqrt(500 * math.max(0, s.pop - i.angle)))), 0 end -- (slows down on the way, as weight does)
        -- The rear brake goes by how hard it is squeezed, and the stick held back does not work against it.
        local braking = i.brake > 0.05 and not s.dropping
        s.braked = braking and i.angle < 91 and (s.braked or 0) + dt or 0
        if braking then
            -- A light drag in the balance with some gas against it slows the bike and leaves the front about where it is.
            local held = 0.95 * between(i.gas, 0.05, 0.2) * (1 - between(i.brake, 0.25, 0.45)) * smooth(i.angle, low - 6, low)
            local squeeze = i.brake ^ 1.4
            -- Up there a tap is only a tap, however hard: it bites in full when it is held. (0.9.3: a full squeeze of 0.3 s went from 86 to 46.)
            squeeze *= 1 - (0.74 - 0.5 * smooth(i.angle, t.edge - 2, TIPS)) * smooth(i.angle, 12, 30) * (1 - smooth(i.angle, TIPS, 95)) * (1 - smooth(s.braked, 0.6, 1.4)) -- (0.10.0: half a second took it from 89 to 44)
            go = math.max(-1.5 * t.brake * squeeze * (1 - held), 3.6 * (s.base - i.angle) - 20) + pushes(i.gas) * s.over
        end
        local more, off = nil, i.gas < 0.05
        -- Coming up it has weight: off the gas it coasts on and slows down, so a blip from lower down carries it into the window.
        if s.go and s.go > 0 and i.brake < 0.05 and not s.dropping then
            local on = s.go - ((s.fling and 420 or 330 - 100 * between(i.angle, low, low + 6)) + (i.clutch and 400 or 0)) * dt -- (in the balance a blip carries it further)
            go = math.max(go, on)
            if s.fling and on < 15 then s.fling = false end
            if on == go or off then more = 0.5 * math.max(0, go - s.rate) end -- (the game pulls 40 degrees a second harder as soon as the gas is gone)
        end
        -- It has weight: no squeeze and no gas moves it at once, and what stops moves on a little. (A pop is a kick, and past the edge every moment counts.)
        if s.go and not s.pop and not s.wild and not s.dropping and i.angle > 15 then
            if go > s.go then go = math.min(go, s.go + (s.go < 0 and 750 or 230 + 90 * i.gas * i.gas) * dt)
            elseif braking then go = math.max(go, s.go - (i.angle > t.edge and 1100 or s.go > 0 and 500 or 230) * dt) end
        end
        if i.angle > TIPS then
            -- (Just past the edge a dab is enough, further over it takes more.)
            local save = braking and math.max(between(i.brake, 0.2, 0.5), between(i.brake, 0.1, 0.25) * (1 - between(i.angle, 91, 93))) * (1 - between(i.angle, 95, SAVED)) or 0
            go = save * go + (1 - save) * math.max(go, 11 + 4 * (i.angle - TIPS))
        end
        -- What was learned at one speed is half a matter of that speed: without taking that along, the front is pushed down as soon as it slows.
        if off and go <= 0 and not braking then more = 0.5 * (go - s.rate) end
        local ease = (more or off or braking) and 1 or float
        -- Back on the gas the game pulls less at once. What was made up for while falling would come out as a kick (0.6.1: twitchy).
        if s.was_off and not off and not braking then s.front = math.min(s.front or 0, math.max(0, (s.front or 0) - 45 + 35 * float)) end
        -- And off it, it pulls that much harder at once: in the balance every let-go cost some degrees, and gas to win them back (0.7.1).
        s.was_off = off
        if (s.pop or s.wild) and s.rate > go then more = (more or 0) - 0.8 * (s.rate - go) end -- what it took to get going low down would throw it over at the top
        local learn = (s.pop or s.wild) and s.rate > go + 8 and 14 or go <= 0 and 5 + 5 * float or s.rate > go + 8 and i.gas < 0.7 and 10 - 5 * float or 5
        if s.go then s.front = (s.front or 0) - 0.5 * (go - s.go) * ease end
        s.go = go
        local told = clamp((more or 0) + 1.5 * go + reach(s, "front", go, s.rate, learn, 110, dt), -200, 230)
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

    -- The speed it should have by now. The game's own engine gives too much on a lot of gas, and takes the speed away on little.
    s.limit = nil
    -- (With the clutch in its speed is the game's: setting it holds the engine to the wheel, so up there it did not rev. On the ground it did.)
    if i.clutch then
        -- Behind the balance point it slows down all the same, as far as that can be done: not while the engine is revved, and only now and then.
        s.came = nil
        if s.clutched > dt and i.angle > low + 4 and not i.revving and mph > 4 then
            s.slowed += dt
            if s.slowed > 0.15 then
                local most = s.rolled - B.coast(i.angle, 0, t, mph, true) / MPH * s.slowed
                if most < i.speed then s.limit = most end
                s.rolled, s.slowed = s.limit or i.speed, 0
            end
        else s.rolled, s.slowed = i.speed, 0 end
    elseif i.grounded and help > 0 and rise > 9 then
        local gain, share = B.gain(i.angle, i.gas, t, mph, i.clutch), smooth(rise, 9, 21) * help
        if s.pop then gain += 5 * s.kick / MPH * (1 - between(i.angle, 50, low + 6)) * between(i.gas, 0.05, 0.3) end -- the pop shoves it on, but not in the balance
        -- Downhill it may run: what the hill gives comes back.
        s.hill = (s.hill or 0) + (clamp(-(i.climb or 0) / math.max(i.speed, 2), 0, 0.3) - (s.hill or 0)) * (1 - math.exp(-dt / 0.3))
        if s.hill > 0.02 then gain += 8 * s.hill end
        local most = s.speed + gain * dt
        if i.speed > most then
            -- (Off the gas nothing holds it back: downhill it may run.)
            -- (In the balance it is made to slow down, which it never did up to 0.9.1: half of what was asked for.)
            if i.angle < low and i.gas >= 0.03 then most = math.max(most, s.speed) end
            if (mph > 9 or i.angle > low) and i.speed > most then s.limit = i.speed * (1 - math.min(1 - most / i.speed, 0.03) * share) end
        elseif i.brake >= 0.05 and i.angle > 30 and (s.braked or 0) < 0.8 and mph > 4 and (s.speed - i.speed) / dt < 30 then
            local least = s.speed - (2 + 5 * i.brake) / MPH * dt -- (the game's own brake took 9 mph to 5 in half a second)
            if least > i.speed then s.limit = least end
        elseif i.brake < 0.05 and not s.dropping and (mph > 3 or s.pop) and (s.speed - i.speed) / dt < 30 then
            -- Never more than a small bike could do, less of it the faster. A far harder stop than the engine's is something in the way.
            local least = s.speed + math.min(gain, 3.5 * (1 - between(mph, 50, 95))) * dt
            if least > i.speed then s.limit = i.speed + (least - i.speed) * smooth(rise, 9, 14) * math.min(1, help / 0.9) end -- (in full from low down: there the chase is strongest)
        end
    end
    -- Coming up drags the rear tyre (12 mph went to 1 in the first test): for that moment it keeps the speed it came with.
    -- Far harder a stop than that is something in the way.
    if s.came and (s.up_time > 0.8 or i.gas < 0.3 or i.brake > 0.08 or i.speed < 0.5 or (s.came - i.speed) / dt > 30) then s.came = nil end
    if s.came then
        if i.speed < s.came then s.limit = math.max(s.limit or 0, s.came) else s.came = s.limit or i.speed end
    end
    s.speed = s.limit or i.speed
    s.told = out
    return out
end

return B
