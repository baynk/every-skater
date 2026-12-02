#!/bin/zsh
# test files of a copy one after the other: tests.sh GAMEDIR NAME t05 t47 ...   -> work/falls2/tests/NAME_tXX.log
cd ${0:h}/../..
G=$1; N=$2; shift 2
mkdir -p work/falls2/tests
for t in $@; do
  f=$(ls $G/tests/cases | grep "^${t}_.*gd$" | head -1)
  timeout 900 godot --headless --fixed-fps 60 --path $G -s res://tests/run_tests.gd -- $f > work/falls2/tests/${N}_$t.log 2>&1 < /dev/null
  echo "$t $(grep -a 'tests,' work/falls2/tests/${N}_$t.log | tail -1) $(date +%H:%M:%S)"
  grep -ah "^FAIL\|SCRIPT ERROR\|Parse Error\|^     - " work/falls2/tests/${N}_$t.log | cut -c1-260 | head -60
done
