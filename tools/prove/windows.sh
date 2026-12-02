#!/bin/zsh
# How much of the fixed set of lines lands with hands that are up to 0.1 s off, and the window of every kind of press, on the
# simulation as it is in the working tree now, or in a frozen copy. About five minutes with 3 processes on a Mac that is busy with other things
# (six with --samples 20).
#   tools/prove/windows.sh [--procs N] [--samples 12] [--practised 1] [--set research/prove/jitter_set.json.gz] [--dest DIR] [--into DIR] [--help 1]
# --dest: a copy that tools/prove/freeze.sh has made; the set is played on that one's simulation and level.
# --into: where it is kept (research/prove).
# --practised 1: the same lines also as somebody skates them who has practised them (every press in the middle of its window
# first); takes three times as long.
# --help 1: the hands go through the game's help first (game/src/game/aim_help.gd), as a player's do; kept under a name that ends in _help.
# Prints the table; keeps it as research/prove/windows/<when>_<commit>[_<set>].txt and .json (nothing is overwritten).
set -e
setopt null_glob
ROOT=${0:A:h:h:h}
source $ROOT/tools/prove/lib.sh
PROCS=${HEAVY_SLOTS:-1} SAMPLES=12 PRACTISED=0 HELP=0 SET=$ROOT/research/prove/jitter_set.json.gz DEST="" INTO=$ROOT/research/prove
while (( $# )); do
  case $1 in
    --procs) PROCS=$2 ;;
    --samples) SAMPLES=$2 ;;
    --practised) PRACTISED=$2 ;;
    --help) HELP=$2 ;;
    --set) SET=${2:A} ;;
    --dest) DEST=${2:A} ;;
    --into) INTO=${2:A} ;;
    *) echo "what is $1?"; exit 1 ;;
  esac
  shift 2
done
WHEN=$(date '+%Y%m%d_%H%M%S')
# (another set than the first one is named)
KIND=${${SET:t}#jitter_set}
KIND=${KIND%.json.gz}
AID=()
if [[ $HELP == 1 ]]; then
  KIND=${KIND}_help
  AID=(--help 1)
fi
GAME=$ROOT/game
OUT=$ROOT/work/prove/win/$WHEN
LEVEL=()
if [[ -n $DEST ]]; then
  GAME=$DEST/game
  OUT=$DEST/win/$WHEN$KIND
  LEVEL=(--level $DEST/level/)
fi
if [[ -n $DEST ]]; then
  COMMIT=$(copy_name $DEST)
else
  COMMIT=$(git -C $ROOT rev-parse --short HEAD)
  git -C $ROOT diff --quiet HEAD -- game/src/sim game/src/score || COMMIT=${COMMIT}+
fi
COMMIT=${COMMIT}${KIND}
PROCS=$(at_most $PROCS)
echo "on $COMMIT"
mkdir -p $OUT
trap stop_all TERM INT
T0=$SECONDS
PIDS=()
for (( i = 0; i < PROCS; i++ )); do
  turns "jitter_set $i/$PROCS" godot --headless --path $GAME -s res://tests/prove/jitter_set.gd -- --out $OUT $LEVEL --set $SET --shard $i/$PROCS --samples $SAMPLES --practise $PRACTISED $AID > $OUT/log_$i.txt 2>&1 &
  PIDS+=($!)
done
for p in $PIDS; do wait $p || true; done
mkdir -p $INTO/windows
$ROOT/.venv/bin/python $ROOT/tools/prove/merge.py --work $OUT --out $OUT --only jitter --copy $INTO/windows/${WHEN}_${COMMIT}
echo "$(( SECONDS - T0 )) s; kept as $INTO/windows/${WHEN}_${COMMIT}.txt and .json"
grep -h "engine errors" $OUT/log_*.txt || true
