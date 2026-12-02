#!/bin/zsh
# E's session and the falls on every square metre (part s), on a copy of what is checked out now (the session's commit is named by the coordinator), and their rows beside the full run's:
#   tools/prove/full_session.sh DEST FULL_DEST [what else tools/prove/run_all.sh takes]      DEST: a fresh copy of its own, FULL_DEST: the full run's
# The simulation has to be the same in both (tools/prove/sim_files.py): what is not is not put together.
set -e
ROOT=${0:A:h:h:h}
DEST=${1:?where to}
FULL=${2:?the full run}
shift 2
export PROVE_COMMAND="zsh tools/prove/full_session.sh $DEST $FULL${*:+ $*}"
[[ -d $DEST/game ]] || ${0:A:h}/freeze.sh $DEST
python3 ${0:A:h}/sim_files.py $FULL/game $DEST/game > $DEST/sim_files.txt || { echo "the simulation or the level of $DEST is not the one of $FULL: see $DEST/sim_files.txt"; exit 4 }
${0:A:h}/run_all.sh --dest $DEST --parts s --procs 2 "$@"
cp $DEST/out/falls_*.jsonl $DEST/out/session_*.jsonl $FULL/out/
{ sed 's/^/E: /' $DEST/what.txt; } > $FULL/out/session_commit.txt
cp $DEST/out/what.txt $FULL/out/what_session.txt 2>/dev/null || true
python3 ${0:A:h}/first_page.py --work $FULL/out --out $FULL --command "$(sed -n 1p $FULL/out/command.txt 2>/dev/null || echo 'zsh tools/prove/full.sh')" > /dev/null
python3 ${0:A:h}/merge.py --work $FULL/out --out $FULL/report --what "$(cat $FULL/what.txt)" > $FULL/out/log_merge_session.txt 2>&1
echo "put together with $FULL"
