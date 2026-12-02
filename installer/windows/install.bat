@echo off
setlocal enabledelayedexpansion
title Pixel Pro - 1-Click Automated Installer for Adobe Premiere Pro

echo ======================================================================
echo   PIXEL PRO - Automated 1-Click Setup for Adobe Premiere Pro
echo   Supports Premiere Pro 2019, 2020, 2021, 2022, 2023, 2024, 2025, 2026+
echo ======================================================================
echo.

:: Resolve Repo Root (2 levels up from installer\windows\)
for %%I in ("%~dp0..\..") do set "REPO_ROOT=%%~fI"

:: 1. Enable Adobe PlayerDebugMode across all Premiere Pro versions (CSXS.9 to CSXS.20)
echo [*] Enabling Adobe CEP Extension Mode in Windows Registry...
for %%v in (9 10 11 12 13 14 15 16 17 18 19 20) do (
    reg add "HKEY_CURRENT_USER\Software\Adobe\CSXS.%%v" /v PlayerDebugMode /t REG_SZ /d 1 /f >nul 2>&1
)
echo [OK] Adobe Extension Debug Mode Enabled for all Premiere Pro versions.

:: 2. Target Adobe CEP Extensions Directory (must be com.flexultimate.ext for host core loader; displays as "Pixel Pro" in Premiere)
set "LEGACY_PIXELPRO=%APPDATA%\Adobe\CEP\extensions\PixelPro"
if exist "%LEGACY_PIXELPRO%" (
    echo [*] Cleaning up previous PixelPro folder to avoid duplicate extension...
    rmdir /S /Q "%LEGACY_PIXELPRO%" >nul 2>&1
)
set "EXT_DIR=%APPDATA%\Adobe\CEP\extensions\com.flexultimate.ext"
set "BIN_DIR=%EXT_DIR%\bin"
set "FLEX_BIN=%USERPROFILE%\.flex_gui_bin"
set "BACKEND_DIR=%EXT_DIR%\backend"
set "VENV_DIR=%BACKEND_DIR%\.venv"

echo [*] Target Directory: %EXT_DIR%
if not exist "%EXT_DIR%" mkdir "%EXT_DIR%"
if not exist "%BIN_DIR%" mkdir "%BIN_DIR%"
if not exist "%FLEX_BIN%" mkdir "%FLEX_BIN%"
if not exist "%BACKEND_DIR%" mkdir "%BACKEND_DIR%"

:: 3. Install Actual Premiere Pro CEP Extension Files
if exist "%REPO_ROOT%\extension\PixelPro\CSXS\manifest.xml" (
    echo [*] Installing Pixel Pro Premiere Pro Extension (CSXS + Client + Host)...
    robocopy "%REPO_ROOT%\extension\PixelPro" "%EXT_DIR%" /E /NFL /NDL /NJH /NJS /NC /NS >nul 2>&1
    if !errorlevel! leq 7 (
        echo [OK] Pixel Pro extension files installed.
    ) else (
        echo [!] Warning: Some extension files could not be copied.
    )
) else (
    echo [ERROR] Extension package missing at "%REPO_ROOT%\extension\PixelPro\CSXS\manifest.xml"
)

:: 4. Setup Portable Standalone FFmpeg
echo [*] Checking FFmpeg audio processing engine...
if not exist "%BIN_DIR%\ffmpeg.exe" (
    if exist "%FLEX_BIN%\ffmpeg.exe" (
        copy /Y "%FLEX_BIN%\ffmpeg.exe" "%BIN_DIR%\ffmpeg.exe" >nul
        echo [OK] Copied existing FFmpeg to extension bin directory.
    ) else (
        echo [*] Downloading standalone portable FFmpeg...
        powershell -NoProfile -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; (New-Object System.Net.WebClient).DownloadFile('https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip', '%TEMP%\ffmpeg.zip')"
        powershell -NoProfile -Command "Expand-Archive -Path '%TEMP%\ffmpeg.zip' -DestinationPath '%TEMP%\ffmpeg_unzip' -Force"
        for /R "%TEMP%\ffmpeg_unzip" %%f in (ffmpeg.exe) do (
            copy /Y "%%f" "%BIN_DIR%\ffmpeg.exe" >nul
        )
        del /Q "%TEMP%\ffmpeg.zip" >nul 2>&1
        rmdir /S /Q "%TEMP%\ffmpeg_unzip" >nul 2>&1
        echo [OK] Portable FFmpeg installed.
    )
) else (
    echo [OK] Bundled FFmpeg is already installed.
)
if exist "%BIN_DIR%\ffmpeg.exe" if not exist "%FLEX_BIN%\ffmpeg.exe" (
    copy /Y "%BIN_DIR%\ffmpeg.exe" "%FLEX_BIN%\ffmpeg.exe" >nul 2>&1
)

