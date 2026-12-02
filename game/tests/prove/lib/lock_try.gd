extends "res://tests/prove/lib/flick_try.gd"
## A try, not the game's: flick_try.gd, and LOCK let go of on an edge is passed on a tenth of a second later, or when he has left the edge, so that the pop or the flick
## out of the grind still finds it held (LOCK held at a pop: up along the edge, SkaterSim._leave_grind; let go of: off to the side). Nothing else: a grind needs no LOCK,
## and without LOCK let go of on an edge no tick is another.

const LOCK_ON := 12              # ticks

var kept_lock := 0
var _lock_was := false


func step(i: SimInput) -> void:
	super.step(i)
	var let_go := _lock_was and not i.lock
	_lock_was = i.lock
	if i.lock or sim.state != SkaterSim.S.GRIND:
		kept_lock = 0
	elif let_go:
		kept_lock = LOCK_ON
	if kept_lock > 0:
		kept_lock -= 1
		i.lock = true
