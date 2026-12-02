#!/bin/zsh
# clean_clone.sh OUT_DIR [--local-bundle FILE]: does a fresh clone of the private repository run? Clones it into OUT_DIR/clone (nothing may be there), gets the big files as assets.lock says, imports, plays the replay
# test, the level's smoke test and three test files in it, and starts the game headless for a run by tape. Report: OUT_DIR/report.txt. (Run it through tools/heavy.py: it is a heavy job of some minutes.)
OUT=${1:?where to}; shift
mkdir -p $OUT; OUT=$(cd $OUT && pwd); C=$OUT/clone
[ -e $C ] && { echo "there is something already: $C" >&2; exit 1 }
REP=$OUT/report.txt; bad=0
say_() { echo "$*" | tee -a $REP }
step() { # step NAME CMD...
  local n=$1; shift; local t=$SECONDS
  "$@" > $OUT/$n.log 2>&1; local e=$?
  say_ "$(printf '%-10s exit %d, %d s | %s' $n $e $((SECONDS - t)) "$(grep -v '^$' $OUT/$n.log | tail -1 | cut -c1-150)")"
  [ $e -ne 0 ] && bad=1
  return 0
}
say_ "clean clone $(date)"
step clone git clone -q https://github.com/baynk/every-skater.git $C
say_ "           $(git -C $C log -1 --format='%h %s' | cut -c1-120)"
step assets python3 $C/tools/assets/assets.py fetch ${1:+--from} ${2:+$2}
step verify python3 $C/tools/assets/assets.py verify
step import timeout 900 godot --headless --path $C/game --import
H=(timeout 900 godot --headless --fixed-fps 60 --path $C/game -s)
step replay $H res://tests/replay_test.gd
step smoke $H res://level/smoke.gd
for t in t01_core t04_hands t40_level; do f=$(ls $C/game/tests/cases | grep "^${t%%_*}_" | grep -v uid | head -1); step ${t%%_*} $H res://tests/run_tests.gd -- $f; done
step start timeout 300 godot --headless --fixed-fps 60 --path $C/game -- --nosave=1 --tape=$C/rounds/03/ten_runs/tapes/$(ls $C/rounds/03/ten_runs/tapes | head -1) --tape_tail=1.5
say_ "script errors in all logs: $(cat $OUT/*.log | grep -c 'SCRIPT ERROR\|Parse Error')"
[ $(cat $OUT/*.log | grep -c 'SCRIPT ERROR\|Parse Error') -ne 0 ] && bad=1
[ -f $C/tools/deliver/test_evidence.py ] && step evidence python3 $C/tools/deliver/test_evidence.py
say_ "$([ $bad = 0 ] && echo 'A FRESH CLONE RUNS' || echo 'NOT: see the steps above')"
exit $bad
