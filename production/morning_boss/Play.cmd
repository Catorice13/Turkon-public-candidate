@echo off
rem Morning market boss room. Double-click to play.
rem Extra words are passed on, for example:  Play.cmd duo   /   Play.cmd foe=qingtuan2 weapon=corn
setlocal
set "HERE=%~dp0"
if "%~1"=="" goto ask
echo %* | findstr /i /c:"foe=" >nul
if not errorlevel 1 goto start
:ask
echo   0. Qingtuan (boss), from the first phase
echo   Q. Qingtuan, second phase only
choice /c 0Q /n /m "Choose [0, Q]: "
if errorlevel 2 (set "FOE=foe=qingtuan2") else (set "FOE=foe=qingtuan")
:start
if not defined GODOT if exist "%HERE%..\..\..\Godot_v4.7.2-stable_win64.exe" set "GODOT=%HERE%..\..\..\Godot_v4.7.2-stable_win64.exe"
if not defined GODOT if exist "%HERE%..\..\Godot_v4.7.2-stable_win64.exe" set "GODOT=%HERE%..\..\Godot_v4.7.2-stable_win64.exe"
if not defined GODOT for %%G in (Godot_v4.7.2-stable_win64.exe godot.exe) do if not defined GODOT for /f "delims=" %%P in ('where %%G 2^>nul') do if not defined GODOT set "GODOT=%%P"
if not defined GODOT (
  echo Godot 4.7.2 was not found. Put Godot_v4.7.2-stable_win64.exe in the repository folder, or set GODOT to its full path.
  pause
  exit /b 1
)
rem VMware's virtual graphics card crashes Windows when Godot uses it. If it is the only card, draw on the CPU instead.
set "DRAW="
for /f %%S in ('powershell -NoProfile -Command "$c = @(Get-CimInstance Win32_VideoController | Where-Object PNPDeviceID -like 'PCI\*'); if ($c.Count -and -not ($c | Where-Object PNPDeviceID -notlike 'PCI\VEN_15AD*')) { 'software' }" 2^>nul') do set "DRAW=--rendering-method forward_plus --rendering-driver d3d12 --gpu-index 1"
if defined DRAW echo VMware graphics card found: drawing on the CPU. Slow, but the picture is the full Forward+ one.
"%GODOT%" %DRAW% --path "%HERE%..\..\turkon" ../production/morning_boss/room.tscn -- %FOE% %*
if errorlevel 1 pause
