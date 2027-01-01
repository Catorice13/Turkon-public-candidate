@echo off
setlocal
if not defined GODOT set "GODOT=%~dp0..\..\..\..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=%~dp0..\..\..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=godot.exe"
set "MODE=%~1"
if not defined MODE (
  echo   1. Turkon gold seal
  echo   2. Morning market
  echo   3. Mall
  choice /c 123 /n /m "Choose [1, 2, 3]: "
  if errorlevel 2 set "MODE=morning"
  if errorlevel 3 set "MODE=mall"
)
set "SCENE=showcase"
set "OPTIONS="
if /i "%MODE%"=="morning" (
  set "SCENE=room"
  set "OPTIONS=morning seed=55 focus=SC"
)
if /i "%MODE%"=="mall" (
  set "SCENE=room"
  set "OPTIONS=mall seed=43 focus=HC"
)
"%GODOT%" --path "%~dp0..\..\..\turkon" ../production/rewards/mint/%SCENE%.tscn -- %OPTIONS%
if errorlevel 1 pause
