# Standalone local release. No downloads, game-file patches, or shared VISE binaries.
function Get-SqVisfZip {
    Join-Path (Get-SqDownloads) 'VISF-v0.1.33-wip.zip'
}
function Test-SqVisf($Stage) {
    $root="$Stage\visf-0133"
    (Test-Path "$root\ready.txt") -and (Test-Path "$root\bin\bbc_mods.dll") -and (Test-Path "$root\bin\xinput1_4.dll") -and (Test-Path "$root\mods\intimacy\packs")
}
function Install-SqVisf($Stage, $Zip=(Get-SqVisfZip)) {
    if (Test-SqVisf $Stage) { return }
    if (!(Test-Path -LiteralPath $Zip -PathType Leaf)) { throw 'Put VISF-v0.1.33-wip.zip in Downloads first.' }
    $expected='F541DFD34F0BE774779F26480CA414F59A67B4867C5D19B6248B4CF79CAA7E61'
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive=$null
    $stream=[IO.File]::OpenRead($Zip)
    try {
        if ((Get-FileHash -InputStream $stream -Algorithm SHA256).Hash -ne $expected) { throw 'VISF zip differs from the reviewed local 0.1.33 package.' }
        $stream.Position=0
        $archive=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Read)
        $dir=Join-Path $Stage ('visf-stage-'+[guid]::NewGuid())
        $count=0
        foreach ($e in $archive.Entries) {
            $path=$e.FullName
            if ($path -notmatch '^(bin/(bbc_mods|xinput1_4)\.dll|mods/intimacy/packs/[^:]+[.](json|panim)|LICENSE|README.md|CHANGELOG.md)$') { continue }
            $target=[IO.Path]::GetFullPath("$dir\$path")
            if (!$target.StartsWith("$dir\",[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid VISF entry' }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$target)
            $count++
        }
        if ($count -ne 226) { throw "Incomplete VISF package ($count/226)" }
        [IO.File]::WriteAllText("$dir\ready.txt",$expected)
        if (Test-Path "$Stage\visf-0133") { throw 'Incomplete VISF installation. Preserve the old folder before reinstalling.' }
        [IO.Directory]::Move($dir,"$Stage\visf-0133")
    } finally {
        if ($archive) { $archive.Dispose() }
        $stream.Dispose()
    }
}
function Start-SqVisfSession($LauncherHome,$Engine,$Data) {
    if (Get-Process squeegta,larp -ErrorAction SilentlyContinue) { throw 'Close the game before switching sessions.' }
    $stage=Get-SqStage $LauncherHome
    Install-SqVisf $stage
    $bin="$stage\visf-0133\bin"
    $source=Split-Path $Engine
    Copy-SqNewer $Engine "$bin\larp.exe"
    Get-ChildItem -LiteralPath $source -File -Filter *.dll | Where-Object Name -Match '^(msvcp140|vcruntime140(_1)?|SDL3|dxil|dxcompiler)\.dll$' |
        ForEach-Object { Copy-SqNewer $_.FullName "$bin\$($_.Name)" }
    if (Test-Path "$source\D3D12") {
        Get-ChildItem "$source\D3D12" -File | ForEach-Object { Copy-SqNewer $_.FullName "$bin\D3D12\$($_.Name)" }
    }
    Backup-SqSaves $Data $LauncherHome
    return "$bin\larp.exe"
}
