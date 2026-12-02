# What the scripts here have in common (sourced).

# Which level that is, as the programs name it (lib/world.gd, key).
level_key() {
	print -rn -- "$(md5 -q $1/col.bin)$(md5 -q $1/edges.json)$(md5 -q $1/meta.json)" | md5 -q | cut -c1-10
}

# The level's name: its key (what the rows are named after) and col.json, which is not in the key and says what everything is made of (bark, Nov 29): KEY/SURFACES.
level_name() {
	print -rn -- "$(level_key $1)/$(md5 -q $1/col.json | cut -c1-8)"
}

# What results of a frozen copy are named after: its commit, + if simulation or score had edits, - and the level's name if that is not the commit's.
copy_name() {
	local c=$(sed 's/.*commit \([0-9a-f]*\).*/\1/' $1/what.txt)
	grep -q "sim and score as committed" $1/what.txt || c=${c}+
	grep -q "level as committed" $1/what.txt || c=${c}-$(level_key $1/level | cut -c1-6)
	print -r -- $c
}

# So many programs at once: what the gate (tools/heavy.py, N slots, one of them for short jobs) leaves for long ones, four at the most; three while it has fewer than five. The number is the
# gate's and stands nowhere else: when it is changed there, it is changed here. (gate() holds it over everybody, however many are asked for here.)
at_most() {
	local n=$(python3 -c 'import sys; sys.path.insert(0, sys.argv[1]); import heavy; print(heavy.N)' $ROOT/tools)
	local most=$(( n >= 8 ? 5 : n >= 5 ? 4 : 3 ))
	(( $1 > most )) && print $most || print $1
}

# One program that computes, when it is its turn (tools/heavy.py: one slot a program; inside a turn, HEAVY_HELD, nothing waits).  A program is
# ended after twelve hours whatever it does (a script error hangs Godot); what it has done by then is in its rows.
gate() {
	local what=$1
	shift
	python3 $ROOT/tools/heavy.py run --wait ${GATE_WAIT:-400000} --what "prover: $what" -- timeout ${GATE_LIMIT:-43200} "$@"
}

# A long one, in turns of ten minutes: it stops by itself when its turn is over (code 3: there is more to do) and waits for the next one, so that
# others come in between.
turns() {
	local what=$1 code
	shift
	while true; do
		code=0
		gate "$what" "$@" --turn ${TURN:-600} || code=$?
		(( code == 3 )) || return $code
	done
}

# What was started in the background, and everything under it: a script that is told to stop (kill, Control-C) stops them, and they give their
# slots back. (trap stop_all TERM INT)
# (by libproc, tools/procs.py: on Nov 27 a process hung in the kernel, and pgrep with it. What asks is a child too, and gone by then.)
under() {
	python3 -c 'import os, sys; sys.path.insert(0, sys.argv[1]); import procs; print(*[p for p in procs.family(int(sys.argv[2])) if p not in (int(sys.argv[2]), os.getpid())], sep="\n")' $ROOT/tools $1
}
stop_all() {
	trap - TERM INT
	local all=($(under $$))
	(( $#all )) && kill $all 2> /dev/null || true
	wait
	exit 143
}
