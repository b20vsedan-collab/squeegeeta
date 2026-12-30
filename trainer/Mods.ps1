$script:packages=[ordered]@{
    Living=@('pictoe/vice-living','^ViceLiving(?:[-_.]v?[\d.]+)?\.zip$','ViceLiving')
    Cars=@('affifuddin-hazam/persistent-cars','^PersistentCars.*\.zip$','PersistentCars')
    Weather=@('kGierek/dynamic-weather-seasons','^(?:DynamicWeatherSeasons\.asi|.*\.zip)$','DynamicWeatherSeasons')
    Camera=@('crxhvrd/simplecameraVI','','SimpleCamera')
    Zombies=@('ssyst3mfr/leonida-undead','^LeonidaUndead.*\.zip$','ZombieMode')
    VISE=@('letilav0/VISE','^VISE-Runner-Bundle-.*-windows-x64\.zip$','vise_core')
}
$script:cameraRevision='eff001642730be63197f6c2136c72f4f2671569b'
# (12-23) The only programs a mod may bring: Vice Living's phone host, which draws its phone apps (its README: without
# it "an app stays dark"; plugins\ViceLivingLink.asi starts it). Every other script and program in a mod's archive is
# never unpacked nor copied; the archive itself is checked against its release's SHA-256 first.
$script:allowedPrograms=@('ViceLiving\phone\ViceLivingPhone.exe')
# A package unpacked under older rules is unpacked again once (2: Vice Living's phone host; 3: its pages' .js files).
$script:packageLayout=3
function Test-AllowedProgram([string]$rel) {
    foreach ($a in $script:allowedPrograms) { if ($rel.EndsWith($a,[StringComparison]::OrdinalIgnoreCase)) { return $true } }
    return $false
}
function Get-ModRelease($id) {
    $repo=$script:packages[$id][0]
    # (A package with a tag and a checksum of its own stays at that release.)
    $tag=$script:packages[$id][3]
    $release=Invoke-RestMethod "https://api.github.com/repos/$repo/releases/$(if ($tag) { "tags/$tag" } else { 'latest' })" -Headers @{'User-Agent'='SqueegeetaTrainer'} -TimeoutSec 30
    $assets=@($release.assets | Where-Object { $_.name -match $script:packages[$id][1] })
    if ($id -eq 'Weather' -and $assets.Count -gt 1) { $assets=@($assets|Where-Object name -eq 'DynamicWeatherSeasons.asi') }
    if ($assets.Count -ne 1) { throw "No unique Windows download for $repo at $($release.tag_name)" }
    $asset=$assets[0]
    if (!$asset.browser_download_url.StartsWith("https://github.com/$repo/releases/download/",[StringComparison]::OrdinalIgnoreCase) -or $asset.digest -notmatch '^sha256:[0-9a-f]{64}$' -or $asset.size -gt 1GB) { throw "Unexpected URL, size or missing release digest for $repo" }
    if ($tag -and $asset.digest -ne "sha256:$($script:packages[$id][4])") { throw "$repo $tag is not the file this launcher knows." }
    return $asset
}
function Expand-ModZip($file,$to) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip=[IO.Compression.ZipFile]::OpenRead($file)
    try {
        $total=0L
        foreach ($item in $zip.Entries) {
            $name=$item.FullName.Replace('/','\')
            $total+=$item.Length
            if ($total -gt 3GB -or $name -match '(^\\|:|(?:^|\\)\.\.?(?:\\|$))') { throw 'Unsafe archive entry' }
            if ($name.EndsWith('\')) { continue }
            # (12-23) Scripts and programs are never unpacked: Deploy-Mod copies none of them (Copy-ModTree skips them),
            # and a mod's own install.ps1 on disk is what antivirus quarantined mid-unpack (Bitdefender,
            # CMD:Heur...Pantera, on Vice Living's), failing the whole setup with "access denied".
            # (Not .js: mods' web pages need theirs, e.g. Vice Living's phone apps read phone\sdk\vl-phone.js; 12-23 a
            # skipped .js left every app blank. Only what Windows itself runs is left out.)
            if ($name -match '\.(ps1|psm1|cmd|bat|vbs|wsf|lnk|msi|reg|exe)$' -and !(Test-AllowedProgram $name)) { continue }
            $dest=[IO.Path]::GetFullPath("$to\$name")
            if (!$dest.StartsWith("$to\",[StringComparison]::OrdinalIgnoreCase)) { throw 'Archive path outside staging' }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
            try { [IO.Compression.ZipFileExtensions]::ExtractToFile($item,$dest) }
            catch [UnauthorizedAccessException], [IO.IOException] {
                throw "Your antivirus blocked $([IO.Path]::GetFileName($dest)) while unpacking (check its quarantine). Add an exception for $(Split-Path (Split-Path $to)) or restore the file, then Play again."
            }
        }
    } finally { $zip.Dispose() }
}
function Build-Camera($stage) {
    $repo=$script:packages.Camera[0]
    $src="$stage\source"
    if (!(Get-Command git -ErrorAction SilentlyContinue)) { throw 'Simple Camera is built from source and needs Git: Check my PC > Install missing software.' }
    # (12-23) Native tools write progress and warnings to stderr, which Windows PowerShell 5.1 turns into a terminating
    # error under ErrorActionPreference Stop: each step is judged by its exit code instead.
    $eap=$ErrorActionPreference; $ErrorActionPreference='Continue'
    try {
        & git clone --quiet --no-checkout "https://github.com/$repo.git" $src 2>$null
        if ($LASTEXITCODE) { throw 'Camera source download failed (offline, or GitHub unreachable).' }
        & git -C $src checkout --quiet --detach $script:cameraRevision 2>$null
        if ($LASTEXITCODE -or (& git -C $src rev-parse HEAD 2>$null) -ne $script:cameraRevision) { throw 'Camera source revision mismatch' }
    } finally { $ErrorActionPreference=$eap }
    $file="$src\src\menu.cpp"
    $code=[IO.File]::ReadAllText($file)
    $combo='input::padDown(0x0200) && input::padPressed(0x0008)'
    if (!$code.Contains($combo)) { throw 'Unknown camera input mapping' }
    [IO.File]::WriteAllText($file,$code.Replace($combo,$combo.Replace('0200','0100')).Replace('RB + D-pad Right','LB + D-pad Right'))
    # Built through cmd.exe with its own redirection, so the compiler's output reaches the log and not PowerShell.
    & cmd.exe /d /c "`"$PSScriptRoot\BuildCamera.cmd`" `"$src`" > `"$stage\camera-build.log`" 2>&1"
    $code=$LASTEXITCODE
    if ($code -in 2,3) { throw 'Simple Camera is built from source and needs Microsoft''s C++ build tools: Check my PC > Install missing software, then Install / update enabled.' }
    if ($code -or !(Test-Path "$src\build\SimpleCamera.asi")) { throw "Camera build failed (code $code). See $stage\camera-build.log" }
    Copy-Item "$src\build\SimpleCamera.asi" "$stage\payload"
}
function Get-ModPackage($root,$id,$refresh) {
    $cache="$root\packages\$id"
    $record=Read-ObjectFile "$cache\installed.json"
    $current=$record.folder -and [int]$record.layout -eq $script:packageLayout -and (Test-Path "$cache\$($record.folder)\payload")
    if (!$refresh -and $current) { return $record }
    $folder=[guid]::NewGuid().ToString()
    $stage="$cache\$folder"
    $payload="$stage\payload"
    if ($id -eq 'Camera') {
        $version=$script:cameraRevision.Substring(0,9)
        $digest=$script:cameraRevision
    } else {
        $asset=Get-ModRelease $id
        $version=$asset.browser_download_url.Split('/')[-2]
        $digest=$asset.digest.Substring(7)
    }
    if ($record.digest -eq $digest -and $current) { return $record }
    [void][IO.Directory]::CreateDirectory($payload)
    if ($id -eq 'Camera') { Build-Camera $stage }
    else {
        $file="$stage\release.bin"
        Invoke-WebRequest $asset.browser_download_url -UseBasicParsing -OutFile $file -TimeoutSec 300
        if ((Get-Item $file).Length -ne $asset.size -or (Get-FileHash $file).Hash -ne $digest) { throw "$id SHA-256 mismatch" }
        if ($asset.name -match '\.asi$') { Copy-Item $file "$payload\DynamicWeatherSeasons.asi" }
        else { Expand-ModZip $file $payload }
        Remove-Item -LiteralPath $file
    }
    return @{version=$version;folder=$folder;digest=$digest;layout=$script:packageLayout}
}
function Copy-ModTree($from,$to,$filter) {
    if (!(Test-Path -LiteralPath $from)) { return }
    foreach ($file in Get-ChildItem -LiteralPath $from -File -Recurse) {
        $rel=$file.FullName.Substring($from.Length+1)
        if ($rel -notmatch $filter) { continue }
        if ($rel -match '\.(exe|cmd|ps1|bat|vbs|lnk|msi)$' -and !($rel -match '\.exe$' -and (Test-AllowedProgram "$(Split-Path -Leaf $to)\$rel"))) { continue }
        $dest="$to\$rel"
        if ((Test-Path -LiteralPath $dest) -and $rel -match '\.(ini|json|db|sqlite|sav|dat|season)$|zones\.txt$') { continue }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        Copy-Item -LiteralPath $file.FullName -Destination $dest -Force
    }
}
function Deploy-Mod($root,$id,$record) {
    $cache="$root\packages\$id"
    $payload="$cache\$($record.folder)\payload"
    $name=$script:packages[$id][2]
    $leaf=if ($id -eq 'VISE') {'vise_core.dll'} else {"$name.asi"}
    $files=@(Get-ChildItem $payload -Recurse -File -Filter $leaf)
    if ($files.Count -ne 1) { throw "$id archive must contain one $leaf" }
    $base=$files[0].DirectoryName
    $mods="$root\mods"
    $bin="$root\livingbin"
    if ($id -eq 'VISE') {
        if (!(Test-Path "$base\xinput1_4.dll") -or !(Test-Path "$base\plugins\vise-luau.asi")) { throw 'VISE runtime layout changed' }
        Copy-ModTree $base $bin '^(xinput1_4\.dll|vise_core\.dll|vise\.ini|profiles\\.*|plugins\\vise-(luau|vfs|textures)\.asi|scripts\\(lib|stdlib)\\.*)$'
    } else {
        if ($id -eq 'Zombies') {
            $mods="$root\undead\mods"
            if (!(Test-Path "$base\ViceHook.dll") -or !(Test-Path "$base\ZombieMode\zones.txt")) { throw 'Missing zombie runtime or zones' }
            Copy-ModTree $base $mods '^(ViceHook\.dll|ZombieMode\.ini)$'
        }
        if ($id -eq 'Living') {
            $parent=Split-Path $base
            foreach ($part in 'plugins','scripts') { Copy-ModTree "$parent\$part" "$bin\$part" '.*' }
        }
        if ($id -in 'Living','Cars','Zombies' -and !(Test-Path "$base\$name")) { throw "Missing $name data" }
        Copy-ModTree "$base\$name" "$mods\$name" '.*'
        [void][IO.Directory]::CreateDirectory($mods)
        Copy-Item -LiteralPath $files[0].FullName -Destination "$mods\$leaf" -Force
    }
    Write-ProfileText "$cache\installed.json" ($record|ConvertTo-Json)
}
function Sync-Mods($root,$prefs,$refresh,$report) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before changing mods.' }
    $ProgressPreference='SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $ids=if ($prefs.Zombies) { 'Zombies' } else { 'VISE','Living','Cars','Weather','Camera' }
    foreach ($id in $ids) {
        $on=if ($id -eq 'VISE') { $prefs.Living } else { $prefs[$id] }
        $asi="$root\mods\$($script:packages[$id][2]).asi"
        $cache="$root\packages\$id"
        if (!$on) {
            if ($id -ne 'VISE' -and (Test-Path $asi) -and (Test-Path "$cache\installed.json")) {
                Move-Item -LiteralPath $asi -Destination "$cache\disabled.asi" -Force
            }
            continue
        }
        & $report "Preparing $id..."
        try {
            $old=Read-ObjectFile "$cache\installed.json"
            $record=Get-ModPackage $root $id $refresh
            $check=switch ($id) {
                'VISE' {"$root\livingbin\vise_core.dll"}
                'Zombies' {"$root\undead\mods\ZombieMode.asi"}
                default { $asi }
            }
            if (!$old.folder -and (Test-Path $check)) { throw 'Unmanaged installation detected' }
            if ($old.folder -ne $record.folder -or !(Test-Path $check)) { Deploy-Mod $root $id $record }
        } catch { throw "$id - $($_.Exception.Message)" }
    }
}

# (12-23, user: an uninstall button, to test the setup as on a new PC) Every mod this launcher installs taken out:
# the five mods' .asi and data folders, VISE and the files Vice Living put beside it (livingbin's plugins\ and
# scripts\), Leonida Undead's mods, and every downloaded package. Saves, the Trainer's settings and the ViceMenu
# trainer (mods\ViceHook.dll and its scripts) stay. What a mod keeps of the player's (homes, garages, seasons) is
# moved to backups\mods-<time>, not deleted; downloads are deleted (fetched again). Returns the backup folder.
function Remove-Mods($root) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before removing mods.' }
    $backup="$root\backups\mods-$(Get-Date -Format yyyyMMdd-HHmmss)"
    $moved=0
    $keep={
        param($path)
        if (!(Test-Path -LiteralPath $path)) { return }
        $rel=$path.Substring($root.Length+1)
        $to="$backup\$rel"
        New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
        Move-Item -LiteralPath $path -Destination $to -Force
        $script:removedCount++
    }
    $script:removedCount=0
    foreach ($id in $script:packages.Keys) {
        if ($id -eq 'VISE') { continue }
        $name=$script:packages[$id][2]
        $mods=if ($id -eq 'Zombies') { "$root\undead\mods" } else { "$root\mods" }
        & $keep "$mods\$name.asi"
        & $keep "$mods\$name"
    }
    & $keep "$root\undead\mods"
    if (Test-Path -LiteralPath "$root\mods\ViceMenu.story.ini") { Move-Item -LiteralPath "$root\mods\ViceMenu.story.ini" -Destination "$root\mods\ViceMenu.ini" -Force }
    foreach ($item in 'vise_core.dll','xinput1_4.dll','vise.ini','profiles','plugins','scripts') { & $keep "$root\livingbin\$item" }
    if (Test-Path -LiteralPath "$root\packages") { Remove-Item -LiteralPath "$root\packages" -Recurse -Force }
    if (Test-Path -LiteralPath "$root\mod-error.txt") { Remove-Item -LiteralPath "$root\mod-error.txt" -Force }
    return [pscustomobject]@{ Backup=$(if ($script:removedCount) { $backup } else { '' }); Count=$script:removedCount }
}
