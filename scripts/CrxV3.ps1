# Local CR-X V3 pack migration. Keep the model data outside Git.
function Install-SqCrxV3([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v3'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '8B2C83216B8E16D6197C0099D7880F4A547D88C8A687AE9A6B386A9968365E33'
        'own-packs.txt' = '775FA9C34ECE77F7E6505A8D95A4A91578D041B479B7447C6A445C2A9D698CC7'
        'own-names.txt' = '2DB76461E09CE1E5A6C517C65497C3027BA08C3CD4A14903A397C399A83FC99F'
        'own-packs.bin' = 'B7BDAA4EA6C1DAA64BD822B4ED250B44F37285901E78B617E8F2E892606C3F30'
        'own-cars.txt' = '59EB7E6FF4E5DEF73D842C5DFABDED43CB0EE4B2AEBB8EB7C7BA3D809E5AFF37'
    }
    $new = @{
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'CB56A4F4C3F8D85C9BF12651EDED61990F0A97653852D6571CB66C0FB0FD511B'
        'own-packs.txt' = '775FA9C34ECE77F7E6505A8D95A4A91578D041B479B7447C6A445C2A9D698CC7'
        'own-names.txt' = 'E83F1D94B5113765982FFE5A23F69957DF56C06D8850AD06082C5E50EE8C925C'
        'own-packs.bin' = 'B7BDAA4EA6C1DAA64BD822B4ED250B44F37285901E78B617E8F2E892606C3F30'
        'own-cars.txt' = '164A7CEF95EA279EBD29E82DA09C35D02EA9AF70B19AC6FCC0A8389E851A68F6'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V3 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v3-' + [guid]::NewGuid())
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
