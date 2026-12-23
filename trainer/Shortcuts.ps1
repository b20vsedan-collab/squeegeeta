function New-SqueegeetaShortcuts($Repo,$Tools,$Desktop) {
    # (12-23) No hidden window and no policy bypass: that pair is how malware starts PowerShell, and behaviour-based
    # antivirus watches for it. Local scripts are allowed for this user instead (RemoteSigned, as developers set it);
    # only where a policy of the PC forbids that does the bypass stay. The window starts minimized.
    if ((Get-ExecutionPolicy) -notin 'RemoteSigned','Unrestricted','Bypass') {
        try { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -ErrorAction Stop } catch { }
    }
    $bypass = if ((Get-ExecutionPolicy) -in 'RemoteSigned','Unrestricted','Bypass') { '' } else { '-ExecutionPolicy Bypass ' }
    $shell = New-Object -ComObject WScript.Shell
    $regular = Join-Path $Repo 'scripts\Squeegeeta.ps1'
    $trainer = Join-Path $Tools 'Trainer.ps1'
    $icon = Join-Path $Tools 'Trainer.ico'
    foreach ($item in $regular,$trainer,$icon) {
        if (!(Test-Path -LiteralPath $item)) { throw "Missing $item" }
    }
    foreach ($name in 'SqueeGTA VI','SqueeGTA VI Trainer') {
        $isTrainer = $name -like '* Trainer'
        $path = Join-Path $Desktop "$name.lnk"
        $exists = Test-Path -LiteralPath $path
        $link = $shell.CreateShortcut($path)
        $scriptPath = if ($isTrainer) { $trainer } else { $regular }
        $link.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $link.Arguments = "-NoProfile $bypass-File `"$scriptPath`""
        $link.WindowStyle = 7
        $link.WorkingDirectory = $Repo
        if ($isTrainer) { $link.IconLocation = "$icon,0" }
        elseif (!$exists -or !$link.IconLocation) {
            $logo = Join-Path $env:USERPROFILE 'Downloads\gta-vi-logo.ico'
            $link.IconLocation = if (Test-Path $logo) { "$logo,0" } else { "$env:SystemRoot\System32\shell32.dll,137" }
        }
        $link.Save()
        if (!$shell.CreateShortcut($path).Arguments.Contains($scriptPath)) { throw "Shortcut verification failed for $name" }
    }
}
