#!/bin/zsh
# does it parse: parse.sh GAMEDIR
cd ${0:h}/../..
G=$1
cp rounds/02/handoff/falls/tests/_parse.gd $G/tests/
timeout 60 godot --headless --path $G -s res://tests/_parse.gd -- res://src/game/fall.gd res://tests/t26_lab.gd res://tests/cases/t26_falls.gd res://tests/t26_where.gd res://src/sim/skater_sim.gd res://src/game/session.gd > work/falls2/parse.log 2>&1 < /dev/null
if grep -q "SCRIPT ERROR\|Parse Error" work/falls2/parse.log; then grep -A3 "SCRIPT ERROR\|Parse Error" work/falls2/parse.log | head -20; exit 1; fi