:: 5. Setup uv + Standalone Python 3.10 + Isolated .venv (Zero System Conflicts)
echo [*] Setting up Python 3.10 & AI Environment...
set "UV_EXE="
where uv >nul 2>&1 && set "UV_EXE=uv"
if "!UV_EXE!"=="" if exist "%USERPROFILE%\.local\bin\uv.exe" set "UV_EXE=%USERPROFILE%\.local\bin\uv.exe"
if "!UV_EXE!"=="" if exist "%BIN_DIR%\uv.exe" set "UV_EXE=%BIN_DIR%\uv.exe"

if "!UV_EXE!"=="" (
    echo [*] Downloading fast Python manager (uv)...
    powershell -NoProfile -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; (New-Object System.Net.WebClient).DownloadFile('https://github.com/astral-sh/uv/releases/latest/download/uv-x86_64-pc-windows-msvc.zip', '%TEMP%\uv.zip')"
    powershell -NoProfile -Command "Expand-Archive -Path '%TEMP%\uv.zip' -DestinationPath '%TEMP%\uv_unzip' -Force"
    for /R "%TEMP%\uv_unzip" %%u in (uv.exe) do (
        copy /Y "%%u" "%BIN_DIR%\uv.exe" >nul
    )
    del /Q "%TEMP%\uv.zip" >nul 2>&1
    rmdir /S /Q "%TEMP%\uv_unzip" >nul 2>&1
    set "UV_EXE=%BIN_DIR%\uv.exe"
)

if not exist "%VENV_DIR%\Scripts\python.exe" (
    echo [*] Creating isolated Python 3.10 virtual environment...
    "!UV_EXE!" venv "%VENV_DIR%" --python 3.10
)

:: Fallback to official Python 3.10 installer if uv venv failed
if not exist "%VENV_DIR%\Scripts\python.exe" (
    echo [!] Falling back to Python 3.10.11 installer...
    powershell -NoProfile -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; (New-Object System.Net.WebClient).DownloadFile('https://www.python.org/ftp/python/3.10.11/python-3.10.11-amd64.exe', '%TEMP%\python_setup.exe')"
    "%TEMP%\python_setup.exe" /quiet InstallAllUsers=0 PrependPath=1 Include_test=0 Shortcuts=0
    del /Q "%TEMP%\python_setup.exe" >nul 2>&1
    "%LOCALAPPDATA%\Programs\Python\Python310\python.exe" -m venv "%VENV_DIR%"
)

:: 6. Install PyTorch (CUDA if NVIDIA GPU present, else CPU) + Whisper + MoviePy
if exist "%VENV_DIR%\Scripts\python.exe" (
    nvidia-smi >nul 2>&1
    if !errorlevel! equ 0 (
        echo [*] NVIDIA GPU detected! Installing CUDA-accelerated PyTorch...
        "!UV_EXE!" pip install --python "%VENV_DIR%\Scripts\python.exe" torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu124 --quiet
    ) else (
        echo [*] Installing CPU PyTorch...
        "!UV_EXE!" pip install --python "%VENV_DIR%\Scripts\python.exe" torch torchvision torchaudio --quiet
    )
    echo [*] Installing Whisper AI & MoviePy dependencies...
    "!UV_EXE!" pip install --python "%VENV_DIR%\Scripts\python.exe" -r "%REPO_ROOT%\installer\requirements.txt" --quiet

    :: Register venv Python path for Premiere Pro Pixel Pro panel
    if not exist "%USERPROFILE%\.flexultimate" mkdir "%USERPROFILE%\.flexultimate"
    if not exist "%USERPROFILE%\.flexgui" mkdir "%USERPROFILE%\.flexgui"
    echo %VENV_DIR%\Scripts\python.exe> "%USERPROFILE%\.flexultimate\python_path.txt"
    echo %VENV_DIR%\Scripts\python.exe> "%USERPROFILE%\.flexgui\python_path.txt"
)

:: 7. Verify All Components
echo.
echo ======================================================================
echo   DIAGNOSTIC STATUS CHECK:
echo ======================================================================

if exist "%EXT_DIR%\CSXS\manifest.xml" (
    echo   [+] Extension:  INSTALLED (CSXS\manifest.xml ready)
) else (
    echo   [-] Extension:  MISSING
)

if exist "%BIN_DIR%\ffmpeg.exe" (
    echo   [+] FFmpeg:     INSTALLED (Ready)
) else (
    echo   [-] FFmpeg:     PENDING
)

"%VENV_DIR%\Scripts\python.exe" --version >nul 2>&1
if !errorlevel! equ 0 (
    echo   [+] Python:     INSTALLED (Python 3.10 isolated .venv active)
) else (
    echo   [-] Python:     PENDING
)

"%VENV_DIR%\Scripts\python.exe" -c "import whisper, faster_whisper, moviepy; print('OK')" >nul 2>&1
if !errorlevel! equ 0 (
    echo   [+] Whisper AI: INSTALLED (Whisper + MoviePy Ready)
) else (
    echo   [-] Whisper AI: PENDING
)

echo ======================================================================
echo.
echo   [SUCCESS] Setup Completed!
echo   Restart Adobe Premiere Pro (2020-2026+) and open:
echo   Window ^> Extensions ^> Pixel Pro
echo.
echo ======================================================================
pause
