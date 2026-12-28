@echo off
setlocal
if not defined GODOT set "GODOT=%~dp0..\..\..\..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=godot.exe"
"%GODOT%" --rendering-method forward_plus --rendering-driver d3d12 --path "%~dp0..\..\..\turkon" ../production/events/borrow_shadow/room.tscn -- pairs
if errorlevel 1 pause
