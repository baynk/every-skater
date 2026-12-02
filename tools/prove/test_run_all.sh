#!/bin/zsh
# Tries run_all.sh from end to end on a small piece cut out of the level as it is now (or of another one), one process, about
# fifteen minutes of a processor (half of it A; stopped, the same FOLDER goes on):
#   python3 tools/heavy.py run -- tools/prove/test_run_all.sh [FOLDER [LEVEL_FOLDER]]        (in one turn: outside it every program would wait for its own)
# Ends with "end to end: fine" if all programs ran, the report has every part, and a second call finds nothing to do.
setopt null_glob
ROOT=${0:A:h:h:h}
D=${1:-$ROOT/work/prove/tiny_$(date +%m%d_%H%M)}
D=${D:A}
if [[ ! -d $D/game ]]; then
	$ROOT/tools/prove/freeze.sh $D $2 || exit 1
	mv $D/level $D/level_whole
	# a piece with a spawn, some ledges and a gap: the first of these that has them
	for win in "-30 -5 -10 15" "-36 -6 -58 -36" "10 40 -30 -5" "-60 -20 -40 0"; do
		python3 $ROOT/tools/prove/cut_level.py $D/level_whole $D/level ${=win} | tee $D/cut.txt
		grep -q "'spawns': [1-9]" $D/cut.txt && grep -q "'edges': [1-9]" $D/cut.txt && break
	done
	echo "a small piece ($win) of: $(cat $D/what.txt)" > $D/what2.txt && mv $D/what2.txt $D/what.txt
fi
$ROOT/tools/prove/run_all.sh --dest $D --procs 1 --lines 60 --jitter 45 --bots 90 --breed 60 --wild 2 --session 2 --set 2 --samples 4 --into $D/report > $D/said.txt 2>&1
BAD=0
for part in SURFACES EDGES LINES JITTER "CHEAP SCORES" "OFF THE MAP" "WILD PLAYERS" "FALLS ON EVERY SQUARE METRE" "LOCK AT EVERY WALL" "IN THE GAME'S OWN SESSION"; do
	grep -q "^$part" $D/report/summary.md || { echo "no $part in the report"; BAD=1 }
done
grep -q "^only moves that also land" $D/report/summary.md || { echo "no lines as a person plans them in the report"; BAD=1 }
grep -n "not run on this level" $D/report/summary.md && BAD=1
# (the picture is the whole level's, so of a piece cut out of it nothing is said)
grep -q "what is seen was not looked at" $D/said.txt || { echo "the picture of another level was looked at"; BAD=1 }
grep -q "what is seen is solid, and what is solid is seen | .*not run" $D/report/summary.md || { echo "no table of what is met"; BAD=1 }
grep -n "ended badly" $D/said.txt && BAD=1
# (what the engine says it has not cleaned up when it ends is no fault of a program)
grep -hn "ERROR\|Parse" $D/out/log_*.txt | grep -v "still in use at exit\|were leaked at exit" | head -5 | grep . && BAD=1
# a set of each kind of lines made of what the searches found, and played
for kind in planned found; do
	SETS=($D/report/windows/*_$kind.txt)
	(( $#SETS )) || { echo "no set of $kind lines: $(tail -1 $D/out/log_set_$kind.txt)"; BAD=1 }
	grep -q "most of the fixed set of $kind lines land" $D/report/summary.md || { echo "the fixed set of $kind lines is not in the table"; BAD=1 }
done
# what is done is not done again: not one row more, and none less (in as many shares as before, and in another number of them)
rows_of() { cat $D/out/{surf,edges,wild,falls,walls,session}_*.jsonl | md5 -q }
WAS=$(rows_of)
for procs in 1 2; do
	$ROOT/tools/prove/run_all.sh --dest $D --procs $procs --parts abe --wild 2 --session 2 --into $D/report > $D/said2_$procs.txt 2>&1
	grep -n "ended badly" $D/said2_$procs.txt && BAD=1
	[[ $(rows_of) == $WAS ]] || { echo "A, B and E were done again ($procs at once)"; BAD=1 }
done
# time that is used up is used up
WAS=$(cat $D/out/bots_*.jsonl | wc -l)
$ROOT/tools/prove/run_all.sh --dest $D --procs 1 --parts d --bots 90 --breed 60 --into $D/report > $D/said3.txt 2>&1
NOW=$(cat $D/out/bots_*.jsonl | wc -l)
(( NOW - WAS <= 2 )) || { echo "the bots played on for another 90 s: $WAS runs, then $NOW"; BAD=1 }
python3 -c "import json,sys; d=json.load(open('$D/report/summary.json')); print({k: (v if isinstance(v, str) else (v.get('runs') or v.get('tries') or v.get('lines') or v.get('times'))) for k, v in d['parts'].items()})" || BAD=1
(( BAD )) && { echo "end to end: NOT fine"; exit 1 }
echo "end to end: fine"
