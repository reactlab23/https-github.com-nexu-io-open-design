#!/bin/sh
# Start Open Design service for launchd / systemd
# Auto-detects nvm, Homebrew, and common Node install paths.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OPENDESIGN_DIR="$(dirname "$SCRIPT_DIR")"

# Build PATH: nvm active version → Homebrew → common system paths
NVM_NODE=""
if [ -s "$HOME/.nvm/nvm.sh" ]; then
  NVM_NODE="$(ls -d "$HOME/.nvm/versions/node"/v24.* 2>/dev/null | tail -1)/bin"
fi

export PATH="${NVM_NODE:+$NVM_NODE:}$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"

cd "$OPENDESIGN_DIR" || exit 1
exec pnpm tools-dev start web --daemon-port 7456 --web-port 7457
