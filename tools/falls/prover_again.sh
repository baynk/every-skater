#!/bin/zsh
# thirteen of the twenty-one falls of the prover's E (7452885) again, tick by tick.  prover_again.sh NAME
cd ${0:h}/../..
# the prover's twenty-one falls again, tick by tick
V=${1:-vi14}; F=./work/wt/prover/work/prover2/e1/falls_6e027a1e27_eec25aa3_v6e2e_0of1.jsonl
for m in "below the world:0" "below the world:1" "below the world:2" "below the world:3" "lying: went through|Undercroft:0" "lying: went through|Upper Haul:0" "lying: went through|Tree:0" "lying: inside:0" "out of the place:0" "head|Window:0" "head|Gatehouse:0" "head|Tree:0" "board:0"; do
echo "=== $m"; timeout 100 /Applications/Godot.app/Contents/MacOS/Godot --headless --path work/falls2/g/$V -s res://tests/prove/prove_falls.gd -- --show $F --match "${m%:*}" --nth ${m##*:} < /dev/null 2>&1 | grep -v "WARN\|ERROR\|^   at\|^Godot" | head -60 | cut -c1-260; done
