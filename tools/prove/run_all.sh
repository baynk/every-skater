#!/bin/zsh
# Runs the proving programs on the game and level as they are now, and puts the
# results into research/prove/ (summary.md, summary.json; everything in full under runs/<level>_<sim>/; earlier results stay).
#   tools/prove/run_all.sh [--parts abcdef] [--level DIR] [--dest DIR] [--procs N] [--planned 4800] [--lines 4800] [--set 91]
#                          [--samples 20] [--jitter 3600] [--bots 6000] [--breed 2400] [--wild 200] [--session 120] [--every N] [--into DIR]
# Every program waits for its turn at the gate (tools/heavy.py, one slot each) and gives the slot back when it ends, or after ten minutes, and waits again.  --procs: so many at once, three
# at most; without it as many as the turn it runs in has (tools/heavy.py run --slots 2 --least 1 -- tools/prove/run_all.sh ...), or one. Outside such
# a turn two long ones run at once over everybody (one slot is kept for short jobs): three at once only as tools/heavy.py run --slots 3 -- ...
# It can be stopped at any time (kill the number in DEST/pid, or Control-C) and gone on with by the same command and the same --dest, with another
# --procs if need be: what is done is not done again, and time that was used counts. Lost: the piece in hand (A half a minute, B some seconds,
# C the round of five minutes, D a run or a breeding, E a run).
#     --parts   in this order (w: E without the session and the falls; s: those alone; e: both): A surfaces, B edges, C lines (as a person plans them first, then any; of each a fixed set is played
#               with every press and release off at once), D cheap scores, E wild players, a fall on every square metre, LOCK at every wall and wild
#               players in the game's own session (with the body that falls and gets up in its own time), F what is seen against what is solid
#     --level   a folder with another level than game/level
#     --into    where the report goes (research/prove)
#     --dest    folder for the frozen copy and the raw results; give the same one again to go on after a stop
#     --planned, --lines, --jitter, --bots, --breed   seconds for each of these, of all its processes together and all calls (A, B and E
#               always run to their end).
#               --planned is the search for lines as a person plans them (as long as --lines if it is not given); 0: none, what
#               tools/prove/planned.sh has found on the same copy is taken
#     --every   only every so many-th patch of A (10: 24 chunks of 239, a quarter of an hour)
#     --set     how many lines a fixed set has, --samples how often each is played; --set 0: no sets
#     --wild    how many wild players, two minutes each; --session: how many of them in the game's own session
# Needs: Godot 4.7.2 on the path, python3. Does not touch the game.
set -e
ROOT=${0:A:h:h:h}
source $ROOT/tools/prove/lib.sh
COMMAND=${PROVE_COMMAND:-"zsh tools/prove/run_all.sh $*"}
PARTS=abcdef
PROCS=${HEAVY_SLOTS:-1}
LINES_S=4800; PLANNED_S=""; JITTER_S=3600; BOTS_S=6000; BREED_S=2400; WILD=200; STAND=300; SESSION=120; SET=91; SAMPLES=20; EVERY=1
DEST=""; LEVEL=""
INTO=$ROOT/research/prove
while (( $# )); do
	case $1 in
		--parts) PARTS=$2; shift 2 ;;
		--level) LEVEL=${2:A}; shift 2 ;;
		--dest) DEST=${2:A}; shift 2 ;;
		--into) INTO=${2:A}; shift 2 ;;
		--procs) PROCS=$2; shift 2 ;;
		--lines) LINES_S=$2; shift 2 ;;
		--planned) PLANNED_S=$2; shift 2 ;;
		--set) SET=$2; shift 2 ;;
		--samples) SAMPLES=$2; shift 2 ;;
		--jitter) JITTER_S=$2; shift 2 ;;
		--bots) BOTS_S=$2; shift 2 ;;
		--breed) BREED_S=$2; shift 2 ;;
		--wild) WILD=$2; shift 2 ;;
		--session) SESSION=$2; shift 2 ;;
		--stand) STAND=$2; shift 2 ;;
		--every) EVERY=$2; shift 2 ;;
		*) echo "what is $1?"; exit 1 ;;
	esac
done
PROCS=$(at_most $PROCS)
[[ -z $PLANNED_S ]] && PLANNED_S=$LINES_S
[[ -z $DEST ]] && DEST=$ROOT/work/prove/run_$(date +%m%d_%H%M)
if [[ ! -d $DEST/game ]]; then
	for k in 1 2 3; do
		$ROOT/tools/prove/freeze.sh $DEST $LEVEL && break
		[[ $k == 3 ]] && { echo "the level keeps changing: nothing was run"; exit 2 }
		# a half made copy is not used again
		DEST=${DEST}b
		sleep 20
	done
else
	echo "going on with $(cat $DEST/what.txt)"
fi
OUT=$DEST/out
mkdir -p $OUT
trap stop_all TERM INT
echo $$ > $DEST/pid
cp $DEST/what.txt $OUT/what.txt
echo "$COMMAND" > $OUT/command.txt
echo "started $(date '+%H:%M') load $(uptime | sed 's/.*averages: //')" | tee -a $OUT/when.txt

