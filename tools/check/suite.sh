#!/bin/zsh
# suite.sh SNAP NAME [FILES...]: the unit suite of a frozen copy, four files at a time, results in work/suite/NAME_*.log
cd "$(dirname "$0")/../.."
mkdir -p work/suite
SNAP=$1; NAME=$2; shift 2
if [ $# -eq 0 ]; then set -- $(ls work/snap/$SNAP/tests/cases | grep '\.gd$' | sed 's/\.gd//'); fi
rm -f work/suite/${NAME}_*.log(N)
printf '%s\n' "$@" | xargs -P ${JOBS:-4} -I{} zsh -c "godot --headless --fixed-fps 60 --path work/snap/$SNAP -s res://tests/run_tests.gd -- {}.gd > work/suite/${NAME}_{}.log 2>&1"
echo "suite $NAME:"
for f in work/suite/${NAME}_*.log; do
  tail -1 $f | sed "s|^|$(basename $f) |"
  grep -h "^FAIL\|SCRIPT ERROR\|Parse Error\|^     - " $f | cut -c1-220
done
