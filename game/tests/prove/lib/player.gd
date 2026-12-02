extends RefCounted
## Plays whole runs with the moves of skills.gd. A move that can be done and did not come off is tried again
## (`skill` says how often), as a player who has practised it would not miss it. Nothing here knows the score's rules.

const Rig := preload("res://tests/prove/lib/rig.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")
const DT := 1.0 / 120.0

var w
var rig: Rig
var places: Places
var sk: Skills
var rng := RandomNumberGenerator.new()
var skill := 1.0                # 1: what can be done is done; 0: the first try counts
var tries := 5
var gave_up := 0                # moves that never came off
var missed := 0                 # ... and those that were let go wrong
var stuck := 0
var budget := 40.0              # seconds of trying, by seconds of run; then the rest is rolled out
var _spent := 0


func setup(world, make_score := Callable(), pl: Places = null, sim: SkaterSim = null) -> void:
	w = world
	rig = Rig.new()
	rig.make_score = make_score
	rig.setup(w, sim)
	places = pl
	if places == null:
		places = Places.new()
		places.setup(w)
	sk = Skills.new()
	sk.setup(rig, places)


func begin(at: Dictionary, seed_: int, secs := 120.0) -> void:
	_spent = sk.total_ticks
	rng.seed = seed_
	gave_up = 0
	missed = 0
	stuck = 0
	rig.begin(at, secs)


func over() -> bool:
	return _ended() or sk.total_ticks - _spent > budget * rig.seconds * 120.0


func _ended() -> bool:
	return rig.score.over or rig.sim.ticks > (rig.seconds + 10.0) * 120.0


## Hands off until the run is over.
func finish() -> void:
	rig.inp.clear()
	while not _ended():
		rig.step()


func heading() -> Vector3:
	var f := Vector3(rig.sim.vel.x, 0, rig.sim.vel.z)
	if f.length() < 0.5:
		f = Vector3(rig.sim.fwd.x, 0, rig.sim.fwd.z)
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


func points() -> int:
	return rig.score.total + rig.score.value()


## On the board and rolling? (after a fall: until he stands again; out of a grind or off a wall he pops)
func ready() -> bool:
	var sim := rig.sim
	var k := 0
	var down := false
	while sim.state != SkaterSim.S.RIDE and k < 600 and not over():
		rig.inp.clear()
		down = down or sim.state == SkaterSim.S.BAIL
		if sim.state == SkaterSim.S.GRIND:
			rig.inp.lock = true
			rig.inp.x = sk.balance()
			# pressed for 0.16 s, let go
			rig.inp.pop = not sim.loading or sim.load_t < 0.16
		elif sim.state == SkaterSim.S.WALL:
			rig.inp.lock = true
			rig.inp.pop = not sim.loading or sim.load_t < 0.08
		rig.step()
		k += 1
	if down:
		# what he fell over may still be in front of him
		for q in 8:
			if over() or sim.state != SkaterSim.S.RIDE or not look_out(sim.vel.length() * 1.1 + 2.0):
				break
	return sim.state == SkaterSim.S.RIDE


## How far it is level and clear that way (m).
func room_ahead(p: Vector3, d: Vector3, far: float) -> float:
	var room := far
	var side := d.cross(Vector3.UP) * 0.35
	for o: Vector3 in [Vector3.ZERO, side, -side]:
		for h: float in [0.25, 0.95]:
			var a := p + o + Vector3.UP * h
			var q: Dictionary = w.ray(a, a + d * far)
			if not q.is_empty():
				room = minf(room, a.distance_to(q.position))
	return minf(room, float(places.runway(p, -d, room, 0.12)[0]))


## Less than `need` metres clear ahead: a fifth of a second of turning to where there is room (towards `home` rather
## than away from it), hard, and on the brake while what is ahead is near. False when there is nothing to turn from.
## (with a home: going away from it, 7 m or more from it, is something to turn from too)
func look_out(need: float, home := Vector3.INF) -> bool:
	var sim := rig.sim
	var f := heading()
	var rel := (home - sim.pos) if home.is_finite() else Vector3.ZERO
	rel.y = 0.0
	var leaving := rel.length() > 7.0 and f.dot(rel.normalized()) < 0.3
	if not leaving and room_ahead(sim.pos, f, need) >= need - 0.5:
		return false
	var away := clampf((rel.length() - 5.0) / 4.0, 0.0, 1.0)
	var best := f
	var bw := -1.0
	for k in 16:
		var q := f.rotated(Vector3.UP, TAU * k / 16.0)
		var wt := room_ahead(sim.pos, q, 14.0) * (1.0 + 0.3 * q.dot(f)) * (1.0 + 0.9 * away * q.dot(rel.normalized()))
		if wt > bw:
			bw = wt
			best = q
	var to := sim.pos + best * 9.0
	for k in 24:
		if over() or sim.state != SkaterSim.S.RIDE:
			break
		var inp := rig.inp
		inp.clear()
		inp.x = sk.point_x(to)
		if k % 6 == 0:
			bw = room_ahead(sim.pos, heading(), 6.0)
		var off := absf(heading().signed_angle_to(best, Vector3.UP))
		if off > 0.25 and bw < sim.vel.length() * 0.75 + 0.6 and sim.vel.length() > 2.2:
			inp.y = -1.0
		else:
			inp.push = sim.vel.length() < 6.0 and bw > 4.0
		rig.step()
		sk.total_ticks += 1
	return true


