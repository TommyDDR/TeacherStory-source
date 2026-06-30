@echo off
REM Lance toute la suite de tests automatises (un seul script).
setlocal
set "AU=C:\Program Files (x86)\AutoIt3\AutoIt3.exe"
if not exist "%AU%" set "AU=C:\Program Files\AutoIt3\AutoIt3.exe"
if not exist "%AU%" (
    echo AutoIt3.exe introuvable. Installez AutoIt ou ajustez le chemin dans ce script.
    exit /b 2
)
"%AU%" "%~dp0run_all.au3"
set RC=%errorlevel%
echo.
if exist "%~dp0last_results.txt" type "%~dp0last_results.txt"
echo.
echo Exit code: %RC%
exit /b %RC%
