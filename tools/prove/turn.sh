#!/bin/zsh
# One turn of at most ten minutes (or TURN seconds) with as much of a list of jobs in it as goes in: whatever is not done of the list, in its order.
#   python3 tools/heavy.py run -- zsh tools/prove/turn.sh LIST DONE        ends with 3 as long as there is more to do, 0 when all of it is done
#   tools/prove/turns.sh LIST DONE                                         turn after turn, through the gate, until all of it is done
# LIST: one job a line,   NAME | LOG | SECONDS | COMMAND      (SECONDS: 0 if the command takes --turn itself and ends with 3 when its turn is over; else how long
# it may take at most: it is begun only when so much is left, or at the beginning of a turn).  DONE: a folder with a file for every job that has ended
# (its code and how many seconds of work it took).  A job that breaks is done too, and said so.
zmodload zsh/datetime
LIST=$1 DONE=$2
T0=$EPOCHREALTIME
TURN=${TURN:-600}
mkdir -p $DONE
n=0
while IFS='|' read -r name log secs cmd; do
	name=${name//[[:space:]]/} log=${log//[[:space:]]/} secs=${secs//[[:space:]]/}
	[[ -z $name || $name == \#* || -e $DONE/$name ]] && continue
	left=$(( TURN - (EPOCHREALTIME - T0) ))
	if (( secs > 0 )); then
		(( n > 0 && left < secs )) && exit 3
		limit=$secs
	else
		(( n > 0 && left < 45 )) && exit 3
		limit=7200
		cmd="$cmd --turn ${$(( left < 60 ? 60 : left ))%.*}"
	fi
	n=$(( n + 1 ))
	t1=$EPOCHREALTIME
	code=0
	eval "timeout $limit $cmd" >> $log 2>&1 < /dev/null || code=$?
	took=$(( EPOCHREALTIME - t1 ))
	printf '%s %.1f\n' "$(date '+%m-%d %H:%M:%S')" $took >> $DONE/.times_$name
	(( code == 3 )) && exit 3
	printf 'code %d, %s s in %d pieces\n' $code "$(awk '{s += $3} END {printf "%.0f", s}' $DONE/.times_$name)" "$(wc -l < $DONE/.times_$name)" > $DONE/$name
	(( code == 0 )) || echo "$name ended badly ($code): see $log"
done < $LIST
exit 0
