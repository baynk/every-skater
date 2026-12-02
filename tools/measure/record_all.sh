#!/bin/zsh
# Records what tools/measure/ours_all.py reads: the ten runs, the fresh critic's runs, the film's run and the test lot, on a game folder. One job at a time.
#   zsh tools/measure/record_all.sh [--tapes DIR] GAME_DIR OUT_DIR [what ...]      what: lot ten critic film (all of them if nothing is said); what is there already is not recorded again
# --tapes: a folder with a copy of the tapes: DIR/ten/*.json, DIR/critic/*.json, DIR/film/ONE.json (without it: the ones of round 3, in the main folder).
# Folders may be relative: they are made absolute here (the engine would look for them inside the game). A folder that is no game, or tapes that are not there, are refused.
# Each recording is a short job of tools/heavy.py (at most 150 s). Ends with 1, and says which, when one failed. $GODOT: another engine (tests).
HERE=${0:A:h}
ROOT=${ROOT:-.}
GODOT=${GODOT:-godot}
TAPES=""
if [[ $1 == --tapes ]]; then TAPES=${2:A}; shift 2; fi
if [[ $# -lt 2 ]]; then print -u2 "record_all.sh [--tapes DIR] GAME_DIR OUT_DIR [lot ten critic film]"; exit 2; fi
GAME=${1:A}; OUT=${2:A}; shift 2
[[ -f $GAME/project.godot ]] || { print -u2 "no game in $GAME (no project.godot)"; exit 2; }
[[ $# -eq 0 ]] && set -- lot ten critic film
setopt null_glob
if [[ -n $TAPES ]]; then
  ten=($TAPES/ten/*.json); critic=($TAPES/critic/*.json); film=($TAPES/film/*.json)
else
  ten=($ROOT/rounds/03/ten_runs/tapes/*.json); critic=($ROOT/rounds/03/critic/tapes/*.json); film=($ROOT/rounds/02/director/fz/film11a_s21_0.json)
fi
for w in $@; do
  case $w in
    ten) [[ ${#ten} -gt 0 ]] || { print -u2 "no tapes of the ten runs in ${TAPES:-$ROOT/rounds/03}"; exit 2; } ;;
    critic) [[ ${#critic} -gt 0 ]] || { print -u2 "no tapes of the critic in ${TAPES:-$ROOT/rounds/03}"; exit 2; } ;;
    film) [[ ${#film} -eq 1 && -f $film[1] ]] || { print -u2 "no tapes of the film (one file) in ${TAPES:-$ROOT/rounds/02}"; exit 2; } ;;
    lot) ;;
    *) print -u2 "what is $w?"; exit 2 ;;
  esac
done
mkdir -p $OUT
bad=0
rec() {        # name, then what measure_rec.gd is told
  local n=$1; shift
  [[ -f $OUT/$n.json ]] && return 0
  python3 $ROOT/tools/heavy.py run --short --what "measure: $n" -- $GODOT --headless --fixed-fps 60 --path $GAME -s $HERE:h:h/game/tests/measure_rec.gd -- --out $OUT/$n "$@" > $OUT/$n.log 2>&1
  local c=$?
  if [[ $c -ne 0 || ! -f $OUT/$n.json ]]; then
    print "$n: FAILED (exit $c): $(tail -1 $OUT/$n.log)"
    bad=1
  else
    print "$n: $(tail -1 $OUT/$n.log)"
  fi
}
for w in $@; do
  case $w in
    lot) for k in a b c d; do rec lot_$k --lot $k; done ;;
    ten) for t in $ten; do rec run_${${t:t:r}%_s<->_<->} --run $t; done ;;
    critic) for t in $critic; do rec critic_${t:t:r} --run $t; done ;;
    film) rec film11a --run $film[1] ;;
  esac
done
exit $bad
