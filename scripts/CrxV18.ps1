# Local CR-X V18 pack migration. Keep the model data outside Git.
function Install-SqCrxV18([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v18'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '7C21DD7B52BE2CF2F1D6BE26BE22C2FA4A51C8F461ABB006097A660F3F211E07'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '08A5E3DAD26C42D7FA30B5F405AA67818C726992018C442ABFD8DDA1F1AD82AA'
    }
    $new = @{
        'own-cars.txt' = 'B312ABAA7DD813F34358D1A6A8865948321E0D01E2419B05D6DC78C6232F24BA'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '340FAFB46F34B613EA52633B1AB46ACA2D6674B642D5AAAF421CDA582C192685'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V18 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v18-' + [guid]::NewGuid())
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

function Update-SqCrxV18Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V18\pack18'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV18 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq 'B312ABAA7DD813F34358D1A6A8865948321E0D01E2419B05D6DC78C6232F24BA') {
        return '340FAFB46F34B613EA52633B1AB46ACA2D6674B642D5AAAF421CDA582C192685'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V18 upgrade pending. Check for a running game or an existing V18 backup.' }
    return $Expected
}
