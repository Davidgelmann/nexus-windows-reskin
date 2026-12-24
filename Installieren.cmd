@echo off
rem Startet die Installation. Nur fuer Windhawk (Glas-Look) fragt Windows nach Administratorrechten.
rem "ExecutionPolicy Bypass" gilt nur fuer diesen einen Aufruf und aendert keine Einstellung.
setlocal
echo.
echo   NEXUS fuer Windows
echo   [D] Dunkel   [H] Hell   [A] Abbrechen
echo.
choice /c DHA /n /m "  Auswahl: "
if errorlevel 3 exit /b
set "MODE=Dark"
if errorlevel 2 set "MODE=Light"
echo.
echo   Glas-Look fuer Dock, Startmenue und Mitteilungen einrichten?
echo   Dafuer wird das Programm Windhawk geladen und installiert.
echo   [J] Ja   [N] Nein   [A] Abbrechen
echo.
choice /c JNA /n /m "  Auswahl: "
if errorlevel 3 exit /b
set "SKIP="
if errorlevel 2 set "SKIP=-Skip Glass"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\nexus-reskin.ps1" -Action Install -Mode %MODE% %SKIP%
echo.
pause
