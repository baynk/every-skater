extends RefCounted
## Somebody who knows a run and skates it: the same plan, by sight, every press and release up to 33 ms off. What does not come
## off is let be: he goes on with the next thing of the plan that he can get to, and after a fall he gets up and does the same.
## When the plan has run out he rolls on.

const DRig := preload("res://tests/director/lib/drig.gd")
const Moves := preload("res://tests/director/lib/moves.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Plan := preload("res://tests/director/lib/plan.gd")

var w
var pl
var most := 4


func setup(world, places) -> void:
	w = world
	pl = places


## d: {at, seconds, plan}. {total, best_line, best_mult, falls, stumbles, tricks, spots, came_off, steps, tape}
func play(d: Dictionary, seed_: int) -> Dictionary:
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.hand.beat = int(d.get("beat", 1))
	r.begin(d.at, float(d.seconds))
	r.hand.jit = most
	r.hand.seed_(60000 + seed_ * 131)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var steps: Array = d.plan.map(func(s): return Plan.resolve(s, pl)).filter(func(s): return not s.is_empty())
	var at := 0
	var came_off := 0
	while at < steps.size() and not r.score.over:
		if not _up_again(r):
			break
		var q := Plan.make(mv, pl, steps[at])
		came_off += int(Plan.came_off(steps[at], q))
		at += 1
		if q.fell or r.sim.state == SkaterSim.S.BAIL:
			_up_again(r)
			at = _catch_up(r, mv, steps, at, rng)
		elif not q.ok and at < steps.size() and steps[at].k == "go" and not pl.fits(pl.entries[int(steps[at].e)], r.sim.pos, heading(r), r.sim.vel.length(), r.sim.up.y):
			at = _catch_up(r, mv, steps, at, rng)
	r.want.clear()
	var guard := 0
	while not r.score.over and guard < 16000:
		r.step()
		guard += 1
	var sc := r.score
	return {"total": sc.total, "best_line": int(sc.best.get("value", 0)), "best_mult": int(sc.best.get("mult", 0)), "falls": r.bails, "stumbles": r.stumbles, "tricks": r.landed.size(), "spots": r.visits.size(), "came_off": came_off, "steps": steps.size(), "tape": r.tape, "rig": r}


static func heading(r: DRig) -> Vector3:
	var f := Vector3(r.sim.vel.x, 0, r.sim.vel.z)
	if f.length() < 0.5:
		f = Vector3(r.sim.fwd.x, 0, r.sim.fwd.z)
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


## On his board again, rolling.
func _up_again(r: DRig) -> bool:
	var k := 0
	while r.sim.state != SkaterSim.S.RIDE and not r.score.over and k < 900:
		r.want.clear()
		if r.sim.state == SkaterSim.S.BAIL:
			r.want.pop = r.sim.respawn_ready and k % 30 < 12
		elif r.sim.state == SkaterSim.S.GRIND:
			r.want.lock = true
			r.want.pop = k % 60 < 20
		r.step()
		k += 1
	r.want.clear()
	return not r.score.over


## The next thing of the plan that he can get to from where he is now; on the way there until then.
func _catch_up(r: DRig, mv: Moves, steps: Array, at: int, rng: RandomNumberGenerator) -> int:
	for tries in 14:
		if r.score.over:
			return at
		if not _up_again(r):
			return at
		for i in range(at, mini(at + 9, steps.size())):
			if steps[i].k == "go" and pl.fits(pl.entries[int(steps[i].e)], r.sim.pos, heading(r), r.sim.vel.length(), r.sim.up.y):
				return i
		# towards the way onto the next
		var to := Vector3.INF
		for i in range(at, mini(at + 6, steps.size())):
			if steps[i].k == "go":
				to = pl.entries[int(steps[i].e)].gate
				break
		if to == Vector3.INF:
			return at
		if r.sim.up.y < 0.9:
			to = r.sim.pos + Places.flat(r.sim.up) * 6.0
		elif rng.randf() < 0.35:
			to = r.sim.pos + pl.roomy(r.sim.pos, heading(r)) * 6.0
		mv.roll(to, 6.4, 0.6, 1.0)
	return at + 1
