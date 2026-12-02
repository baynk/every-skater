#!/bin/zsh
# The game plays tapes (headless, its own Session) at 60, 30 and 120 pictures a second and measures the camera:
#   tools/director/check.sh SNAP OUT.jsonl TAPE.json [TAPE.json ...]
# One line per tape and rate in OUT.jsonl (film_check.gd); what is there already is not played again.
cd ${0:h}/../..
SNAP=${1:a}; OUT=${2:a}; shift 2
there() { python3 - "$OUT" "$1" "$2" <<'PY'
import json, os, sys
p, tape, fps = sys.argv[1:]
sys.exit(0 if os.path.exists(p) and any(d["tape"] == tape and int(d["fps"]) == int(fps) for d in map(json.loads, filter(str.strip, open(p)))) else 1)
PY
}
for f in 60 30 120; do
  L=()
  for t in "$@"; do
    there "${t:t}" $f || L+=(${t:a})
  done
  (( ${#L} )) || continue
  timeout 7200 nice -n 10 godot --headless --fixed-fps $f --path "$SNAP" -s res://tests/director/film_check.gd -- --tapes "${(j:,:)L}" --fps $f --out "$OUT"
done
