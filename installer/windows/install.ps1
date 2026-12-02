# Pixel Pro - Automated 1-Click Installer for Adobe Premiere Pro (Windows 10/11)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "  PIXEL PRO - Automated 1-Click Setup for Adobe Premiere Pro" -ForegroundColor Green
Write-Host "  Supports Premiere Pro 2019, 2020, 2021, 2022, 2023, 2024, 2025, 2026+" -ForegroundColor Gray
Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host ""

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$ExtSrc   = Join-Path $RepoRoot "extension\PixelPro"
$ReqFile  = Join-Path $RepoRoot "installer\requirements.txt"

$CepBase  = Join-Path $env:APPDATA "Adobe\CEP\extensions"
$Legacy   = Join-Path $CepBase "PixelPro"
$ExtDir   = Join-Path $CepBase "com.flexultimate.ext"
$BinDir   = Join-Path $ExtDir "bin"
$FlexBin  = Join-Path $env:USERPROFILE ".flex_gui_bin"
$BackDir  = Join-Path $ExtDir "backend"
$VenvDir  = Join-Path $BackDir ".venv"
$VenvPy   = Join-Path $VenvDir "Scripts\python.exe"

# 1. Enable Adobe PlayerDebugMode across all Premiere Pro versions (CSXS.9 to CSXS.20)
Write-Host "[*] Enabling Adobe CEP Extension Mode in Windows Registry..."
foreach ($v in 9..20) {
    $regPath = "HKCU:\Software\Adobe\CSXS.$v"
    if (-not (Test-Path $regPath)) { New-Item -Path $regPath -Force | Out-Null }
    Set-ItemProperty -Path $regPath -Name "PlayerDebugMode" -Value "1" -Type String -Force
}
Write-Host "[OK] Adobe Extension Debug Mode enabled for all Premiere Pro versions." -ForegroundColor Green

# 2. Clean legacy PixelPro folder to avoid duplicate plugin IDs
if (Test-Path $Legacy) {
    Write-Host "[*] Cleaning up previous PixelPro folder..."
    Remove-Item -Path $Legacy -Recurse -Force -ErrorAction SilentlyContinue
}

# 3. Create target directories
foreach ($d in @($CepBase, $ExtDir, $BinDir, $FlexBin, $BackDir)) {
    if (-not (Test-Path $d)) { New-Item -Path $d -ItemType Directory -Force | Out-Null }
}

# 4. Copy Premiere Pro CEP Extension files
if (Test-Path (Join-Path $ExtSrc "CSXS\manifest.xml")) {
    Write-Host "[*] Installing Pixel Pro Premiere Pro extension files..."
    $null = & robocopy $ExtSrc $ExtDir /E /NFL /NDL /NJH /NJS /NC /NS
    if ($LASTEXITCODE -le 7) {
        Write-Host "[OK] Extension files installed to $ExtDir" -ForegroundColor Green
    } else {
        Write-Host "[!] Warning: robocopy returned exit code $LASTEXITCODE" -ForegroundColor Yellow
    }
} else {
    throw "Extension package missing at $ExtSrc\CSXS\manifest.xml. Please extract the full ZIP before running INSTALL.bat."
}

# 5. Setup Portable Standalone FFmpeg
Write-Host "[*] Checking FFmpeg audio engine..."
$ExtFfmpeg  = Join-Path $BinDir "ffmpeg.exe"
$FlexFfmpeg = Join-Path $FlexBin "ffmpeg.exe"

