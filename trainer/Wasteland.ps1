# SqueeGTA VI Wasteland: the third launcher. The Trainer's code, mods and data (Trainer.ps1 -Wasteland), its own save
# copy (squeegeeta-data\trainer\wasteland\data) and settings (wasteland-settings.json, wasteland-mode.json).
# The first run puts a "SqueeGTA VI Wasteland" shortcut on the desktop beside the Trainer's, started the same way.
$ErrorActionPreference='Stop'
$desktop=[Environment]::GetFolderPath('Desktop')
$link=Join-Path $desktop 'SqueeGTA VI Wasteland.lnk'
$trainerLink=Join-Path $desktop 'SqueeGTA VI Trainer.lnk'
if (!(Test-Path -LiteralPath $link) -and (Test-Path -LiteralPath $trainerLink)) {
    try {
        $shell=New-Object -ComObject WScript.Shell
        $from=$shell.CreateShortcut($trainerLink)
        $to=$shell.CreateShortcut($link)
        $to.TargetPath=$from.TargetPath
        $to.Arguments=$from.Arguments.Replace('Trainer.ps1','Wasteland.ps1')
        $to.WorkingDirectory=$from.WorkingDirectory
        $to.WindowStyle=$from.WindowStyle
        $to.IconLocation=$from.IconLocation
        $to.Save()
    } catch { }
}
& (Join-Path $PSScriptRoot 'Trainer.ps1') -Wasteland @args
