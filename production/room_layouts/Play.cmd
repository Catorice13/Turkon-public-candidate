@echo off
setlocal
if not defined GODOT set "GODOT=%~dp0..\..\..\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=godot.exe"
if not "%~1"=="" goto custom
echo 1 Dock    2 Food court    3 Tea bridge    4 Tea walk    5 Tea islands
choice /c 123456789 /m "6 Dessert    7 Breakfast    8 Rain quay    9 Dining and atrium"
if errorlevel 9 goto galleries
if errorlevel 8 goto strand
if errorlevel 7 goto breakfast
if errorlevel 6 goto dessert
if errorlevel 5 goto islands
if errorlevel 4 goto walk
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
:galleries
set "THEME=mall"
set "SEED=43"
set "FOCUS="
echo Dining: A Flower window    B Sushi conveyor    C Corner booths
echo Atrium: D Paper moon       E Teatime           F Cinema
choice /c 0ABCDEF /m "0 Full floor    A-F Jump to room"
if errorlevel 2 set "FOCUS=focus=LA"
if errorlevel 3 set "FOCUS=focus=LB"
if errorlevel 4 set "FOCUS=focus=LC"
if errorlevel 5 set "FOCUS=focus=HA"
if errorlevel 6 set "FOCUS=focus=HB"
if errorlevel 7 set "FOCUS=focus=HC"
goto launch
:strand
set "THEME=morning"
set "SEED=55"
set "FOCUS="
choice /c 0ABC /m "0 Full floor (B+C)    A Sky mirror    B Tide ridge    C Moon cove"
if errorlevel 2 set "FOCUS=focus=SA"
if errorlevel 3 set "FOCUS=focus=SB"
if errorlevel 4 set "FOCUS=focus=SC"
if "%FOCUS%"=="focus=SA" set "SEED=21"
goto launch
:breakfast
set "THEME=morning"
set "SEED=21"
set "FOCUS="
choice /c 0ABC /m "0 Full floor    A Steamer alley    B Watermill    C Willow ferry"
if errorlevel 2 set "FOCUS=focus=VA"
if errorlevel 3 set "FOCUS=focus=VB"
if errorlevel 4 set "FOCUS=focus=VC"
goto launch
:dessert
set "THEME=mall"
set "SEED=73"
set "FOCUS="
choice /c 0ABC /m "0 Full floor    A Strawberry carousel    B Gelato    C Crescent bakery"
if errorlevel 2 set "FOCUS=focus=DA"
if errorlevel 3 set "FOCUS=focus=DB"
if errorlevel 4 set "FOCUS=focus=DC"
goto launch
:tea
set "THEME=morning"
set "SEED=78"
set "FOCUS=focus=T"
goto launch
:walk
set "THEME=morning"
set "SEED=14"
set "FOCUS=focus=TB"
goto launch
:islands
set "THEME=morning"
set "SEED=33"
set "FOCUS=focus=TC"
:launch
"%GODOT%" --path "%~dp0..\..\turkon" ../production/room_layouts/preview.tscn -- %THEME% seed=%SEED% %FOCUS%
goto done
:custom
"%GODOT%" --path "%~dp0..\..\turkon" ../production/room_layouts/preview.tscn -- %*
:done
if errorlevel 1 pause