## Standing in a corner, or slow on a bank: down it, to where there is room, until there is speed again.
func get_going(want := 4.2) -> void:
	var sim := rig.sim
	for k in 9:
		if over() or not ready() or (sim.vel.length() > want and sim.up.y > 0.9):
			return
		var d: Vector3 = Places.flat(sim.up) if sim.up.y < 0.94 else places.roomy(sim.pos, heading())
		sk.go_to(sim.pos + d * 9.0, 6.4, 0.4, 0.5)


## What can be gone for from here.
func reach(n: int, looks := 220) -> Array:
	return places.reachable(rig.sim.pos, heading(), rig.sim.vel.length(), rng, n, looks, rig.sim.up.y)


## Does f(); again from the same place while it does not come off. f returns what skills.gd's moves return.
func attempt(f: Callable) -> Dictionary:
	if not ready() or over():
		return {"ok": false, "over": true}
	var s := rig.save()
	var sure := rng.randf() < skill
	var r := {}
	for k in (tries if sure else 1):
		if k > 0:
			rig.restore(s)
		r = f.call()
		if r.ok:
			return r
	if sure:
		rig.restore(s)
		gave_up += 1
		r = {"ok": false, "gave_up": true}
	else:
		missed += 1
	return r


## Goes round until one of these entries can be gone for. False if it was not to be.
func come_round(list: Array, looks := 10) -> bool:
	if list.is_empty() or not ready():
		return false
	var s := rig.save()
	var best := {}
	var best_t := 1e9
	for k in looks:
		if k > 0:
			rig.restore(s)
		var e: Dictionary = list[rng.randi() % list.size()]
		var t0 := rig.sim.time
		var gate: Vector3 = e.gate - Vector3(e.d) * rng.randf_range(0.0, 3.0) + Vector3(e.r) * rng.randf_range(-1.5, 1.5)
		var bad := false
		# some way round: a turn first, or straight there
		if rng.randf() < 0.5:
			sk.go_to(rig.sim.pos + heading().rotated(Vector3.UP, rng.randf_range(-2.4, 2.4)) * 6.0, 6.4, rng.randf_range(0.4, 1.6), 1.5)
			bad = rig.bails > s.bails or rig.stumbles > s.stumbles
		var found := false
		for leg in 26:
			if bad or over() or rig.sim.time - t0 > minf(best_t, 8.0):
				break
			if any_fits(list):
				found = true
				break
			sk.go_to(gate, 6.4, 0.25, 1.0)
			bad = rig.bails > s.bails or rig.stumbles > s.stumbles
			if Vector2(gate.x - rig.sim.pos.x, gate.z - rig.sim.pos.z).length() < 1.6:
				gate = e.at
		if found and not bad and rig.sim.time - t0 < best_t:
			best_t = rig.sim.time - t0
			best = rig.save()
			if best_t < 1.0:
				break
	if best.is_empty():
		rig.restore(s)
		stuck += 1
		# a second and a half somewhere else, whatever comes of it
		sk.go_to(rig.sim.pos + heading().rotated(Vector3.UP, rng.randf_range(-2.6, 2.6)) * 8.0, 6.4, 1.5, 1.0)
		return false
	rig.restore(best)
	return true


func any_fits(list: Array) -> bool:
	return not fitting(list, 1).is_empty()


## Entries of the list that can be gone for from here, at most n.
func fitting(list: Array, n := 6) -> Array:
	var out: Array = []
	var f := heading()
	var sp: float = rig.sim.vel.length()
	var at := rng.randi() % maxi(list.size(), 1)
	for k in mini(list.size(), 400):
		var e: Dictionary = list[(at + k) % list.size()]
		if places.fits(e, rig.sim.pos, f, sp, rig.sim.up.y):
			out.append(e)
			if out.size() >= n:
				break
	return out


