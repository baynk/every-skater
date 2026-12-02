#!/bin/zsh
# Pictures of plays of t43_ledges.gd (tools/film/ledge_film.gd) from a frozen copy of the game: ledge_film.sh work/snap/NAME OUT.jpg --edge ... --grind ...
# Nothing opens a window and it takes one of the two turns on the graphics card (tools/film/EMBEDDED.md, tools/gpu.py).
cd ${0:h}/../..
SNAP=$1
cp tools/film/ledge_film.gd $SNAP/tests/ledge_film.gd
[ -f $SNAP/tests/cases/t54_locks.gd ] || cp game/tests/cases/t54_locks.gd $SNAP/tests/cases/ 2>/dev/null || cp work/slides/keep/t54_locks.gd $SNAP/tests/cases/
H=(${(f)"$(PLAY_GAME=$PWD/$SNAP python3 tools/play.py how --embedded 2>/dev/null)"})
.venv/bin/python tools/gpu.py run --what "ledge film" -- nice -n 15 timeout 900 $H --fixed-fps 60 --resolution 320x180 -s res://tests/ledge_film.gd -- ${@:2} < /dev/null 2>&1 | grep "^saved\|^no lock\|SCRIPT ERROR\|Parse Error" | head -80
