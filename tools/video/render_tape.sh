#!/bin/bash
# Film a saved run (tape) from inside the game, with its sound.
#   tools/video/render_tape.sh TAPE.json OUT.mp4 [WIDTH HEIGHT] [--app PATH.app] [--embedded | --window] [-- extra game options]
# PLAY_GAME=DIR: another copy of the game (tools/snap.sh). Where no window can be opened it is drawn without one (tools/film/EMBEDDED.md): always
# at the project's own 1920x1080 then, and the film is scaled to WIDTH HEIGHT.
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TAPE="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; OUT="$2"; shift 2
W=1920; H=1080
if [[ "$1" =~ ^[0-9]+$ ]]; then W="$1"; H="$2"; shift 2; fi
HOW=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --app) HOW+=(--app "$2"); shift 2 ;;
    --embedded|--window) HOW+=("$1"); shift ;;
    --) shift; break ;;
    *) break ;;
  esac
done
CMD=()
while IFS= read -r w; do CMD+=("$w"); done < <(python3 "$ROOT/tools/play.py" how "${HOW[@]}")
[[ ${#CMD[@]} -gt 0 ]] || exit 1
if [[ " ${CMD[*]} " == *" --embedded "* && $((W * 9)) -ne $((H * 16)) ]]; then echo "render_tape: without a window only 16:9" >&2; exit 1; fi
mkdir -p "$(dirname "$OUT")" "$ROOT/work/video"
OUT="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
AVI="$ROOT/work/video/$(basename "${OUT%.*}").avi"
python3 "$ROOT/tools/gpu.py" run --what "film of $(basename "$TAPE")" -- "${CMD[@]}" --write-movie "$AVI" --fixed-fps 60 --resolution "${W}x${H}" --windowed -- --tape="$TAPE" --nosave=1 --windowed=1 "$@" < /dev/null
SCALE=()
GOT="$(ffprobe -v error -select_streams v -show_entries stream=width,height -of csv=s=x:p=0 "$AVI")"
if [[ "$GOT" != "${W}x${H}" ]]; then echo "render_tape: drawn at $GOT, scaled to ${W}x${H}" >&2; SCALE=(-vf "scale=$W:$H:flags=area"); fi
# A film is a little quieter than people's films are (-26 LUFS); 3 dB up and a limiter: -23.4 LUFS, peaks under -1.2 dB (LOUD= "" leaves it as the game plays it)
LOUD="${LOUD-volume=3dB,alimiter=limit=0.87:attack=2:release=60:level=false:latency=true}"
AF=(); [[ -n "$LOUD" ]] && AF=(-af "$LOUD")
ffmpeg -y -loglevel error -i "$AVI" "${SCALE[@]}" "${AF[@]}" -c:v libx264 -preset slow -crf "${CRF:-20}" -maxrate 24M -bufsize 48M -pix_fmt yuv420p -movflags +faststart -c:a aac -b:a 256k "$OUT"
rm -f "$AVI"
ffprobe -v error -show_entries format=duration,size:stream=codec_name,width,height,r_frame_rate -of compact "$OUT"