# (what goes by pictures: so many a second, as fast as they come)
PACE=()
# one program, one share, output to a log (to be started in the background and waited for: told to stop, the script then stops at once)
one() {
	local program=$1 share=$2 log=$3
	shift 3
	turns "$program $share" godot --headless $PACE --path $DEST/game -s res://tests/prove/$program.gd -- --out $OUT --level $DEST/level/ --shard $share "$@" >> $OUT/log_$log.txt 2>&1 || echo "$program $share ended badly: see $OUT/log_$log.txt"
}
# the same program in PROCS shares at once
all() {
	local program=$1 log=$2
	shift 2
	local i
	for (( i = 0; i < PROCS; i++ )); do
		one $program $i/$PROCS ${log}_$i "$@" &
	done
	wait
}
# a search's rounds: of five minutes, or as long as each share has
round_of() {
	local s=$(( $1 / PROCS ))
	print $(( s < 1 ? 1 : (s < 300 ? s : 300) ))
}
# a fixed set of the lines that were found there, played with hands that are off
fixed() {
	(( SET > 0 )) || return 0
	$ROOT/tools/prove/planned.sh --kind $1 --dest $DEST --from $2 --into $INTO --procs $PROCS --samples $SAMPLES --n $SET >> $OUT/log_set_$1.txt 2>&1 &
	wait $! || echo "the set of $1 lines ended badly: see $OUT/log_set_$1.txt"
	tail -2 $OUT/log_set_$1.txt
}

T0=$SECONDS
for part in ${(s::)PARTS}; do
	T1=$SECONDS
	case $part in
	a)
		one prove_surfaces 0/1 surfaces --prepare &
		wait
		all prove_surfaces surfaces --every $EVERY
		echo "surfaces: $(( SECONDS - T1 )) s" | tee -a $OUT/when.txt
		;;
	b)
		all prove_edges edges
		echo "edges: $(( SECONDS - T1 )) s" | tee -a $OUT/when.txt
		;;
	c)
		# lines as a person plans them: every move lands with hands that are a little off
		ANY=$OUT
		OUT=$ANY/sure
		mkdir -p $OUT
		(( PLANNED_S > 0 )) && all find_lines lines --mode search --sure 6 --left 1.0 --each 12 --total $PLANNED_S --round $(round_of $PLANNED_S)
		fixed planned $OUT
		(( JITTER_S > 0 )) && all find_lines jitter --mode jitter --total $JITTER_S
		OUT=$ANY
		echo "planned lines: $(( SECONDS - T1 )) s" | tee -a $OUT/when.txt
		T1=$SECONDS
		(( LINES_S > 0 )) && all find_lines lines --mode search --total $LINES_S --round $(round_of $LINES_S)
		fixed found $OUT
		(( JITTER_S > 0 )) && all find_lines jitter --mode jitter --total $JITTER_S
		echo "found lines: $(( SECONDS - T1 )) s" | tee -a $OUT/when.txt
		;;
	d)
		(( BOTS_S > 0 )) && all exploit_bots bots --mode bots --total $BOTS_S
		(( BREED_S > 0 )) && all exploit_bots breed --mode evolve --total $BREED_S
		echo "cheap scores: $(( SECONDS - T1 )) s" | tee -a $OUT/when.txt
		;;
	e|w|s)
		# (w: what is the simulation's alone: wild players, LOCK at walls, standing. s: what is the body's that falls and gets up, as the session of a named commit plays it. e: both)
		if [[ $part != s ]]; then
			one prove_wild 0/1 wild --prepare &
			wait
			all prove_wild wild --players $WILD
		fi
		[[ $part == w ]] || all prove_falls falls
		if [[ $part != s ]]; then
			all prove_walls walls
			all prove_stand stand --places $STAND
		fi
		if [[ $part != w ]]; then
			PACE=(--fixed-fps 60)
			all prove_session session --players $SESSION
			PACE=()
		fi
		echo "part $part: wild players, falls, walls, standing, the game's own session: $(( SECONDS - T1 )) s" | tee -a $OUT/when.txt
		;;
	f)
		# the picture is the game's as it is now and no frozen copy's: on another level it would say nothing
		if cmp -s $DEST/level/col.bin $ROOT/game/level/col.bin; then
			gate "prove_drawn" godot --headless --path $ROOT/game -s res://tests/prove/prove_drawn.gd -- --out $INTO >> $OUT/log_drawn.txt 2>&1 &
			wait $! || echo "prove_drawn ended badly: see $OUT/log_drawn.txt"
		else
			echo "the level is another one by now: what is seen was not looked at"
		fi
		;;
	*) echo "what is part $part?" ;;
	esac
done
echo "ended $(date '+%H:%M') after $(( SECONDS - T0 )) s, load $(uptime | sed 's/.*averages: //')" | tee -a $OUT/when.txt
# the first page of condition 2 (tools/prove/first_page.py), and everything (merge.py)
mkdir -p $INTO
if python3 $ROOT/tools/prove/first_page.py --work $OUT --out $DEST --command "$COMMAND" > $OUT/log_first_page.txt 2>&1; then
	for e in md json; do cp $DEST/first_page.$e $INTO/first_page_$(copy_name $DEST).$e; done
else
	echo "no first page: $(tail -1 $OUT/log_first_page.txt)"
fi
python3 $ROOT/tools/prove/merge.py --work $OUT --out $INTO
