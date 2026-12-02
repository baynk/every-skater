#!/bin/zsh
# falls in the place itself with the game's own camera and dressing: strips.sh GAMEDIR OUTDIR TAG "flat,ledge,..." [SECONDS after he rolls again]
# (embedded, no window)
cd ${0:h}/../..
G=$1; O=$2; T=$3; N=$4; A=${5:-1.2}
[[ -z $G || -z $N ]] && exit 2
mkdir -p $O
exec .venv/bin/python tools/gpu.py run --what "falls: strips" --wait 900 -- timeout 400 godot --embedded -d --ignore-error-breaks --audio-driver Dummy --fixed-fps 60 --resolution 800x450 --path $G -s res://tests/t26_strip.gd -- --out ${O:a} --tag $T --only "$N" --to 7.4 --after $A < /dev/null