## What a run was made of.
func summary() -> Dictionary:
	var sc := rig.score
	var by := {}
	var counts := {}
	var sum := 0.0
	var n := 0
	var spots := {}
	for l: Dictionary in sc.lines:
		for it: Dictionary in l["items"]:
			var name := plain(it.name)
			by[name] = float(by.get(name, 0.0)) + float(it.pts) * float(l.mult)
			counts[name] = int(counts.get(name, 0)) + 1
			sum += float(it.pts) * float(l.mult)
			n += 1
			if int(it.spot) != 0:
				spots[int(it.spot)] = true
	var names: Array = by.keys()
	names.sort_custom(func(a, b): return by[a] > by[b])
	var k90 := 0
	var acc := 0.0
	for nm: String in names:
		if acc >= sum * 0.9:
			break
		acc += by[nm]
		k90 += 1
	var top := {}
	for nm: String in names.slice(0, 6):
		top[nm] = [int(by[nm]), counts[nm]]
	var c := Vector3.ZERO
	for p in rig.trail:
		c += p
	c /= maxf(rig.trail.size(), 1.0)
	var ds: Array = []
	for p in rig.trail:
		ds.append(Vector2(p.x - c.x, p.z - c.z).length())
	ds.sort()
	var r90: float = ds[int(ds.size() * 0.9)] if not ds.is_empty() else 0.0
	var away := 0                      # quarters of a second spent off the map, and where that began
	var away_at: Array = []
	for p in rig.trail:
		if not w.in_water(p) and not w.in_play(p, 0.6) and not w.over_water(p):
			away += 1
			if away_at.is_empty():
				away_at = [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)]
	return {"total": sc.total, "best": best_line(sc), "lines": sc.lines.size(), "best_line": int(sc.best.get("value", 0)), "best_mult": int(sc.best.get("mult", 0)), "falls": rig.bails, "stumbles": rig.stumbles, "let_go": rig.let_go, "by_itself": rig.by_itself, "airs_by_themselves": rig.airs_by_themselves, "tricks": n, "did": rig.did.duplicate(), "names": names.size(), "kinds_90": k90, "by_name": top, "spots": spots.size(), "radius": snappedf(r90, 0.01), "lost": sc.lost, "gaps": sc.gaps_landed.size(), "secs": snappedf(rig.sim.ticks / 120.0, 0.01), "over": sc.over, "top_speed": snappedf(rig.top_speed, 0.01), "fall_speed": snappedf(rig.fall_speed, 0.01), "top_e": snappedf(rig.top_e, 0.01), "away": away, "away_at": away_at, "wet": rig.wet / 2, "after_horn": maxi(0, sc.total - maxi(rig.at_horn, 0)) if sc.horn else 0, "fall_far": _fall_far(), "bad_up": _bad_places(), "gave_up": gave_up, "missed": missed, "stuck": stuck, "tried": snappedf((sk.total_ticks - _spent) / 120.0 / maxf(rig.seconds, 1.0), 0.1)}


## The dearest line of the run taken apart: what it is worth, how long it took, what share of it came from what.
func best_line(sc: LineScore) -> Dictionary:
	if sc.lines.is_empty():
		return {}
	var k := 0
	for i in sc.lines.size():
		if int(sc.lines[i].value) > int(sc.lines[k].value):
			k = i
	var l: Dictionary = sc.lines[k]
	var of := {}
	var sum := 0.0
	var list: Array = []
	for it: Dictionary in l["items"]:
		var what := _made_of(it)
		of[what] = float(of.get(what, 0.0)) + float(it.pts)
		sum += float(it.pts)
		list.append([it.name, int(it.pts), int(it.spot)])
	for q: String in of:
		of[q] = snappedf(of[q] / maxf(sum, 1.0), 0.001)
	if sum <= 0.0:
		of = {"nothing": 1.0}
	list.sort_custom(func(a, b): return a[1] > b[1])
	var q: Array = rig.line_log[k] if k < rig.line_log.size() else [0, 0]
	return {"value": int(l.value), "mult": int(l.mult), "secs": snappedf((int(q[1]) - int(q[0])) / 120.0, 0.1), "tricks": l["items"].size(), "of": of, "top": list.slice(0, 5)}


static func _made_of(it: Dictionary) -> String:
	var n := String(it.name)
	if n.ends_with("Manual"):
		return "manuals"
	if n == "Wallride":
		return "wallrides"
	if int(it.spot) >= 10000:
		return "gaps"
	if n.contains(" to ") or n.contains("Stall") or n.contains("Rock to Fakie"):
		return "grinds"
	for g: String in SkaterSim.GRINDS:
		if n.contains(String(SkaterSim.GRINDS[g].name)):
			return "grinds"
	if int(it.spot) == 0:
		return "plain ground"
	return "air off an obstacle"


## Stood up again where nobody could: in a wall, in the water, off the map. [how often, where first]
func _bad_places() -> Array:
	var n := 0
	var at: Array = []
	for f: Array in rig.fell:
		if f.size() < 4:
			continue
		var p: Vector3 = f[2]
		if w.inside(p + Vector3.UP * 0.5) or w.in_water(p) or not w.in_play(p, 0.6) or not w.stands(p + Vector3.UP * 0.01):
			n += 1
			if at.is_empty():
				at = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
	return [n, at]


## The furthest a fall has carried anybody, and how fast that was: [metres, metres a second]
func _fall_far() -> Array:
	var far := 0.0
	var fast := 0.0
	for f: Array in rig.fell:
		if f.size() < 4:
			continue
		var d := Vector2(f[2].x - f[0].x, f[2].z - f[0].z).length()
		far = maxf(far, d)
		fast = maxf(fast, d / maxf((int(f[3]) - int(f[1])) / 120.0, 0.05))
	return [snappedf(far, 0.1), snappedf(fast, 0.1)]


## The trick without which way round it was and which stance it was done in.
static func plain(name: String) -> String:
	var s := name.get_slice(",", 0)
	for p: String in ["Fakie ", "Switch ", "Nollie ", "Frontside ", "Backside "]:
		s = s.replace(p, "")
	return s.strip_edges() if s.strip_edges() != "" else name
