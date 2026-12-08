#!/bin/zsh
# Start driftwall at login (LaunchAgent for the current user). Arguments are passed to driftwall,
# e.g. ./install-autostart.sh --page drift3.html --fps 24
set -e
cd "$(dirname "$0")"; DIR="$PWD"
[[ -x tools/driftwall ]] || ./build.sh
mkdir -p out ~/Library/LaunchAgents
PLIST=~/Library/LaunchAgents/io.github.jandolecekk.driftwall.plist
ARGS=""; for a in "$@"; do ARGS+="<string>${a//&/&amp;}</string>"; done
sed -e "s|__DIR__|$DIR|g" -e "s|__ARGS__|$ARGS|" launchd/driftwall.plist.template > "$PLIST"
./stop.sh >/dev/null 2>&1 || true
launchctl unload "$PLIST" 2>/dev/null || true
launchctl load "$PLIST"
echo "installed: $PLIST"
