<#
Downloads AMD's two signed FidelityFX DLLs that FSR 3 frame generation needs (VICTORY_FSR_FRAMEGEN=1) from AMD's
own FidelityFX SDK repository on GitHub, at release v2.4.0, and checks each against its SHA-256 before keeping it.
The DLLs are MIT-licensed but never part of this repository.

  powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Get-FidelityFX.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Get-FidelityFX.ps1 -To 'D:\GTA6\fidelityfx'

The hashes are the ones tshadofr/Leila's engine/build.ps1 pins for the same files, checked again on 2026-12-02.
#>
param([string]$To = 'D:\GTA6\fidelityfx')

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$base = 'https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/v2.4.0/Kits/FidelityFX'
$files = [ordered]@{
    'amd_fidelityfx_loader_dx12.dll'          = 'E2191D3C0828BE45EB8AFFD4E3EC0378F2293ADC345B772A7170EDCF3B021ECB'
    'amd_fidelityfx_framegeneration_dx12.dll' = 'E6843252F58B0341A0D80F6A20BC0D840643EE95BC48C22CAC08745344577BB6'
}
New-Item -ItemType Directory -Force $To | Out-Null
foreach ($name in $files.Keys) {
    $path = Join-Path $To $name
    if ((Test-Path -LiteralPath $path) -and (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -eq $files[$name]) {
        Write-Host "$name is there already."
        continue
    }
    Write-Host "Downloading $name ..."
    Invoke-WebRequest -Uri "$base/signedbin/$name" -OutFile $path -UseBasicParsing
    $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    if ($hash -ne $files[$name]) {
        Remove-Item -LiteralPath $path
        throw "$name does not match its expected SHA-256 (got $hash): removed."
    }
}
Invoke-WebRequest -Uri "$base/docs/license.md" -OutFile (Join-Path $To 'LICENSE.md') -UseBasicParsing
Write-Host "FidelityFX frame generation DLLs ready in $To"
