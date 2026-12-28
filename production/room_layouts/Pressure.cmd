@echo off
setlocal
set "HOSTFILE=%~dp0..\.tools\pressure-host.local"
if not exist "%HOSTFILE%" goto denied
set "PERFPC="
set /p PERFPC=<"%HOSTFILE%"
if not defined PERFPC goto denied
if /i not "%COMPUTERNAME%"=="%PERFPC%" goto denied
if not defined GODOT set "GODOT=%~dp0..\..\..\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT%" set "GODOT=godot.exe"
if /i "%~1"=="regression" goto regression
if /i "%~1"=="baseline" goto baseline
if not "%~1"=="" exit /b 2
choice /c RD /m "R Playable scene regression (3 rooms x 3 runs)    D Diagnostic probes"
if errorlevel 2 goto diagnostic
if errorlevel 1 goto regression
exit /b 2
:baseline
powershell.exe -NoProfile -File "%~dp0tests\performance.ps1" -Mode Baseline
exit /b %errorlevel%
:regression
powershell.exe -NoProfile -File "%~dp0tests\performance.ps1" -Mode Regression
set "CODE=%errorlevel%"
if "%~1"=="" pause
exit /b %CODE%
:diagnostic
set "SCENE=morning seed=55"
choice /c 123 /m "1 Moon cove    2 Watermill    3 Cinema"
if errorlevel 2 set "SCENE=morning seed=21 mill"
if errorlevel 3 set "SCENE=mall seed=43"
set "AA=4"
choice /c 123 /m "MSAA: 1 Default 4x    2 Reduced 2x    3 Off"
if errorlevel 2 set "AA=2"
if errorlevel 3 set "AA=off"
set "MODE="
choice /c 1234 /m "1 Quick stress    2 Compare 1P / 2P / 4P    3 Items + sauces    4 Render profile"
if errorlevel 2 set "MODE=compare"
if errorlevel 3 set "MODE=focus"
if errorlevel 4 set "MODE=render"
echo Diagnostic only. May substitute timed components. Not a regression result.
"%GODOT%" --path "%~dp0..\..\turkon" --resolution 1920x1080 --disable-vsync --max-fps 0 --script ../production/room_layouts/tests/pressure.gd -- %SCENE% msaa=%AA% %MODE%
set "CODE=%errorlevel%"
pause
exit /b %CODE%
:denied
echo HOST ONLY. Do not run pressure tests on Claude's VM.
exit /b 2
