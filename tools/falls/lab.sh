#!/bin/zsh
# the lab's falls of one game folder: lab.sh NAME GAMEDIR [arguments of t26_dump.gd, e.g. --only stairs]   -> work/falls2/lab/NAME_*.json, NAME.txt
# in as many processes as the gate gave it (HEAVY_SLOTS)
cd ${0:h}/../..
N=$1; G=$2; shift 2
D=$PWD/work/falls2/lab; mkdir -p $D
rm -f $D/${N}_[0-9].json(N)
J=${HEAVY_SLOTS:-1}
run() { timeout 1500 godot --headless --fixed-fps 60 --path $G -s res://tests/t26_dump.gd -- --out $D/${N}_$1.json --from $2 --to $3 "${@:4}" > $D/${N}_$1.log 2>&1 < /dev/null }
if [[ $J -ge 2 ]]; then
  run 0 0 44 "$@" &
  run 1 45 999 "$@" &
  wait
else
  run 0 0 999 "$@"
fi
grep -h "SCRIPT ERROR\|Parse Error" -A3 $D/${N}_*.log | head -12
python3 tools/falls/tab2.py $D/${N}_[0-9].json > $D/$N.txt
python3 tools/falls/crit.py $D/${N}_[0-9].json >> $D/$N.txt
cat $D/$N.txt
