#!/bin/zsh
# The final run: everything once more on the final commit, in four shares (three when memory gets tight), what decides condition 2 first.
#   tools/prove/final.sh COMMIT KEY LEVEL DEST [what else tools/prove/run_all.sh takes]
#     COMMIT   the commit that was named; it has to be in what is checked out, with the same game/src, game/level and game/anim (exit 5)
#     KEY      the simulation's key (tools/prove/sim_files.py game); another one: nothing is begun (exit 6)
#     LEVEL    KEY/SURFACES: the level's key (md5 of the md5s of col.bin, edges.json and meta.json, the first ten: the rows are named after it), and the first eight of the md5 of col.json
#              (what everything is made of; it is not in the key); another one, or the key alone: nothing is begun (exit 6)
#   start      nohup zsh tools/prove/final.sh COMMIT KEY LEVEL $PWD/work/prover2/final > work/prover2/final.log 2>&1 < /dev/null &
#   stop       kill $(cat DEST/pid)          go on     the same command: what is done is not done again
# In this order (PARTS="ab c d s wf x"): A (every surface) and B; the lines (C); the bots (D); these need the simulation, the score and the level. Then what needs the body: the session and the falls on
# every square metre (s); the wild players, the walls, standing (w) and seen and solid (F), the falls out of the trees and the ways on to a bough as tapes; and (x) the search for a way on to a bough and
# wild players in the trees (they begin as fast as C and D were), and the ways out. (In round 3 a stop in D cut w, F and the trees off: they are PARTS of their own.)
#   OF=FIRST_DEST PARTS="s wf x" zsh tools/prove/final.sh COMMIT KEY LEVEL DEST      the same simulation and level, another body: a copy of its own in DEST, the results into FIRST_DEST/out (and
#                                                                                    session_commit.txt there says so; the first page prints it)
# After every part the first page and the report are made again; DEST/out/final.txt has the commit and the key, and the first page prints both.
# TIMES: of one processor (measured Nov 28/29, seconds): A 8181, B 905, s 2215, C about 12000, D 15600, w 535, F 90: 11 hours. With two shares and others at the gate it was 11 hours of the clock too.
set -e
ROOT=${0:A:h:h:h}
source $ROOT/tools/prove/lib.sh
COMMIT=${1:?the commit}
KEY=${2:?the key of the simulation}
LEVEL=${3:?the key of the level}
DEST=${4:?where to}
shift 4
FULL=$(git -C $ROOT rev-parse --verify -q "$COMMIT^{commit}") || { echo "no commit $COMMIT"; exit 5 }
git -C $ROOT merge-base --is-ancestor $FULL HEAD || { echo "$COMMIT is not in what is checked out"; exit 5 }
git -C $ROOT diff --quiet $FULL HEAD -- game/src game/level game/anim || { echo "game/src, game/level or game/anim is not as in $COMMIT"; exit 5 }
git -C $ROOT diff --quiet HEAD -- game/src game/level game/anim || { echo "game/src, game/level or game/anim has edits"; exit 5 }
key_of() {
	python3 $ROOT/tools/prove/sim_files.py $1 | sed -n "s/.*the simulation's key \([0-9a-f]*\).*/\1/p" | head -1
}
NOW=$(key_of $ROOT/game)
[[ $NOW == $KEY ]] || { echo "the simulation's key is $NOW and not $KEY"; exit 6 }
NOW=$(level_name $ROOT/game/level)
[[ $NOW == $LEVEL ]] || { echo "the level is $NOW and not $LEVEL"; exit 6 }
[[ -d $DEST/game ]] || $ROOT/tools/prove/freeze.sh $DEST
NOW=$(key_of $DEST/game)
[[ $NOW == $KEY ]] || { echo "the simulation of the copy has the key $NOW and not $KEY"; exit 6 }
NOW=$(level_name $DEST/level)
[[ $NOW == $LEVEL ]] || { echo "the level of the copy is $NOW and not $LEVEL"; exit 6 }
PARTS=${PARTS:-ab c d s wf x}
NAMED="commit $(git -C $ROOT rev-parse --short=10 $FULL) ($COMMIT) key $KEY level $(level_name $DEST/level)"
if [[ -n $OF ]]; then
	OF=${OF:A}
	[[ -d $OF/out ]] || { echo "no results in $OF"; exit 1 }
	ln -sfn $OF/out $DEST/out
	# (what another call has put there stays: parts of it can have been driven one after the other)
	grep -qxF "$PARTS: $NAMED: $(cat $DEST/what.txt)" $OF/out/session_commit.txt 2> /dev/null || echo "$PARTS: $NAMED: $(cat $DEST/what.txt)" >> $OF/out/session_commit.txt
	SAVED=$DEST/first
	mkdir -p $SAVED
	cp $OF/out/what.txt $OF/out/command.txt $SAVED/
else
	mkdir -p $DEST/out
	echo $NAMED > $DEST/out/final.txt
