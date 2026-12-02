#!/bin/zsh
# The full run on a simulation that stays as it is: A on every tenth patch, B, E without the session (w), the lines, D, F, and then the rest of A, in two shares. (E's session and the falls on every
# square metre, part s, are asked for with the session's own commit: tools/prove/full_session.sh.)   tools/prove/full.sh DEST [what else tools/prove/run_all.sh takes]
#   start   nohup zsh tools/prove/full.sh work/prover2/full > work/prover2/full.log 2>&1 &      (a fresh DEST is frozen from what is checked out now)
#   stop    kill $(cat DEST/pid)        go on     the same command: what is done is not done again (lost: the piece in hand, half a minute to five)
# Every program waits for its slot at the gate and gives it back after ten minutes at the most. Time of one process, measured: see TIMES below and rounds/02/handoff/prover.md.
# TIMES (seconds of one process; two shares halve them, the gate's waits come on top): A 900, B 900, E 2600, planned lines 4800, found 4200, jitter 2 x 600,
#       D 12000, bred 3600, F 90: 8 h 25 alone, 4 h 15 in two slots; the rest of A 7000: 10 h 20 alone, 5 h 10 in two slots.
set -e
code=0
DEST=${1:?where to}
shift
export PROVE_COMMAND="zsh tools/prove/full.sh $DEST${*:+ $*}"
${0:A:h}/run_all.sh --dest $DEST --parts abwcdf --every 10 --procs 2 --planned 4800 --lines 4200 --jitter 600 --bots 12000 --breed 3600 "$@" || code=$?
# (told to stop: 143. A report that could not be put together does not keep the rest from being done)
(( code == 143 )) && exit 143
# ... and the other nine tenths of A (condition 2 says every surface): 215 chunks, two hours of one process
${0:A:h}/run_all.sh --dest $DEST --parts a --procs 2 "$@"
