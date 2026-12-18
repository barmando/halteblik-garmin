@echo off
setlocal
cd /d "%~dp0"
echo Halteblik 3.1.1 - Connect IQ Store export
echo.
if not exist "monkey.jungle" (
  echo Zet dit script in de uitgepakte Halteblik3-map, naast Bouw.cmd.
  goto fout
)
if not exist "manifest.xml" goto fout
set "SDK="
if exist "%APPDATA%\Garmin\ConnectIQ\current-sdk.cfg" set /p SDK=<"%APPDATA%\Garmin\ConnectIQ\current-sdk.cfg"
set "MC=%SDK%\bin\monkeyc.bat"
if not exist "%MC%" set "MC=monkeyc.bat"
set "KEY=%LOCALAPPDATA%\Halteblik\developer.der"
if not exist "%KEY%" (
  echo Bestaande ontwikkelaarssleutel niet gevonden.
  echo Gebruik dezelfde sleutel als bij Bouw.cmd. Maak geen nieuwe sleutel voor updates.
  goto fout
)
if not exist "build" mkdir "build"
if not exist "build" goto fout
if exist "build\Halteblik-3.1.1.iq" (
  echo Er bestaat al een IQ-bestand. Hernoem of verplaats het eerst.
  goto fout
)
call "%MC%" -e -f monkey.jungle -r -y "%KEY%" -o "build\Halteblik-3.1.1.iq"
if errorlevel 1 goto fout
if not exist "build\Halteblik-3.1.1.iq" goto fout
echo.
echo Export voltooid: build\Halteblik-3.1.1.iq
echo Bewaar je developer.der prive en maak een veilige backup.
echo Publiceer pas na de praktijktest en de controle op de datavoorwaarden.
pause
exit /b 0
:fout
echo.
echo Export niet voltooid. Controleer de melding hierboven.
pause
exit /b 1
