#!/bin/zsh
# Spustí animovanou tapetu na pozadí (jen externí displeje). Výchozí stránka = 3D drift (src/drift.html).
# Příklady: ./start.sh --page drift2.html (spec 2)   ./start.sh --grip 0.8 --finale 6   ./start.sh --page scene.html --color black (2D v1)
cd "$(dirname "$0")"
./stop.sh 2>/dev/null
nohup ./tools/driftwall "$@" > out/driftwall.log 2>&1 &
echo "driftwall běží (PID $!), log: out/driftwall.log"