if (-not (Test-Path $ExtFfmpeg)) {
    if (Test-Path $FlexFfmpeg) {
        Copy-Item -Path $FlexFfmpeg -Destination $ExtFfmpeg -Force
        Write-Host "[OK] Reused existing FFmpeg." -ForegroundColor Green
    } else {
        Write-Host "[*] Downloading portable FFmpeg (one-time setup)..."
        $ffZip   = Join-Path $env:TEMP "pixelpro_ffmpeg.zip"
        $ffUnzip = Join-Path $env:TEMP "pixelpro_ffmpeg_unzip"
        if (Test-Path $ffUnzip) { Remove-Item $ffUnzip -Recurse -Force }
        Invoke-WebRequest -Uri "https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip" -OutFile $ffZip -UseBasicParsing
        Expand-Archive -Path $ffZip -DestinationPath $ffUnzip -Force
        $foundFfmpeg = Get-ChildItem -Path $ffUnzip -Recurse -Filter "ffmpeg.exe" | Select-Object -First 1
        if ($foundFfmpeg) {
            Copy-Item -Path $foundFfmpeg.FullName -Destination $ExtFfmpeg -Force
            Write-Host "[OK] Portable FFmpeg installed." -ForegroundColor Green
        }
        Remove-Item $ffZip -Force -ErrorAction SilentlyContinue
        Remove-Item $ffUnzip -Recurse -Force -ErrorAction SilentlyContinue
    }
} else {
    Write-Host "[OK] FFmpeg is already installed." -ForegroundColor Green
}

if ((Test-Path $ExtFfmpeg) -and (-not (Test-Path $FlexFfmpeg))) {
    Copy-Item -Path $ExtFfmpeg -Destination $FlexFfmpeg -Force
}

# 6. Setup uv + Isolated Python 3.10 .venv
Write-Host "[*] Setting up Python 3.10 & AI Environment..."
$UvExe = $null
$cmdUv = Get-Command uv -ErrorAction SilentlyContinue
if ($cmdUv) { $UvExe = $cmdUv.Source }
elseif (Test-Path (Join-Path $env:USERPROFILE ".local\bin\uv.exe")) { $UvExe = Join-Path $env:USERPROFILE ".local\bin\uv.exe" }
elseif (Test-Path (Join-Path $BinDir "uv.exe")) { $UvExe = Join-Path $BinDir "uv.exe" }

if (-not $UvExe) {
    Write-Host "[*] Downloading fast Python manager (uv)..."
    $uvZip   = Join-Path $env:TEMP "pixelpro_uv.zip"
    $uvUnzip = Join-Path $env:TEMP "pixelpro_uv_unzip"
    if (Test-Path $uvUnzip) { Remove-Item $uvUnzip -Recurse -Force }
    Invoke-WebRequest -Uri "https://github.com/astral-sh/uv/releases/latest/download/uv-x86_64-pc-windows-msvc.zip" -OutFile $uvZip -UseBasicParsing
    Expand-Archive -Path $uvZip -DestinationPath $uvUnzip -Force
    $foundUv = Get-ChildItem -Path $uvUnzip -Recurse -Filter "uv.exe" | Select-Object -First 1
    if ($foundUv) {
        $UvExe = Join-Path $BinDir "uv.exe"
        Copy-Item -Path $foundUv.FullName -Destination $UvExe -Force
    }
    Remove-Item $uvZip -Force -ErrorAction SilentlyContinue
    Remove-Item $uvUnzip -Recurse -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path $VenvPy)) {
    Write-Host "[*] Creating isolated Python 3.10 virtual environment..."
    if ($UvExe) {
        & $UvExe venv $VenvDir --python 3.10
    }
    if (-not (Test-Path $VenvPy)) {
        Write-Host "[!] Falling back to official Python 3.10.11 installer..."
        $pySetup = Join-Path $env:TEMP "python_310_setup.exe"
        Invoke-WebRequest -Uri "https://www.python.org/ftp/python/3.10.11/python-3.10.11-amd64.exe" -OutFile $pySetup -UseBasicParsing
        Start-Process -FilePath $pySetup -ArgumentList "/quiet InstallAllUsers=0 PrependPath=1 Include_test=0 Shortcuts=0" -Wait
        Remove-Item $pySetup -Force -ErrorAction SilentlyContinue
        $sysPy310 = Join-Path $env:LOCALAPPDATA "Programs\Python\Python310\python.exe"
        if (Test-Path $sysPy310) {
            & $sysPy310 -m venv $VenvDir
        }
    }
}

