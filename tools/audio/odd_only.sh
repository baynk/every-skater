#!/bin/zsh
# What is heard that he did not do on purpose, made to happen on plain shapes, exact, nothing drawn (odd_only.gd): tools/audio/odd_only.sh GAME OUT
#   GAME a frozen copy (tools/snap.sh); one turn of the card (tools/gpu.py) is taken here: run it inside the gate (tools/heavy.py)
cd "$(dirname "$0")/../.." || exit 1
G=$1; O=$2
[ -n "$G" ] && [ -n "$O" ] || { sed -n 2,4p "$0"; exit 1; }
mkdir -p "$O"; O=$(cd "$O" && pwd)
[ -f "$G/override.cfg" ] || { [ "$(cd "$G" && pwd)" != "$PWD/game" ] || { echo "$G is the game itself: a copy of it, please"; exit 1; }; printf '[display]\nwindow/size/viewport_width=160\nwindow/size/viewport_height=90\nwindow/stretch/mode="disabled"\nwindow/dpi/allow_hidpi=false\n[editor]\nmovie_writer/mjpeg_quality=0.05\n' > "$G/override.cfg"; }
A=$(mktemp -d "$O/avi_XXXX")
W=("${(@f)$(PLAY_GAME=$(cd "$G" && pwd) python3 tools/play.py how --embedded)}")
.venv/bin/python tools/gpu.py run --what "odd sounds (nothing drawn)" -- "${W[@]}" --write-movie "$A/m.avi" --fixed-fps 60 --disable-vsync --max-fps 0 -s "$PWD/tools/audio/odd_only.gd" -- --out "$O" < /dev/null
R=$?
rm -r "$A"
exit $R
