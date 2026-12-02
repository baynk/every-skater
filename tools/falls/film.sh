#!/bin/zsh
# contact sheets of lab falls: film.sh GAMEDIR OUTDIR TAG NAME,NAME... [more arguments of t26_film.gd]   (embedded, no window; takes the card's turn itself)
cd ${0:h}/../..
G=$1; O=$2; T=$3; N=$4; shift 4
mkdir -p $O
exec .venv/bin/python tools/gpu.py run --what "falls: sheets" --wait 1800 -- timeout 900 godot --embedded -d --ignore-error-breaks --audio-driver Dummy --fixed-fps 60 --resolution 320x240 --path $G -s res://tests/t26_film.gd -- --out ${O:a} --tag $T --only "$N" "$@" < /dev/null