# 7. Install PyTorch (CUDA if NVIDIA GPU present, else CPU) + Whisper + MoviePy
if (Test-Path $VenvPy) {
    $hasWhisper = $false
    try {
        & $VenvPy -c "import whisper, faster_whisper, moviepy" 2>$null
        if ($LASTEXITCODE -eq 0) { $hasWhisper = $true }
    } catch {}

    if (-not $hasWhisper) {
        $hasNvidia = $null -ne (Get-Command nvidia-smi -ErrorAction SilentlyContinue)
        if ($UvExe) {
            if ($hasNvidia) {
                Write-Host "[*] NVIDIA GPU detected! Installing CUDA-accelerated PyTorch..."
                & $UvExe pip install --python $VenvPy torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu124
            } else {
                Write-Host "[*] Installing CPU PyTorch..."
                & $UvExe pip install --python $VenvPy torch torchvision torchaudio
            }
            Write-Host "[*] Installing Whisper AI & MoviePy dependencies..."
            & $UvExe pip install --python $VenvPy -r $ReqFile
        } else {
            if ($hasNvidia) {
                Write-Host "[*] NVIDIA GPU detected! Installing CUDA-accelerated PyTorch..."
                & $VenvPy -m pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu124 --quiet
            } else {
                Write-Host "[*] Installing CPU PyTorch..."
                & $VenvPy -m pip install torch torchvision torchaudio --quiet
            }
            Write-Host "[*] Installing Whisper AI & MoviePy dependencies..."
            & $VenvPy -m pip install -r $ReqFile --quiet
        }
    } else {
        Write-Host "[OK] Whisper AI & MoviePy already installed in .venv." -ForegroundColor Green
    }

    # Register venv Python path for Premiere Pro Pixel Pro panel
    foreach ($cfgDir in @((Join-Path $env:USERPROFILE ".flexultimate"), (Join-Path $env:USERPROFILE ".flexgui"))) {
        if (-not (Test-Path $cfgDir)) { New-Item -Path $cfgDir -ItemType Directory -Force | Out-Null }
        Set-Content -Path (Join-Path $cfgDir "python_path.txt") -Value $VenvPy -Encoding Ascii -NoNewline
    }
}

# 8. Diagnostic Status Check
Write-Host ""
Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host "  DIAGNOSTIC STATUS CHECK:" -ForegroundColor White
Write-Host "======================================================================" -ForegroundColor Cyan

$okExt = Test-Path (Join-Path $ExtDir "CSXS\manifest.xml")
$okFf  = Test-Path $ExtFfmpeg
$okPy  = Test-Path $VenvPy
$okAi  = $false
if ($okPy) {
    try {
        & $VenvPy -c "import whisper, faster_whisper, moviepy; print('OK')" 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { $okAi = $true }
    } catch {}
}

if ($okExt) { Write-Host "  [+] Extension:  INSTALLED (CSXS\manifest.xml ready)" -ForegroundColor Green } else { Write-Host "  [-] Extension:  MISSING" -ForegroundColor Red }
if ($okFf)  { Write-Host "  [+] FFmpeg:     INSTALLED (Ready)" -ForegroundColor Green } else { Write-Host "  [-] FFmpeg:     PENDING" -ForegroundColor Red }
if ($okPy)  { Write-Host "  [+] Python:     INSTALLED (Python 3.10 isolated .venv active)" -ForegroundColor Green } else { Write-Host "  [-] Python:     PENDING" -ForegroundColor Red }
if ($okAi)  { Write-Host "  [+] Whisper AI: INSTALLED (Whisper + MoviePy Ready)" -ForegroundColor Green } else { Write-Host "  [-] Whisper AI: PENDING" -ForegroundColor Red }

Write-Host "======================================================================" -ForegroundColor Cyan
Write-Host ""
if ($okExt -and $okFf -and $okPy -and $okAi) {
    Write-Host "  [SUCCESS] Setup Completed! All dependencies are ready." -ForegroundColor Green
    Write-Host "  Restart Adobe Premiere Pro (2020-2026+) and open:" -ForegroundColor White
    Write-Host "  Window > Extensions > Pixel Pro" -ForegroundColor Yellow
} else {
    Write-Host "  [WARNING] Some components did not finish. Check messages above." -ForegroundColor Yellow
}
Write-Host ""
