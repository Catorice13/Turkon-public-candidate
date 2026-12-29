@echo off
setlocal
echo   1. Bun       2. Dumpling    3. Milk
echo   4. Soy       5. Youtiao     6. Lasagna
echo   7. Ice cream 8. Chocolate   9. Bubble tea
echo   0. Qingtuan (boss)
choice /c 1234567890 /n /m "Choose opponent [0-9]: "
set "pick=%errorlevel%"
if "%pick%"=="1" set "foe=bun"
if "%pick%"=="2" set "foe=jiao"
if "%pick%"=="3" set "foe=milk"
if "%pick%"=="4" set "foe=soy"
if "%pick%"=="5" set "foe=stick"
if "%pick%"=="6" set "foe=lasagna"
if "%pick%"=="7" set "foe=ice"
if "%pick%"=="8" set "foe=chocolate"
if "%pick%"=="9" set "foe=tea"
if "%pick%"=="10" set "foe=qingtuan"
if defined foe call "%~dp0Play.cmd" foe=%foe%
