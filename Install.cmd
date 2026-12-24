@echo off
rem Starts the installation. Windows asks for administrator rights only for Windhawk (glass look).
rem "ExecutionPolicy Bypass" applies only to this one call and changes no setting.
if not exist "%~dp0scripts\nexus-reskin.ps1" (echo Please extract the whole ZIP file first. & pause & exit /b 1)
setlocal
echo.
echo   NEXUS for Windows
echo   [D] Dark   [L] Light   [C] Cancel
echo.
choice /c DLC /n /m "  Your choice: "
if errorlevel 3 exit /b
set "MODE=Dark"
if errorlevel 2 set "MODE=Light"
echo.
echo   Set up the glass look, app icons and smooth animations?
echo   This downloads and installs the program Windhawk.
echo   [Y] Yes   [N] No   [C] Cancel
echo.
choice /c YNC /n /m "  Your choice: "
if errorlevel 3 exit /b
set "SKIP="
if errorlevel 2 set "SKIP=-Skip Glass"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\nexus-reskin.ps1" -Action Install -Mode %MODE% %SKIP%
echo.
pause
