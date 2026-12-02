#!/bin/zsh
# The sound of skating of many tapes, exact, with nothing drawn (sound_only.gd): [LIVE=1] tools/audio/sound_only.sh GAME OUT [--secs N] [--master] [--whole] TAPE [TAPE ...]
#   GAME a frozen copy (tools/snap.sh); OUT gets NAME_skate.wav, NAME.json, NAME_played.json (--master: NAME_in.wav, NAME_out.wav). About as long as the tapes are, half of it when the Mac is free.
cd "$(dirname "$0")/../.." || exit 1
G=$1; O=$2; shift 2
[ -n "$G" ] && [ -n "$1" ] || { sed -n 2,5p "$0"; exit 1; }
mkdir -p "$O"
O=$(cd "$O" && pwd)
[ -n "$LIVE" ] || [ -f "$G/override.cfg" ] || { [ "$(cd "$G" && pwd)" != "$PWD/game" ] || { echo "$G is the game itself: a copy of it, please"; exit 1; }; printf '[display]\nwindow/size/viewport_width=160\nwindow/size/viewport_height=90\nwindow/stretch/mode="disabled"\nwindow/dpi/allow_hidpi=false\n[editor]\nmovie_writer/mjpeg_quality=0.05\n' > "$G/override.cfg"; }
T=(); for a in "$@"; do case "$a" in --*|[0-9]|[0-9][0-9]|[0-9][0-9][0-9]) T+=("$a");; *) T+=("$(cd "$(dirname "${a%%@*}")" && pwd)/$(basename "$a")");; esac; done
if [ -n "$LIVE" ]; then   # no graphics card: in step with the mixer, a minute takes a minute
  nice -n 15 godot --headless --path "$G" --max-fps 500 -s "$PWD/tools/audio/sound_only.gd" -- --mix=1 --out "$O" "${T[@]}" < /dev/null
  exit $?
fi
A=$(mktemp -d "$O/avi_XXXX")
W=("${(@f)$(PLAY_GAME=$(cd "$G" && pwd) python3 tools/play.py how --embedded)}")
.venv/bin/python tools/gpu.py run --what "sound only (nothing drawn)" -- "${W[@]}" --write-movie "$A/m.avi" --fixed-fps 60 --disable-vsync --max-fps 0 -s "$PWD/tools/audio/sound_only.gd" -- --out "$O" "${T[@]}" < /dev/null
R=$?
rm -r "$A"
exit $R
