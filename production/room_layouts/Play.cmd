@echo off
setlocal
if not defined GODOT set "GODOT=%~dp0..\..\..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=godot.exe"
if not "%~1"=="" goto custom
choice /c 123 /m "1 Dock    2 Food court    3 Tea bridge"
if errorlevel 3 goto tea
if errorlevel 2 (set "THEME=mall") else (set "THEME=morning")
set "SEED=59"
if "%THEME%"=="mall" set "SEED=7"
choice /c 0ABC /m "0 Full floor    A / B / C Jump to room"
set "FOCUS="
if errorlevel 2 set "FOCUS=focus=A"
if errorlevel 3 set "FOCUS=focus=B"
if errorlevel 4 set "FOCUS=focus=C"
goto launch
:tea
set "THEME=morning"
set "SEED=78"
set "FOCUS=focus=T"
:launch
"%GODOT%" --path "%~dp0..\..\turkon" ../production/room_layouts/preview.tscn -- %THEME% seed=%SEED% %FOCUS%
goto done
:custom
"%GODOT%" --path "%~dp0..\..\turkon" ../production/room_layouts/preview.tscn -- %*
:done
if errorlevel 1 pause
