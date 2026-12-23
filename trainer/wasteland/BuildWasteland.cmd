@echo off
rem Builds WastelandCore.asi from WastelandCore.cpp: %1 is the source folder, %2 the output folder.
rem Exit codes as BuildCamera.cmd: 2 no Visual Studio installer, 3 no C++ tools, 4 vcvars failed.
setlocal
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" exit /b 2
set "PATH=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer;%PATH%"
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VC=%%i\VC\Auxiliary\Build\vcvars64.bat"
if not defined VC exit /b 3
call "%VC%" >nul || exit /b 4
if not exist "%~2" mkdir "%~2"
cl /nologo /std:c++17 /O2 /EHsc /MT /LD /W3 /D_CRT_SECURE_NO_WARNINGS /Fo"%~2\WastelandCore.obj" "%~1\WastelandCore.cpp" /link user32.lib /OUT:"%~2\WastelandCore.asi"
exit /b %errorlevel%
