extends RefCounted
## Somebody who skates well and knows the place, but has no plan: at every moment the thing he can get to that he likes best (of what
## the book knows: what it gives, how sure it is), not what he has just done; hands up to 33 ms off; nothing is taken back. He
## falls, gets up and goes on.

const DRig := preload("res://tests/director/lib/drig.gd")
const Search := preload("res://tests/director/lib/search.gd")
const Book := preload("res://tests/director/lib/book.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")

var s: Search
var most := 4


func setup(world, places, book, ways) -> void:
	s = Search.new()
	s.setup(world, places)
	s.book = book
	s.ways = ways


func play(at: Dictionary, secs: float, seed_: int) -> Dictionary:
	s.secs = secs
	s.route = {}
	s.goal_pos = []
	s.known = {}
	s.avoid = {}
	s.rng.seed = seed_
	s.places._rng.seed = seed_ * 7919 + 1
	var r := s.rig
	r.begin(at, secs)
	r.hand.jit = most
	r.hand.seed_(70000 + seed_ * 13)
	var did := 0
	var ok := 0
	while not r.score.over:
		if not _up_again():
			break
		var n := {"id": -1, "goal": 0, "bonus": 0.0, "t": r.sim.time, "elite": []}
		n.cand = s._candidates(n)
		# the best of a few that come to mind
		var best := {}
		var bv := -1e9
		for k in 5:
			var q := s.propose(n, 1 + s.rng.randi() % 7)
			var v := _like(q)
			if v > bv:
				bv = v
				best = q
		best.erase("booked")
		var m := s.make(best)
		did += 1
		ok += int(m.ok)
	var sc := r.score
	r.hand.jit = 0
	return {"total": sc.total, "best_line": int(sc.best.get("value", 0)), "best_mult": int(sc.best.get("mult", 0)), "falls": r.bails, "stumbles": r.stumbles, "tricks": r.landed.size(), "spots": r.visits.size(), "came_off": ok, "steps": did, "tape": r.tape, "rig": r}


func _like(q: Dictionary) -> float:
	match String(q.k):
		"go":
			var e: Dictionary = s.places.entries[int(q.e)]
			var v: Array = s.rig.visits.get(int(e.group), [0, 0.0])
			var known := s.book.best(e.key) if s.book != null and e.has("key") else 0.0
			var far := Vector2(e.at.x - s.rig.sim.pos.x, e.at.z - s.rig.sim.pos.z).length()
			return (0.6 + known) * [1.0, 0.25, 0.08][mini(int(v[0]), 2)] - 0.05 * far + 0.4 * s.rng.randf()
		"flat":
			return 0.1 + 0.3 * s.rng.randf()
	return -0.3 + 0.3 * s.rng.randf()


func _up_again() -> bool:
	var r := s.rig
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
