-- Standalone regression: run from repository root with Lua (or an equivalent
-- interpreter exposing loadfile). Entirely synthetic skeleton, no game data.
local M=assert(loadfile('scripts/mods/wheelie_pose_math.luau'))()
local v=M.v
local function near(a,b,t) assert(math.abs(a-b)<(t or 0.0001),tostring(a)..' vs '..tostring(b)) end
for _,hz in ipairs({30,60,120}) do
    local s=M.new_state();local dt=1/hz
    for i=1,math.floor(2.4*hz) do s=M.step(s,dt,true,true,65,0,i==10,true) end
    assert(s.active and not s.unlocked and s.k==0 and s.lean==1)
    for i=1,math.ceil(0.2*hz) do s=M.step(s,dt,true,true,67,0,false,true) end
    assert(s.unlocked and s.standing and s.k>0 and s.k<1)
    for i=1,hz do s=M.step(s,dt,true,true,65,(i%2==0) and 20 or -20,false,true) end
    near(s.k,1);assert(s.standing and not s.landing)
    s=M.step(s,dt,true,true,65,0,true,true);assert(not s.standing)
    for i=1,hz do s=M.step(s,dt,true,true,60,0,false,true) end
    assert(s.unlocked and s.k==0)
    s=M.step(s,dt,true,true,65,0,true,true);assert(s.standing)
    for i=1,hz do s=M.step(s,dt,true,true,65,0,false,true) end
    for i=1,math.ceil(0.21*hz) do s=M.step(s,dt,true,true,25,-30,false,true) end
    assert(s.landing and not s.unlocked and s.k<1 and s.k>0)
    -- Another pitch oscillation before landing may not restart the pose.
    s=M.step(s,dt,true,true,55,30,true,true);assert(s.landing and not s.standing)
    for i=1,hz do s=M.step(s,dt,true,false,0,0,false,true) end
    assert(not s.active and not s.unlocked and s.k==0 and s.lean==0)
    for i=1,4*hz do s=M.step(s,dt,true,true,50,0,true,false) end
    assert(s.active and not s.unlocked and s.k==0) -- no usable rear seat
    s=M.step(s,dt,false,true,50,0,true,true);assert(not s.active)
end
local knee=M.bend(v(0,0,0),nil,v(.5,0,0),v(0,1,0),.4,.35)
near(M.length(knee),.4);near(M.length(M.sub(v(.5,0,0),knee)),.35)
assert(not M.bend(v(0,0,0),nil,v(1,0,0),v(0,1,0),.4,.35))
local x=M.rotate(M.arc(v(1,0,0),v(0,1,0)),v(1,0,0));near(x[2],1);near(x[1],0)
print('PASS: timing, stance toggle, balance oscillation, landing, rider release, unavailable rear seat, limb geometry (30/60/120 Hz)')
