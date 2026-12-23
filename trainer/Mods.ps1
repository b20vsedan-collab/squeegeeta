$script:packages=[ordered]@{
    Living=@('pictoe/vice-living','^ViceLiving(?:[-_.]v?[\d.]+)?\.zip$','ViceLiving')
    Cars=@('affifuddin-hazam/persistent-cars','^PersistentCars.*\.zip$','PersistentCars')
    Weather=@('kGierek/dynamic-weather-seasons','^(?:DynamicWeatherSeasons\.asi|.*\.zip)$','DynamicWeatherSeasons')
    Camera=@('crxhvrd/simplecameraVI','','SimpleCamera')
    Zombies=@('ssyst3mfr/leonida-undead','^LeonidaUndead.*\.zip$','ZombieMode')
    VISE=@('letilav0/VISE','^VISE-Runner-Bundle-.*-windows-x64\.zip$','vise_core')
}
$script:cameraRevision='eff001642730be63197f6c2136c72f4f2671569b'
function Get-ModRelease($id) {
    $repo=$script:packages[$id][0]
    $release=Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{'User-Agent'='SqueegeetaTrainer'} -TimeoutSec 30
    $assets=@($release.assets | Where-Object { $_.name -match $script:packages[$id][1] })
    if ($id -eq 'Weather' -and $assets.Count -gt 1) { $assets=@($assets|Where-Object name -eq 'DynamicWeatherSeasons.asi') }
    if ($assets.Count -ne 1) { throw "No unique Windows download for $repo at $($release.tag_name)" }
    $asset=$assets[0]
    if (!$asset.browser_download_url.StartsWith("https://github.com/$repo/releases/download/",[StringComparison]::OrdinalIgnoreCase) -or $asset.digest -notmatch '^sha256:[0-9a-f]{64}$' -or $asset.size -gt 1GB) { throw "Unexpected URL, size or missing release digest for $repo" }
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
            if ($name -match '\.(ps1|psm1|cmd|bat|vbs|js|wsf|lnk|msi|reg|exe)$') { continue }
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
    & git clone --quiet --no-checkout "https://github.com/$repo.git" $src
    if ($LASTEXITCODE) { throw 'Camera source download failed' }
    & git -C $src checkout --quiet --detach $script:cameraRevision
    if ($LASTEXITCODE -or (git -C $src rev-parse HEAD) -ne $script:cameraRevision) { throw 'Camera source revision mismatch' }
    $file="$src\src\menu.cpp"
    $code=[IO.File]::ReadAllText($file)
    $combo='input::padDown(0x0200) && input::padPressed(0x0008)'
    if (!$code.Contains($combo)) { throw 'Unknown camera input mapping' }
    [IO.File]::WriteAllText($file,$code.Replace($combo,$combo.Replace('0200','0100')).Replace('RB + D-pad Right','LB + D-pad Right'))
    & "$PSScriptRoot\BuildCamera.cmd" $src > "$stage\camera-build.log" 2>&1
    if ($LASTEXITCODE -or !(Test-Path "$src\build\SimpleCamera.asi")) { throw "Camera build failed. See $stage\camera-build.log" }
    Copy-Item "$src\build\SimpleCamera.asi" "$stage\payload"
}
function Get-ModPackage($root,$id,$refresh) {
    $cache="$root\packages\$id"
    $record=Read-ObjectFile "$cache\installed.json"
    if (!$refresh -and $record.folder -and (Test-Path "$cache\$($record.folder)\payload")) { return $record }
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
    if ($record.digest -eq $digest -and (Test-Path "$cache\$($record.folder)\payload")) { return $record }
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
    return @{version=$version;folder=$folder;digest=$digest}
}
function Copy-ModTree($from,$to,$filter) {
    if (!(Test-Path -LiteralPath $from)) { return }
    foreach ($file in Get-ChildItem -LiteralPath $from -File -Recurse) {
        $rel=$file.FullName.Substring($from.Length+1)
        if ($rel -notmatch $filter -or $rel -match '\.(exe|cmd|ps1|bat|vbs|lnk|msi)$') { continue }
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
    if (Get-Process larp -ErrorAction SilentlyContinue) { throw 'Close the game before changing mods.' }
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
