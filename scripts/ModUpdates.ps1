<#
Update buttons of the Mods tab (2027-01-01, user: "some sort of 'update' button next to the mods that have repos that are
pullable from"). The launcher stays at the version of each mod it was tried with (StoryMods.ps1); an update the player asks
for is noted in mods-session\mod-updates.json and used instead, until the launcher itself has one as new. "Back to" takes it
out again. Checked before anything changes: the release's own page, its size and SHA-256, and that the files are where this
launcher looks for them. Tested by scripts/tests/Test-ModUpdates.ps1. Part of StoryMods.ps1. ASCII only; PowerShell 5.1.
#>
# Var: the mod's entry in StoryMods.ps1. Asset: its ZIP at a release. Hash: the entry's checksums of files inside. Need: files
# that must be inside. Hold: not by button, and why (something of ours is fitted to the exact version).
$script:sqUpdates = [ordered]@{
    CustomRadio = @{ Name = 'Custom radio'; Var = 'sqRadio'; Repo = 'kunaiss/GTA-6-Custom-Radio-Station'; Asset = '^GTA6-Custom-Radio\.zip$'; Hash = @{ Asi = '^GTA6-Custom-Radio/plugins/gta6-custom-radio\.asi$' }; Need = @('^GTA6-Custom-Radio/plugins/gta6-custom-radio/radio\.ini$'); Keep = 'Your songs, links and settings stay.' }
    Emotes = @{ Name = 'Emotes'; Var = 'sqEmotes'; Repo = 'skicarver522/VI-Emotes'; Asset = '^VI-Emotes-v[\d.]+\.zip$'; Hash = @{ Asi = '^plugins/vi-emotes-pose\.asi$' }; Need = @('^scripts/vi_emotes\.luau$', '^scripts/vi_emotes/poses/'); Keep = '' }
    Homestead = @{ Name = 'Homestead'; Var = 'sqHomestead'; Repo = 'seven/homestead'; Host = 'git.gtahub.st'; Asset = '^Homestead-[\d.]+\.zip$'; Hash = @{ Dll = '^homestead\.dll$' }; Need = @('^Homestead/furnishings\.tsv$'); Keep = 'Your homes stay. Pictures you added yourself are moved to mods-session\homestead\before. Make a manual save first: an older Homestead may not read what a newer one saved.' }
    ExtendedShops = @{ Name = 'Extended shops'; Var = 'sqShops'; Repo = 'iMex6K/ExtendedShops'; Asset = '^ExtendedShops-[\d.]+\.zip$'; Hash = @{ Asi = '^ExtendedShops-[\d.]+/bin/plugins/ExtendedShops\.asi$'; Fitter = '^ExtendedShops-[\d.]+/bin/plugins/ExtendedShops/converter/esconvert\.exe$' }; Need = @('^ExtendedShops-[\d.]+/bin/scripts/ExtendedShops_pause_icon\.luau$'); Keep = 'Your settings and bought styles stay. Make a manual save first: an older version may not know a newer one''s styles.' }
    BetterGps = @{ Name = 'Better GPS'; Var = 'sqGps'; Repo = 'Alexr03/x3GPS'; Asset = '^x3GPS-v[\d.]+\.zip$'; Hash = @{ Dll = '^x3GPS\.dll$' }; Need = @(); Keep = '' }
    RealFlorida = @{ Name = 'Real Florida'; Var = 'sqFlorida'; Repo = 'ZBGC/Real-Florida-Overhaul'; Asset = '^Real-Florida-Overhaul-Lite-v[\d.]+\.zip$'; Hash = @{}; Need = @('^bin/mods/textures/.+\.dgtex$', '^bin/scripts/.+\.luau$'); Keep = 'It needs 3 GB free. Changes you made in its files by hand are not kept.' }
    VISE = @{ Name = 'VISE'; Package = 'VISE'; Repo = 'letilav0/VISE'; Asset = '^VISE-Runner-Bundle-.*-windows-x64\.zip$'; Keep = 'VISE runs most of these mods, so a new one can affect all of them.' }
    Wheelies = @{ Name = 'Twelve O''Clock'; Package = 'Wheelies'; Repo = 'ywsav/twelve-oclock'; Asset = '^Twelve-OClock-[\d.]+\.zip$'; Hold = 'StuntzMode is fitted to the version you have' }
    TrueKeys = @{ Name = 'Truekeys'; Var = 'sqTrueKeys'; Repo = 'FiveNine/truekeys'; Asset = '^truekeys-[\d.]+-windows\.zip$'; Hold = 'the launcher''s key pictures are fitted to the version you have' }
}
function Get-SqVersionOf([string]$Text) { if ($Text -match '(\d+(?:\.\d+){1,3})') { try { [version]$Matches[1] } catch { } } }
# The launcher's own versions, as StoryMods.ps1 has them.
$script:sqTried = @{}
foreach ($k in $script:sqUpdates.Keys) { $v = $script:sqUpdates[$k].Var; if ($v) { $script:sqTried[$k] = (Get-Variable -Scope Script -Name $v -ValueOnly).Clone() } }

function Get-SqUpdateFile([string]$Stage) { "$Stage\mod-updates.json" }
function Read-SqUpdates([string]$Stage) {
    $all = @{}
    try { $j = Get-Content -LiteralPath (Get-SqUpdateFile $Stage) -Raw -ErrorAction Stop | ConvertFrom-Json; foreach ($p in $j.PSObject.Properties) { if ($script:sqTried.ContainsKey($p.Name)) { $all[$p.Name] = $p.Value } } } catch { }
    $all
}
function Write-SqUpdates([string]$Stage, $All) {
    $f = Get-SqUpdateFile $Stage; [void][IO.Directory]::CreateDirectory($Stage)
    [IO.File]::WriteAllText("$f.new", (ConvertTo-Json -InputObject $All -Depth 4)); Move-Item -LiteralPath "$f.new" -Destination $f -Force
}
# Each mod's entry for this PC: the launcher's, or the player's update while that one is newer.
function Use-SqUpdates([string]$Stage) {
    $mine = Read-SqUpdates $Stage
    foreach ($k in $script:sqTried.Keys) {
        $e = $script:sqTried[$k].Clone(); $u = $mine[$k]
        if ($u -and (Get-SqVersionOf $u.Version) -gt (Get-SqVersionOf $e.Url.Split('/')[-2])) {
            $e.Url = [string]$u.Url; $e.Size = [long]$u.Size; $e.Sha = [string]$u.Sha; $e.Updated = [string]$u.Version
            foreach ($h in $script:sqUpdates[$k].Hash.Keys) { $e[$h] = [string]$u.Hash.$h }
        }
        Set-Variable -Scope Script -Name $script:sqUpdates[$k].Var -Value $e
    }
}
# The version in use, as text; nothing for a package that is not there.
function Get-SqModVersion([string]$Stage, [string]$Id) {
    $u = $script:sqUpdates[$Id]
    if ($u.Package) { try { $r = Get-Content -LiteralPath "$Stage\packages\$($u.Package)\installed.json" -Raw -ErrorAction Stop | ConvertFrom-Json; return "$(Get-SqVersionOf $r.version)" } catch { return '' } }
    $e = Get-Variable -Scope Script -Name $u.Var -ValueOnly
    "$(Get-SqVersionOf $(if ($e.Updated) { $e.Updated } else { $e.Url.Split('/')[-2] }))"
}
# The newest release of a mod, from the answer of its page; throws when it has not what an update needs.
function ConvertTo-SqNews([string]$Id, $Release) {
    $u = $script:sqUpdates[$Id]; $site = if ($u.Host) { $u.Host } else { 'github.com' }
    $v = Get-SqVersionOf $Release.tag_name; $a = @($Release.assets | Where-Object { $_.name -match $u.Asset })
    if (-not $v -or $a.Count -ne 1) { throw "$($u.Name): its newest release has no download this launcher knows." }
    if (-not "$($a[0].browser_download_url)".StartsWith("https://$site/$($u.Repo)/releases/download/", [StringComparison]::OrdinalIgnoreCase)) { throw "$($u.Name): its download is not on its own page." }
    $sha = if ($a[0].digest -match '^sha256:([0-9a-f]{64})$') { $Matches[1].ToUpper() } else { '' }
    if (-not $sha -and -not $u.Host) { throw "$($u.Name): its release has no checksum." }
    $notes = ("$($Release.body)" -replace '[#*`>]|\r', '' -replace '\[([^\]]*)\]\([^)]*\)', '$1' -replace '(?s)<[^>]*>', '' -replace '\n\s*\n+', "`n").Trim()
    [pscustomobject]@{ Id = $Id; Version = "$v"; Url = [string]$a[0].browser_download_url; Size = [long]$a[0].size; Sha = $sha; Notes = $(if ($notes.Length -gt 500) { $notes.Substring(0, 500) + '...' } else { $notes }) }
}
function Get-SqNews([string]$Id) {
    $u = $script:sqUpdates[$Id]; $api = if ($u.Host) { "https://$($u.Host)/api/v1/repos/$($u.Repo)/releases/latest" } else { "https://api.github.com/repos/$($u.Repo)/releases/latest" }
    ConvertTo-SqNews $Id (Invoke-RestMethod $api -UseBasicParsing -Headers @{ 'User-Agent' = 'SqueegeetaTrainer' } -TimeoutSec 20)
}
# Is that one newer than what is in use?
function Test-SqNewer([string]$Stage, $News) { $now = Get-SqVersionOf (Get-SqModVersion $Stage $News.Id); $now -and (Get-SqVersionOf $News.Version) -gt $now }

# Downloads and looks through a release before anything of the mod changes, then installs it. $News empty: back to the launcher's.
function Install-SqModUpdate([string]$Stage, [string]$Id, $News, $Shared) {
    $u = $script:sqUpdates[$Id]; $mine = Read-SqUpdates $Stage
    if ($u.Hold) { throw "$($u.Name) is not updated by button: $($u.Hold)." }
    if ($u.Package) { Install-SqPackage $Stage 'VISE' @('vise_core.dll', 'xinput1_4.dll', 'vise-luau.asi') 'Getting the newest VISE' $true $Shared; return }
    # (What runs on VISE asks for a recent one: it comes along, as with Install / update.)
    if ($News -and $Id -in $script:sqViseMods) { Install-SqPackage $Stage 'VISE' @('vise_core.dll', 'xinput1_4.dll', 'vise-luau.asi') 'Getting the newest VISE' $true $Shared }
    Use-SqUpdates $Stage; $was = $mine[$Id]; $zip = "$Stage\mod-update\$Id.zip"
    # (A download stopped half way is the other version's: it must not be gone on with.)
    $half = @{ CustomRadio = 'radio\radio.zip'; Emotes = 'emotes\emotes.zip'; Homestead = 'homestead\homestead.zip'; ExtendedShops = 'shops\shops.zip'; BetterGps = 'gps\gps.zip'; RealFlorida = 'florida\florida.zip' }[$Id]
    $clear = { if (Test-Path -LiteralPath "$Stage\$half") { Remove-Item -LiteralPath "$Stage\$half" -Force } }
    $put = {
        & $clear
        # (The same program in both versions: everything else would count as there already.)
        $part = @{ CustomRadio = 'radio\gta6-custom-radio.asi'; ExtendedShops = 'shops\ExtendedShops.asi' }[$Id]
        if ($part -and (& $script:sqMods[$Id].Test $Stage)) { Remove-Item -LiteralPath "$Stage\$part" -Force }
        if ($Id -eq 'RealFlorida' -and (Test-Path -LiteralPath "$Stage\florida\units.txt")) {
            # (Its 5,000 files whole: what a version no longer has must not stay.)
            Set-SqFlorida $Stage $false $false; if (Test-Path -LiteralPath "$Stage\florida-before") { Remove-Item -LiteralPath "$Stage\florida-before" -Recurse -Force }
            [IO.Directory]::Move("$Stage\florida", "$Stage\florida-before")
        }
        if ($Id -eq 'Homestead') {
            # (Its page, 0.6.0: an update does not go over these three. Kept aside once: the player may have pictures of their own there.)
            $old = "$Stage\homestead\before"; if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
            foreach ($d in 'pictures', 'properties', 'pets') { if (Test-Path -LiteralPath "$Stage\bin\mods\Homestead\$d") { [void][IO.Directory]::CreateDirectory($old); [IO.Directory]::Move("$Stage\bin\mods\Homestead\$d", "$old\$d") } }
        }
        switch ($Id) { CustomRadio { Install-SqRadio $Stage $Shared } Emotes { Install-SqEmotes $Stage $Shared } Homestead { Install-SqHomestead $Stage $Shared } ExtendedShops { Install-SqShops $Stage $Shared } BetterGps { Install-SqGps $Stage $Shared } RealFlorida { Install-SqFlorida $Stage $Shared } }
    }
    try {
        if ($News) {
            [void][IO.Directory]::CreateDirectory("$Stage\mod-update")
            if ($News.Size -le 0 -or $News.Size -gt 2GB) { throw "$($u.Name): the download has an odd size." }
            if ((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Stage))).AvailableFreeSpace -lt 2 * $News.Size + 1GB) { throw "$($u.Name): not enough free disk space for the update." }
            $sha = $News.Sha
            if ($sha) { Get-SqFile $News.Url $zip $News.Size $sha "$($u.Name) $($News.Version)" $Shared }
            else {
                # (Homestead's page gives no checksum: what comes from it over HTTPS is taken, and held to from then on.)
                $Shared.message = "$($u.Name) $($News.Version): downloading"; if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
                Invoke-WebRequest $News.Url -UseBasicParsing -OutFile $zip -TimeoutSec 600
                if ((Get-Item -LiteralPath $zip).Length -ne $News.Size) { throw "$($u.Name): the download is not whole. Try again." }
                $sha = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
            }
            $hash = @{}; Add-Type -AssemblyName System.IO.Compression.FileSystem; $z = [IO.Compression.ZipFile]::OpenRead($zip)
            try {
                $odd = "$($u.Name) $($News.Version) is laid out differently, so this launcher can't install it yet. You keep $(Get-SqModVersion $Stage $Id)."
                foreach ($n in $u.Need) { if (-not @($z.Entries | Where-Object { $_.FullName -match $n } | Select-Object -First 1).Count) { throw $odd } }
                foreach ($h in $u.Hash.Keys) {
                    $e = @($z.Entries | Where-Object { $_.FullName -match $u.Hash[$h] }); if ($e.Count -ne 1) { throw $odd }
                    $s = $e[0].Open(); try { $hash[$h] = (Get-FileHash -InputStream $s -Algorithm SHA256).Hash } finally { $s.Dispose() }
                }
            } finally { $z.Dispose() }
            $mine[$Id] = @{ Version = $News.Version; Url = $News.Url; Size = $News.Size; Sha = $sha; Hash = $hash }
            $script:sqHaveZip = @{ $News.Url = $zip }
        } else { $mine.Remove($Id) }
        Write-SqUpdates $Stage $mine; Use-SqUpdates $Stage
        try { & $put } catch {
            $why = $_.Exception.Message; & $clear
            if ($was) { $mine[$Id] = $was } else { $mine.Remove($Id) }; Write-SqUpdates $Stage $mine; Use-SqUpdates $Stage
            if (Test-Path -LiteralPath "$Stage\florida-before") { if (Test-Path -LiteralPath "$Stage\florida") { Remove-Item -LiteralPath "$Stage\florida" -Recurse -Force }; [IO.Directory]::Move("$Stage\florida-before", "$Stage\florida") }
            if ($Id -eq 'Homestead') { foreach ($d in 'pictures', 'properties', 'pets') { if (Test-Path -LiteralPath "$Stage\homestead\before\$d") { Move-SqTree "$Stage\homestead\before\$d" "$Stage\bin\mods\Homestead\$d" } } }
            throw "$why You keep $($u.Name) $(Get-SqModVersion $Stage $Id): press Install / update if it says Not installed."
        }
        if (Test-Path -LiteralPath "$Stage\florida-before") { Remove-Item -LiteralPath "$Stage\florida-before" -Recurse -Force }
    } finally { $script:sqHaveZip = @{}; if (Test-Path -LiteralPath "$Stage\mod-update") { Remove-Item -LiteralPath "$Stage\mod-update" -Recurse -Force -ErrorAction SilentlyContinue } }
}

