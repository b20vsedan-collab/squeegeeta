# Local CR-X V8 pack migration. Keep the model data outside Git.
function Install-SqCrxV8([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v8'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '7B45ED2000BBB95BCCCBE4ED5CD33601F236FDCD1721974D2FAF89317C5D4E2E'
        'own-names.txt' = 'E83F1D94B5113765982FFE5A23F69957DF56C06D8850AD06082C5E50EE8C925C'
        'own-packs.bin' = '439D945C9831D7A64724C50755D9E8AACB907171D2D638373A3B7150C8600D91'
        'own-packs.txt' = '8412D53787B044A4F27FD4BD08E3FE3302A362BF8E280DFA7F6D2C3F046259E7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '9B3E1DCD874D1350020D7278B213055180138A7358B17AECF90070A4D4411703'
    }
    $combo = @{
        'own-cars.txt' = '4416A3B52C5AD127789E3173D683EAD92D45F54ECF0FEEA082D96FF736385626'
        'own-names.txt' = '08847B51BA415A56927581021A1B2FE30A817B6C65DFA4C130A74CA2790EB195'
        'own-packs.bin' = 'A6490A7CBF6E61383CDC29C23B691A9E24C5CFC1CB4FFA1DC3BDCA7F3B5ACB0F'
        'own-packs.txt' = '0C757D1A8C95C70EBB2DFC406C7BFD333A89A16B41CBBBFF6B0584495913EEC5'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'E3017EA8C7796F6C5048217484FE94C2DAE3ED66F67E87790EE42586E2370C14'
    }
    $current = (Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash
    if ($current -eq $combo['own-cars.txt']) { $old = $combo }
    $new = @{
        'own-cars.txt' = 'FA2E1C2636E690659240FA675ED34EA0D198F42C9DAE61318D9356410E35C0E2'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = '439D945C9831D7A64724C50755D9E8AACB907171D2D638373A3B7150C8600D91'
        'own-packs.txt' = '8412D53787B044A4F27FD4BD08E3FE3302A362BF8E280DFA7F6D2C3F046259E7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'B970D02C07F3FF9DEF0EE1483E1256A858DB82DC0D39929DC00F427F1E0D5167'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V8 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v8-' + [guid]::NewGuid())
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

function Update-SqCrxV8Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V8\pack8'
    if ((Test-Path -LiteralPath "$root\own-cars\own-cars.txt") -and (Get-FileHash -LiteralPath "$root\own-cars\own-cars.txt").Hash -eq '4416A3B52C5AD127789E3173D683EAD92D45F54ECF0FEEA082D96FF736385626') { $Expected = 'E3017EA8C7796F6C5048217484FE94C2DAE3ED66F67E87790EE42586E2370C14' }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV8 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq 'FA2E1C2636E690659240FA675ED34EA0D198F42C9DAE61318D9356410E35C0E2') {
        return 'B970D02C07F3FF9DEF0EE1483E1256A858DB82DC0D39929DC00F427F1E0D5167'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V8 upgrade pending. Check for a running game or an existing V8 backup.' }
    return $Expected
}
