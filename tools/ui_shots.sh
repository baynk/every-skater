#!/bin/zsh
# Pictures of every screen: tools/ui_shots.sh OUTDIR [stage]
set -e
cd "$(dirname "$0")/.."
OUT=${1:-work/ui}
ST=${2:-lot}
mkdir -p "$OUT"
export PLAY_PORT=${PLAY_PORT:-7781}
python3 tools/play.py launch --godot --state --size 1920x1080 --port $PLAY_PORT --stage=$ST > "$OUT/launch.log" 2>&1
python3 tools/play.py do "step 60; shot $OUT/title.jpg 1280; tap enter; step 30; shot $OUT/howto.jpg 1280; tap enter; step 40; hold space; step 22; release space; step 7; tap j 6; step 20; shot $OUT/run1.jpg 1280; step 30; hold l; step 20; shot $OUT/run2.jpg 1280; step 40; shot $OUT/run3.jpg 1280; release l; step 60" >/dev/null
python3 tools/play.py do "tap esc; step 30; shot $OUT/pause.jpg 1280; tap enter; step 10" > /dev/null
python3 tools/play.py call test_bail > /dev/null
python3 tools/play.py do "step 30; shot $OUT/bail.jpg 1280; step 120" > /dev/null
python3 tools/play.py call test_clock "[1.0]" > /dev/null
python3 tools/play.py do "step 220; shot $OUT/result.jpg 1280" > /dev/null
python3 tools/play.py quit > /dev/null
