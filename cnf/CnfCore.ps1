<#
CNF Mods: what the window (CnfMods.ps1) does to CNF 2.0. No window here; Windows PowerShell 5.1.

  <app>\data\settings.json     what is on, and where CNF and SqueeGTA are
  <app>\data\library\<Id>\     each installed mod: bin\ goes over CNF's bin folder while it is on; keep\ too, but only files that are not there
                               yet (settings a player changes, records); mod.json: its version
  <app>\data\placed.json       which files in CNF's bin are ours. Only those are ever taken away.
  <app>\data\save backups\     CNF's saves, copied before each change when they are new
  <cnf>\cars\                  the replacement cars: the game's two archives under a second name (hard links, no space) and their data

cnf.exe and the game's files are never written to. With everything off CNF is as it was downloaded.
#>
Set-StrictMode -Off
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$script:cmApp = $PSScriptRoot
$script:cmData = Join-Path $PSScriptRoot 'data'
$script:cmRepo = 'b20vsedan-collab/squeegeeta'
$script:cmAppFiles = [ordered]@{ 'CnfMods.ps1' = 'cnf/CnfMods.ps1'; 'CnfCore.ps1' = 'cnf/CnfCore.ps1'; 'CNF Mods.cmd' = 'cnf/CNF Mods.cmd'; 'squeegta-cnf.dll' = 'cnf/squeegta-cnf.dll'; 'LauncherTheme.ps1' = 'scripts/LauncherTheme.ps1' }

# The mods this knows. Needs: what else goes in with it. From: where a new version comes from.
$script:cmMods = [ordered]@{
    Loader = @{ Name = 'Mod loader'; Hidden = $true; Text = 'cnf-loader, which lets CNF load mods. In whenever anything is on.'; From = 'github'; Repo = 'scarlettdoppler/cnf-loader'; Asset = '^avrt\.dll$' }
    Vise = @{ Name = 'VISE'; Text = 'The base the script mods run on. On by itself it does nothing you can see.'; From = 'github'; Repo = 'letilav0/VISE'; Asset = '^VISE-Runner-Bundle-[\d.]+-windows-x64\.zip$' }
    Homestead = @{ Name = 'Homestead'; Text = 'Buy, build and furnish homes. H on foot opens it, or hold View on a pad. Save by hand after buying.'; From = 'gtahub'; Repo = 'seven/homestead'; Asset = '^Homestead-[\d.]+\.zip$' }
    BetterGps = @{ Name = 'Better GPS'; Text = 'Arrows on the road, shorter routes and minimap zoom. Home opens its settings.'; From = 'github'; Repo = 'Alexr03/x3GPS'; Asset = '^x3GPS-v[\d.]+\.zip$' }
    TrueKeys = @{ Name = 'Truekeys'; Text = 'Real keyboard and mouse controls and key pictures, with your own keys from SqueeGTA. F11 frees the mouse for CNF''s menu.'; From = 'github'; Repo = 'FiveNine/truekeys'; Asset = '^(avrt\.dll|truekeys-[\d.]+-windows\.zip)$' }
    RealStuntz = @{ Name = 'RealStuntz'; Needs = @('Vise'); Text = 'Your wheelies and stunts, the newest from the Alpha branch.'; From = 'repo'; Branch = 'alpha'; Path = 'scripts/mods/realstuntz'
        Files = [ordered]@{ 'realstuntz.luau' = 'scripts\realstuntz.luau'; 'realstuntz_balance.luau' = 'scripts\lib\realstuntz_balance.luau'; 'realstuntz_easy.luau' = 'scripts\lib\realstuntz_easy.luau'; 'realstuntz_fov.asi' = 'plugins\realstuntz_fov.asi' } }
    Dashboard = @{ Name = 'Dashboard'; Needs = @('Vise'); Text = 'Speed, revs, fuel and warning lights on screen while you drive. \ moves it around.'; From = 'repo'; Branch = 'rtx3080-baseline'; Path = 'scripts/dashboard'
        Files = [ordered]@{ 'painel_carro.luau' = 'scripts\painel_carro.luau'; 'painel_carro/atlas_base.png' = 'scripts\painel_carro\atlas_base.png'; 'painel_carro/atlas_classico.png' = 'scripts\painel_carro\atlas_classico.png'
            'painel_carro/atlas_esportivo.png' = 'scripts\painel_carro\atlas_esportivo.png'; 'painel_carro/atlas_seda.png' = 'scripts\painel_carro\atlas_seda.png'; 'painel_carro/atlas_utilitario.png' = 'scripts\painel_carro\atlas_utilitario.png'
            'painel_carro/fivela.wav' = 'scripts\painel_carro\fivela.wav'; 'painel_carro/taque.wav' = 'scripts\painel_carro\taque.wav'; 'painel_carro/tique.wav' = 'scripts\painel_carro\tique.wav'; 'painel_carro/tranca.wav' = 'scripts\painel_carro\tranca.wav' } }
    Spotify = @{ Name = 'Spotify'; Needs = @('Vise'); Text = 'Spotify on the in-game phone (or F8) and on the radio wheel. Taken from SqueeGTA.'; From = 'squeegta' }
}
# What players say about other mods in CNF 2.0 (cnf-loader's own list, 2027-01): a file's name, and what to tell.
$script:cmKnown = @(
    @('^NativeFirstPerson', 'bad', 'ends the game on CNF'), @('^Valoria', 'bad', 'loads on CNF but stays off; cnf-weather is the one that works'),
    @('^(cnf-weather|FairRaces|jf-?pc|JF_?PC|VarIable|WorldSmith|Barber|BikeOutfit|Extended.?Trunk|ExtendedShops|Hair.?Control|Leonida|Mirror.?Styles|Parq|Persistent.?Makeup|Superhuman|VIronMan|cnf-interiors|ViceGarage)', 'good', 'known to work on CNF')
)

