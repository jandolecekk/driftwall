#!/bin/zsh
# Start the live wallpaper in the background (external displays only; add --include-builtin for the laptop screen).
# Examples: ./start.sh --page drift3.html   ./start.sh --grip 0.8 --finale 6   ./start.sh --page scene.html --color black
cd "$(dirname "$0")"
[[ -x tools/driftwall ]] || ./build.sh
mkdir -p out
./stop.sh >/dev/null 2>&1
nohup ./tools/driftwall "$@" > out/driftwall.log 2>&1 &
echo "driftwall running (PID $!), log: out/driftwall.log"
