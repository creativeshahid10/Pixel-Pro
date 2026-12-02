@echo off
title Pixel Pro - 1-Click Automated Installer for Adobe Premiere Pro
if not exist "%~dp0install.ps1" (
    echo [ERROR] install.ps1 not found! Please extract the full ZIP folder first.
    pause
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
echo.
pause
