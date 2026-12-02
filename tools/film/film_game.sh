#!/bin/bash
# A tape as a film of 1920x1080 with its sound, from a copy of the game, without a window. Like film_app.sh, for a copy instead of an exported app's pack.
#   tools/film/film_game.sh TAPE.json OUT.mp4 GAME_DIR [more game options]
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TAPE="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; OUT="$2"; GAME="$(cd "$3" && pwd)"; shift 3
mkdir -p "$(dirname "$OUT")" "$ROOT/work/video"
# (while the card is kept between films, work/director2/hold_card.py)
[ -f "$ROOT/work/director2/hold_card" ] && export GPU_N=2
OUT="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
AVI="$ROOT/work/video/$(basename "${OUT%.*}").avi"
CMD=()
while IFS= read -r w; do CMD+=("$w"); done < <(PLAY_GAME="$GAME" python3 "$ROOT/tools/play.py" how --embedded)
python3 "$ROOT/tools/gpu.py" run --what "film of $(basename "$TAPE")" -- "${CMD[@]}" --write-movie "$AVI" --fixed-fps 60 --resolution 1920x1080 --windowed -- --tape="$TAPE" --nosave=1 --windowed=1 --tape_stop=1 --tape_tail=1.0 --log="${OUT%.*}_log.json" "$@" < /dev/null
ffmpeg -y -loglevel error -i "$AVI" -af "volume=3dB,alimiter=limit=0.87:attack=2:release=60:level=false:latency=true" -c:v libx264 -preset faster -crf 19 -maxrate 34M -bufsize 68M -pix_fmt yuv420p -movflags +faststart -c:a aac -b:a 256k "$OUT"
rm -f "$AVI"
ffprobe -v error -show_entries format=duration,size:stream=codec_name,width,height,r_frame_rate -of compact "$OUT"
