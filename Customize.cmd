@echo off
rem Opens the settings app of the reskin. It works before and after the installation.
rem "ExecutionPolicy Bypass" applies only to this one call and changes no setting.
if not exist "%~dp0scripts\nexus-reskin.ps1" (echo Please extract the whole ZIP file first. & pause & exit /b 1)
start "" "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0scripts\nexus-settings.ps1"
