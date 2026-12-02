#!/bin/zsh
# suite_some.sh COPY OUT TEST...: single test files on a frozen copy, two at a time; what each said is in work/suite/OUT/TEST.txt
cd "$(dirname "$0")/../.."
SNAP=$1; OUT=$2; shift 2
D=work/suite/$OUT; mkdir -p $D
printf '%s\n' "$@" | xargs -P ${JOBS:-2} -I{} zsh -c "timeout 1500 godot --headless --fixed-fps 60 --path work/snap/$SNAP -s res://tests/run_tests.gd -- {} > $D/{}.txt 2>&1"
for t in "$@"; do
  echo "$t: $(grep 'tests,' $D/$t.txt | tail -1)"
  grep "FAIL\|     - \|SCRIPT ERROR" $D/$t.txt | cut -c1-200
done
