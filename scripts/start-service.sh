#!/bin/sh
export PATH="/Users/fishtv/.local/bin:/Users/fishtv/.nvm/versions/node/v24.15.0/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
cd "/Users/fishtv/Development/7-工具/open-design"
exec pnpm tools-dev start web --daemon-port 7456 --web-port 7457
