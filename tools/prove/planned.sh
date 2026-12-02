#!/bin/zsh
# Lines as a person plans them, on the game as it is now: searches for them (a move is kept only when it also lands six times
# out of six with its own presses and releases moved by up to 0.1 s, and with each of them alone 0.1 s too early and too late,
# and when nothing is counted with less than a second left of the line's time), makes a fixed set of 91 of them, plays every
# line of it 20 times with everything moved at once, and prints the share of lines that land in more than half of their plays.
#   tools/prove/planned.sh [--kind planned|found] [--secs 1200] [--procs N] [--dest DIR] [--samples 20] [--n 91] [--from DIR] [--into DIR]
#     --kind   found: lines as they are found, by whatever works (nothing is asked of their moves)
#     --from   a folder with such a search already done on the frozen copy in --dest (run_all.sh: DEST/out/sure, or DEST/out): not done again
#     --into   where set and report are kept (research/prove)
#     --secs   of all processes together; --procs: at once, as in run_all.sh (every program waits for its turn at the gate)
# Takes --secs, and about ten minutes more; can be stopped and gone on with as run_all.sh can (give --dest). Keeps research/prove/jitter_set_<kind>_<copy>.json.gz (never edited again;
# tools/prove/windows.sh --set FILE plays it on any later simulation) and research/prove/windows/<when>_<copy>_<kind>.txt/.json.
set -e
setopt null_glob
ROOT=${0:A:h:h:h}
source $ROOT/tools/prove/lib.sh
SECS=1200 PROCS=${HEAVY_SLOTS:-1} DEST="" SAMPLES=20 N=91 FROM="" INTO=$ROOT/research/prove KIND=planned
while (( $# )); do
  case $1 in
    --kind) KIND=$2 ;;
    --secs) SECS=$2 ;;
    --procs) PROCS=$2 ;;
    --dest) DEST=${2:A} ;;
    --samples) SAMPLES=$2 ;;
    --n) N=$2 ;;
    --from) FROM=${2:A} ;;
    --into) INTO=${2:A} ;;
    *) echo "what is $1?"; exit 1 ;;
  esac
  shift 2
done
PROCS=$(at_most $PROCS)
case $KIND in
  planned) SURE=(--sure 6 --left 1.0 --each 12) ;;
  found) SURE=() ;;
  *) echo "what kind of lines is $KIND?"; exit 1 ;;
esac
WHEN=$(date '+%Y%m%d_%H%M%S')
[[ -z $DEST ]] && DEST=$ROOT/work/prove/${KIND}_$WHEN
[[ -d $DEST/game ]] || $ROOT/tools/prove/freeze.sh $DEST
NAME=$(copy_name $DEST)
OUT=$DEST/$KIND
mkdir -p $OUT
trap stop_all TERM INT
all() {
  local log=$1 program=$2 i
  shift 2
  for (( i = 0; i < PROCS; i++ )); do
    # (in braces: of "a || b &" zsh would put only b into the background)
    { turns "$program $KIND $i/$PROCS" godot --headless --path $DEST/game -s res://tests/prove/$program.gd -- --level $DEST/level/ --shard $i/$PROCS "$@" >> $OUT/log_${log}_$i.txt 2>&1 || echo "$program $i ended badly: see $OUT/log_${log}_$i.txt" } &
  done
  wait
}
if [[ -z $FROM ]]; then
  # (where run_all.sh looks for them, with --planned 0 it does not search again)
  FROM=$DEST/out
  [[ $KIND == planned ]] && FROM=$DEST/out/sure
  mkdir -p $FROM
  all search find_lines --out $FROM --mode search $SURE --total $SECS --round $(( SECS / PROCS < 1 ? 1 : (SECS / PROCS < 300 ? SECS / PROCS : 300) ))
fi
SET=$INTO/jitter_set_${KIND}_${NAME}.json.gz
mkdir -p $INTO/windows
if [[ ! -e $SET ]]; then
  gate "jitter_set make" godot --headless --path $DEST/game -s res://tests/prove/jitter_set.gd -- --mode make --lines $FROM --level $DEST/level/ --set $SET --commit $NAME --n $N $SURE >> $OUT/log_make.txt 2>&1 &
  wait $!
  tail -1 $OUT/log_make.txt
fi
all play jitter_set --out $OUT/win --set $SET --samples $SAMPLES
if $ROOT/.venv/bin/python $ROOT/tools/prove/merge.py --work $OUT/win --out $OUT/win --only jitter --copy $INTO/windows/${WHEN}_${NAME}_${KIND}; then
  echo "set: $SET; kept as $INTO/windows/${WHEN}_${NAME}_${KIND}.txt and .json"
else
  echo "set: $SET; nothing was played (${NAME}_${KIND})"
fi
grep -h "engine errors" $OUT/log_*.txt || true
