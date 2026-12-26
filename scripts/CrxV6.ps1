# Local CR-X V6 pack migration. Keep the model data outside Git.
function Install-SqCrxV6([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v6'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-packs.bin' = '439D945C9831D7A64724C50755D9E8AACB907171D2D638373A3B7150C8600D91'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '7391ADBDF7430FBBA737C3DCFD6BAFF5D5ED00B5D32CECB451C29BF9313CDD2C'
        'own-cars.txt' = '68B6BCB18338604835405AE26877D877C236B40FB89979857B5160C5235309C9'
        'own-names.txt' = 'E83F1D94B5113765982FFE5A23F69957DF56C06D8850AD06082C5E50EE8C925C'
        'own-packs.txt' = '8412D53787B044A4F27FD4BD08E3FE3302A362BF8E280DFA7F6D2C3F046259E7'
    }
    $new = @{
        'own-cars.txt' = '7B45ED2000BBB95BCCCBE4ED5CD33601F236FDCD1721974D2FAF89317C5D4E2E'
        'own-names.txt' = 'E83F1D94B5113765982FFE5A23F69957DF56C06D8850AD06082C5E50EE8C925C'
        'own-packs.bin' = '439D945C9831D7A64724C50755D9E8AACB907171D2D638373A3B7150C8600D91'
        'own-packs.txt' = '8412D53787B044A4F27FD4BD08E3FE3302A362BF8E280DFA7F6D2C3F046259E7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '9B3E1DCD874D1350020D7278B213055180138A7358B17AECF90070A4D4411703'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V6 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v6-' + [guid]::NewGuid())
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

# Run before reading the redirect table even if the Cars page was never opened.
function Update-SqCrxSession([string]$Stage) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V6\pack6'
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if (!(Test-Path -LiteralPath $list)) { return }
    $v5 = '68B6BCB18338604835405AE26877D877C236B40FB89979857B5160C5235309C9'
    $v6 = '7B45ED2000BBB95BCCCBE4ED5CD33601F236FDCD1721974D2FAF89317C5D4E2E'
    $hash = (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash
    if ($hash -eq $v5 -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV6 $root $source
        $hash = (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash
        if ($hash -eq $v5) { throw 'CR-X V5 is still installed. V6 could not be applied. Check for a running game or an existing V6 backup.' }
    }
    if ($hash -eq $v6) { return '9B3E1DCD874D1350020D7278B213055180138A7358B17AECF90070A4D4411703' }
}
function Confirm-SqCrxSession([string]$Stage, [string]$Expected, [string]$Key = 'crx91') {
    $stamp = [IO.File]::ReadAllText("$Stage\cars\own-tail.txt").Split(' ')[0].Split('+')
    if ($Expected -and $Expected -notin $stamp) { throw 'CR-X was installed but the session archive still points to a different pack.' }
    $model = Get-SqOwnCars $Stage | Where-Object Key -eq $Key | Select-Object -First 1
    $line = "$(Get-Date -Format s) $($model.Name) session $($stamp -join '+')"
    [IO.File]::AppendAllText("$Stage\cars\crx-session.log", $line + [Environment]::NewLine)
}