function Read-CmJson([string]$Path) { if (Test-Path -LiteralPath $Path) { try { return [IO.File]::ReadAllText($Path) | ConvertFrom-Json } catch { } } }
function Write-CmText([string]$Path, [string]$Text) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText("$Path.new", $Text, (New-Object Text.UTF8Encoding $false))
    if (Test-Path -LiteralPath $Path) { [IO.File]::Replace("$Path.new", $Path, [NullString]::Value) } else { [IO.File]::Move("$Path.new", $Path) }
}
function Get-CmSettings {
    $s = [ordered]@{ Cnf = ''; Squeegta = ''; All = $true; On = @(); Cars = @(); Touchpad = $true }
    $was = Read-CmJson "$script:cmData\settings.json"
    if ($was) { foreach ($k in @($s.Keys)) { if ($null -ne $was.$k) { $s[$k] = $was.$k } } }
    $s.On = @($s.On | Where-Object { $_ }); $s.Cars = @($s.Cars | Where-Object { $_ })
    $beside = Split-Path -Parent $script:cmApp
    if (-not (Test-CmCnf $s.Cnf)) { $s.Cnf = @("$beside\CNF", $beside, "$beside\cnf 2.0") | Where-Object { Test-CmCnf $_ } | Select-Object -First 1 }
    if (-not (Test-CmSqueegta $s.Squeegta)) { $s.Squeegta = @("$beside\Squeegeeta", "$beside\SqueeGTA") | Where-Object { Test-CmSqueegta $_ } | Select-Object -First 1 }
    return $s
}
function Save-CmSettings($s) { Write-CmText "$script:cmData\settings.json" ($s | ConvertTo-Json) }
function Test-CmCnf([string]$Dir) { [bool]$Dir -and (Test-Path -LiteralPath "$Dir\bin\cnf.exe") }
function Test-CmSqueegta([string]$Dir) { [bool]$Dir -and (Test-Path -LiteralPath "$Dir\squeegeeta-data\launcher\mods-session") }
function Test-CmRunning { [bool](Get-Process -Name cnf -ErrorAction SilentlyContinue) }
function Assert-CmClosed { if (Test-CmRunning) { throw 'CNF is running. Close the game first, then try again.' } }
function Get-CmStage($s) { "$($s.Squeegta)\squeegeeta-data\launcher\mods-session" }

function Copy-CmNewer([string]$From, [string]$To) {
    $a = Get-Item -LiteralPath $From; $b = Get-Item -LiteralPath $To -ErrorAction SilentlyContinue
    if ($b -and $a.Length -eq $b.Length -and $a.LastWriteTimeUtc -eq $b.LastWriteTimeUtc) { return }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    Copy-Item -LiteralPath $From -Destination $To -Force
}
function Get-CmFiles([string]$Dir) {
    if (-not (Test-Path -LiteralPath $Dir)) { return }
    $root = (Get-Item -LiteralPath $Dir).FullName
    foreach ($f in Get-ChildItem -LiteralPath $root -Recurse -File -Force) { [pscustomobject]@{ Rel = $f.FullName.Substring($root.Length + 1); Full = $f.FullName } }
}

# ---- installing ----

