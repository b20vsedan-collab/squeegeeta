# Local CR-X V20 pack migration. Keep the model data outside Git.
function Install-SqCrxV20([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v20'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '236F9DE1A20086FB559E4AD7ADA7E4B34735F1AD2D680155F47D5C05FA783A32'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '82EB20F3F7AC716748F397CD31951D7F6D0C965EC7DDA69A64E906590E377FB4'
    }
    $new = @{
        'own-cars.txt' = '03426BCE665BEDCAD68E63D2D3F394063A8C996790C30026BFC2ABA80D2955E9'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'E386D5574CDBE6F309C7A755548F2BBE8A4EE5182B027DEEC06A4CD92C795B7B'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V20 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v20-' + [guid]::NewGuid())
    [void][IO.Directory]::CreateDirectory($temp)
    try {
        foreach ($file in $new.Keys) { [IO.File]::Copy((Join-Path $Source $file),(Join-Path $temp $file)) }
        Confirm-SqCrxPack $temp $new
        if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
        [IO.Directory]::Move($live,$backup)
        try { [IO.Directory]::Move($temp,$live) }
        catch { [IO.Directory]::Move($backup,$live); throw }
    } finally {
        if ([IO.Directory]::Exists($temp)) {
            foreach ($file in $new.Keys) { [IO.File]::Delete((Join-Path $temp $file)) }
            [IO.Directory]::Delete($temp)
        }
    }
}

function Update-SqCrxV20Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V20\pack20'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV20 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq '03426BCE665BEDCAD68E63D2D3F394063A8C996790C30026BFC2ABA80D2955E9') {
        return 'E386D5574CDBE6F309C7A755548F2BBE8A4EE5182B027DEEC06A4CD92C795B7B'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V20 upgrade pending. Check for a running game or an existing V20 backup.' }
    return $Expected
}
function Set-SqCrxRuntime20([string]$Stage,[string[]]$Cars,[bool]$Vise) {
    $file = Join-Path $Stage 'bin\scripts\squeegta_crx20.luau'
    $list = Join-Path (Get-SqOwnFolder $Stage) 'own-cars.txt'
    if ($Vise -and 'blista2=own.crx91' -in $Cars -and (Test-Path -LiteralPath $list) -and
        (Get-FileHash -LiteralPath $list).Hash -eq '03426BCE665BEDCAD68E63D2D3F394063A8C996790C30026BFC2ABA80D2955E9') {
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
        $src = @'
-- Installed only for the V20 CR-X replacement. All pose writes expire automatically.
local function call(n,s,...)
    local ok,a,b,c=pcall(vise.native.call,n,s,...)
    if ok then return a,b,c end
end
local function valid(h) return type(h)=="string" and vise.native.handle_valid(h) end
local function log(s) vise.log("[crx20] "..s) end
local car,driver,last,pose,elapsed
local follow
local function impact(v,dt)
    local h=call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH","h->f32",v)
    local x,y,z=call("ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",v,0)
    if type(h)~="number" or type(z)~="number" or h<0 or h>1 then last=nil return end
    if follow and elapsed>=follow then
        log(string.format("engine delayed %.3f",h))
        follow=nil
    end
    local window,block=0,0
    if last and dt>0 and dt<0.15 then
        local planar=math.sqrt((x-last.x)^2+(y-last.y)^2)
        local vertical=math.abs(z-last.z)
        local loss=last.h-h
        block=math.max(0,(last.block or 0)-dt)
        if planar>=2.3 or math.max(math.abs(z),math.abs(last.z))>=3.5 then block=.30 end
        if planar<2.3 and math.abs(last.z)<3.5 and math.abs(z)<3.5 and x*x+y*y>1 then
            window=math.max(0,last.window-dt)
            -- V16 recorded a 42.2% loss with planar delta 1.20 and vertical delta 0.04.
            if vertical>=0.025 then window=0.18 end
            if planar<=1.65 and loss>=0.20 and vertical>=0.015 then window=0.18 end
        end
        if loss>0.025 then
            follow=elapsed+.25
            local corrected=false
            if window>0 and last.h>0.15 and block==0 then
                corrected=pcall(vise.native.call,"VEHICLE::SET_VEHICLE_ENGINE_HEALTH","h,f32->",v,last.h)
            end
            log(string.format("engine %.3f -> %.3f planar %.2f vertical %.2f correction %s",last.h,h,planar,vertical,tostring(corrected)))
            if corrected then
                h=call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH","h->f32",v) or h
                log(string.format("engine readback %.3f",h))
            end
        end
    end
    last={x=x,y=y,z=z,h=h,window=window,block=block}
end
local function seat(p,v,dt)
    if not vise.anim or not vise.anim.pose or elapsed<0.65 then return end
    local a,b,c=call("PED::GET_PED_BONE_COORDS","h,i32,v3->v3",p,21030,0,0,0)
    if not c then return end
    local x,y,z=call("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",v,a,b,c)
    if not z or math.abs(x)>.62 or math.abs(y)>.65 or z<.3 or z>1.25 then return end
    if not pose then
        if z<.605 then return end
        local buf=buffer.fromstring(p)
        local bones={0}
        if type(vise.joaat)=="function" then
            for _,name in ipairs({"SKEL_ROOT","SKEL_Pelvis"}) do
                local hash=vise.joaat(name)
                if type(hash)=="number" then
                    local idx=call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME","h,u32->i32",p,hash%4294967296)
                    if type(idx)=="number" and idx>0 and idx~=bones[#bones] then table.insert(bones,idx) end
                end
            end
        end
        local function word(i) return string.format("%08x",buffer.readu32(buf,i)) end
        pose={bones=bones,ids={"0x"..word(4)..word(0),"0x"..word(12)..word(8),"0x"..word(0),"0x"..word(8)},i=1,drop=0}
        log(string.format("head height %.3f",z))
    end
    local t=pose
    if t.i>4*#t.bones or (t.wait and elapsed<t.wait) then return end
    if not t.start then t.start=z t.time=elapsed t.goal=math.min(.18,math.max(.04,z-.585)) end
    t.drop=math.min(t.goal,t.drop+dt*.4)
    local ok,yes=pcall(vise.anim.pose.set,t.ids[(t.i-1)%4+1],t.bones[math.ceil(t.i/4)],{pos={0,0,-t.drop,x=0,y=0,z=-t.drop},additive=true,ttl=240})
    if ok and yes and elapsed-t.time<.8 then return end
    if ok and yes and z<t.start-.025 then
        if not t.confirmed then log(string.format("head after pose %.3f",z)) t.confirmed=true end
        return
    end
    if t.confirmed and ok and yes then return end
    t.i=t.i+1 t.start=nil t.drop=0 t.wait=elapsed+.32
    if t.i>4*#t.bones then log("no confirmed pose adjustment across "..#t.bones.." bones") end
end
vise.on_tick(function(dt)
    local p=call("PLAYER::PLAYER_PED_ID","->h")
    local v=valid(p) and call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",p,false)
    if not valid(v) then car=nil return end
    if v~=car or p~=driver then
        local id=call("ENTITY::GET_ENTITY_MODEL","h->u64",v)
        if type(id)~="string" or string.upper(id):gsub("^0X","")~="2C2AED8CDC208C27" then car=nil return end
        car,driver,last,pose,elapsed=v,p,nil,nil,0
        follow=nil
        log("active")
    end
    elapsed=elapsed+dt
    impact(v,dt)
    seat(p,v,dt)
end)
log("ready")
'@
        [IO.File]::WriteAllText($file,$src)
    } elseif (Test-Path -LiteralPath $file) {
        Remove-Item -LiteralPath $file -Force
    }
}