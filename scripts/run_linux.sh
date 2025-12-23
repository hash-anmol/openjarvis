#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$REPO_ROOT"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}🤖 Jarvis Setup${NC}"
echo ""

# Check for required system dependencies
check_dependencies() {
    local missing=()
    
    # Check for PortAudio (required for sounddevice)
    if ! pkg-config --exists portaudio-2.0 2>/dev/null; then
        missing+=("portaudio19-dev")
    fi
    
    # Check for FFmpeg
    if ! command -v ffmpeg &> /dev/null; then
        missing+=("ffmpeg")
    fi
    
    # Check for Python dev headers
    if ! python3 -c "import sysconfig; assert sysconfig.get_path('include')" 2>/dev/null; then
        missing+=("python3-dev")
    fi
    
    if [ ${#missing[@]} -gt 0 ]; then
        echo -e "${YELLOW}⚠️  Missing system dependencies: ${missing[*]}${NC}"
        echo ""
        echo "Please install them with your package manager:"
        echo ""
        echo "  Ubuntu/Debian:"
        echo -e "    ${GREEN}sudo apt install ${missing[*]}${NC}"
        echo ""
        echo "  Fedora/RHEL:"
        echo -e "    ${GREEN}sudo dnf install portaudio-devel ffmpeg python3-devel${NC}"
        echo ""
        echo "  Arch:"
        echo -e "    ${GREEN}sudo pacman -S portaudio ffmpeg python${NC}"
        echo ""
        exit 1
    fi
}

check_dependencies

# Create virtual environment if needed
if [ ! -d .venv ]; then
    echo "📦 Creating virtual environment..."
    python3 -m venv .venv
fi
source .venv/bin/activate
echo "📦 Installing Python requirements..."
pip install -q -r requirements.txt

# Copy example config if not exists
CONFIG_DIR="$HOME/.config/jarvis"
CONFIG_FILE="$CONFIG_DIR/config.json"
if [ ! -f "$CONFIG_FILE" ]; then
    echo "📋 Setting up default configuration..."
    mkdir -p "$CONFIG_DIR"
    cp "$REPO_ROOT/examples/config.json" "$CONFIG_FILE"
    echo -e "   Config saved to: ${GREEN}$CONFIG_FILE${NC}"
fi

# Load existing .env file if present
ENV_FILE="$REPO_ROOT/.env"
if [ -f "$ENV_FILE" ]; then
    set -a
    source "$ENV_FILE"
    set +a
fi

# Check for OpenRouter API key
if [ -z "${OPENROUTER_API_KEY:-}" ]; then
    echo ""
    echo -e "${YELLOW}🔑 OpenRouter API Key Required${NC}"
    echo ""
    echo "Jarvis uses OpenRouter for fast cloud-based AI responses."
    echo "Get your free API key at: https://openrouter.ai/keys"
    echo ""
    read -p "Enter your OpenRouter API key: " api_key
    
    if [ -z "$api_key" ]; then
        echo -e "${RED}❌ API key is required. Exiting.${NC}"
        exit 1
    fi
    
    # Save to .env file
    echo "OPENROUTER_API_KEY=$api_key" > "$ENV_FILE"
    export OPENROUTER_API_KEY="$api_key"
    echo -e "${GREEN}✅ API key saved to .env file${NC}"
    echo ""
fi

export PYTHONPATH="$REPO_ROOT/src"
export JARVIS_VOICE_DEBUG=${JARVIS_VOICE_DEBUG:-0}

echo ""
echo -e "${GREEN}🚀 Starting Jarvis...${NC}"
echo ""
python -m jarvis.daemon
