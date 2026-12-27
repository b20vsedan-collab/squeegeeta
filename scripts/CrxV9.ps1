# Local CR-X V9 pack migration. Keep the model data outside Git.
function Install-SqCrxV9([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v9'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = 'FA2E1C2636E690659240FA675ED34EA0D198F42C9DAE61318D9356410E35C0E2'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = '439D945C9831D7A64724C50755D9E8AACB907171D2D638373A3B7150C8600D91'
        'own-packs.txt' = '8412D53787B044A4F27FD4BD08E3FE3302A362BF8E280DFA7F6D2C3F046259E7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'B970D02C07F3FF9DEF0EE1483E1256A858DB82DC0D39929DC00F427F1E0D5167'
    }
    $new = @{
        'own-cars.txt' = '6EBD97460C1D9B0DF2F63C7EB17A248ECCC2F02F33DC1422A046C0FEB2F1C3A1'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = '439D945C9831D7A64724C50755D9E8AACB907171D2D638373A3B7150C8600D91'
        'own-packs.txt' = '8412D53787B044A4F27FD4BD08E3FE3302A362BF8E280DFA7F6D2C3F046259E7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '2BF0DA1995392E6C9ACBEA16FF176F71A49E7DB8633262A86A30FB09EA1C1F86'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V9 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v9-' + [guid]::NewGuid())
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

function Update-SqCrxV9Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V9\pack9'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV9 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq '6EBD97460C1D9B0DF2F63C7EB17A248ECCC2F02F33DC1422A046C0FEB2F1C3A1') {
        return '2BF0DA1995392E6C9ACBEA16FF176F71A49E7DB8633262A86A30FB09EA1C1F86'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V9 upgrade pending. Check for a running game or an existing V9 backup.' }
    return $Expected
}
