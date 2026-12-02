#!/bin/zsh
# the lab's falls from other poses to begin with (T26_POSE: so many fifths of a second later in what he does with his arms, where he looks, how he stands):
# how often what is red.  poses.sh NAME GAMEDIR FROM TO  -> work/falls2/lab/NAMEpK_0.json
cd ${0:h}/../..
N=$1; G=$2
for k in {$3..$4}; do
  T26_POSE=$k timeout 220 godot --headless --fixed-fps 60 --path $G -s res://tests/t26_dump.gd -- --out $PWD/work/falls2/lab/${N}p${k}_0.json > work/falls2/lab/${N}p${k}_0.log 2>&1 < /dev/null
done
python3 tools/falls/rates.py $PWD/work/falls2/lab/${N}p*_0.json
