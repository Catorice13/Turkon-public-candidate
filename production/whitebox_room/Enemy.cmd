@echo off
setlocal
echo   1. Bun       2. Dumpling    3. Milk
echo   4. Soy       5. Youtiao     6. Lasagna
echo   7. Ice cream 8. Chocolate   9. Bubble tea
echo   E. Tea egg   G. Guokui      D. Douhua pair
echo   R. Roujiamo  C. Spring roll T. Sugar triangle
echo   0. Qingtuan (boss)
echo   Q. Qingtuan, second phase only
echo   S. Four Sushi (boss, belt sushi shop)
choice /c 1234567890QSEGDRCT /n /m "Choose opponent [0-9, E, G, D, R, C, T, Q, S]: "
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
if "%pick%"=="11" set "foe=qingtuan2"
if "%pick%"=="12" goto sushi
if "%pick%"=="13" set "foe=egg"
if "%pick%"=="14" set "foe=guokui"
if "%pick%"=="15" set "foe=douhua"
if "%pick%"=="16" set "foe=roujiamo"
if "%pick%"=="17" set "foe=chunjuan"
if "%pick%"=="18" set "foe=tangsanjiao"
if defined foe call "%~dp0Play.cmd" foe=%foe% %*
exit /b

:sushi
echo.
echo   1. The whole fight, random order
echo   2. The whole fight, I pick the order
echo   3. Last one standing: starts enraged
echo   4. Last one standing: opens with its ultimate
choice /c 1234 /n /m "Choose [1-4]: "
set "mode=%errorlevel%"
if "%mode%"=="1" call "%~dp0Play.cmd" foe=sushi %*
if "%mode%"=="1" exit /b
echo.
echo   1. Mango     2. Roe     3. Eel     4. Avocado
if "%mode%"=="2" goto order
if "%mode%"=="3" set "extra="
if "%mode%"=="4" set "extra=ult"
if not "%mode%"=="3" if not "%mode%"=="4" exit /b
call :which "Which sushi [1-4]: "
if defined who call "%~dp0Play.cmd" foe=sushi last=%who% %extra% %*
exit /b

:order
call :which "First [1-4]: "
set "a=%who%"
call :which "Second [1-4]: "
set "b=%who%"
call :which "Third [1-4]: "
set "c=%who%"
if defined a if defined b if defined c call "%~dp0Play.cmd" foe=sushi order=%a%,%b%,%c% %*
exit /b

:which
set "who="
choice /c 1234 /n /m %1
set "n=%errorlevel%"
if "%n%"=="1" set "who=mango"
if "%n%"=="2" set "who=roe"
if "%n%"=="3" set "who=eel"
if "%n%"=="4" set "who=avocado"
exit /b
