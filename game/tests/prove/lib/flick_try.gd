extends RefCounted
## A try, not the game's: what it would be worth if the layer between a player's hands and the tape (game/src/game/aim_help.gd is one) kept a flick that comes in
## the last tenth of a second before the wheels are down for the jump after the landing. In that tenth nobody can have a flip in the air (the shortest takes
## 0.19 s, hurried as far as it goes): the simulation takes no notice of it (under FLICK_NONE, 0.07 s) or lets him fall with the board still turning. Nothing else is
## touched: without a flick in that tenth no tick is another.
##   jitter_set.gd --help res://tests/prove/lib/flick_try.gd

const LAST := 0.12               # s (the place where he comes down is foretold a little late or early)
const MOST := 30                 # ticks it is kept, at most

var sim: SkaterSim
var kept := false
var x := 0.0
var y := 0.0
var t := 0
var gave := 0
var _was := false


func setup(s: SkaterSim) -> void:
	sim = s


func step(i: SimInput) -> void:
	var pressed := i.flip and not _was
	_was = i.flip
	if pressed and sim.state == SkaterSim.S.AIR and sim.land_known and sim.land_t <= LAST and sim.land_n.y > 0.85 and sim.flip_id == "" and sim.grab_id == "":
		kept = true
		t = 0
		x = i.x
		y = i.y
	if not kept:
		return
	t += 1
	if sim.state == SkaterSim.S.RIDE and sim.grounded:
		kept = false
		gave += 1
		i.flip = true
		i.x = x
		i.y = y
	elif sim.state != SkaterSim.S.AIR or t > MOST:
		kept = false
	else:
		i.flip = false
