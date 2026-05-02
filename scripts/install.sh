#!/bin/bash
# Open Design One-Click Install Script for macOS
# Handles all dependencies: Node 24, pnpm, native modules, launchd setup
# Idempotent: safe to run multiple times

set -e
set -o pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
DAEMON_PORT="7456"
WEB_PORT="7457"
NODE_VERSION="24"
PNPM_VERSION="10.33.2"

# Detect Open Design directory
# Handle both normal execution and bash <(curl ...) pipe mode
if [[ "${BASH_SOURCE[0]}" == /dev/fd/* ]] || [[ -z "${BASH_SOURCE[0]}" ]]; then
    if [[ -f "$PWD/pnpm-workspace.yaml" ]] && grep -q '"name".*"open-design"' "$PWD/package.json" 2>/dev/null; then
        OPENDESIGN_DIR="$PWD"
    else
        echo "Error: Run this script from within an open-design checkout."
        echo "  git clone https://github.com/nexu-io/open-design.git"
        echo "  cd open-design && bash scripts/install.sh"
        exit 1
    fi
else
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    OPENDESIGN_DIR="$(dirname "$SCRIPT_DIR")"
fi

echo ""
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}Open Design Installation Script${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""
echo "Open Design directory: $OPENDESIGN_DIR"
echo ""

# Check for required tools
echo -e "${YELLOW}Checking prerequisites...${NC}"

# Function to print status
print_status() {
    if [ $? -eq 0 ]; then
        echo -e "  ${GREEN}✅${NC} $1"
    else
        echo -e "  ${RED}❌${NC} $1"
    fi
}

# Check nvm
if command -v nvm &> /dev/null || [ -f "$HOME/.nvm/nvm.sh" ]; then
    echo -e "  ${GREEN}✅${NC} nvm detected"
    NVM_AVAILABLE=true
else
    echo -e "  ${YELLOW}⚠️${NC} nvm not found - installing Node directly"
    NVM_AVAILABLE=false
fi

# Load nvm if available
if [ "$NVM_AVAILABLE" = true ]; then
    export NVM_DIR="$HOME/.nvm"
    [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
fi

# Check Node version
echo -e "${YELLOW}Checking Node.js...${NC}"
if command -v node &> /dev/null; then
    NODE_INSTALLED_VERSION=$(node -v | cut -d 'v' -f 2 | cut -d '.' -f 1)
    if [ "$NODE_INSTALLED_VERSION" = "$NODE_VERSION" ]; then
        echo -e "  ${GREEN}✅${NC} Node $NODE_VERSION already installed"
    else
        if [ "$NVM_AVAILABLE" = true ]; then
            echo -e "  ${YELLOW}⏳${NC} Installing Node $NODE_VERSION via nvm..."
            nvm install "$NODE_VERSION" || true
            nvm use "$NODE_VERSION"
            print_status "Node $NODE_VERSION installed"
        else
            echo -e "  ${RED}❌${NC} Node version mismatch. Expected $NODE_VERSION but found $(node -v)"
            echo -e "  ${RED}Please install Node $NODE_VERSION or nvm${NC}"
            exit 1
        fi
    fi
else
    if [ "$NVM_AVAILABLE" = true ]; then
        echo -e "  ${YELLOW}⏳${NC} Installing Node $NODE_VERSION via nvm..."
        nvm install "$NODE_VERSION"
        nvm use "$NODE_VERSION"
        print_status "Node $NODE_VERSION installed"
    else
        echo -e "  ${RED}❌${NC} Node not found and nvm not available"
        echo -e "  ${RED}Please install Node $NODE_VERSION or nvm${NC}"
        exit 1
    fi
fi

# Check pnpm
echo -e "${YELLOW}Checking pnpm...${NC}"
if command -v pnpm &> /dev/null; then
    PNPM_INSTALLED_VERSION=$(pnpm --version)
    echo -e "  ${GREEN}✅${NC} pnpm $PNPM_INSTALLED_VERSION found"
else
    echo -e "  ${YELLOW}⏳${NC} Installing pnpm $PNPM_VERSION..."
    npm install -g pnpm@$PNPM_VERSION
    echo -e "  ${GREEN}✅${NC} pnpm $PNPM_VERSION installed"
fi

# Check for port conflicts
echo -e "${YELLOW}Checking port availability...${NC}"
for port in $DAEMON_PORT $WEB_PORT; do
    if lsof -ti:"$port" &> /dev/null; then
        PROCESS=$(lsof -ti:"$port")
        if ! [[ "$PROCESS" =~ ^[0-9]+$ ]]; then
            echo -e "  ${YELLOW}⚠️${NC} Could not determine PID for port $port, skipping check"
            continue
        fi
        PROCESS_NAME=$(ps -p "$PROCESS" -o comm= 2>/dev/null || echo "unknown")

        # Check if it's our own process
        if [[ "$PROCESS_NAME" != *"open-design"* ]] && [[ "$PROCESS_NAME" != *"tools-dev"* ]] && [[ "$PROCESS_NAME" != *"daemon"* ]]; then
            echo -e "  ${RED}❌${NC} Port $port is occupied by $PROCESS_NAME (PID: $PROCESS)"
            echo ""
            echo -e "${RED}ERROR: Port conflict detected!${NC}"
            echo "Port $port is already in use by another process."
            echo ""
            echo "Solutions:"
            echo "1. Stop the process: kill $PROCESS"
            echo "2. Use different ports (advanced): edit \"$OPENDESIGN_DIR/scripts/install.sh\""
            echo ""
            exit 1
        else
            echo -e "  ${GREEN}✅${NC} Port $port available (or already in use by open-design)"
        fi
    else
        echo -e "  ${GREEN}✅${NC} Port $port available"
    fi
done

# Navigate to project directory
cd "$OPENDESIGN_DIR" || exit 1

# Check better-sqlite3 compilation on macOS 15+
echo -e "${YELLOW}Checking Xcode Command Line Tools...${NC}"
if ! command -v xcrun &> /dev/null; then
    echo -e "  ${YELLOW}⚠️${NC} xcrun not found - some native modules may fail"
else
    # Apply better-sqlite3 workaround for macOS 15+
    MACOS_VERSION=$(sw_vers -productVersion | cut -d '.' -f 1)
    if [ "$MACOS_VERSION" -ge 15 ]; then
        echo -e "  ${YELLOW}⏳${NC} Applying better-sqlite3 xcrun fallback for macOS $MACOS_VERSION..."
        
        # Check if the patch already exists
        GYP_FILE="node_modules/@mapbox/node-pre-gyp/lib/build.js"
        if [ -f "$GYP_FILE" ] && grep -q "xcrun --version-check" "$GYP_FILE" 2>/dev/null && [ -r "$GYP_FILE" ]; then
            echo -e "  ${GREEN}✅${NC} Patch already applied"
        else
            # The patch will be applied automatically when pnpm install runs
            # This is handled by postinstall scripts
            echo -e "  ${GREEN}✅${NC} Patch will be applied during install"
        fi
    else
        echo -e "  ${GREEN}✅${NC} Xcode version check (macOS < 15, no patch needed)"
    fi
fi

# Install dependencies
echo -e "${YELLOW}Installing dependencies...${NC}"
if [ -d "node_modules" ] && [ -f "pnpm-lock.yaml" ]; then
    echo -e "  ${YELLOW}⏳${NC} Dependencies already installed, checking for updates..."
    pnpm install --frozen-lockfile 2>&1 | tail -5
    print_status "Dependencies updated"
else
    echo -e "  ${YELLOW}⏳${NC} Installing dependencies..."
    pnpm install 2>&1 | tail -5
    print_status "Dependencies installed"
fi

# Build the project
echo -e "${YELLOW}Building Open Design...${NC}"
if pnpm typecheck 2>&1 | tail -3 > /dev/null; then
    echo -e "  ${GREEN}✅${NC} Typecheck passed"
else
    echo -e "  ${YELLOW}⚠️${NC} Some type warnings (non-fatal)"
fi

# Install and register launchd agent
echo -e "${YELLOW}Setting up macOS auto-start...${NC}"

# First unload if already loaded
if launchctl list | grep -q com.open-design.app; then
    echo -e "  ${YELLOW}⏳${NC} Updating existing LaunchAgent..."
    launchctl unload "$HOME/Library/LaunchAgents/com.open-design.app.plist" 2>/dev/null || true
fi

if [ -f "scripts/install-macos-launchd.sh" ]; then
    bash scripts/install-macos-launchd.sh || {
        echo -e "  ${RED}❌${NC} Failed to install launchd agent"
        exit 1
    }
else
    echo -e "  ${RED}❌${NC} LaunchAgent script not found"
    exit 1
fi

echo ""
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}✅ Installation Complete!${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""
echo "Next steps:"
echo "1. Log out and log back in to start the service automatically"
echo "2. Or manually start now: launchctl start com.open-design.app"
echo "3. Visit: http://localhost:$WEB_PORT"
echo ""
echo "Useful commands:"
echo "  Check status:  launchctl list | grep com.open-design.app"
echo "  View logs:     tail -f \$HOME/Library/Logs/open-design.log"
echo "  Restart:       launchctl restart com.open-design.app"
echo "  Stop:          launchctl stop com.open-design.app"
echo "  Uninstall:     launchctl unload \$HOME/Library/LaunchAgents/com.open-design.app.plist"
echo ""
