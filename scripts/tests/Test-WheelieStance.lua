-- Standalone regression: run from repository root with Lua (or an equivalent
-- interpreter exposing loadfile). Entirely synthetic skeleton, no game data.
local M=assert(loadfile('scripts/mods/stuntzmode/wheelie_pose_math.luau'))()
local v=M.v
local function near(a,b,t) assert(math.abs(a-b)<(t or 0.0001),tostring(a)..' vs '..tostring(b)) end
for _,hz in ipairs({30,60,120}) do
    local s=M.new_state();local dt=1/hz;local both={knee=true,stand=true}
    for i=1,math.floor(.8*hz) do s=M.step(s,dt,true,true,65,0,i==10 and "knee" or nil,both,true) end
    assert(s.active and not s.unlocked and s.k==0 and s.s==0 and s.lean==1)
    for i=1,math.ceil(.2*hz) do s=M.step(s,dt,true,true,65,0,nil,both,true) end
    assert(s.unlocked and s.target=="seated" and s.k+s.s==0)
    s=M.step(s,dt,true,true,65,0,"knee",both,false)
    assert(s.target=="knee" and s.k+s.s==0,"must await root verification")
    for i=1,hz do s=M.step(s,dt,true,true,65,0,nil,both,true) end
    near(s.k,1);near(s.s,0)
    s=M.step(s,dt,true,true,65,0,"stand",both,true)
    assert(s.target=="stand" and s.k>0 and s.s>0)
    for i=1,hz do s=M.step(s,dt,true,true,65,(i%2==0) and 20 or -20,nil,both,true);assert(s.k+s.s<=1.00001) end
    near(s.s,1);near(s.k,0)
    s=M.step(s,dt,true,true,65,0,"stand",both,true);assert(s.target=="seated")
    for i=1,hz do s=M.step(s,dt,true,true,60,0,nil,both,true) end
    assert(s.unlocked and s.k+s.s==0)
    s=M.step(s,dt,true,true,65,0,"knee",both,true)
    for i=1,hz do s=M.step(s,dt,true,true,65,0,nil,both,true) end
    for i=1,math.ceil(.21*hz) do s=M.step(s,dt,true,true,25,-30,nil,both,true) end
    assert(s.landing and not s.unlocked and s.k<1 and s.k>0)
    s=M.step(s,dt,true,true,55,30,"stand",both,true);assert(s.landing and s.target=="seated")
    for i=1,hz do s=M.step(s,dt,true,false,0,0,nil,both,true) end
    assert(not s.active and not s.unlocked and s.k+s.s==0 and s.lean==0)
    for i=1,4*hz do s=M.step(s,dt,true,true,50,0,"knee",{},true) end
    assert(s.active and not s.unlocked and s.k+s.s==0)
    s=M.step(s,dt,false,true,50,0,"stand",both,true);assert(not s.active)
end
local knee=M.bend(v(0,0,0),nil,v(.5,0,0),v(0,1,0),.4,.35)
near(M.length(knee),.4);near(M.length(M.sub(v(.5,0,0),knee)),.35)
assert(not M.bend(v(0,0,0),nil,v(1,0,0),v(0,1,0),.4,.35))
local x=M.rotate(M.arc(v(1,0,0),v(0,1,0)),v(1,0,0));near(x[2],1);near(x[1],0)
-- Helper bones follow a thigh by the share they were seen to take, from either body half.
local seated=M.axisq(v(0,.1,1),math.rad(85));local standing=M.axisq(v(0,.1,1),math.rad(20))
local half=M.axisq(v(0,.1,1),math.rad(-40))
local made=M.follow("L",seated,half,standing);assert(M.angle(made,M.axisq(v(0,.1,1),math.rad(-9)))<4,"helper share")
assert(M.angle(M.follow("R",seated,half,seated),half)<.1,"helper moved while the thigh did not")
-- Measured or estimated, a bike's touch points come in the same shape.
local ref0={Pelvis={p=v(0,-.17,.42)}}
local known=M.shape(ref0,v(0,-.72,.4837),{step=-.525,seat=.352,pad=.509,tank={.1,.481}},v(0,-.297,.365))
assert(known.step==-.525 and known.tank[2]==.481)
local guess=M.shape(ref0,v(0,-.72,.4837),nil,v(0,-.297,.365))
assert(math.abs(guess.step-known.step)<.07 and math.abs(guess.seat-known.seat)<.07 and math.abs(guess.pad-known.pad)<.06 and math.abs(guess.tank[2]-known.tank[2])<.06)
-- The boot hooked under the peg: the instep against its underside, and what it is seen to miss by is made up for.
do
    local foot,toe=v(-.20,-.324,-.019),v(-.22,-.233,-.094)
    local rig={ref={L_Foot={p=foot,q={.22068,.65752,.38842,.60672}},L_Toe0={p=toe}},shape={peg={-.26,-.127}}}
    local h=M.hook(rig);local along=M.unit(M.rotate(M.qmul(h.q,M.inv(rig.ref.L_Foot.q)),M.sub(toe,foot)))
    local peg=v(h.p[1],-.26,-.127);local reach=M.dot(M.sub(peg,h.p),along)
    local gap=M.length(M.sub(M.sub(peg,h.p),M.mul(along,reach)))
    assert(gap>.045 and gap<.065 and reach>.03 and reach<.10 and h.p[3]+along[3]*reach<peg[3],"the peg is not across his instep: "..gap.." "..reach)
    rig.hook=nil;rig.shape={};local guess=M.hook(rig);assert(M.length(M.sub(guess.p,h.p))<.03,"a bike nobody measured")
    local fix,far,turn;local push,twist=v(-.05,.02,-.01),M.axisq(v(0,0,1),math.rad(16))
    for _=1,25 do
        local p=M.add(M.add(guess.p,fix and fix.p or v(0,0,0)),push)
        fix,far,turn=M.miss(rig,{p=p,q=M.qmul(twist,M.qmul(fix and fix.q or {0,0,0,1},guess.q))},fix);assert(fix)
    end
    assert(far<.002 and turn<1,"it does not come home: "..far.." "..turn)
    assert(M.miss(rig,{p=M.add(guess.p,v(0,0,-.3)),q=guess.q})==nil)
    -- Opened, a finger is nearly straight, and the thumb is out of the palm.
    local held={M.axisq(v(0,0,1),-1.2),M.axisq(v(0,0,1),-1.3),M.axisq(v(0,0,1),-.6)}
    for which=1,4 do local sum=0;for _,q in ipairs(M.finger(held,which)) do sum=sum+math.deg(math.acos(M.clamp(M.rotate(q,v(1,0,0))[1],-1,1))) end;assert(sum>20 and sum<40,"finger bent "..sum) end
    assert(math.abs(M.rotate(M.finger(held,0,v(0,-1,0))[1],v(1,0,0))[2])<.4,"thumb still round the grip")
end
print('PASS: timing, stance toggle, balance oscillation, landing, rider release, unavailable rear seat, limb geometry (30/60/120 Hz)')
