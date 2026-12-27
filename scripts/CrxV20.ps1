# Local CR-X V20 pack migration. Keep the model data outside Git.
function Install-SqCrxV20([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v20'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '236F9DE1A20086FB559E4AD7ADA7E4B34735F1AD2D680155F47D5C05FA783A32'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '82EB20F3F7AC716748F397CD31951D7F6D0C965EC7DDA69A64E906590E377FB4'
    }
    $new = @{
        'own-cars.txt' = '03426BCE665BEDCAD68E63D2D3F394063A8C996790C30026BFC2ABA80D2955E9'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'E386D5574CDBE6F309C7A755548F2BBE8A4EE5182B027DEEC06A4CD92C795B7B'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V20 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v20-' + [guid]::NewGuid())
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

function Update-SqCrxV20Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V20\pack20'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV20 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq '03426BCE665BEDCAD68E63D2D3F394063A8C996790C30026BFC2ABA80D2955E9') {
        return 'E386D5574CDBE6F309C7A755548F2BBE8A4EE5182B027DEEC06A4CD92C795B7B'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V20 upgrade pending. Check for a running game or an existing V20 backup.' }
    return $Expected
}

# Local CR-X V21 pack migration. Keep the model data outside Git.
function Install-SqCrxV21([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v21'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '03426BCE665BEDCAD68E63D2D3F394063A8C996790C30026BFC2ABA80D2955E9'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'E386D5574CDBE6F309C7A755548F2BBE8A4EE5182B027DEEC06A4CD92C795B7B'
    }
    $new = @{
        'own-cars.txt' = 'C01ACF6E14D3F5D165EFDADC4B3D00F87F5837CECABBA0C6A37189B51AF21F61'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '6523FBA34692A984206B56A0FBFE5C01F42247E9E676A470FEF3FBB32570C385'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V21 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v21-' + [guid]::NewGuid())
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

function Update-SqCrxV21Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V21\pack21'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV21 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq 'C01ACF6E14D3F5D165EFDADC4B3D00F87F5837CECABBA0C6A37189B51AF21F61') {
        return '6523FBA34692A984206B56A0FBFE5C01F42247E9E676A470FEF3FBB32570C385'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V21 upgrade pending. Check for a running game or an existing V21 backup.' }
    return $Expected
}

# Local CR-X V22 pack migration. Keep the model data outside Git.
function Install-SqCrxV22([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v22'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = 'C01ACF6E14D3F5D165EFDADC4B3D00F87F5837CECABBA0C6A37189B51AF21F61'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '6523FBA34692A984206B56A0FBFE5C01F42247E9E676A470FEF3FBB32570C385'
    }
    $new = @{
        'own-cars.txt' = '71E77CCD850DAB62E187783E8776909C1F2AC9469848CE6D83093CEBBE7E1C46'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '34737DDB135F273A0266D732E2A5CE96BC61A2DE745053114C5B354AE152D94A'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V22 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v22-' + [guid]::NewGuid())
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

function Update-SqCrxV22Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V22\pack22'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV22 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq '71E77CCD850DAB62E187783E8776909C1F2AC9469848CE6D83093CEBBE7E1C46') {
        return '34737DDB135F273A0266D732E2A5CE96BC61A2DE745053114C5B354AE152D94A'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V22 upgrade pending. Check for a running game or an existing V22 backup.' }
    return $Expected
}

# Local CR-X V23 pack migration. Keep the model data outside Git.
function Install-SqCrxV23([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v23'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '71E77CCD850DAB62E187783E8776909C1F2AC9469848CE6D83093CEBBE7E1C46'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '34737DDB135F273A0266D732E2A5CE96BC61A2DE745053114C5B354AE152D94A'
    }
    $new = @{
        'own-cars.txt' = 'BC6F10FF1828148A705A64C78881851923CAE15D70C05FBCF80099E524755F13'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '033FC794BA7AD86E3E864B62E4A2A1D9EE2B2C128B03203BDF06653D4BDAD279'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V23 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v23-' + [guid]::NewGuid())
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

function Update-SqCrxV23Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V23\pack23'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV23 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq 'BC6F10FF1828148A705A64C78881851923CAE15D70C05FBCF80099E524755F13') {
        return '033FC794BA7AD86E3E864B62E4A2A1D9EE2B2C128B03203BDF06653D4BDAD279'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V23 upgrade pending. Check for a running game or an existing V23 backup.' }
    return $Expected
}

# Local CR-X V24 pack migration. Keep the model data outside Git.
function Install-SqCrxV24([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v24'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = 'BC6F10FF1828148A705A64C78881851923CAE15D70C05FBCF80099E524755F13'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '033FC794BA7AD86E3E864B62E4A2A1D9EE2B2C128B03203BDF06653D4BDAD279'
    }
    $new = @{
        'own-cars.txt' = 'F372158F2C5E87E099FD7323A7EFA5DDE0B9776CF6E079ACF569E71D214C68CA'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'D0C64BA957A16ADBF728D206AE8CD831C1451ABE7AB24F3774A00E8B185C8FEA'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V24 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v24-' + [guid]::NewGuid())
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

function Update-SqCrxV24Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V24\pack24'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV24 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq 'F372158F2C5E87E099FD7323A7EFA5DDE0B9776CF6E079ACF569E71D214C68CA') {
        return 'D0C64BA957A16ADBF728D206AE8CD831C1451ABE7AB24F3774A00E8B185C8FEA'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V24 upgrade pending. Check for a running game or an existing V24 backup.' }
    return $Expected
}

# Local CR-X V25 pack migration. Keep the model data outside Git.
function Install-SqCrxV25([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v25'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = 'F372158F2C5E87E099FD7323A7EFA5DDE0B9776CF6E079ACF569E71D214C68CA'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'D0C64BA957A16ADBF728D206AE8CD831C1451ABE7AB24F3774A00E8B185C8FEA'
    }
    $new = @{
        'own-cars.txt' = '70932185D3FFC9B7D6DD34787EE2F2DD3D3F3910FFBDAC23899171D59AC3661A'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'E700017FEC528F8ED57473EA32A653EA607EEDCD97F304C351EC868C04ED76E7'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V25 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v25-' + [guid]::NewGuid())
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

function Update-SqCrxV25Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V25\pack25'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV25 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq '70932185D3FFC9B7D6DD34787EE2F2DD3D3F3910FFBDAC23899171D59AC3661A') {
        return 'E700017FEC528F8ED57473EA32A653EA607EEDCD97F304C351EC868C04ED76E7'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V25 upgrade pending. Check for a running game or an existing V25 backup.' }
    return $Expected
}

# Local CR-X V26 pack migration. Keep the model data outside Git.
function Install-SqCrxV26([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v26'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '70932185D3FFC9B7D6DD34787EE2F2DD3D3F3910FFBDAC23899171D59AC3661A'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'E700017FEC528F8ED57473EA32A653EA607EEDCD97F304C351EC868C04ED76E7'
    }
    $new = @{
        'own-cars.txt' = 'C8E57520937B9C41A951B3614D734B3DAF54023920D81AACCE6B47A498A98C76'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '3B44DE9587CBF4CADF2CC686306B4503A3CC4769D1F0772DC4A7B94BF736D46B'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V26 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v26-' + [guid]::NewGuid())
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

function Update-SqCrxV26Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V26\pack26'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV26 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq 'C8E57520937B9C41A951B3614D734B3DAF54023920D81AACCE6B47A498A98C76') {
        return '3B44DE9587CBF4CADF2CC686306B4503A3CC4769D1F0772DC4A7B94BF736D46B'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V26 upgrade pending. Check for a running game or an existing V26 backup.' }
    return $Expected
}

# Local CR-X V27 pack migration. Keep the model data outside Git.
function Install-SqCrxV27([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v27'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = 'C8E57520937B9C41A951B3614D734B3DAF54023920D81AACCE6B47A498A98C76'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '3B44DE9587CBF4CADF2CC686306B4503A3CC4769D1F0772DC4A7B94BF736D46B'
    }
    $new = @{
        'own-cars.txt' = '07B4BB40EB67FF56705DD081E535A61987D81DBE4BF3F179F429C9D50168AB54'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'BAADD426750D13B57D34807B10C5313EB8BBF26DA608037383EBFA70EDC783F0'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V27 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v27-' + [guid]::NewGuid())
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

function Update-SqCrxV27Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V27\pack27'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV27 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq '07B4BB40EB67FF56705DD081E535A61987D81DBE4BF3F179F429C9D50168AB54') {
        return 'BAADD426750D13B57D34807B10C5313EB8BBF26DA608037383EBFA70EDC783F0'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V27 upgrade pending. Check for a running game or an existing V27 backup.' }
    return $Expected
}

# Local CR-X V28 pack migration. Keep the model data outside Git.
function Install-SqCrxV28([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v28'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '07B4BB40EB67FF56705DD081E535A61987D81DBE4BF3F179F429C9D50168AB54'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'BAADD426750D13B57D34807B10C5313EB8BBF26DA608037383EBFA70EDC783F0'
    }
    $new = @{
        'own-cars.txt' = '7EEC87AF3F1FF6B67B37DF5E9BAB244E23B10E58C208115D8F5B21B11D0523BD'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '0A4510DB0FAA7F917821FE0DDBB82FA9E5C161FEA4C9CE7AB5193CBC8BE638D7'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V28 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v28-' + [guid]::NewGuid())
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

function Update-SqCrxV28Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V28\pack28'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV28 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq '7EEC87AF3F1FF6B67B37DF5E9BAB244E23B10E58C208115D8F5B21B11D0523BD') {
        return '0A4510DB0FAA7F917821FE0DDBB82FA9E5C161FEA4C9CE7AB5193CBC8BE638D7'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V28 upgrade pending. Check for a running game or an existing V28 backup.' }
    return $Expected
}

# Local CR-X V29 pack migration. Keep the model data outside Git.
function Install-SqCrxV29([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx-v29'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin") -or
        !(Test-Path -LiteralPath "$live\own-cars.txt")) { return }
    $old = @{
        'own-cars.txt' = '7EEC87AF3F1FF6B67B37DF5E9BAB244E23B10E58C208115D8F5B21B11D0523BD'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '0A4510DB0FAA7F917821FE0DDBB82FA9E5C161FEA4C9CE7AB5193CBC8BE638D7'
    }
    $new = @{
        'own-cars.txt' = '21BAF893C6318D9CB2E05DACF653BD863D28ADB037BF36043844A6728390D606'
        'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
        'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '6B30E7D3E2937E1D8AAC69C05F3F08AF01CB844193A02627A784D520B85F756B'
    }
    if ((Get-FileHash -LiteralPath "$live\own-cars.txt" -Algorithm SHA256).Hash -ne $old['own-cars.txt']) { return }
    function Confirm-SqCrxPack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. CR-X V29 upgrade stopped."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    Confirm-SqCrxPack $live $old
    $temp = Join-Path $LauncherHome ('crx-v29-' + [guid]::NewGuid())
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

function Update-SqCrxV29Session([string]$Stage, [string]$Expected) {
    $root = Split-Path -Parent $Stage
    $source = Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V29\pack29'
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) {
        Install-SqCrxV29 $root $source
    }
    $list = Join-Path $root 'own-cars\own-cars.txt'
    if ((Test-Path -LiteralPath $list) -and (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -eq '21BAF893C6318D9CB2E05DACF653BD863D28ADB037BF36043844A6728390D606') {
        return '6B30E7D3E2937E1D8AAC69C05F3F08AF01CB844193A02627A784D520B85F756B'
    }
    if ($Expected -and (Test-Path -LiteralPath "$source\own.bin")) { throw 'CR-X V29 upgrade pending. Check for a running game or an existing V29 backup.' }
    return $Expected
}
