#!/bin/zsh
PLIST=~/Library/LaunchAgents/io.github.jandolecekk.driftwall.plist
[[ -f $PLIST ]] && launchctl unload "$PLIST" 2>/dev/null; rm -f "$PLIST" && echo "removed: $PLIST"
