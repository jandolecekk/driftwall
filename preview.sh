#!/bin/zsh
# Preview the whole scene in your browser, with display outlines and a HUD. ES modules need HTTP, hence a local server.
# Usage: ./preview.sh                             (drift.html)
#        PAGE=drift3.html ./preview.sh "seed=5"   (other page, extra URL parameters)
#        ./preview.sh "displays=$(tools/driftwall layout)"   (your real display layout)
cd "$(dirname "$0")"
PAGE=${PAGE:-drift.html}
PORT=${PORT:-8765}
if ! lsof -iTCP:$PORT -sTCP:LISTEN >/dev/null 2>&1; then
  (cd src && nohup python3 -m http.server $PORT --bind 127.0.0.1 >/dev/null 2>&1 &)
  sleep 0.6
fi
open "http://localhost:$PORT/$PAGE?view=scene${1:+&$1}"
echo "server: http://localhost:$PORT  (stop: pkill -f 'http.server $PORT')"
