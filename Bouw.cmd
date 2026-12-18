@echo off
setlocal
cd /d "%~dp0"
echo Halteblik 3.1.1 - Garmin Venu 4
choice /c AB /m "A = 41 mm, B = 45 mm"
if errorlevel 3 goto fout
if errorlevel 2 (set "MODEL=venu445mm") else (set "MODEL=venu441mm")
set "SDK="
if exist "%APPDATA%\Garmin\ConnectIQ\current-sdk.cfg" set /p SDK=<"%APPDATA%\Garmin\ConnectIQ\current-sdk.cfg"
set "MC=%SDK%\bin\monkeyc.bat"
if not exist "%MC%" set "MC=monkeyc.bat"
set "KEY=%LOCALAPPDATA%\Halteblik\developer.der"
java MaakSleutel.java "%KEY%"
if errorlevel 1 goto fout
if not exist build mkdir build
call "%MC%" -f monkey.jungle -d %MODEL% -r -y "%KEY%" -o "build\Halteblik-%MODEL%.prg"
if errorlevel 1 goto fout
echo Gereed. Kopieer build\Halteblik-%MODEL%.prg naar GARMIN\APPS op je horloge.
pause
exit /b 0
:fout
echo Bouwen mislukt. Bekijk de foutmeldingen hierboven. Zie LEESMIJ.txt.
pause
exit /b 1
