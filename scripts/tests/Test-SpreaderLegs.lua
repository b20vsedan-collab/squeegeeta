-- The spreader's legs and feet, on a seated rider as vise.log gives him ("SQ wheelie ref", the user's CBR600RR).
-- Run from the repository's root: lua scripts/tests/Test-SpreaderLegs.lua [pose math file] [file to draw into]
local file,draw=arg[1] or "scripts/mods/stuntzmode/wheelie_pose_math.luau",arg[2]
local M=assert(loadfile(file))()
local text=[[
ROOT=0.01886,-0.31650,0.54312,-0.28214,0.05759,-0.00707,0.95762; Pelvis=0.01886,-0.31650,0.54312,-0.19448,0.71784,-0.20454,0.63643
Spine_Root=0.01886,-0.31650,0.54312,-0.20454,-0.63643,0.19448,0.71784; Spine0=0.01935,-0.32509,0.55202,-0.31411,-0.58603,0.31268,0.67833
Spine1=0.02643,-0.27673,0.58851,-0.28589,-0.60035,0.27353,0.69500; Spine2=0.03481,-0.23046,0.63183,-0.31044,-0.59261,0.29954,0.68023
Spine3=0.04305,-0.17647,0.67497,-0.31981,-0.59186,0.31113,0.67128; Spine4=0.05201,-0.11056,0.72424,-0.39061,-0.55562,0.39314,0.61980
Spine5=0.05934,-0.01679,0.76321,-0.49384,-0.47045,0.51897,0.51524; Spine6=0.06137,0.09715,0.76005,-0.54862,-0.40894,0.57388,0.44994
L_Clavicle=0.03269,0.04283,0.70955,-0.03029,0.91240,-0.40161,-0.07289; L_UpperArm=-0.13570,0.04330,0.73648,0.19892,0.89163,-0.11474,0.39021
L_Forearm=-0.32533,0.12493,0.50833,0.64531,0.64865,0.11559,0.38662; L_Hand=-0.29042,0.37122,0.41465,0.66637,0.74397,-0.01906,0.04580
R_Clavicle=0.08081,0.04170,0.70645,-0.40985,-0.02949,-0.02124,0.91143; R_UpperArm=0.25086,0.03905,0.71875,-0.14304,0.50879,0.17079,0.83156
R_Forearm=0.38138,0.08170,0.44338,0.20573,0.48490,0.64699,0.55132; R_Hand=0.29967,0.32439,0.37199,0.13184,-0.03405,0.66886,0.73082
Neck0=0.06137,0.09715,0.76005,-0.49195,-0.47714,0.48762,0.54088; Neck1=0.06482,0.14410,0.76150,-0.46041,-0.50864,0.43175,0.58557
Neck2=0.06938,0.18661,0.77042,-0.44415,-0.52654,0.38596,0.61362; Head=0.07645,0.23141,0.78496,-0.30085,-0.62042,0.21845,0.69054
L_Thigh=-0.08737,-0.34634,0.46151,0.36206,0.69343,0.40424,0.47398; L_Calf=-0.21950,0.05926,0.29454,-0.35411,0.68819,-0.17513,0.60855
L_Foot=-0.22310,-0.24613,-0.01682,0.14408,0.68876,0.15958,0.69238; R_Thigh=0.10231,-0.35516,0.44125,0.44056,0.46924,0.35514,0.67793
R_Calf=0.24300,0.05488,0.29323,-0.16059,0.63013,-0.37287,0.66191; R_Foot=0.21162,-0.24873,-0.01832,0.24698,0.66591,0.09992,0.69684
L_Toe0=-0.22330,-0.17850,-0.16347,0.32149,0.62954,0.40464,0.58017]]
local ref={}
for name,list in text:gmatch("([%w_]+)=([%d%.,-]+)") do
    local n={};for x in list:gmatch("[^,]+") do n[#n+1]=tonumber(x) end
    ref[name]={p={n[1],n[2],n[3]},q={n[4],n[5],n[6],n[7]}}
end
local rear=M.v(.00223,-.72018,.48373)
local r=assert(M.prepare(ref))
r.shape=M.shape(ref,rear,{step=-.525,seat=.352,pad=.509,tank={.10,.481}})
local hands={L=ref.L_Hand,R=ref.R_Hand}
local pose=assert((function()
    local job=M.begin_fit(r,rear,78,hands,"spread")
    while true do local done,k=M.advance_fit(job,32);if done then return k end end
end)(),"no spreader for this rider")
local sub,unit,dot,len=M.sub,M.unit,M.dot,M.length
local function look(world,s)
    local knee,boot=world[s.."_Calf"].p,world[s.."_Foot"].p
    local l=sub(ref.L_Toe0.p,ref.L_Foot.p);l=M.rotate(M.inv(ref.L_Foot.q),l)
    if s=="R" then l={l[1],l[2],-l[3]} end
    local toe=M.rotate(world[s.."_Foot"].q,l)
    local thigh,shin=unit(sub(knee,world[s.."_Thigh"].p)),unit(sub(boot,knee))
    return {bent=math.deg(math.acos(dot(thigh,shin))),toes=math.deg(math.acos(dot(shin,unit(toe)))),
        up=math.deg(math.asin(unit(sub(boot,world[s.."_Thigh"].p))[3])),at=boot,toe=M.add(boot,toe)}
end
print(string.format("on the pegs the toes are %.0f and %.0f degrees off the shin",look(ref,"L").toes,look(ref,"R").toes))
local frames={}
local function ride(hz,seconds,what)
    local life,stat=M.new_life(),{L={},R={}}
    local dt,was,fast,apart,n=1/hz,nil,0,0,0
    local hips0,knee0
    for i=1,math.floor(seconds*hz) do
        local u=what(i*dt,i);u.pitch=u.pitch or 60
        local motion=M.live(life,dt,u)
        motion.jump,motion.crouch,motion.leap=0,0,0
        local got=assert(M.solve(r,ref.ROOT,1,pose,1,u.pitch,hands,0,nil,motion),"no pose at "..i*dt)
        assert(len(sub(got.world.L_Hand.p,ref.L_Hand.p))<.006 and len(sub(got.world.R_Hand.p,ref.R_Hand.p))<.006,"hand off the bar")
        local now={L=look(got.world,"L"),R=look(got.world,"R")}
        for _,s in ipairs({"L","R"}) do for _,k in ipairs({"bent","toes","up"}) do
            local a=stat[s][k] or {now[s][k],now[s][k]};a[1]=math.min(a[1],now[s][k]);a[2]=math.max(a[2],now[s][k]);stat[s][k]=a
        end end
        stat.hips=math.max(stat.hips or 0,len(sub(got.world.L_Thigh.p,(hips0 or got.world.L_Thigh).p)));hips0=hips0 or got.world.L_Thigh
        stat.knee=math.max(stat.knee or 0,len(sub(got.world.L_Calf.p,(knee0 or got.world.L_Calf).p)));knee0=knee0 or got.world.L_Calf
        if was then
            fast=math.max(fast,len(sub(now.L.at,was.L.at))/dt,len(sub(now.R.at,was.R.at))/dt)
            apart=apart+math.abs((now.L.up-was.L.up)-(now.R.up-was.R.up))/dt;n=n+1
        end
        was=now
        if draw and i%math.floor(hz/5)==0 then frames[#frames+1]={got.world,now,u.pitch} end
    end
    stat.fast,stat.apart=fast,apart/math.max(1,n)
    return stat
end
local function say(name,s)
    print(string.format("%-22s knee bent L %.0f-%.0f R %.0f-%.0f, toes off the shin L %.0f-%.0f R %.0f-%.0f, leg up L %.0f..%.0f R %.0f..%.0f; fastest boot %.2f m/s; hips move %.1f cm, knee %.1f",name,
        s.L.bent[1],s.L.bent[2],s.R.bent[1],s.R.bent[2],s.L.toes[1],s.L.toes[2],s.R.toes[1],s.R.toes[2],s.L.up[1],s.L.up[2],s.R.up[1],s.R.up[2],s.fast,s.hips*100,s.knee*100))
end
local calm=ride(60,12,function() return {rate=0} end);say("a smooth road",calm)
-- The bike bobs on its back wheel: 7 degrees either way, a bit faster than once in two seconds, a bump every 3 s.
local function bobbing(t,i) return {pitch=60+7*math.sin(3.6*t),rate=25*math.cos(3.6*t),roll=6*math.sin(1.1*t),gas=.4,jolt=i%180==0 and 1.2 or 0} end
local bob=ride(60,12,bobbing);say("bobbing",bob)
local slow=ride(30,12,bobbing);say("bobbing at 30 fps",slow)
local hard=ride(60,12,function(t,i) return {pitch=60+24*math.sin(2.5*t),rate=60*math.cos(2.5*t),roll=25*math.sin(2*t),steer=math.sin(3*t),gas=1,brake=i%120<60 and 1 or 0,jolt=i%40==0 and 3 or 0} end);say("as rough as it gets",hard)
if not arg[1] then
    for _,s in ipairs({"L","R"}) do
        assert(calm[s].toes[1]>20 and calm[s].toes[2]<48,"feet at an angle again")
        assert(calm[s].bent[1]>25 and bob[s].bent[1]>18 and bob[s].bent[2]<75,"legs stiff or folded")
        assert(calm[s].up[2]-calm[s].up[1]>1.2,"legs still on a smooth road")
        assert(bob[s].up[2]-bob[s].up[1]>7,"legs do not follow the bike's bobbing")
        assert(bob[s].toes[2]-bob[s].toes[1]>6,"feet do not follow")
        assert(hard[s].up[1]>calm[s].up[1]-12,"legs drop on the bars")
    end
    assert(bob.apart>2,"both legs in step")
    assert(calm.fast<.35 and bob.fast<1.6 and hard.fast<4,"legs twitch")
    assert(bob.hips<.02 and bob.knee<.05,"hips or thighs off the tank")
    -- The jump, from the seat: he is on the tank first, legs out wide and low, and they come up after it.
    local s,life=M.new_state(),M.new_life();local both={spread=true}
    for i=1,70 do s=M.step(s,1/60,true,true,60,0,nil,both,true) end
    s=M.step(s,1/60,true,true,60,0,"spread",both,true)
    local landed,up,before,top=nil,nil,nil,0
    for i=1,120 do
        s=M.step(s,1/60,true,true,60,0,nil,both,true)
        local motion=M.live(life,1/60,{pitch=60,rate=0})
        motion.jump,motion.crouch,motion.leap,motion.lateL,motion.lateR=s.jump,s.crouch,s.leap,s.lateL,s.lateR
        local got=assert(M.solve_poses(r,ref.ROOT,1,{{pose,s.x}},60,hands,0,nil,motion),"no pose in the jump")
        local now=look(got.world,"L").up+60 -- against the road
        if s.x>.97 and not landed then landed=i/60;assert(now<50,"legs up before he is down: "..now) end
        if landed and not up and now>60 then up=i/60 end
        top=math.max(top,now)
        if before then assert(len(sub(got.world.L_Foot.p,before))*60<16,"boot flicks in the jump") end
        before=got.world.L_Foot.p
    end
    assert(landed and landed<.5 and up and up-landed>.04 and up-landed<.5,"the legs do not follow the landing")
    print(string.format("on the tank after %.2f s, legs up after %.2f s",landed,up))
    print("PASS: the spreader's legs")
end
if draw then
    local f=assert(io.open(draw,"w"))
    for _,e in ipairs(frames) do
        local c,s=math.cos(math.rad(e[3])),math.sin(math.rad(e[3]))
        local function pt(p) return string.format("%.4f,%.4f",p[2]*c-p[3]*s,p[2]*s+p[3]*c) end
        local w=e[1];local line={}
        for _,n in ipairs({"Head","Neck0","Spine4","Spine0","Pelvis","L_Thigh","L_Calf","L_Foot"}) do line[#line+1]=pt(w[n].p) end
        line[#line+1]=pt(e[2].L.toe)
        for _,n in ipairs({"R_Thigh","R_Calf","R_Foot"}) do line[#line+1]=pt(w[n].p) end
        line[#line+1]=pt(e[2].R.toe)
        for _,n in ipairs({"L_UpperArm","L_Forearm","L_Hand"}) do line[#line+1]=pt(w[n].p) end
        f:write(table.concat(line," "),"\n")
    end
    f:close()
end