function Get-CmDownload([string]$Url, [string]$To, [string]$Sha, [scriptblock]$Say, [string]$What) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    $ask = [Net.HttpWebRequest]::Create($Url); $ask.UserAgent = 'cnf-mods'; $ask.Timeout = 30000; $ask.ReadWriteTimeout = 30000
    $answer = $ask.GetResponse()
    try {
        $in = $answer.GetResponseStream(); $out = [IO.File]::Create($To)
        try {
            $buffer = New-Object byte[] 1MB; $done = 0L; $told = -1
            while (($n = $in.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $out.Write($buffer, 0, $n); $done += $n
                if ($answer.ContentLength -gt 3MB) { $part = [int](10 * $done / $answer.ContentLength); if ($part -ne $told) { $told = $part; & $Say "Downloading $What... $($part * 10)%" } }
            }
        } finally { $out.Dispose(); $in.Dispose() }
    } finally { $answer.Close() }
    if ($Sha -and (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash -ne $Sha) { Remove-Item -LiteralPath $To -Force; throw "${What}: the download did not arrive whole. Try again." }
}
function Get-CmWeb([string]$Url) {
    $ask = [Net.HttpWebRequest]::Create($Url); $ask.UserAgent = 'cnf-mods'; $ask.Timeout = 15000
    $answer = $ask.GetResponse(); try { $r = New-Object IO.StreamReader($answer.GetResponseStream(), [Text.Encoding]::UTF8); $r.ReadToEnd() } finally { $answer.Close() }
}
# The newest version of a mod: @{ Version; Files = @(@{ Name; Url; Sha }) }
function Get-CmNewest([string]$Id) {
    $m = $script:cmMods[$Id]
    switch ($m.From) {
        'github' { $r = Get-CmWeb "https://api.github.com/repos/$($m.Repo)/releases/latest" | ConvertFrom-Json }
        'gtahub' { $r = @(Get-CmWeb "https://git.gtahub.st/api/v1/repos/$($m.Repo)/releases?limit=1" | ConvertFrom-Json)[0]; if ($r -is [array]) { $r = $r[0] } }
        'repo' {
            $c = @(Get-CmWeb "https://api.github.com/repos/$script:cmRepo/commits?sha=$($m.Branch)&path=$($m.Path)&per_page=1" | ConvertFrom-Json)[0]; if ($c -is [array]) { $c = $c[0] }
            return @{ Version = $c.sha.Substring(0, 8); Date = ([DateTime]$c.commit.committer.date).ToString('MMM d'); Files = @($m.Files.Keys | ForEach-Object { @{ Name = $_; Url = "https://raw.githubusercontent.com/$script:cmRepo/$($c.sha)/$($m.Path)/$_" } }) }
        }
        default { return }
    }
    $files = @($r.assets | Where-Object { $_.name -match $m.Asset } | ForEach-Object { @{ Name = $_.name; Url = $_.browser_download_url; Sha = $(if ($_.digest -match '^sha256:(\w{64})$') { $Matches[1] }) } })
    if (-not $files) { throw "$($m.Name): its newest release has no file this knows. Nothing was changed." }
    $sums = $r.assets | Where-Object name -eq 'SHA256SUMS.txt' | Select-Object -First 1
    if ($sums -and -not $files[0].Sha) { $text = Get-CmWeb $sums.browser_download_url; foreach ($f in $files) { if ($text -match "(?m)^(\w{64})\s+\*?$([regex]::Escape($f.Name))\s*$") { $f.Sha = $Matches[1] } } }
    return @{ Version = $r.tag_name.TrimStart('v'); Files = $files }
}
function Get-CmInstalled([string]$Id) { Read-CmJson "$script:cmData\library\$Id\mod.json" }

# Entries of a zip, as $Pick names them (a path below $To, or nothing to leave one out).
function Expand-CmZip([string]$Zip, [string]$To, [scriptblock]$Pick) {
    $root = [IO.Path]::GetFullPath($To).TrimEnd('\') + '\'; $n = 0
    $z = [IO.Compression.ZipFile]::OpenRead($Zip)
    try {
        foreach ($e in $z.Entries) {
            if (-not $e.Name) { continue }
            $rel = & $Pick $e.FullName.Replace('\', '/')
            if (-not $rel) { continue }
            $out = [IO.Path]::GetFullPath((Join-Path $root $rel.Replace('/', '\')))
            if (-not $out.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { throw 'The zip has a path that leaves its folder. Not installed.' }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($out))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $out, $true); $n++
        }
    } finally { $z.Dispose() }
    if (-not $n) { throw 'The zip has none of the files this looks for. Not installed.' }
}
# Truekeys' key pictures, which only its installer has inside it: a GFX movie, its length 4 bytes after the name.
function Get-CmMovie([string]$Exe) {
    $b = [IO.File]::ReadAllBytes($Exe); $text = [Text.Encoding]::GetEncoding(28591).GetString($b); $at = -1
    while (($at = $text.IndexOf('GFX', $at + 1, [StringComparison]::Ordinal)) -ge 0) {
        if ($at + 8 -gt $b.Length) { break }
        $n = [BitConverter]::ToUInt32($b, $at + 4)
        if ($b[$at + 3] -in 6..60 -and $n -gt 100000 -and $n -lt 20000000 -and $at + $n -le $b.Length) { $movie = New-Object byte[] $n; [Array]::Copy($b, $at, $movie, 0, $n); return , $movie }
    }
    throw 'Truekeys: its key pictures were not found in the new version.'
}

# Brings a mod into the library, new or newer. It is put together in a folder of its own and only then takes the old one's place.
function Install-CmMod($s, [string]$Id, [scriptblock]$Say) {
    $m = $script:cmMods[$Id]; $dir = "$script:cmData\library\$Id"; $new = "$dir.new"; $get = "$script:cmData\downloads\$Id"
    foreach ($d in $new, $get) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force } }
    [void][IO.Directory]::CreateDirectory("$new\bin")
    & $Say "Getting $($m.Name)..."
    $newest = Get-CmNewest $Id
    foreach ($f in $newest.Files) { $f.At = Join-Path $get $f.Name.Replace('/', '\'); Get-CmDownload $f.Url $f.At $f.Sha $Say $m.Name }
    $stage = $(if ($s.Squeegta) { Get-CmStage $s }); $version = $newest.Version; $shown = $version
    $keep = { param($from, $rel) if ($stage -and (Test-Path -LiteralPath $from)) { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName("$new\keep\$rel")); Copy-Item -LiteralPath $from -Destination "$new\keep\$rel" } }
    switch ($Id) {
        'Loader' { Copy-Item -LiteralPath $newest.Files[0].At -Destination "$new\bin\avrt.dll" }
        'Vise' {
            # Without its trainer menu, its keyboard setup and its file overrides, as in SqueeGTA. ViceHook.dll is for Better GPS.
            Expand-CmZip $newest.Files[0].At "$new\bin" { param($n) $r = $n -replace '^VISE-Runner-Bundle[^/]*/', ''
                if ($r -match '^(xinput1_4\.dll|vise_core\.dll|ViceHook\.dll|vise-bundle\.json|profiles/.+|plugins/vise-(luau|textures)\.asi|scripts/(lib|stdlib)/.+)$') { $r } }
        }
        'Homestead' {
            Expand-CmZip $newest.Files[0].At "$new\bin\mods" { param($n) if ($n -match '^(homestead\.dll|Homestead/.+)$') { $n } }
            # CNF does not tell mods where its saves are, so Homestead keeps what you own in its own folder. SqueeGTA's is copied once.
            if ($stage) { foreach ($f in Get-ChildItem -LiteralPath "$($s.Squeegta)\squeegeeta-data\larp\data" -Filter 'homestead-*.tsv' -File -ErrorAction SilentlyContinue) { & $keep $f.FullName "mods\Homestead\$($f.Name)" } }
        }
        'BetterGps' { Expand-CmZip $newest.Files[0].At "$new\bin\mods" { param($n) if ($n -match '(^|/)x3GPS\.dll$') { 'x3GPS.dll' } }; & $keep "$stage\bin\mods\x3gps.ini" 'mods\x3gps.ini' }
        'TrueKeys' {
            $dll = $newest.Files | Where-Object { $_.Name -eq 'avrt.dll' }; $zip = $newest.Files | Where-Object { $_.Name -like '*.zip' }
            if (-not $dll -or -not $zip) { throw 'Truekeys: its newest release has no build for CNF. Nothing was changed.' }
            [void][IO.Directory]::CreateDirectory("$new\bin\mods"); Copy-Item -LiteralPath $dll.At -Destination "$new\bin\mods\truekeys.dll"
            Expand-CmZip $zip.At "$get\x" { param($n) if ($n -match '(^|/)truekeys\.exe$') { 'truekeys.exe' } }
            [IO.File]::WriteAllBytes("$new\bin\input_icons_truekeys.gfx", (Get-CmMovie "$get\x\truekeys.exe"))
            # It reads its settings from beside cnf.exe, so the game's folder and SqueeGTA's Truekeys stay as they are.
            & $keep "$stage\truekeys\truekeys.ini" 'truekeys.ini'
            $ini = "$new\keep\truekeys.ini"
            if (Test-Path -LiteralPath $ini) {
                $t = [IO.File]::ReadAllText($ini)
                if ($t -match '(?m)^overlay_key[ \t]*=[ \t]*\r?$') { $t = $t -replace '(?m)^overlay_key[ \t]*=[ \t]*(?=\r?$)', 'overlay_key = F11' }
                elseif ($t -notmatch '(?m)^overlay_key[ \t]*=') { $t = $t -replace '(?m)^(\[options\][ \t]*)(\r?\n)', "`$1`$2overlay_key = F11`$2" }
                [IO.File]::WriteAllText($ini, $t, (New-Object Text.UTF8Encoding $false))
            }
        }
        'Spotify' {
            if (-not $stage -or -not (Test-Path -LiteralPath "$stage\spotify-app\plugins\spotify_phone.asi")) { throw 'Spotify is copied from SqueeGTA. Press Install / update on SqueeGTA''s Mods tab first.' }
            foreach ($f in 'plugins\spotify_phone.asi', 'plugins\vi_radio.asi', 'plugins\vi_radio.toml', 'scripts\spotify_phone\icon.png') { Copy-CmNewer "$stage\spotify-app\$f" "$new\bin\$f" }
            . "$($s.Squeegta)\squeegeeta\scripts\StoryMods.ps1"
            Set-SqSpotifyScript "$stage\spotify-app\scripts\spotify_phone.luau" "$new\bin\scripts\spotify_phone.luau"
            & $keep "$stage\bin\scripts\.data\spotify_phone.json" 'scripts\.data\spotify_phone.json'
            $version = (Get-FileHash -LiteralPath "$new\bin\plugins\spotify_phone.asi" -Algorithm SHA256).Hash.Substring(0, 8); $shown = 'from SqueeGTA'
        }
        default {
            foreach ($f in $newest.Files) { Copy-CmNewer $f.At "$new\bin\$($m.Files[$f.Name])" }
            $shown = $newest.Date
            if ($Id -eq 'RealStuntz') {
                if ([IO.File]::ReadAllText("$new\bin\scripts\realstuntz.luau") -match '(?i)version\s*=\s*["'']([\d.]+)["'']') { $shown = $Matches[1] }
                & $keep "$stage\bin\scripts\.data\realstuntz.json" 'scripts\.data\realstuntz.json'
            }
        }
    }
    Write-CmText "$new\mod.json" (@{ Version = $version; Shown = $shown; Name = $m.Name } | ConvertTo-Json)
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    Move-Item -LiteralPath $new -Destination $dir
    if (Test-Path -LiteralPath $get) { Remove-Item -LiteralPath $get -Recurse -Force }
}

# A mod the player drops on the window: a zip, .dll, .asi or .luau. Gives its id and what to tell.
function Install-CmOwn($s, [string]$Path) {
    $base = [IO.Path]::GetFileNameWithoutExtension($Path); $ext = [IO.Path]::GetExtension($Path).ToLower(); $note = 'not known yet on CNF. If the game does not start, turn it off'
    foreach ($k in $script:cmKnown) { if ($base -match $k[0]) { if ($k[1] -eq 'bad') { throw "${base}: $($k[2]). Not installed." }; $note = $k[2] } }
    if ($ext -in '.rpf', '.zft', '.ytd', '.exe', '.7z', '.rar') { throw "$base$ext is not something CNF can load. It takes a .zip, .dll, .asi or .luau (unpack a .7z or .rar first)." }
    if ($ext -notin '.zip', '.dll', '.asi', '.luau') { throw "$base$ext is not a mod. CNF takes a .zip, .dll, .asi or .luau." }
    $id = 'own-' + ($base -replace '[^\w.-]+', '-'); $dir = "$script:cmData\library\$id"; $new = "$dir.new"; $x = "$script:cmData\downloads\$id"
    foreach ($d in $new, $x) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force } }
    if ($ext -eq '.zip') { Expand-CmZip $Path $x { param($n) $n } } else { Copy-CmNewer $Path "$x\$([IO.Path]::GetFileName($Path))" }
    $files = @(Get-CmFiles $x)
    # Where CNF's bin folder is in it: above the folders it has, or else each file by its kind, what lies beside it with it.
    $at = @($files | ForEach-Object { if ("\$($_.Rel)" -match '^(.*?)\\(plugins|scripts|mods|packages|profiles)\\') { $Matches[1] } } | Sort-Object Length | Select-Object -First 1)
    $code = @($files | Where-Object { $_.Rel -match '\.(dll|asi|luau)$' } | Sort-Object { $_.Rel.Split('\').Count } | Select-Object -First 1)
    if (-not $code) { throw "$base has no .dll, .asi or .luau in it: nothing CNF could load. Not installed." }
    $vise = $false; $n = 0
    foreach ($f in $files) {
        if ($f.Rel -match '\.(exe|cmd|bat|ps1|sh|vbs|msi|pdb|lib|url)$' -or $f.Rel -match '(^|\\)(xinput1_4|vise_core|ViceHook|avrt|dinput8|version|winmm|dxgi)\.dll$') { continue }
        $rel = "\$($f.Rel)"
        if ($at -and $rel.StartsWith("$($at[0])\", [StringComparison]::OrdinalIgnoreCase)) { $to = $rel.Substring($at[0].Length + 1); if ($to -notmatch '\\' -and $to -notmatch '\.(dll|asi|luau|ini|toml|json)$') { continue } }
        elseif ($at) { continue }
        else {
            $home_ = [IO.Path]::GetDirectoryName("\$($code[0].Rel)").TrimEnd('\')
            if (-not $rel.StartsWith("$home_\", [StringComparison]::OrdinalIgnoreCase)) { continue }
            $kind = [IO.Path]::GetExtension($code[0].Rel).ToLower()
            $in = $(if ($kind -eq '.luau') { 'scripts' } elseif ($kind -eq '.asi' -and [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($code[0].Full)) -match 'vise_|VisePlugin') { 'plugins' } else { 'mods' })
            $to = "$in\$($rel.Substring($home_.Length + 1))"
        }
        if ($to -notmatch '\\' -and $to -match '\.(dll|asi)$') { $to = "mods\$to" } elseif ($to -match '^[^\\]+\.luau$') { $to = "scripts\$to" }
        if ($to -match '^(plugins|scripts|packages)\\') { $vise = $true }
        Copy-CmNewer $f.Full "$new\$(if ($to -match '\.(ini|toml|cfg)$') { 'keep' } else { 'bin' })\$to"; $n++
    }
    if (-not (Test-Path -LiteralPath "$new\bin")) { throw "$base has its own installer and nothing that can be put in by itself. Not installed." }
    Write-CmText "$new\mod.json" (@{ Version = ''; Shown = 'added by you'; Name = $base; Needs = $(if ($vise) { , @('Vise') } else { @() }); Note = $note } | ConvertTo-Json)
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    Move-Item -LiteralPath $new -Destination $dir; Remove-Item -LiteralPath $x -Recurse -Force
    return @{ Id = $id; Note = "${base}: $note." }
}
function Get-CmOwnMods {
    foreach ($d in Get-ChildItem -LiteralPath "$script:cmData\library" -Directory -Filter 'own-*' -ErrorAction SilentlyContinue) {
        if ($d.Name -like '*.new') { continue }
        $j = Read-CmJson "$($d.FullName)\mod.json"; if ($j) { [pscustomobject]@{ Id = $d.Name; Name = $j.Name; Needs = @($j.Needs | Where-Object { $_ }); Note = $j.Note } }
    }
}

# ---- the cars ----

# Each replacement car made on this PC, from SqueeGTA's own-cars folder, and the car of the game it stands in for.
function Get-CmCars($s) {
    if (-not $s.Squeegta) { return }
    $dir = "$($s.Squeegta)\squeegeeta-data\launcher\own-cars"; if (-not (Test-Path -LiteralPath "$dir\own-cars.txt")) { return }
    $game = @{}; $list = "$($s.Squeegta)\squeegeeta\scripts\story-cars.txt"
    if (Test-Path -LiteralPath $list) { foreach ($l in [IO.File]::ReadAllLines($list)) { $p = $l.Split('|'); if ($p.Length -ge 4 -and $l[0] -ne '#') { $game[$p[2]] = @($p[0], $p[1]) } } }
    $seen = @{}
    foreach ($l in [IO.File]::ReadAllLines("$dir\own-cars.txt")) {
        $p = $l.Split("`t"); $pick = "$($p[0])=own.$($p[1])"
        if ($p.Length -ne 4 -or $p[0][0] -eq '*' -or $seen[$pick]) { continue }
        $seen[$pick] = 1
        [pscustomobject]@{ Pick = $pick; Id = $p[0]; Key = $p[1]; Name = ($p[2] -replace '(?i)\s+(?:Forza\s+)?V\d+(?:\.\d+)*\s*$', ''); Kind = $(if ($game[$p[0]]) { $game[$p[0]][0] }); Stock = $(if ($game[$p[0]]) { $game[$p[0]][1] } else { $p[0] }) }
    }
}
function Get-CmSqueegtaPicks($s) {
    $j = $(if ($s.Squeegta) { Read-CmJson "$($s.Squeegta)\squeegeeta-data\launcher\settings.json" })
    if ($j) { @("$($j.CarPicks)" -split ',' | Where-Object { $_ -match '^\w+=own\.\w+$' }) }
}
if (-not ('CmLink' -as [type])) { Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class CmLink { [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)] public static extern bool CreateHardLinkW(string name, string existing, IntPtr security); }' }

$script:cmArchives = @{   # the game's archives, and the pack's data, which our models' places are counted behind
    levels = @{ Size = 76155065056L; Trailer = 119520L; Pack = 3581126640L; Own = 'own.bin' }
    packs = @{ Size = 4798213264L; Trailer = 7312L; Pack = 131084112L; Own = 'own-packs.bin' }
}
# <cnf>\cars: links to the two archives, and a copy of the cars' data that SqueeGTA's own changes do not reach. Made again only when the cars' files changed.
function Set-CmCarData($s, [scriptblock]$Say) {
    $cars = "$($s.Cnf)\cars"; $own = "$($s.Squeegta)\squeegeeta-data\launcher\own-cars"; $stage = Get-CmStage $s
    $game = Split-Path -Parent ([IO.File]::ReadAllText("$env:LOCALAPPDATA\cnf\game.txt").Trim())
    [void][IO.Directory]::CreateDirectory("$cars\mods")
    $changed = $false
    foreach ($n in 'levels', 'packs') {
        $a = $script:cmArchives[$n]; $real = "$game\$n.rpf"; $link = "$cars\$n.rpf"; $tail = "$cars\mods\$n.o6tail"; $meta = "$cars\mods\$n.o6meta"
        $r = Get-Item -LiteralPath $real
        if ($r.Length -ne $a.Size) { throw "Cars: $n.rpf is not the size the cars were made for." }
        $l = Get-Item -LiteralPath $link -ErrorAction SilentlyContinue
        if (-not $l -or $l.Length -ne $r.Length -or $l.LastWriteTimeUtc -ne $r.LastWriteTimeUtc) {
            if ($l) { Remove-Item -LiteralPath $link -Force }
            if (-not [CmLink]::CreateHardLinkW($link, $real, [IntPtr]::Zero)) { throw "Cars: CNF and the game have to be on the same drive ($n.rpf could not be linked)." }
        }
        $mine = Get-Item -LiteralPath "$own\$($a.Own)"; $note = "$($mine.Length) $($mine.LastWriteTimeUtc.Ticks)"; $was = Read-CmJson "$meta.json"
        if ($was -and $was.Note -eq $note -and (Test-Path -LiteralPath $tail) -and (Get-Item -LiteralPath $tail).Length -eq $was.Size) { continue }
        $pack = "$game\mods\$n.pack"; if (-not (Test-Path -LiteralPath $pack)) { $pack = "$game\mods\$n.o6tail" }
        if (-not (Test-Path -LiteralPath $pack) -or (Get-Item -LiteralPath $pack).Length -lt $a.Pack) { throw 'Cars: SqueeGTA''s car pack is not installed. Press Install on SqueeGTA''s Cars tab first.' }
        $need = $a.Pack + $mine.Length; $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($tail))
        if ($drive.AvailableFreeSpace -lt $need + 1GB) { throw "Cars: $([math]::Ceiling($need / 1GB) + 1) GB free needed on $($drive.Name)" }
        if (Test-Path -LiteralPath "$meta.json") { Remove-Item -LiteralPath "$meta.json" -Force }
        # The pack's data, then ours, which ends with the archive's own end.
        $sha = [Security.Cryptography.SHA256]::Create(); $out = [IO.File]::Create($tail); $buffer = New-Object byte[] 8MB; $done = 0L; $told = -1
        try {
            foreach ($from in @($pack, $a.Pack), @($mine.FullName, $mine.Length)) {
                $in = New-Object IO.FileStream($from[0], 'Open', 'Read', 'ReadWrite', 1MB, 'SequentialScan')
                try {
                    $left = [long]$from[1]
                    while ($left -gt 0) {
                        $got = $in.Read($buffer, 0, [int][math]::Min($left, $buffer.Length)); if ($got -le 0) { throw "Cars: $($from[0]) ended early." }
                        $out.Write($buffer, 0, $got); [void]$sha.TransformBlock($buffer, 0, $got, $null, 0); $left -= $got; $done += $got
                        $part = [int](10 * $done / $need); if ($part -ne $told) { $told = $part; & $Say "Copying the cars' data ($n)... $($part * 10)%" }
                    }
                } finally { $in.Dispose() }
            }
            [void]$sha.TransformFinalBlock($buffer, 0, 0)
        } finally { $out.Dispose() }
        $sum = $sha.Hash; $b = [IO.File]::ReadAllBytes("$game\mods\$n.o6meta")
        if ($b.Length -ne 168 -or [Text.Encoding]::ASCII.GetString($b, 0, 7) -ne 'O6LITE1') { throw 'Cars: SqueeGTA''s car pack is damaged. Uninstall and Install it on SqueeGTA''s Cars tab.' }
        [Array]::Copy([BitConverter]::GetBytes([long]$need), 0, $b, 32, 8); [Array]::Copy($sum, 0, $b, 40, 32)
        [IO.File]::WriteAllBytes($meta, $b)
        Write-CmText "$meta.json" (@{ Note = $note; Size = $need } | ConvertTo-Json)
        $changed = $true
    }
    return $changed
}
# The list of what stands in for what, for the chosen cars alone, as Set-SqCarList in SqueeGTA's StoryMods.ps1 writes it.
function Set-CmCarList($s, [string[]]$Picks) {
    $own = "$($s.Squeegta)\squeegeeta-data\launcher\own-cars"; $mods = "$($s.Cnf)\cars\mods"; $mine = @(); $shared = @()
    foreach ($l in [IO.File]::ReadAllLines("$own\own-cars.txt")) {
        $p = $l.Split("`t"); if ($p.Length -ne 4 -or $p[3] -notmatch '^redirect \w+ \w+ \w+ ') { continue }
        if ($p[0][0] -eq '*') { $shared += , $p } elseif ("$($p[0])=own.$($p[1])" -in $Picks) { $mine += , $p }
    }
    $same = { param($keys) @($keys.Split('+') | Sort-Object) -join '+' }; $tables = [ordered]@{}
    foreach ($g in $mine | Group-Object { $_[3].Split(' ')[1] }) {
        $mix = @($g.Group | ForEach-Object { $_[1] } | Sort-Object -Unique) -join '+'
        $t = $shared | Where-Object { $_[0] -eq "*$($g.Name)" -and (& $same $_[1]) -eq $mix } | Select-Object -First 1
        if (-not $t) { throw "Cars: no shared table for $mix together. Make the cars' files again in SqueeGTA." }
        $f = $t[3].Split(' '); $tables["$($f[1]) $($f[2])"] = $t[3]
    }
    $out = @([IO.File]::ReadAllLines("$(Get-CmStage $s)\cars\opensix-lite.txt") | Where-Object { $_ -notmatch '^(redirect|add) ' }) + @($mine | ForEach-Object { $_[3] }) + @($tables.Values)
    if (Test-Path -LiteralPath "$own\own-packs.txt") {
        $lines = @([IO.File]::ReadAllLines("$own\own-packs.txt") | Where-Object { $_ -match '^[\w+]+\tredirect \w+ \w+ \w+ ' })
        $have = @{}; foreach ($l in $lines) { foreach ($k in $l.Split("`t")[0].Split('+')) { $have[$k] = 1 } }
        $mix = @($mine | ForEach-Object { $_[1] } | Sort-Object -Unique | Where-Object { $have[$_] }) -join '+'
        if ($mix) { $out += @($lines | Where-Object { (& $same $_.Split("`t")[0]) -eq $mix } | ForEach-Object { $_.Split("`t")[1] }) }
    }
    $text = ($out -join "`r`n") + "`r`n"; $list = "$mods\opensix-lite.txt"
    $changed = -not (Test-Path -LiteralPath $list) -or [IO.File]::ReadAllText($list) -cne $text
    if ($changed) { [IO.File]::WriteAllText($list, $text, [Text.Encoding]::ASCII) }
    $sha = [Security.Cryptography.SHA256]::Create(); $sum = $sha.ComputeHash([IO.File]::ReadAllBytes($list))
    foreach ($n in 'levels', 'packs') {
        $b = [IO.File]::ReadAllBytes("$mods\$n.o6meta")
        [Array]::Copy([BitConverter]::GetBytes((Get-Item -LiteralPath "$($s.Cnf)\cars\$n.rpf").LastWriteTimeUtc.ToFileTimeUtc()), 0, $b, 16, 8); [Array]::Copy($sum, 0, $b, 72, 32)
        [IO.File]::WriteAllBytes("$mods\$n.o6meta", $b)
    }
    return $changed
}
# The cars' names on screen, by SqueeGTA's own function: a script for VISE, in a folder laid out as it expects.
function Get-CmCarNames($s, [string[]]$Picks) {
    $root = "$script:cmData\library\car-names"; $stage = "$root\mods-session"; $own = "$($s.Squeegta)\squeegeeta-data\launcher\own-cars"
    Copy-CmNewer "$own\own-cars.txt" "$root\own-cars\own-cars.txt"
    if (Test-Path -LiteralPath "$own\own-names.txt") { Copy-CmNewer "$own\own-names.txt" "$root\own-cars\own-names.txt" }
    if (-not (Test-Path -LiteralPath "$root\own-cars\own.bin")) { [IO.File]::WriteAllBytes("$root\own-cars\own.bin", [byte[]]@()) }   # (only asked whether it is there)
    . "$($s.Squeegta)\squeegeeta\scripts\StoryMods.ps1"
    Set-SqCarNames $stage $Picks $false $true
    $file = "$stage\bin\scripts\squeegta_car_names.luau"; if (Test-Path -LiteralPath $file) { $file }
}
# CNF keeps unpacked game data on disk, by the place it came from: another car's there would be shown. It fills them again by itself.
function Clear-CmCaches { foreach ($n in 'texture_cache', 'zlib_cache') { $d = "$env:LOCALAPPDATA\cnf\$n"; if (Test-Path -LiteralPath $d) { Get-ChildItem -LiteralPath $d -Force | Remove-Item -Recurse -Force } } }

# ---- putting it all in place ----

function Backup-CmSaves {
    $from = "$env:LOCALAPPDATA\cnf\GameSave"; if (-not (Test-Path -LiteralPath $from)) { return }
    $files = @(Get-ChildItem -LiteralPath $from -Recurse -File -Force); if (-not $files) { return }
    $newest = ($files | Measure-Object LastWriteTimeUtc -Maximum).Maximum; $root = "$script:cmData\save backups"
    $have = @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Sort-Object Name)
    if ($have -and $have[-1].CreationTimeUtc -gt $newest) { return }
    $to = "$root\$([DateTime]::Now.ToString('yyyy-MM-dd HH.mm.ss'))"; [void][IO.Directory]::CreateDirectory($root)
    Copy-Item -LiteralPath $from -Destination $to -Recurse
    if ($have.Count -ge 10) { $have[0..($have.Count - 10)] | Remove-Item -Recurse -Force }
}
# What is on, with what that needs.
function Get-CmActive($s) {
    if (-not $s.All) { return }
    $own = @{}; foreach ($o in Get-CmOwnMods) { $own[$o.Id] = $o }
    $ids = @($s.On | Where-Object { $script:cmMods.Contains($_) -or $own[$_] })
    foreach ($i in @($ids)) { $ids += @($(if ($own[$i]) { $own[$i].Needs } else { $script:cmMods[$i].Needs })) }
    if ($s.Cars) { $ids += 'Vise' }   # (the cars' names on screen)
    $ids = @($ids | Where-Object { $_ } | Select-Object -Unique)
    if ($ids -or $s.Cars -or $s.Touchpad) { 'Loader' }; $ids
}
# Makes CNF's bin folder match the settings. Installs what is missing.
function Set-CmSession($s, [scriptblock]$Say) {
    Assert-CmClosed
    if (-not (Test-CmCnf $s.Cnf)) { throw 'CNF was not found. Press Find CNF and pick its folder (the one with launch.cmd).' }
    $bin = "$($s.Cnf)\bin"; $lib = "$script:cmData\library"; $active = @(Get-CmActive $s)
    foreach ($id in $active) { if ($script:cmMods.Contains($id) -and -not (Get-CmInstalled $id)) { Install-CmMod $s $id $Say } }
    Backup-CmSaves
    $plan = @{}; $keep = @{}
    foreach ($id in $active) {
        foreach ($f in Get-CmFiles "$lib\$id\bin") { $plan[$f.Rel] = $f.Full }
        foreach ($f in Get-CmFiles "$lib\$id\keep") { $keep[$f.Rel] = $f.Full }
    }
    if ($active -contains 'Vise') {
        if ($active -notcontains 'BetterGps') { $plan.Remove('ViceHook.dll') }
        # (As SqueeGTA sets it. enable_luau_watch: without it VISE loads no script at all.)
        $cfg = "[vise]`r`ntick_hz = 60`r`ngame_tick = frame`r`nlog_level = info`r`nenable_save_blob = false`r`nenable_luau_watch = true`r`nupdate_reminder = false`r`n"
        if ($active -contains 'Spotify') { $cfg += "enable_overlay = true`r`nframe_gen_compat = off`r`n" }
        Write-CmText "$lib\vise.ini" $cfg; $plan['vise.ini'] = "$lib\vise.ini"
    }
    $cars = @($(if ($s.All) { $s.Cars })); $ours = $cars -or ($s.All -and $s.Touchpad)
    if ($ours) {
        $plan['mods\00-squeegta.dll'] = "$script:cmApp\squeegta-cnf.dll"
        Write-CmText "$lib\squeegta-cnf.ini" "[squeegta]`r`ntouchpad=$(if ($s.Touchpad) { 1 } else { 0 })`r`n"; $plan['mods\squeegta-cnf.ini'] = "$lib\squeegta-cnf.ini"
    }
    $fresh = $false
    if ($cars) {
        & $Say 'Setting up the cars...'
        $fresh = Set-CmCarData $s $Say; if (Set-CmCarList $s $cars) { $fresh = $true }
        $dll = "$(Get-CmStage $s)\cars\opensix_lite.dll"
        if ((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash -ne '7ED142F22DA804AE002C920D65F41547CD62F184FB153A77F12948701F5E8FB3') { throw 'Cars: their loader in SqueeGTA is not the one this knows.' }
        $plan['mods\opensix_lite.dll'] = $dll
        $names = Get-CmCarNames $s $cars; if ($names) { $plan['scripts\squeegta_car_names.luau'] = $names }
    }
    & $Say 'Putting the mods in place...'
    $placed = @{}; $was = Read-CmJson "$script:cmData\placed.json"; if ($was) { foreach ($p in @($was)) { foreach ($f in @($p.Files)) { if ($f) { $placed[$f] = 1 } } } }
    $now = @($plan.Keys)
    # Noted before anything is copied: a file of ours is never taken for CNF's own after an interruption.
    foreach ($rel in $now) {
        if ($placed[$rel] -or -not (Test-Path -LiteralPath "$bin\$rel")) { continue }
        if (-not (Test-Path -LiteralPath "$script:cmData\replaced\$rel")) { Copy-CmNewer "$bin\$rel" "$script:cmData\replaced\$rel" }   # (one that was there before us: put back when ours goes)
    }
    Write-CmText "$script:cmData\placed.json" (@{ Files = @(@($placed.Keys) + $now | Select-Object -Unique) } | ConvertTo-Json)
    if (($placed['mods\opensix_lite.dll'] -and $true) -ne [bool]$cars) { $fresh = $true }
    foreach ($rel in @($placed.Keys)) {
        if ($plan[$rel]) { continue }
        if (Test-Path -LiteralPath "$bin\$rel") { Remove-Item -LiteralPath "$bin\$rel" -Force }
        if (Test-Path -LiteralPath "$script:cmData\replaced\$rel") { Copy-CmNewer "$script:cmData\replaced\$rel" "$bin\$rel"; Remove-Item -LiteralPath "$script:cmData\replaced\$rel" -Force }
    }
    foreach ($rel in $now) { Copy-CmNewer $plan[$rel] "$bin\$rel" }
    foreach ($rel in $keep.Keys) { if (-not (Test-Path -LiteralPath "$bin\$rel")) { Copy-CmNewer $keep[$rel] "$bin\$rel" } }
    # VISE reads a script again and again while its date lies ahead.
    $utc = [DateTime]::UtcNow; foreach ($f in Get-ChildItem -LiteralPath "$bin\scripts" -Recurse -File -Filter *.luau -ErrorAction SilentlyContinue) { if ($f.LastWriteTimeUtc -gt $utc) { $f.LastWriteTimeUtc = $utc.AddMinutes(-1) } }
    Write-CmText "$script:cmData\placed.json" (@{ Files = $now } | ConvertTo-Json)
    if ($fresh) { & $Say 'Emptying CNF''s caches so the right cars show...'; Clear-CmCaches }
}
function Uninstall-CmMod($s, [string]$Id, [scriptblock]$Say) {
    Assert-CmClosed
    $s.On = @($s.On | Where-Object { $_ -ne $Id }); Save-CmSettings $s; Set-CmSession $s $Say
    if ((Get-CmActive $s) -contains $Id) { throw "$($script:cmMods[$Id].Name) is still needed by another mod that is on. Turn that off first." }
    if (Test-Path -LiteralPath "$script:cmData\library\$Id") { Remove-Item -LiteralPath "$script:cmData\library\$Id" -Recurse -Force }
}
# Which installed mods have something newer: @{ Id = version }
function Find-CmUpdates {
    $found = @{}
    foreach ($id in $script:cmMods.Keys) {
        $have = Get-CmInstalled $id; if (-not $have -or $script:cmMods[$id].From -eq 'squeegta') { continue }
        try { $n = Get-CmNewest $id; if ($n.Version -ne $have.Version) { $found[$id] = $(if ($n.Date) { $n.Date } else { $n.Version }) } } catch { }
    }
    try { $c = Get-CmAppNewest; if ($c -and $c -ne (Get-CmAppVersion)) { $found['App'] = $c } } catch { }
    return $found
}
function Get-CmAppVersion { if (Test-Path -LiteralPath "$script:cmData\app.txt") { [IO.File]::ReadAllText("$script:cmData\app.txt").Trim() } }
function Get-CmAppNewest {
    $at = @(foreach ($p in 'cnf', 'scripts/LauncherTheme.ps1') { $c = Get-CmWeb "https://api.github.com/repos/$script:cmRepo/commits?sha=rtx3080-baseline&path=$p&per_page=1" | ConvertFrom-Json; @($c)[0] })
    ($at | Sort-Object { [DateTime]$_.commit.committer.date } | Select-Object -Last 1).sha
}
function Update-CmApp([scriptblock]$Say) {
    Assert-CmClosed
    $sha = Get-CmAppNewest; $dir = "$script:cmData\downloads\app"; if (-not $sha) { throw 'The newest version could not be read.' }
    foreach ($n in $script:cmAppFiles.Keys) { Get-CmDownload "https://raw.githubusercontent.com/$script:cmRepo/$sha/$([Uri]::EscapeUriString($script:cmAppFiles[$n]))" "$dir\$n" '' $Say 'CNF Mods' }
    foreach ($n in $script:cmAppFiles.Keys) { Copy-Item -LiteralPath "$dir\$n" -Destination "$script:cmApp\$n" -Force }
    Write-CmText "$script:cmData\app.txt" $sha; Remove-Item -LiteralPath $dir -Recurse -Force
}
# For the Help box: what the last start of the game said, in plain words.
function Get-CmReport($s) {
    $bin = "$($s.Cnf)\bin"; $out = @()
    $read = { param($p) if (Test-Path -LiteralPath $p) { try { $f = [IO.File]::Open($p, 'Open', 'Read', 'ReadWrite'); $r = New-Object IO.StreamReader $f; $r.ReadToEnd(); $r.Dispose() } catch { } } }
    $own = & $read "$bin\squeegta-cnf.log"; $loader = & $read "$bin\mods.log"; $vise = & $read "$bin\vise.log"; $cars = & $read "$bin\opensix-mods.log"; if (-not $cars) { $cars = & $read "$($s.Cnf)\cars\logs\opensix-mods.log" }
    if (-not $loader) { return 'Play once with mods on, then this shows what loaded.' }
    $out += 'FROM THE LAST TIME YOU PLAYED', '', "Mod loader:`r`n$loader"
    if ($own) { $out += "Cars and touchpad:`r`n$own" }
    if ($cars) { $out += "Cars, their loader:`r`n$cars" }
    if ($vise) { $bad = @($vise -split "`r?`n" | Where-Object { $_ -match '(?i)\b(error|failed)\b' } | Select-Object -Last 15); $out += $(if ($bad) { "VISE, its last errors:`r`n$($bad -join "`r`n")" } else { 'VISE: no errors.' }) }
    return $out -join "`r`n"
}
