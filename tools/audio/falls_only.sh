#!/bin/zsh
# The sound of falls, exact, nothing drawn, no window (falls_only.gd): tools/audio/falls_only.sh GAME OUT ["case name" ...]
#   GAME a copy of the game (not game/ itself: it gets an override.cfg); OUT gets NAME.wav (the bus of skating, 12 dB down) and NAME.json of every case
cd "$(dirname "$0")/../.." || exit 1
G=$1; O=$2; shift 2
[ -n "$G" ] && [ -n "$O" ] || { sed -n 2,3p "$0"; exit 1; }
[ "$(cd "$G" && pwd)" != "$PWD/game" ] || { echo "$G is the game itself: a copy of it, please"; exit 1; }
mkdir -p "$O"; O=$(cd "$O" && pwd)
[ -f "$G/override.cfg" ] || printf '[display]\nwindow/size/viewport_width=160\nwindow/size/viewport_height=90\nwindow/stretch/mode="disabled"\nwindow/dpi/allow_hidpi=false\n[editor]\nmovie_writer/mjpeg_quality=0.05\n' > "$G/override.cfg"
A=$(mktemp -d "$O/avi_XXXX")
W=("${(@f)$(PLAY_GAME=$(cd "$G" && pwd) python3 tools/play.py how --embedded)}")
.venv/bin/python tools/gpu.py run --what "sound of falls (nothing drawn)" -- "${W[@]}" --write-movie "$A/m.avi" --fixed-fps 60 --disable-vsync --max-fps 0 -s "$PWD/tools/audio/falls_only.gd" -- --out "$O" "$@" < /dev/null
R=$?
rm -r "$A"
exit $R
