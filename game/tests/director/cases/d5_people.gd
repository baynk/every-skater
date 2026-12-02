extends TestCase
## The practised player: skates a plan with hands that are off, lands most of it, and goes on after what did not come off.

const D4 := preload("res://tests/director/cases/d4_plan.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Practised := preload("res://tests/director/lib/practised.gd")
const Hands := preload("res://tests/director/lib/hands.gd")


func test_he_skates_the_plan_with_hands_that_are_off() -> void:
	var t := D4.new()
	t.tree = tree
	t.begin()
	var w = await t._lot()
	var pl := Places.new()
	pl.setup(w)
	var d: Dictionary = t._run(w, pl)
	d.seconds = 20.0
	var p := Practised.new()
	p.setup(w, pl)
	var off := 0
	var tapes := {}
	for k in 8:
		var q := p.play(d, k)
		off += int(q.came_off)
		tapes[q.tape] = true
		check(int(q.steps) == 5, "five steps")
		check(int(Hands.limits(q.tape).short) == 0, "human hands")
	check(off >= 26, "most of it comes off: %d of 32" % off)
	check(tapes.size() >= 4, "not twice the same: %d different tapes of 8" % tapes.size())
	var one := p.play(d, 3)
	var two := p.play(d, 3)
	check(one.tape == two.tape and one.total == two.total, "the same hands make the same run")
	t.finish()


func test_he_goes_on_when_something_does_not_come_off() -> void:
	var t := D4.new()
	t.tree = tree
	t.begin()
	var w = await t._lot()
	var pl := Places.new()
	pl.setup(w)
	var d: Dictionary = t._run(w, pl)
	d.seconds = 24.0
	# the first ledge cannot be done like this: hardly a pop
	d.plan[0].p.load = 0.02
	d.plan[0].p.early = 0.0
	var p := Practised.new()
	p.setup(w, pl)
	var q := p.play(d, 1)
	check(int(q.came_off) >= 2, "he goes on with the rest: %d of %d came off" % [q.came_off, q.steps])
	t.finish()


func test_he_improvises() -> void:
	var t := preload("res://tests/director/cases/d6_search.gd").new()
	t.tree = tree
	t.begin()
	var w = await t._world()
	var pl := Places.new()
	pl.setup(w)
	var im := preload("res://tests/director/lib/improviser.gd").new()
	im.setup(w, pl, null, null)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var one: Dictionary = im.play(at, 30.0, 4)
	check(int(one.tricks) >= 4, "something is done: %d tricks, %d points" % [one.tricks, one.total])
	var two: Dictionary = im.play(at, 30.0, 4)
	check(one.tape == two.tape, "the same dice, the same run")
	check(int(Hands.limits(one.tape).short) == 0, "human hands")
	t.finish()
