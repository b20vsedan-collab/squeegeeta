function Get-ProgressHash($dir) {
    $lines=foreach ($part in 'saves','storage') {
        if (Test-Path "$dir\$part") {
            Get-ChildItem "$dir\$part" -File -Recurse -Force | Sort-Object FullName | ForEach-Object {
                $_.FullName.Substring($dir.Length)+(Get-FileHash -LiteralPath $_.FullName).Hash
            }
        }
    }
    return ($lines -join '|')
}
function Copy-Progress($root,$original) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before copying progress.' }
    if (!(Get-ChildItem "$original\saves" -File -Force -Recurse)) { throw 'No regular saves found.' }
    $live="$root\data\7952987A"
    $hash=Get-ProgressHash $original
    if ((Test-Path $live) -and (Get-ProgressHash $live) -eq $hash) { return 'Already matches regular saves.' }
    $tag=(Get-Date -Format 'yyyyMMdd-HHmmss-fff')
    $new="$root\seed-$tag"
    $backup="$root\backups\$tag"
    New-Item -ItemType Directory -Force $new,"$root\data","$root\backups"|Out-Null
    if (Test-Path $live) {
        Get-ChildItem $live -Force | Where-Object Name -NotIn 'saves','storage','temp','playtime.lock' | Copy-Item -Destination $new -Recurse -Force
    } else {
        foreach ($item in 'settings.ini','controls.ini','menu_style.ini') {
            if (Test-Path "$original\$item") { Copy-Item "$original\$item" $new }
        }
    }
    foreach ($part in 'saves','storage') {
        if (Test-Path "$original\$part") { Copy-Item "$original\$part" $new -Recurse -Force }
    }
    if ((Get-ProgressHash $new) -ne $hash -or (Get-ProgressHash $original) -ne $hash) { throw 'Save copy changed during verification. Original profiles untouched.' }
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Game started during copy.' }
    if (Test-Path $live) { [IO.Directory]::Move($live,$backup) }
    try { [IO.Directory]::Move($new,$live) } catch {
        if (Test-Path $backup) { [IO.Directory]::Move($backup,$live) }
        throw
    }
    return "Copied regular progress. Previous trainer profile kept in backups\$tag"
}
function Write-ProfileText($file,$value) {
    $dir=Split-Path $file
    [void][IO.Directory]::CreateDirectory($dir)
    $temp="$file.$([guid]::NewGuid()).tmp"
    [IO.File]::WriteAllText($temp,$value,[Text.UTF8Encoding]::new($false))
    if (Test-Path $file) { [IO.File]::Replace($temp,$file,"$file.previous") }
    else { [IO.File]::Move($temp,$file) }
}
function Read-ObjectFile($path) {
    $values=@{}
    if (Test-Path $path) {
        $obj=Get-Content $path -Encoding UTF8 -Raw | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) { $values[$p.Name]=$p.Value }
    }
    return $values
}
function Read-MenuValues($path) {
    $values=@{}
    $inside=$false
    if (Test-Path $path) {
        foreach ($line in [IO.File]::ReadAllLines($path)) {
            if ($line -match '^\s*\[([^\]]+)\]') { $inside=$Matches[1] -eq 'menu' }
            elseif ($inside -and $line -match '^\s*(\w+)\s*=\s*([^;\s]+)') { $values[$Matches[1]]=$Matches[2] }
        }
    }
    return $values
}
function Write-MenuValues($path,$values) {
    if (!$values.Count) { return }
    $lines=[Collections.Generic.List[string]]::new()
    if (Test-Path $path) { $lines.AddRange([IO.File]::ReadAllLines($path)) }
    $section=-1
    $inside=$false
    $found=@{}
    for ($i=0;$i -lt $lines.Count;$i++) {
        if ($lines[$i] -match '^\s*\[([^\]]+)\]') {
            $inside=$Matches[1] -eq 'menu'
            if ($inside) { $section=$i }
        } elseif ($inside -and $lines[$i] -match '^(\s*(\w+)\s*=\s*)[^;\s]*(.*)$') {
            $key=$Matches[2]
            if ($values.ContainsKey($key)) {
                $lines[$i]=$Matches[1]+$values[$key]+$Matches[3]
                $found[$key]=1
            }
        }
    }
    if ($section -lt 0) { $section=$lines.Count; $lines.Add('[menu]') }
    foreach ($key in $values.Keys) {
        if (!$found[$key]) { $lines.Insert($section+1,"$key=$($values[$key])") }
    }
    Write-ProfileText $path (($lines -join [Environment]::NewLine)+[Environment]::NewLine)
}
function Read-Startup($root,$fields) {
    $menu=Read-MenuValues "$root\mods\ViceMenu.ini"
    $time=Read-ObjectFile "$root\mods\scripts\time\store.json"
    $result=Read-ObjectFile "$root\custom.json"
    $pending=Read-ObjectFile "$root\pending.json"
    foreach ($p in $fields.PSObject.Properties) {
        $key=$p.Name
        $field=$p.Value
        $value=$field.default
        if ($field.source -eq 'custom') {
            if ($result.ContainsKey($key)) { $value=$result[$key] }
        } elseif ($field.source -eq 'time') {
            if ($time.ContainsKey($key)) {
                if ($key -eq 'speed') { $value=[int]$time[$key]-1 } else { $value=[int][bool]$time[$key] }
            }
        } elseif ($menu.ContainsKey($key)) {
            if ($key -eq 'language') { $value=@('auto','en','zh-CN').IndexOf($menu[$key]) }
            elseif ($menu[$key] -match '^\d+$') { $value=[int]$menu[$key] }
        }
        if ($pending.ContainsKey($key)) { $value=$pending[$key] }
        if ($value -lt 0 -or $value -ge $field.options.Count) { $value=$field.default }
        $result[$key]=[int]$value
    }
    return $result
}
function Save-Startup {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before editing trainer settings.' }
    $pending=Read-ObjectFile "$home_\pending.json"
    $custom=@{}
    foreach ($key in $script:trainerControls.Keys) {
        $value=$script:trainerControls[$key].SelectedIndex
        if ($value -lt 0) { throw "Choose a value for $key" }
        if ($script:catalog.fields.$key.source -eq 'custom') { $custom[$key]=$value }
        elseif ($value -ne $script:initialValues[$key]) { $pending[$key]=$value }
    }
    Write-ProfileText "$home_\custom.json" ($custom|ConvertTo-Json)
    Write-ProfileText "$home_\pending.json" ($pending|ConvertTo-Json)
    foreach ($key in $script:trainerControls.Keys) { $script:initialValues[$key]=$script:trainerControls[$key].SelectedIndex }
}
function Apply-Startup($root,$fields) {
    $pending=Read-ObjectFile "$root\pending.json"
    $timePath="$root\mods\scripts\time\store.json"
    $time=Read-ObjectFile $timePath
    $timeChanged=$false
    $menu=@{}
    foreach ($key in $pending.Keys) {
        $field=$fields.$key
        $value=[int]$pending[$key]
        if (!$field -or $value -lt 0 -or $value -ge $field.options.Count) { throw "Invalid option $key" }
        if ($field.source -eq 'time') {
            $timeChanged=$true
            if ($key -eq 'speed') { $time[$key]=$value+1 } else { $time[$key]=[bool]$value }
        } elseif ($key -eq 'language') { $menu[$key]=@('auto','en','zh-CN')[$value] }
        else { $menu[$key]=$value }
    }
    if ($timeChanged) { Write-ProfileText $timePath ($time|ConvertTo-Json -Depth 30) }
    Write-MenuValues "$root\mods\ViceMenu.ini" $menu
    $custom=Read-ObjectFile "$root\custom.json"
    $lines=foreach ($key in $custom.Keys) { "$key=$($custom[$key])" }
    Write-ProfileText "$root\mods\scripts\Squeegeeta\startup.txt" ($lines -join [Environment]::NewLine)
    Write-ProfileText "$root\pending.json" '{}'
}
