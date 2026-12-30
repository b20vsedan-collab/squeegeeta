$ErrorActionPreference='Stop'
$t='D:\GTA6\Squeegeeta\squeegeeta-data\car-tools';$w="$t\work\fireblade";$env:W=$w;$env:T=$t;$env:OPENSIX_DATA_FOLDER="$t\data";$py="C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe";
function Assert-BuildSuccess { if($LASTEXITCODE -ne 0){throw "Build failed with $LASTEXITCODE. Check fbshop logs."} }
if(!(Test-Path fbshop/tool/opensix.exe)){throw 'Prepare patched tool first (README)'}
if(Test-Path fbshop/stockparts/list.txt){throw 'Use fresh scratch folder to avoid duplicate stock part rows'}
New-Item -ItemType Directory -Force fbshop/parts,fbshop/packs | Out-Null
$builder=(Get-Content "$PSScriptRoot/../squeecars/Program.cs" -Raw).Replace('0x97ADA064]', '0x97ADA064, 0x5A323121, 0x70E8DE62]')
if(!$builder.Contains('0x70E8DE62')){throw 'Check mirror slot handling'}
Set-Content fbshop/builder/Program.cs $builder -Encoding UTF8
foreach($project in 'builder','ex','move','palette','picture'){
 dotnet build (Get-ChildItem "fbshop/$project/*.csproj").FullName -c Release -p:NuGetAudit=false --source "$env:USERPROFILE\.nuget\packages"
 Assert-BuildSuccess
}
dotnet fbshop/ex/bin/Release/net10.0/squeecars.dll D:/GTA6 sfb1000 fbshop/stockparts
Assert-BuildSuccess
foreach($step in 'art','build','shop'){
 & $py "fbshop/$step.py"
 Assert-BuildSuccess
}
dotnet fbshop/move/bin/Release/net10.0/squeecars.dll *> fbshop/moved.log
Assert-BuildSuccess
if((Select-String 'FAILED' fbshop/moved.log) -or (Get-ChildItem fbshop/parts/*.bin).Count -ne 78){throw 'Inspect moved.log'}
& fbshop/port.ps1
Assert-BuildSuccess
dotnet fbshop/picture/bin/Release/net10.0/squeecars.dll D:/GTA6 fbshop/own-picture.bin 4096 "$t\..\launcher\own-cars\own-picture.bin" 5351464952454240=fbshop/paint.bin 5351464952454250=fbshop/blank.bin *> fbshop/tx.log
Assert-BuildSuccess
$env:OPENSIX_DATA_FOLDER="$t\data"
$dir="$pwd\fbshop"
Copy-Item "$dir\build\fireblade.o6veh" "$dir\fireblade.o6veh" -Force
dotnet "$dir\builder\bin\Release\net10.0\squeecars.dll" build D:/GTA6 "$t\..\launcher\mods-session\cars\opensix-lite.txt" "$dir\packs" "sfb1000=Honda CBR1000RR=$dir\fireblade.o6veh" *> "$dir\pack.log"
if($LASTEXITCODE -eq 0){
$designs=(Get-Content "$dir\palette.txt").Split(' ')
dotnet "$dir\palette\bin\Release\net10.0\squeecars.dll" "$dir\packs" fireblade 5DC1FB6D 36B5133A @designs *> "$dir\lv.log"
if($LASTEXITCODE -eq 0){Copy-Item "$dir\own-picture.bin" "$dir\packs\own-picture.bin"}
}
Assert-BuildSuccess
& $py fbshop/roundtrip.py
Assert-BuildSuccess
