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
    
    if ! command -v pkg-config &> /dev/null; then
        missing+=("pkg-config")
    fi
    
    # Check for ffmpeg (prefer ffmpeg@6 for PyAV compatibility)
    if ! command -v ffmpeg &> /dev/null; then
        missing+=("ffmpeg@6")
    fi
    
    if [ ${#missing[@]} -gt 0 ]; then
        echo -e "${YELLOW}⚠️  Missing system dependencies: ${missing[*]}${NC}"
        echo ""
        echo "Please install them with Homebrew:"
        echo -e "${GREEN}  brew install ${missing[*]}${NC}"
        if [[ " ${missing[*]} " =~ " ffmpeg@6 " ]]; then
            echo -e "${GREEN}  brew link ffmpeg@6 --force${NC}"
        fi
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

# Build Swift capture helper (scaffold)
if [ -d mac/CaptureCLI ]; then
    echo "🔨 Building Swift capture helper..."
    (cd mac/CaptureCLI && swift build -c release 2>/dev/null) || true
fi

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
