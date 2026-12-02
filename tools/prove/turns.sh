#!/bin/zsh
# A list of jobs (tools/prove/turn.sh), turn after turn of ten minutes through the gate, until all of it is done.   tools/prove/turns.sh LIST DONE
# Stop: kill $(cat DONE/.pid); the same command goes on.
ROOT=${0:A:h:h:h}
source $ROOT/tools/prove/lib.sh
mkdir -p $2
trap stop_all TERM INT
echo $$ > $2/.pid
while true; do
	code=0
	gate "${WHAT:-a turn} (10 min)" zsh $ROOT/tools/prove/turn.sh $1 $2 &
	wait $! || code=$?
	(( code == 3 )) || exit $code
done
