extends TestCase
## A run is made better and never worse, and stays a run that can be made again; plans of earlier runs go along.

const D6 := preload("res://tests/director/cases/d6_search.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Search := preload("res://tests/director/lib/search.gd")
const Polish := preload("res://tests/director/lib/polish.gd")
const Dress := preload("res://tests/director/lib/dress.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Moves := preload("res://tests/director/lib/moves.gd")
const Plan := preload("res://tests/director/lib/plan.gd")


func test_polish() -> void:
	var t := D6.new()
	t.tree = tree
	t.begin()
	var w = await t._world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var s: Search = t._find(w, pl, {"name": "t", "start": at, "goals": []}, 5, 24000)
	check(s.finals.size() > 0, "there is a run")
	if s.finals.is_empty():
		return
	var p := Polish.new()
	p.setup(s, at, s.plan_of(s.finals[0]))
	check(absf(p.value - float(s.finals[0].v)) < 0.3, "the plan again is worth the same: %.2f, %.2f" % [p.value, s.finals[0].v])
	var before := p.value
	p.run(60000, 3)
	check(p.value >= before, "never worse")
	check(p.kept > 0, "something has been made better: %d of %d tried" % [p.kept, p.tried])
	info["value"] = [snappedf(before, 0.1), snappedf(p.value, 0.1)]
	# what it is now can be made again from the plan, and played from the tape
	s.rig.restore(p.end)
	var tape: PackedByteArray = s.rig.tape.duplicate()
	var text := s.rig.state_text()
	var d := Dress.play(w, at, s.secs, tape, pl)
	check(d.state == text, "played from nothing it is the same run")
	check(d.falls == 0 and d.stumbles == 0, "nobody falls")
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.begin(at, s.secs)
	for q: Dictionary in p.steps:
		Plan.make(mv, pl, q)
	r.want.clear()
	while not r.score.over:
		r.step()
	check(r.tape == tape, "made from the plan it is the same tape")
	t.finish()


## A few seconds of a run are looked for again, with the rest of it by sight behind them.
func test_a_window() -> void:
	var t := D6.new()
	t.tree = tree
	t.begin()
	var w = await t._world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	# a run with a hole in it: a step of what was found is gone
	var s: Search = t._find(w, pl, {"name": "t", "start": at, "goals": []}, 5, 9000)
	check(s.finals.size() > 0, "there is a run")
	if s.finals.is_empty():
		return
	var p := Polish.new()
	var whole := s.plan_of(s.finals[0])
	# (Nov 27: without some steps the poor search's run is even better; then it is two or three that are gone. And what a run is worth may be less than nothing, since waits cost more:
	# a plan that is none is worth -1e9)
	for n in range(1, 4):
		for k in range(1, whole.size() - n + 1):
			p.setup(s, at, whole.slice(0, k) + whole.slice(k + n))
			if p.value > 0.0 and p.value < float(s.finals[0].v) - 2.0:
				break
		if p.value > 0.0 and p.value < float(s.finals[0].v) - 2.0:
			break
	var before := p.value
	check(before > 0.0 and before < float(s.finals[0].v) - 2.0, "a hole: %.1f, %.1f without it" % [before, s.finals[0].v])
	p.look = 30000
	p.windows(120000, 3)
	check(p.value > before + 1.0, "better: %.1f, %.1f before" % [p.value, before])
	info["value"] = [snappedf(before, 0.1), snappedf(p.value, 0.1)]
	info["windows"] = p.by
	s.rig.restore(p.end)
	var tape: PackedByteArray = s.rig.tape.duplicate()
	var d := Dress.play(w, at, s.secs, tape, pl)
	check(d.state == s.rig.state_text() and d.falls == 0 and d.stumbles == 0, "played from nothing it is the same run, nobody falls")
	var q := Polish.new()
	q.setup(s, at, p.steps)
	check(absf(q.value - p.value) < 0.05, "the plan again is worth the same: %.2f, %.2f" % [q.value, p.value])
	s.rig.restore(q.end)
	check(s.rig.tape == tape, "... and the same tape")
	t.finish()


## What is to stay stays: nothing is changed before that second.
func test_the_beginning_stays() -> void:
	var t := D6.new()
	t.tree = tree
	t.begin()
	var w = await t._world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var s: Search = t._find(w, pl, {"name": "t", "start": at, "goals": []}, 5, 9000)
	check(s.finals.size() > 0, "there is a run")
	if s.finals.is_empty():
		return
	var p := Polish.new()
	p.setup(s, at, s.plan_of(s.finals[0]))
	s.rig.restore(p.end)
	var was: PackedByteArray = s.rig.tape.duplicate()
	var before := p.value
	p.first = 6.0
	p.look = 20000
	p.windows(60000, 3)
	p.run(30000, 4)
	s.rig.restore(p.end)
	var n := int(6.0 * 120.0) * 3
	check(s.rig.tape.slice(0, n) == was.slice(0, n), "six seconds are as they were")
	check(p.kept > 0 and p.value > before, "what comes after is better: %.1f, %.1f (%d kept)" % [before, p.value, p.kept])
	t.finish()


## A plan that ends before the run does is gone on with from where it ends (runs made in pieces).
func test_a_plan_is_gone_on_with() -> void:
	var t := D6.new()
	t.tree = tree
	t.begin()
	var w = await t._world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var s: Search = t._find(w, pl, {"name": "t", "start": at, "goals": []}, 5, 9000)
	check(s.finals.size() > 0, "there is a run")
	if s.finals.is_empty():
		return
	var plan := s.plan_of(s.finals[0])
	var half := plan.slice(0, plan.size() / 2)
	var p := Polish.new()
	p.setup(s, at, half)
	check(p.steps.size() == half.size() + 1 and p.steps[-1].k == "roll", "he rolls on after the last of it")
	var first := float(p.states[-1].tape.size()) / 360.0
	var was: PackedByteArray = p.states[-1].tape.duplicate()
	var before := p.value
	p.first = first - 0.01
	p.look = 30000
	p.windows(60000, 3)
	check(p.value > before + 2.0, "%.1f s of it were there (%.1f), now it is whole: %.1f" % [first, before, p.value])
	s.rig.restore(p.end)
	check(s.rig.tape.slice(0, was.size()) == was, "what was there is as it was")
	t.finish()


func test_a_plan_goes_along() -> void:
	var t := D6.new()
	t.tree = tree
	t.begin()
	var w = await t._world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var one: Search = t._find(w, pl, {"name": "t", "start": at, "goals": []}, 5, 60000)
	if one.finals.is_empty():
		check(false, "there is a run")
		return
	var plan := one.plan_of(one.finals[0])
	var best: float = one.finals[0].v
	# a poor search with other dice finds less by itself; with the plan along it is as good
	var alone: Search = t._find(w, pl, {"name": "t", "start": at, "goals": []}, 77, 6000)
	var s := Search.new()
	s.setup(w, pl)
	s.width = 3
	s.sure = 2
	s.sure_min = 1
	s.ticks_all = 6000
	s.secs = 14.0
	s.elites = [plan]
	s.begin({"name": "t", "start": at, "goals": []}, 77)
	s.run()
	check(s.finals.size() > 0 and float(s.finals[0].v) > best - 1.6, "with the plan along %.1f (the plan %.1f, alone %.1f)" % [s.finals[0].v if s.finals.size() > 0 else -1.0, best, alone.finals[0].v if alone.finals.size() > 0 else -1.0])
	t.finish()


## To look for all of it again from early on costs what ten windows cost: mostly it is some seconds then, and to the end when that is near.
func test_how_far_a_window_goes() -> void:
	check(absf(Polish.to_the_end(14.0) - 0.8) < 0.01 and absf(Polish.to_the_end(40.0) - 0.8) < 0.01, "near the end to the end")
	check(Polish.to_the_end(80.0) < 0.5 and Polish.to_the_end(110.0) < 0.4 and Polish.to_the_end(110.0) >= 0.15, "early on mostly not: %.2f" % Polish.to_the_end(110.0))
