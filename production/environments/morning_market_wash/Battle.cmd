@echo off
setlocal
set "GODOT=%~dp0..\..\..\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT=%~dp0..\..\enemies\jiao_pilot\lab"
set "REPORT=%~dp0review"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0build\stage_combat_scenery.ps1"
if errorlevel 1 goto failure
"%GODOT%" --headless --path "%PROJECT%" --import --quit --log-file "%REPORT%\battle_import.log" >nul 2>&1
if errorlevel 1 goto failure
set "SCENE=res://market/battle.tscn"
if "%~1"=="" set "SCENE=res://market/title.tscn"
"%GODOT%" --path "%PROJECT%" --log-file "%REPORT%\battle_play.log" "%SCENE%" %*
if errorlevel 1 goto failure
exit /b 0
:failure
echo Battle trial failed. Check "%REPORT%\battle_import.log" and "%REPORT%\battle_play.log".
pause
exit /b 1