# ---- The Mods tab.
$script:sqNews = @{}; $script:sqNewsJob = $null
function New-SqUpdateWorker([string]$What, [object[]]$Give) {
    $w = [PowerShell]::Create()
    [void]$w.AddScript("param(`$Scripts, `$Stage, `$Shared, `$Id, `$News)
        `$ErrorActionPreference = 'Stop'; `$ProgressPreference = 'SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        . `"`$Scripts\..\trainer\Profiles.ps1`"; . `"`$Scripts\..\trainer\Mods.ps1`"; . `"`$Scripts\StoryMods.ps1`"
        $What")
    foreach ($g in @($script:sqScripts, (Get-SqStage $modsHome)) + $Give) { [void]$w.AddArgument($g) }
    $w
}
# Asks each page once, beside the window. By itself when the tab is first seen, at most every 6 hours; the button asks again.
function Start-SqNews([bool]$Asked) {
    if ($script:sqNewsJob) { return }
    $file = "$(Get-SqStage $modsHome)\mod-news.json"; $script:sqNewsAsked = $Asked
    if (-not $Asked) {
        try { $f = Get-Item -LiteralPath $file -ErrorAction Stop; if ($f.LastWriteTimeUtc -gt [DateTime]::UtcNow.AddHours(-6) -and $f.LastWriteTimeUtc -le [DateTime]::UtcNow) { foreach ($n in (Get-Content -LiteralPath $file -Raw | ConvertFrom-Json)) { if ($n.Id) { $script:sqNews[$n.Id] = $n } }; Show-SqNews; return } } catch { }
    } else { & $say 'Looking for updates of the mods...' }
    $shared = [hashtable]::Synchronized(@{ cancel = $false; failed = 0 })
    $w = New-SqUpdateWorker 'foreach ($k in $script:sqUpdates.Keys) { if ($Shared.cancel) { return }; try { Get-SqNews $k } catch { $Shared.failed++ } }' @($shared)
    $script:sqNewsJob = @{ Worker = $w; Task = $w.BeginInvoke(); Shared = $shared; File = $file }
    $script:sqNewsTimer.Start()
}
function Complete-SqNews {
    $j = $script:sqNewsJob; if (-not $j -or -not $j.Task.IsCompleted) { return }
    $script:sqNewsTimer.Stop(); $got = @(); try { $got = @($j.Worker.EndInvoke($j.Task) | Where-Object { $_.Id }) } catch { } finally { $j.Worker.Dispose(); $script:sqNewsJob = $null }
    foreach ($n in $got) { $script:sqNews[$n.Id] = $n }
    if ($got -and -not $j.Shared.failed) { try { [IO.File]::WriteAllText($j.File, (ConvertTo-Json -InputObject $got -Depth 3)) } catch { } }
    Show-SqNews
    if ($script:sqNewsAsked -and -not $script:run) {
        $stage = Get-SqStage $modsHome; $new = @($script:sqNews.Values | Where-Object { Test-SqNewer $stage $_ })
        $can = @($new | Where-Object { -not $script:sqUpdates[$_.Id].Hold } | ForEach-Object { "$($script:sqUpdates[$_.Id].Name) $($_.Version)" })
        $wait = @($new | Where-Object { $script:sqUpdates[$_.Id].Hold } | ForEach-Object { "$($script:sqUpdates[$_.Id].Name) $($_.Version) is out and comes with a launcher update." })
        & $say ((@($(if (-not $got) { 'No mod page could be reached. Check the internet connection.' } elseif ($can) { "New: $($can -join ', ')." } elseif ($j.Shared.failed) { 'No updates found, but not every page answered.' } else { 'The mods are up to date.' })) + $wait) -join ' ')
    }
}
# The buttons: in a mod's row in place of "Installed" when there is a newer one.
function Show-SqNews {
    if (-not $script:sqNewsButtons) { return }
    $stage = Get-SqStage $modsHome; Use-SqUpdates $stage; $solo = $script:sqSession.SelectedIndex -eq 1
    foreach ($k in $script:sqNewsButtons.Keys) {
        $b = $script:sqNewsButtons[$k]; $n = $script:sqNews[$k]; $there = $false
        try { $there = if ($k -eq 'VISE') { Test-SqPackage $stage 'VISE' } else { & $script:sqMods[$k].Test $stage } } catch { }
        $new = $there -and $n -and (Test-SqNewer $stage $n); $b.Visible = [bool]($new -and -not $solo)
        if ($new) { $b.Text = $(if ($k -eq 'VISE') { "Update to $($n.Version)" } else { "Update $($n.Version)" }) }
        if ($script:sqBadges[$k]) { $script:sqBadges[$k].Visible = -not $b.Visible }
    }
    foreach ($k in $script:sqUpdates.Keys) {
        $n = $script:sqNews[$k]
        if ($script:sqUpdates[$k].Hold -and $n -and $script:sqBadges[$k] -and $script:sqBadges[$k].Text -eq 'Installed' -and (Test-SqNewer $stage $n)) { $script:sqBadges[$k].Text = "$($n.Version) is out"; $script:sqBadges[$k].ForeColor = [SqSkin]::Muted }
    }
    $v = Get-SqModVersion $stage 'VISE'; $script:sqViseLabel.Text = $(if ($v) { "VISE $v" } else { '' }); $script:sqViseLabel.Visible = -not $solo; $script:sqNewsCheck.Visible = -not $solo
    Show-SqBack
}
function Show-SqBack {
    if (-not $script:sqBack) { return }
    $id = $script:sqFocused; $u = $script:sqUpdates[$id]; $e = if ($u.Var) { Get-Variable -Scope Script -Name $u.Var -ValueOnly }
    $script:sqBack.Visible = [bool]($e -and $e.Updated)
    if ($script:sqBack.Visible) { $script:sqExtra.Height = 81; $script:sqBack.Text = "Back to $(Get-SqVersionOf $script:sqTried[$id].Url.Split('/')[-2])" }
}
function Start-SqModUpdate([string]$Id, [bool]$Back) {
    $u = $script:sqUpdates[$Id]; $stage = Get-SqStage $modsHome; $news = if (-not $Back) { $script:sqNews[$Id] }
    if ($script:sqSetup) { & $say 'Another download is running. Wait for it, or press Stop.'; return }
    if ($script:run -or (Get-Process squeegta, larp -ErrorAction SilentlyContinue)) { & $say 'Close the game before changing mods.'; return }
    $now = Get-SqModVersion $stage $Id
    $ask = if ($Back) { "Put $($u.Name) back to $(Get-SqVersionOf $script:sqTried[$Id].Url.Split('/')[-2]), the version this launcher was tried with?`n`n$($u.Keep)" }
        else { "Update $($u.Name) from $now to $($news.Version)?`n`n$($u.Keep)$(if ($Id -in $script:sqViseMods) { "`n`nThe newest VISE comes with it." })`n`nThis launcher hasn't been tried with it yet.$(if ($u.Var) { ' If something goes wrong, select the mod and press Back to.' })$(if ($news.Notes) { "`n`nWhat its page says:`n$($news.Notes)" })" }
    if ([Windows.Forms.MessageBox]::Show($form, $ask, "$($u.Name)", 'YesNo', 'Question') -ne 'Yes') { return }
    $script:sqSetup = [hashtable]::Synchronized(@{ message = "$($u.Name)..."; cancel = $false }); $script:modInstall.Text = 'Stop'; $w = $null
    try {
        $w = New-SqUpdateWorker 'Install-SqModUpdate $Stage $Id $News $Shared' @($script:sqSetup, $Id, $news); $task = $w.BeginInvoke()
        while (-not $task.IsCompleted) { & $say $script:sqSetup.message; Start-Sleep -Milliseconds 100 }
        try { [void]$w.EndInvoke($task) } catch { throw $_.Exception.GetBaseException().Message }
        Use-SqUpdates $stage; & $say "$($u.Name) is $(Get-SqModVersion $stage $Id) now. Press Play."
    } catch { & $say "$($_.Exception.Message)" }
    finally { if ($w) { $w.Dispose() }; $script:sqSetup = $null; $script:modInstall.Text = 'Install / update'; Show-SqModState }
}
function Add-SqModUpdates {
    $box = $script:modInstall.Parent; $script:sqNewsButtons = [ordered]@{}; $stage = Get-SqStage $modsHome; Use-SqUpdates $stage
    foreach ($k in $script:sqUpdates.Keys) {
        if ($script:sqUpdates[$k].Hold -or ($k -ne 'VISE' -and -not $script:sqBadges[$k])) { continue }
        if ($k -eq 'VISE') { $b = New-SqModWidget $box Button '' 502 564 138 33 }
        else { $at = $script:sqBadges[$k].Bounds; $b = New-SqModWidget $box Button '' ($at.X - 4) $at.Y 108 28 }
        $b.Tag = $k; $b.Visible = $false; $b.ForeColor = [SqSkin]::Teal; $b.AccessibleName = "Update $($script:sqUpdates[$k].Name)"
        $b.Add_Click({ Start-SqModUpdate $this.Tag $false }); $script:sqNewsButtons[$k] = $b
    }
    $script:sqNewsCheck = New-SqModWidget $box Button 'Check for updates' 182 564 160 33
    $script:sqNewsCheck.Add_Click({ Start-SqNews $true })
    $script:sqViseLabel = New-SqModWidget $box Label '' 356 564 140 33; $script:sqViseLabel.ForeColor = [SqSkin]::Muted
    $script:sqBack = New-SqModWidget $script:sqInfo Button 'Back' 215 286 190 30; $script:sqBack.Visible = $false
    $script:sqBack.Add_Click({ Start-SqModUpdate $script:sqFocused $true })
    foreach ($k in $script:sqTitles.Keys) { $script:sqTitles[$k].Add_Click({ Show-SqBack }); $script:modSwitch[$k].Add_Enter({ Show-SqBack }) }
    $script:sqSession.Add_SelectedIndexChanged({ Show-SqNews })
    $script:sqNewsTimer = New-Object Windows.Forms.Timer; $script:sqNewsTimer.Interval = 300; $script:sqNewsTimer.Add_Tick({ Complete-SqNews })
    $tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $script:sqModsPage -and -not $script:sqNewsSeen) { $script:sqNewsSeen = $true; Start-SqNews $false } })
    $form.Add_FormClosing({ $script:sqNewsTimer.Stop(); if ($script:sqNewsJob) { $script:sqNewsJob.Shared.cancel = $true } })
}
