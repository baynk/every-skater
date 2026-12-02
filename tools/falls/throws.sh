#!/bin/zsh
# the lab's falls thrown several times, each time a hair to the side (T26_THROW): how often what is red.  throws.sh NAME GAMEDIR FROM TO  -> work/falls2/lab/NAMEtK_0.json
cd ${0:h}/../..
N=$1; G=$2
for k in {$3..$4}; do
  T26_THROW=$k timeout 140 godot --headless --fixed-fps 60 --path $G -s res://tests/t26_dump.gd -- --out $PWD/work/falls2/lab/${N}t${k}_0.json > work/falls2/lab/${N}t${k}_0.log 2>&1 < /dev/null
done
python3 tools/falls/rates.py $PWD/work/falls2/lab/${N}t*_0.json
