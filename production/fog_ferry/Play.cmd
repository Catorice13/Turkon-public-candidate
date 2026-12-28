@echo off
setlocal
set "HERE=%~dp0"
if not defined GODOT set "GODOT=%HERE%..\..\..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=%HERE%..\..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Set GODOT to Godot 4.7.2 first.
  pause
  exit /b 1
)
set "MODE=%*"
if not "%~1"=="" goto play
echo Turkon  /  Two districts
echo G. Market mirror to mall / elevator back to well
echo H. Mall escalator to market / ferry back to mall
echo.
echo Cinematic review only
echo A. Fog Ferry - meet A-Zhe at the market
echo B. Hybrid - live character on a 60 fps plate
echo C. Hybrid - change to corn
echo D. Fog Ferry - meet A-Zhe at the mall
echo E. The Lift Shaft - start at the mall
echo F. The Lift Shaft - start at the market well
echo.
choice /c ABCDEFGH /n /m "G / H / A / B / C / D / E / F ? "
if errorlevel 8 (
  set "MODE=floor mall"
  goto district
)
if errorlevel 7 (
  set "MODE=floor morning"
  goto district
)
if errorlevel 6 (
  set "MODE=shore lift"
) else if errorlevel 5 (
  set "MODE=shore lift mall"
) else if errorlevel 4 (
  set "MODE=shore mall"
) else if errorlevel 3 (
  set "MODE=hybrid corn"
) else if errorlevel 2 (
  set "MODE=hybrid"
) else (
  set "MODE=shore"
)
if not "%MODE:~0,5%"=="shore" goto play
choice /c 1234 /n /m "Party size: 1 / 2 / 3 / 4 ? "
set "MODE=%MODE% %ERRORLEVEL%"
goto play
:district
choice /c 0123 /n /m "0 Start / 1 Blocked return / 2 Open reception / 3 One-way departure ? "
if errorlevel 4 (
  set "MODE=%MODE% focus=outward"
) else if errorlevel 3 (
  set "MODE=%MODE% focus=second"
) else if errorlevel 2 (
  set "MODE=%MODE% focus=first"
)
:play
if "%MODE:~0,5%"=="floor" (
  "%GODOT%" --path "%HERE%..\..\turkon" ../production/room_layouts/connected.tscn -- %MODE%
  if errorlevel 1 pause
  exit /b
)
set "SCRIPT=watch"
if "%MODE:~0,5%"=="shore" set "SCRIPT=quayside"
"%GODOT%" --path "%HERE%..\..\turkon" --resolution 1600x900 --script ../production/fog_ferry/%SCRIPT%.gd -- %MODE%
if errorlevel 1 pause
