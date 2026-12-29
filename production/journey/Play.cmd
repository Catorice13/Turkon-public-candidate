@echo off
setlocal
pushd "%~dp0..\.." || exit /b 1
if not exist "turkon\.godot\global_script_class_cache.cfg" goto prepare
if not exist "turkon\_journey_local\pearl\pearl.tscn" goto prepare
if not exist "turkon\_journey_local\silver\companion.tscn" goto prepare
if not exist "turkon\_journey_local\pearl\Pearl.glb.import" goto prepare
if exist "turkon\_journey_local\silver\Airborne.glb.import" goto play
:prepare
powershell.exe -NoProfile -File "%~dp0prepare.ps1"
if errorlevel 1 goto failed
:play
if not defined GODOT set "GODOT=%CD%\..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=godot.exe"
"%GODOT%" --path turkon --resolution 1600x900 ../production/journey/journey.tscn
if errorlevel 1 goto failed
popd
exit /b 0
:failed
popd
pause
exit /b 1
