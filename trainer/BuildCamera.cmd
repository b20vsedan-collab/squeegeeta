@echo off
setlocal
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" exit /b 2
rem (12-23) vcvars64.bat calls vswhere.exe by name: the Build Tools do not put its folder on PATH.
set "PATH=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer;%PATH%"
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VC=%%i\VC\Auxiliary\Build\vcvars64.bat"
if not defined VC exit /b 3
call "%VC%" || exit /b 4
cd /d "%~1" || exit /b 5
if not exist build mkdir build
lib /nologo /def:external\vicehook\ViceHook.def /machine:x64 /out:build\ViceHook.lib || exit /b 6
cl /nologo /std:c++17 /O2 /EHsc /MT /LD /utf-8 /W3 /D_CRT_SECURE_NO_WARNINGS /DNOMINMAX /Iexternal\vicehook\inc /Iexternal\reshade /Iexternal\imgui /Isrc /Fobuild\ src\*.cpp /link /LIBPATH:build ViceHook.lib user32.lib psapi.lib /IMPLIB:build\SimpleCamera.lib /OUT:build\SimpleCamera.asi
exit /b %errorlevel%