fi
# (what run_all writes there about itself is the second copy's: the first page is about the first)
as_it_was() {
	[[ -z $OF ]] || cp $SAVED/what.txt $SAVED/command.txt $OF/out/
}
export PROVE_COMMAND="zsh tools/prove/final.sh $COMMIT $KEY $LEVEL $DEST${*:+ $*}"
# the first page with the runs that went through, one by one, what only the program's start can have had, and how much of it is number by number as in the run before (BEFORE: its rows)
BEFORE=${BEFORE-$ROOT/work/prover2/final/out}
pages() {
	local out=$DEST/out
	as_it_was
	{
		python3 $ROOT/tools/prove/unreached.py $out $out $out/sure --margin 0.5 --out $out/unreached.json > $out/unreached.txt
		python3 $ROOT/tools/prove/through.py $out --reach $out --reach $out/sure --words $ROOT/rounds/02/prover/a_whole_22_words.json --out $out/through.md
		python3 $ROOT/tools/prove/first_page.py --work $out --out $DEST --command "$(cat $out/command.txt)" --through $out/through.md --decided $ROOT/rounds/02/prover/decided.txt ${BEFORE:+--before} ${BEFORE:+$BEFORE}
	} > $out/log_pages.txt 2>&1 || echo "the page was not put together: $(tail -1 $out/log_pages.txt)"
}
# (what is told to stop ends with 143; a report that could not be put together does not keep the rest from being done)
# Four shares (SHARES), three when memory gets tight (tools/prove/mem.py: long before the gate starts nothing more): looked at before every part and every half minute (FINAL_EVERY); three times in a row
# tight, and what runs is told to stop (what is done is not done again; lost: the piece in hand) and the same part is gone on with in three. DEST/out/memory.txt has what it looked like.
SHARES=${SHARES:-4}
EVERY=${FINAL_EVERY:-30}
MEM=$DEST/out/memory.txt
zmodload zsh/datetime
trap stop_all TERM INT
# the trees (nobody skates one): falls out of the crowns with the game's own body, the ways on to a bough that were found on Nov 29, the search for one, and wild players
OUT=$DEST/out
crown() {
	local what=$1
	shift
	turns "crowns, $what" godot --headless --path $DEST/game -s res://tests/prove/prove_crowns.gd -- --out $OUT --level $DEST/level/ --mode $what "$@" >> $OUT/log_crowns_$what.txt 2>&1 || echo "crowns, $what: ended with $? (tape: 1 means that somebody skates a tree): see $OUT/log_crowns_$what.txt"
}
# (short, and nothing of it needs what C and D find)
trees_short() {
	turns "falls out of the crowns" godot --headless --fixed-fps 60 --path $DEST/game -s res://tests/prove/prove_crown_falls.gd -- --out $OUT --level $DEST/level/ --falls 100 >> $OUT/log_crown_falls.txt 2>&1 &
	crown tape --file $ROOT/research/prove/crown_ways_all.json &
	wait
	echo "the trees, the short parts: ended at $(date '+%H:%M')"
}
# the search for a way on to a bough, and wild players in the trees (as fast as C and D were there); and the ways out
long_ones() {
	# the search for a way on to a bough, and wild players in the trees: as fast as C and D were there
	python3 $ROOT/tools/prove/crown_report.py --grid $OUT/crown_grid.json $OUT $OUT/sure > /dev/null || true
	local LISTS=($OUT/wild_places_*.bin(N)) k=0 at way
	[[ -n $LISTS ]] && LISTS=(--lists $LISTS[1])
	crown search --total ${CROWNS:-5400} $LISTS --reach $OUT/crown_grid.json &
	crown wild --runs 1000 $LISTS --reach $OUT/crown_grid.json &
	wait
	python3 $ROOT/tools/prove/crown_report.py $OUT --out $OUT/crowns.txt > /dev/null || true
	echo "crowns ended at $(date '+%H:%M')"
	pages
	# the ways out: where A's energy says that somebody could get out (C and D had what it takes near it), somebody is sent on purpose: found or not found, in so many tries
	for at in $(python3 $ROOT/tools/prove/ways_had.py $OUT --tries ${WAYS:-36000} 2>> $OUT/log_ways.txt); do
		way=$OUT/escape_${at//,/_}
		mkdir -p $way
		turns "a way out at $at" godot --headless --path $DEST/game -s res://tests/prove/prove_escape.gd -- --out $way --level $DEST/level/ $LISTS --reach $OUT/crown_grid.json --at $at --tries ${WAYS:-36000} >> $way/log.txt 2>&1 || echo "a way out at $at: ended with $?" >> $OUT/log_ways.txt &
		k=$(( k + 1 ))
		(( k % 2 == 0 )) && wait
	done
	wait
	echo "the ways out: $k places, ended at $(date '+%H:%M')"
}
for parts in ${=PARTS}; do
	if [[ $parts == x ]]; then
		long_ones
		pages
		continue
	fi
	n=$(python3 $ROOT/tools/prove/mem.py --shares $SHARES --of $$ 2>> $MEM) || n=3          # (what cannot be told is taken for tight)
	while true; do
		echo "$(date '+%H:%M:%S') part $parts with $n shares" >> $MEM
		code=0
		$ROOT/tools/prove/run_all.sh --dest $DEST --parts $parts --procs $n --planned 4800 --lines 4200 --jitter 600 --bots 12000 --breed 3600 "$@" &
		run=$!
		tight=0
		looked=$EPOCHREALTIME
		while (( tight < 3 )) && kill -0 $run 2> /dev/null; do
			sleep 0.5 &
			wait $! || true
			(( EPOCHREALTIME - looked >= EVERY )) || continue
			looked=$EPOCHREALTIME
			got=$(python3 $ROOT/tools/prove/mem.py --shares $n --of $run 2>> $MEM) || got=3
			if (( got < n )); then tight=$(( tight + 1 )); else tight=0; fi
		done
		if (( tight >= 3 )); then
			echo "$(date '+%H:%M:%S') memory is tight: part $parts goes on with 3" >> $MEM
			kill $run 2> /dev/null || true
			wait $run || true
			n=3
			continue
		fi
		wait $run || code=$?
		break
	done
	if (( code == 143 )); then exit 143; fi
	echo "part $parts ended ($code) at $(date '+%H:%M') with $n shares"
	[[ $parts == wf ]] && trees_short
	pages
done
exit 0
