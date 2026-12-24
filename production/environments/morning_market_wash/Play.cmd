@echo off
setlocal
set "GODOT=%~dp0..\..\..\Godot_v4.7.2-stable_win64"
if not exist "%~dp0lab\.godot\imported\EN_DawnQuay.glb-*.scn" (
  "%GODOT%_console.exe" --headless --path "%~dp0lab" --import --quit
  if errorlevel 1 exit /b 1
)
if /I "%~1"=="--check" (
  "%GODOT%_console.exe" --headless --path "%~dp0lab" -- --check
  exit /b
)
start "" "%GODOT%.exe" --path "%~dp0lab"
