@echo off
setlocal
set "GRAYBOX_ENGINE=%~dp0..\..\Godot_v4.7.2-stable_win64.exe"
if exist "%GRAYBOX_ENGINE%" (
    "%GRAYBOX_ENGINE%" --path "%~dp0." %*
) else (
    echo Godot 4.7.2 was not found in the Turkon workspace root.
    exit /b 1
)
