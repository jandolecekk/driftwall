#!/bin/zsh
# Náhled celé scény v prohlížeči (oba monitory v jednom okně). Three.js vyžaduje HTTP, proto lokální server.
# Použití: ./preview.sh                 (3D drift, výchozí)
#          ./preview.sh "speed=17&drift=40"   (parametry do URL)
#          PAGE=scene.html ./preview.sh  (2D verze v1)
cd "$(dirname "$0")"
PAGE=${PAGE:-drift.html}
PORT=8765
if ! lsof -iTCP:$PORT -sTCP:LISTEN >/dev/null 2>&1; then
  (cd src && nohup python3 -m http.server $PORT >/dev/null 2>&1 &)
  sleep 0.6
fi
open "http://localhost:$PORT/$PAGE?view=scene${1:+&$1}"
echo "server: http://localhost:$PORT  (ukončení: pkill -f 'http.server $PORT')"
