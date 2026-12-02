#!/bin/zsh
# one turn at the gate: parse, lab, sheets of a copy: job.sh NAME "fall,fall,..." (sheets; empty: none)
cd ${0:h}/../..
N=$1; G=work/falls2/g/$N
cp rounds/02/handoff/falls/tests/_parse.gd $G/tests/
for f in res://src/game/fall.gd res://tests/t26_lab.gd res://tests/cases/t26_falls.gd res://tests/t26_where.gd res://src/sim/skater_sim.gd res://src/game/session.gd; do
  timeout 90 godot --headless --path $G -s res://tests/_parse.gd -- $f > work/falls2/parse_$N.log 2>&1 < /dev/null
  if grep -q "SCRIPT ERROR\|Parse Error" work/falls2/parse_$N.log; then grep -A3 "SCRIPT ERROR\|Parse Error" work/falls2/parse_$N.log | head -12; exit 1; fi
done
zsh tools/falls/lab.sh $N $G
[[ -n $2 ]] && zsh tools/falls/film.sh $G work/falls2/sheets _$N "$2" --every 4 --cols 12 --cell 240x180 --from -0.1 --to 4.2
echo done
zsh tools/falls/worker.sh 900
