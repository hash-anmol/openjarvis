Param()

$ErrorActionPreference = 'Stop'

function Write-Info($msg) { Write-Host "[jarvis] $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "[jarvis] $msg" -ForegroundColor Yellow }
function Write-Err($msg) { Write-Host "[jarvis] $msg" -ForegroundColor Red }

Write-Host ""
Write-Host "🤖 Jarvis Setup" -ForegroundColor Green
Write-Host ""

# Repo root
$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$REPO_ROOT = Resolve-Path (Join-Path $SCRIPT_DIR '..')
Set-Location $REPO_ROOT

# Helper to set env vars for the current process
$env:PYTHONPATH = Join-Path $REPO_ROOT 'src'
if (-not $env:JARVIS_VOICE_DEBUG) { $env:JARVIS_VOICE_DEBUG = '0' }

# Copy example config if not exists
$configDir = Join-Path $env:USERPROFILE '.config\jarvis'
$configFile = Join-Path $configDir 'config.json'
if (-not (Test-Path $configFile)) {
    Write-Info "Setting up default configuration..."
    New-Item -ItemType Directory -Force -Path $configDir | Out-Null
    Copy-Item (Join-Path $REPO_ROOT 'examples\config.json') $configFile
    Write-Info "Config saved to: $configFile"
}

# Load existing .env file if present
$envFile = Join-Path $REPO_ROOT '.env'
if (Test-Path $envFile) {
    Get-Content $envFile | ForEach-Object {
        if ($_ -match '^([^=]+)=(.*)$') {
            [Environment]::SetEnvironmentVariable($matches[1], $matches[2], 'Process')
        }
    }
}

# Check for OpenRouter API key
if (-not $env:OPENROUTER_API_KEY) {
    Write-Host ""
    Write-Warn "🔑 OpenRouter API Key Required"
    Write-Host ""
    Write-Host "Jarvis uses OpenRouter for fast cloud-based AI responses."
    Write-Host "Get your free API key at: https://openrouter.ai/keys"
    Write-Host ""
    $apiKey = Read-Host "Enter your OpenRouter API key"
    
    if ([string]::IsNullOrWhiteSpace($apiKey)) {
        Write-Err "❌ API key is required. Exiting."
        exit 1
    }
    
    # Save to .env file
    "OPENROUTER_API_KEY=$apiKey" | Out-File -FilePath $envFile -Encoding UTF8
    $env:OPENROUTER_API_KEY = $apiKey
    Write-Info "✅ API key saved to .env file"
    Write-Host ""
}

# Prefer micromamba for pre-built dependencies (webrtcvad, av, etc.)
$micromamba = Get-Command micromamba -ErrorAction SilentlyContinue
if ($micromamba) {
    $envPrefix = Join-Path $REPO_ROOT '.mamba_env'
    Write-Info "Using Micromamba environment at '$envPrefix' (avoids compilation issues)"

    if (-not (Test-Path $envPrefix)) {
        Write-Info 'Creating environment (python 3.12)...'
        micromamba create -y -p $envPrefix python=3.12 -c conda-forge
    }

    Write-Info 'Installing PyAV (FFmpeg bindings) from conda-forge...'
    micromamba install -y -p $envPrefix -c conda-forge av

    Write-Info 'Installing Python requirements with pip...'
    micromamba run -p $envPrefix pip install -r requirements.txt

    # Prefer launching python.exe directly so Ctrl+C propagates to the child on Windows
    $envPython = Join-Path $envPrefix 'python.exe'
    if (Test-Path $envPython) {
        Write-Host ""
        Write-Info '🚀 Starting Jarvis...'
        Write-Host ""
        & $envPython -m jarvis.daemon
        exit $LASTEXITCODE
    } else {
        # Fallback to micromamba run if python.exe is not found for some reason
        Write-Host ""
        Write-Info '🚀 Starting Jarvis (fallback via micromamba run)...'
        Write-Host ""
        micromamba run -p $envPrefix python -m jarvis.daemon
        exit $LASTEXITCODE
    }
}

# Fallback: venv + pip (may require Visual C++ Build Tools for compilation)
$venvPath = Join-Path $REPO_ROOT '.venv'
$venvPython = Join-Path $venvPath 'Scripts/python.exe'
Write-Warn "Micromamba not found, using regular Python (may need Visual C++ Build Tools for native deps)"

if (-not (Test-Path $venvPython)) {
    Write-Info 'Creating virtual environment (.venv)...'
    python -m venv $venvPath
}

Write-Info 'Installing Python requirements with pip...'
& $venvPython -m pip install -q -r requirements.txt

Write-Host ""
Write-Info '🚀 Starting Jarvis...'
Write-Host ""
& $venvPython -m jarvis.daemon
