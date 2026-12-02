extends RefCounted
## flick_try.gd, and a flick in the last tenth before the wood is on an edge (LOCK held, the edge chosen) is kept until it is: that is the flick out of the grind,
## which began the fall of sixty plays of the found lines in C.

const LAST := 0.12
const MOST := 30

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
	if pressed and sim.state == SkaterSim.S.AIR and sim.flip_id == "" and sim.grab_id == "":
		var ground := sim.land_known and sim.land_t <= LAST and sim.land_n.y > 0.85
		var edge := i.lock and sim.aim_poly >= 0 and sim.aim_in > 0.0 and sim.aim_in <= LAST
		if ground or edge:
			kept = true
			t = 0
			x = i.x
			y = i.y
	if not kept:
		return
	t += 1
	if sim.state == SkaterSim.S.RIDE and sim.grounded or sim.state == SkaterSim.S.GRIND:
		kept = false
		gave += 1
		i.flip = true
		i.x = x
		i.y = y
	elif sim.state != SkaterSim.S.AIR or t > MOST:
		kept = false
	else:
		i.flip = false
