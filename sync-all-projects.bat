@echo off
setlocal
cd /d "%~dp0"
echo ========================================================
echo   Godot AI Sidebar - Tum Projeleri Senkronize Et
echo ========================================================
powershell -ExecutionPolicy Bypass -File "%~dp0scripts\sync-example.ps1" -All -Link
echo.
pause
