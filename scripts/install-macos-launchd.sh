#!/bin/bash
# Install and configure Open Design as a macOS LaunchAgent
# This script creates a plist file that will automatically start the Open Design daemon
# on user login with fixed ports 7456 (daemon) and 7457 (web)

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
PLIST_FILE="$HOME/Library/LaunchAgents/com.open-design.app.plist"
LOG_DIR="$HOME/Library/Logs"
LOG_FILE="$LOG_DIR/open-design.log"
DAEMON_PORT="7456"
WEB_PORT="7457"

# Find open-design installation directory
# First, try to use the script's parent directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPENDESIGN_DIR="$(dirname "$SCRIPT_DIR")"

# Verify it's actually the open-design directory
if [ ! -f "$OPENDESIGN_DIR/pnpm-workspace.yaml" ] || [ ! -d "$OPENDESIGN_DIR/apps/web" ]; then
    # Look for open-design in common locations
    if [ -d "$HOME/Development/7-工具/open-design" ]; then
        OPENDESIGN_DIR="$HOME/Development/7-工具/open-design"
    elif [ -d "$HOME/Development/open-design" ]; then
        OPENDESIGN_DIR="$HOME/Development/open-design"
    elif [ -d "$HOME/open-design" ]; then
        OPENDESIGN_DIR="$HOME/open-design"
    else
        echo -e "${RED}❌${NC} Could not find open-design directory"
        exit 1
    fi
fi

echo "Installing Open Design LaunchAgent..."
echo "Open Design directory: $OPENDESIGN_DIR"

# Create logs directory if it doesn't exist
mkdir -p "$LOG_DIR"

# Create the plist content with proper shell wrapper
PLIST_CONTENT="<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">
<plist version=\"1.0\">
<dict>
	<key>Label</key>
	<string>com.open-design.app</string>
	<key>ProgramArguments</key>
	<array>
		<string>/bin/sh</string>
		<string>-c</string>
		<string>
# Load nvm
export NVM_DIR=\"\$HOME/.nvm\"
[ -s \"\$NVM_DIR/nvm.sh\" ] && . \"\$NVM_DIR/nvm.sh\"

# Load shell profile for PATH
[ -f \"\$HOME/.zshrc\" ] && . \"\$HOME/.zshrc\" 2>/dev/null || true
[ -f \"\$HOME/.bashrc\" ] && . \"\$HOME/.bashrc\" 2>/dev/null || true

# Navigate to open-design and start the service
cd \"$OPENDESIGN_DIR\" || exit 1
pnpm tools-dev start web --daemon-port $DAEMON_PORT --web-port $WEB_PORT
		</string>
	</array>
	<key>WorkingDirectory</key>
	<string>$OPENDESIGN_DIR</string>
	<key>StandardOutPath</key>
	<string>$LOG_FILE</string>
	<key>StandardErrorPath</key>
	<string>$LOG_FILE</string>
	<key>KeepAlive</key>
	<dict>
		<key>SuccessfulExit</key>
		<false/>
	</dict>
	<key>RunAtLoad</key>
	<true/>
	<key>ThrottleInterval</key>
	<integer>5</integer>
	<key>TimeOut</key>
	<integer>30</integer>
	<key>ProcessType</key>
	<string>Background</string>
</dict>
</plist>"

# Write the plist file
mkdir -p "$HOME/Library/LaunchAgents"
echo "$PLIST_CONTENT" > "$PLIST_FILE"
chmod 644 "$PLIST_FILE"

echo -e "${GREEN}✅${NC} Created LaunchAgent plist at: $PLIST_FILE"
echo -e "${GREEN}✅${NC} Log file location: $LOG_FILE"
echo -e "${GREEN}✅${NC} Daemon port: $DAEMON_PORT"
echo -e "${GREEN}✅${NC} Web port: $WEB_PORT"
echo -e "${GREEN}✅${NC} Open Design directory: $OPENDESIGN_DIR"

# Load the plist（使用 bootstrap，macOS Big Sur+ 正確語法）
launchctl bootstrap gui/$(id -u) "$PLIST_FILE"

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅${NC} LaunchAgent loaded successfully"
else
    echo -e "${RED}❌${NC} Failed to load LaunchAgent"
    exit 1
fi

# Wait a moment for the service to start
echo -e "${YELLOW}⏳${NC} Waiting for service to start..."
sleep 3

# Verify the service is loaded
if launchctl list | grep -q com.open-design.app; then
    echo -e "${GREEN}✅${NC} Open Design service is registered with launchd"
else
    echo -e "${YELLOW}⚠️${NC} Open Design service not found in launchctl list"
fi

echo ""
echo -e "${GREEN}Installation complete!${NC}"
echo ""
echo "Next steps:"
echo "1. Log out and log back in (or restart your Mac) to start the service automatically"
echo "2. Once logged back in, visit: http://localhost:$WEB_PORT"
echo ""
echo "To check the service status:"
echo "  launchctl list | grep com.open-design.app"
echo ""
echo "To view logs:"
echo "  tail -f $LOG_FILE"
echo ""
echo "To uninstall:"
echo "  launchctl bootout gui/$(id -u) $PLIST_FILE"
echo "  rm $PLIST_FILE"

