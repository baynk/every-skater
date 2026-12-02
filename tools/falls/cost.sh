#!/bin/zsh
# What a fall costs, in Godot's release template (tests/t26_cost.gd): cost.sh GAMEDIR [options of t26_cost]   (GAMEDIR: a copy of snap.sh; a copy of it with the template is made beside it, GAMEDIRr)
cd ${0:h}/../..
G=${1%/}; shift
[[ -e ${G}r ]] || zsh tools/director/rel.sh make $G > /dev/null || exit 2
cp game/tests/t26_cost.gd ${G}r/tests/director/
exec timeout 140 nice -n 0 ${G}r/godot_rel --headless --fixed-fps 60 -- --prog t26_cost --nosave "$@" < /dev/null
