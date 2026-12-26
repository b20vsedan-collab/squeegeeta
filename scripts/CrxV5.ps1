# Local CR-X V5 pack migration. Keep the model data outside Git.
function Install-SqCrxV5([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v5'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-packs.bin' = 'B7BDAA4EA6C1DAA64BD822B4ED250B44F37285901E78B617E8F2E892606C3F30'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '5F4564E2EF699C3A8082132E76092ADF28F95D6E765F806561DD11BF5800CDA1'
        'own-cars.txt' = 'B0148194334D09F46E5C4C7C98A9B6B01E4CBA61AEEFFD7E9AD438295F305437'
        'own-names.txt' = 'E83F1D94B5113765982FFE5A23F69957DF56C06D8850AD06082C5E50EE8C925C'
        'own-packs.txt' = '775FA9C34ECE77F7E6505A8D95A4A91578D041B479B7447C6A445C2A9D698CC7'
    }
    $new = @{
        'own-packs.bin' = '439D945C9831D7A64724C50755D9E8AACB907171D2D638373A3B7150C8600D91'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '7391ADBDF7430FBBA737C3DCFD6BAFF5D5ED00B5D32CECB451C29BF9313CDD2C'
        'own-cars.txt' = '68B6BCB18338604835405AE26877D877C236B40FB89979857B5160C5235309C9'
        'own-names.txt' = 'E83F1D94B5113765982FFE5A23F69957DF56C06D8850AD06082C5E50EE8C925C'
        'own-packs.txt' = '8412D53787B044A4F27FD4BD08E3FE3302A362BF8E280DFA7F6D2C3F046259E7'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V5 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v5-' + [guid]::NewGuid())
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
