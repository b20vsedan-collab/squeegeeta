-- The way from one wheelie pose to another, on a seated rider as vise.log gives him (the user's CBR600RR).
-- Run from the repository's root: lua scripts/tests/Test-PoseChanges.lua [pose math file] [file to draw into]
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
local out=draw and assert(io.open(draw,"w"))
local function ride(who,r,ref,rear,hands)
    local function fit(what)
        local job=M.begin_fit(r,rear,78,hands,what)
        while true do local done,k=M.advance_fit(job,32);if done then return assert(k,"no "..what.." for this rider") end end
    end
    local knee,stand,spread=fit("height"),fit("seat"),fit("spread")
    local sub,len=M.sub,M.length
    local ready={knee=true,stand=true,spread=true}
    local half=0
    local live=M.reactive
    M.reactive=function(rig,pose,motion) if type(motion)=="table" and motion.halved then half=half+1 end;return live(rig,pose,motion) end
    local function solve(s,life,dt,pitch)
        local motion=M.live(life,dt,{pitch=pitch,rate=0});motion.rest={q=ref.Head.q,pitch=60}
        motion.jump,motion.crouch,motion.leap,motion.lateL,motion.lateR=s.jump,s.crouch,s.leap,s.lateL,s.lateR
        local poses={}
        for n,p in pairs({k=knee,s=stand,x=spread}) do
            local e={p,s[n]};if s.legs then e.L,e.R=s.legs.L[n],s.legs.R[n] end
            if e[2]>0 or (e.L or 0)>0 or (e.R or 0)>0 then poses[#poses+1]=e end
        end
        return assert(M.solve_poses(r,ref.ROOT,1,poses,pitch,hands,0,nil,motion),"no pose on the way")
    end
    -- Where a foot can carry him: its peg, the back seat, or the knee on the rider's seat.
    local function carried(w,s)
        local boot,peg=w[s.."_Foot"].p,ref[s.."_Foot"].p
        if len(sub(boot,peg))<.03 or len(sub(boot,stand[s].p))<.04 then return true end
        return s=="L" and len(sub(w.L_Calf.p,knee.knee))<.05
    end
    local worst={}
    local function change(from,to,hz,land)
        local s,life,dt=M.new_state(),M.new_life(),1/hz
        local function run(t,press) for i=1,math.floor(t*hz+.5) do s=M.step(s,dt,true,true,60,0,i==1 and press or nil,ready,true);if s.k+s.s+s.x>0 then solve(s,life,dt,60) end end end
        run(1.2);if from~="seated" then run(2.2,from) end
        local got={name=from.." > "..to,air=0,wide=0,fast=0,half=0};local was
        local tell=out and out:write("# "..got.name.."\n")
        half=0
        local press=to=="seated" and from or to
        for i=1,math.floor(1.6*hz) do
            if land then s=M.step(s,dt,true,i*dt<.12,math.max(4,40-120*i*dt),-60,nil,ready,true) else s=M.step(s,dt,true,true,60,0,i==1 and press or nil,ready,true) end
            local total=s.k+s.s+s.x
            local w=total>0 and solve(s,life,dt,60).world or ref
            local jumps=to=="spread" or from=="spread" and s.x>.02
            if not (carried(w,"L") or carried(w,"R")) and not jumps then got.air=got.air+dt end
            for _,n in ipairs({"L","R"}) do
                if not jumps then got.wide=math.max(got.wide,math.abs(w[n.."_Foot"].p[1]),math.abs(w[n.."_Calf"].p[1])-.05) end
                if was then got.fast=math.max(got.fast,len(sub(w[n.."_Foot"].p,was[n.."_Foot"].p))/dt) end
            end
            if was then got.hips=math.max(got.hips or 0,len(sub(w.L_Thigh.p,was.L_Thigh.p))/dt) end
            -- The head: how fast it turns, and how suddenly that changes.
            if was then
                local q=M.qmul(w.Head.q,M.inv(was.Head.q));if q[4]<0 then q={-q[1],-q[2],-q[3],-q[4]} end
                local spin={math.deg(2*q[1])/dt,math.deg(2*q[2])/dt,math.deg(2*q[3])/dt}
                got.turn=math.max(got.turn or 0,len(spin))
                if got.spin then local j=len(sub(spin,got.spin));if j>(got.jerk or 0) then got.jerk,got.at=j,i*dt end end
                got.spin=spin
                local move=M.mul(sub(w.Head.p,was.Head.p),1/dt);got.head=math.max(got.head or 0,len(move))
                if got.move then got.kick=math.max(got.kick or 0,len(sub(move,got.move))) end
                got.move=move
            end
            was=w
            local done=s[({knee="k",stand="s",spread="x"})[to] or "k"]
            if not got.time and (to=="seated" and total<=0 or to~="seated" and done>=1) then got.time=i*dt end
            if out and i%math.floor(hz*.0667+.5)==0 then
                local line={}
                for _,n in ipairs({"Head","Neck0","Spine4","Spine0","Pelvis","L_Thigh","L_Calf","L_Foot","R_Thigh","R_Calf","R_Foot","L_UpperArm","L_Forearm","L_Hand","R_UpperArm","R_Forearm","R_Hand"}) do line[#line+1]=string.format("%.4f,%.4f,%.4f",table.unpack(w[n].p)) end
                out:write(table.concat(line," "),"\n")
            end
        end
        got.half=half
        print(string.format("%-18s there after %.2f s, nothing under him %.2f s, widest %.2f m, boot %.1f m/s, hips %.1f; head turns %.0f deg/s, jerks %.0f at %.2f s, moves %.1f m/s, kicks %.2f; halved %d",got.name,got.time or -1,got.air,got.wide,got.fast,got.hips,got.turn,got.jerk or 0,got.at or 0,got.head,got.kick or 0,got.half))
        return got
    end
    local ways={{"seated","knee",.60},{"knee","stand",.80},{"stand","knee",.80},{"seated","stand",.80},{"stand","seated",.74},{"knee","seated",.60},{"spread","stand",1.2},{"spread","knee",1.05},{"stand","spread",.55},{"stand","seated",.75,true},{"spread","seated",.55}}
    for _,hz in ipairs(who=="tall" and {30,60,120} or {60}) do for _,e in ipairs(ways) do
        local got=change(e[1],e[2],hz,e[4])
        local what=who.." rider, "..got.name.." at "..hz.." Hz"
        assert(got.time and got.time<=e[3],what..": takes too long")
        -- One foot, or the knee, carries him: he does not float from place to place.
        assert(got.air<=(e[4] and .20 or .04),what..": nothing under him for "..got.air.." s")
        assert(got.wide<.50,what..": a leg swings out "..got.wide.." m")
        assert(got.fast<9 and got.hips<3,what..": a limb flicks")
        if e[1]=="spread" then assert(got.kick*hz<45 and got.jerk*hz<7000,what..": the head is jolted") end
        assert(got.half==0,what..": out of reach on the way")
    end end
    -- Changed his mind halfway: from where he is, without a jump.
    for _,first in ipairs({"knee","stand","spread"}) do for _,next in ipairs({"knee","stand","spread"}) do for _,after in ipairs({.1,.25,.4,.55}) do
        local s,life,was,most=M.new_state(),M.new_life(),nil,0
        for i=1,240 do
            local at=(i-1)/60
            s=M.step(s,1/60,true,true,60,0,math.abs(at-1.2)<.001 and first or math.abs(at-1.2-after)<.009 and next or nil,ready,true)
            local w=s.k+s.s+s.x>0 and solve(s,life,1/60,60).world or ref
            if was then for _,n in ipairs({"L_Foot","R_Foot","L_Calf","R_Calf","Pelvis","Head"}) do most=math.max(most,len(sub(w[n].p,was[n].p))*60) end end
            was=w
        end
        assert(most<13,who.." rider jumps when "..next.." is pressed "..after.." s after "..first..": "..most.." m/s")
    end end end
end
ride("tall",r,ref,rear,hands)
-- A shorter body on the same bike.
local small={}
for n,f in pairs(ref) do small[n]={p=M.mul(f.p,.94),q=f.q} end
ride("short",assert(M.prepare(small)),small,rear,{L=small.L_Hand,R=small.R_Hand})
if out then out:close() end
print("PASS: from pose to pose with a foot under him, and changing his mind on the way")
