@echo off
title Pixel Pro - 1-Click Automated Installer for Adobe Premiere Pro
if not exist "%~dp0installer\windows\install.ps1" (
    echo [ERROR] Please extract the full ZIP folder first before running INSTALL.bat!
    echo Right-click the ZIP file ^> Extract All... ^> then double-click INSTALL.bat.
    pause
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0installer\windows\install.ps1"
echo.
pause
