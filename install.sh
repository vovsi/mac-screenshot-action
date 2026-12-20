#!/bin/zsh
# Install the trigger server as a LaunchAgent (starts at login).
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
LABEL="local.macshot"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
TOKEN_FILE="$HOME/.config/macshot/token"
PORT="${MACSHOT_PORT:-8799}"
KEEP="${MACSHOT_KEEP:-25}"

mkdir -p "$(dirname "$TOKEN_FILE")"
if [[ ! -s "$TOKEN_FILE" ]]; then
    openssl rand -hex 16 > "$TOKEN_FILE"
    chmod 600 "$TOKEN_FILE"
fi
chmod +x "$DIR/bin/mac-shot.sh" "$DIR/bin/server.py"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>/Library/Developer/CommandLineTools/Library/Frameworks/Python3.framework/Versions/3.9/Resources/Python.app/Contents/MacOS/Python</string>
        <string>$DIR/bin/server.py</string>
    </array>
    <key>EnvironmentVariables</key>
    <dict>
        <key>MACSHOT_PORT</key><string>$PORT</string>
        <key>MACSHOT_KEEP</key><string>$KEEP</string>
    </dict>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><true/>
    <key>StandardOutPath</key><string>/tmp/macshot.log</string>
    <key>StandardErrorPath</key><string>/tmp/macshot.log</string>
</dict>
</plist>
EOF

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo "URL: http://$(scutil --get LocalHostName).local:$PORT/shot?token=$(cat "$TOKEN_FILE")"
echo "LAN IP: $(ipconfig getifaddr en0 2>/dev/null || echo '?')"
