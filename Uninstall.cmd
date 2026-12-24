@echo off
rem Restores the saved settings and deletes the files of the reskin.
rem The last line is a single line on purpose: this file deletes itself while it runs.
cd /d "%TEMP%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\nexus-reskin.ps1" -Action Uninstall & pause & exit /b
