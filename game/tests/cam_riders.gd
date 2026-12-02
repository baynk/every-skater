extends RefCounted
## Two riders nobody planned, for the programs that look at the filmer: one wanders and keeps off walls (camera_lines), one does not know the place
## and holds keys too long (camera_tight).

## Looks when everything in a picture has its place (a signal of the tree's comes before that).
class Late:
	extends Node
	signal seen

	func _process(_dt: float) -> void:
		seen.emit()


var session: Session
var rng := RandomNumberGenerator.new()
var plan := {}
var kind := ""
var seed0 := 0                   # other plays than the ones that were looked at when the filmer was made


func begin(s: Session, k: String, i: int) -> void:
	session = s
	kind = k
	rng.seed = (4000 if k == "wander" else 9000) + i * 31 + seed0 * 100003
	if k == "tester":
		rng.seed = hash(s.stage.meta.spawns[i % s.stage.meta.spawns.size()].id) + seed0 * 977
	plan = {"first": i} if k == "airs" or k == "fallen" else {}


func keys(inp: SimInput, dt: float) -> void:
	if kind == "wander":
		_wander(inp, dt)
	elif kind == "tester":
		_tester(inp, dt)
	elif kind == "airs":
		_airs(inp)
	elif kind == "fallen":
		inp.clear()
		if session.sim.time > 0.8 and not plan.get("done", false) and session.sim.state == SkaterSim.S.RIDE:
			plan.done = true
			session.sim._bail(WHYS[int(plan.first) % WHYS.size()])
	else:
		_clumsy(inp, dt)


## (the rider of camera_lines)
func _wander(inp: SimInput, dt: float) -> void:
	var sim := session.sim
	plan.t = float(plan.get("t", 0.0)) - dt
	if plan.t <= 0.0:
		plan = {"t": rng.randf_range(0.35, 1.1), "steer": rng.randf_range(-1.0, 1.0) if rng.randf() < 0.45 else 0.0, "pop": rng.randf() < 0.55, "flip": rng.randf() < 0.35, "lock": rng.randf() < 0.5, "turn": rng.randi_range(-1, 1) if rng.randf() < 0.25 else 0, "hold": rng.randf_range(0.1, 0.35), "grab": rng.randf() < 0.2, "age": 0.0}
	plan.age = float(plan.get("age", 0.0)) + dt
	inp.clear()
	inp.push = true
	inp.x = plan.get("steer", 0.0)
	match sim.state:
		SkaterSim.S.RIDE:
			var f := sim.fwd
			var r := f.cross(Vector3.UP).normalized()
			if sim.wq.sweep(sim.pos + Vector3.UP * 0.8, f * 5.0, 0.3) < 1.0:
				var lf := sim.wq.sweep(sim.pos + Vector3.UP * 0.8, (f - r).normalized() * 5.0, 0.3)
				var rf := sim.wq.sweep(sim.pos + Vector3.UP * 0.8, (f + r).normalized() * 5.0, 0.3)
				inp.x = 1.0 if rf > lf else -1.0
			if plan.get("pop", false):
				inp.pop = plan.age < float(plan.hold)
		SkaterSim.S.AIR:
			inp.x = 0.0
			inp.flip = plan.get("flip", false) and sim.air_t > 0.04 and sim.air_t < 0.2
			inp.grab = plan.get("grab", false) and not plan.get("flip", false) and not (sim.land_known and sim.land_t < 0.26)
			inp.lock = plan.get("lock", false) and sim.air_t > 0.1
			inp.left = plan.get("turn", 0) < 0 and sim.air_t < 0.4
			inp.right = plan.get("turn", 0) > 0 and sim.air_t < 0.4
		SkaterSim.S.GRIND:
			inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1, 1)
			inp.lock = true
		SkaterSim.S.BAIL:
			inp.pop = sim.respawn_ready and int(sim.time * 20.0) % 2 == 0


## (the rider of camera_tight: somebody who does not know the place)
func _clumsy(inp: SimInput, dt: float) -> void:
	var sim := session.sim
	plan.t = float(plan.get("t", 0.0)) - dt
	if plan.t <= 0.0:
		plan = {"t": rng.randf_range(0.25, 1.4), "x": [-1.0, -0.5, 0.0, 0.0, 0.5, 1.0][rng.randi() % 6], "y": [1.0, 1.0, 0.0, 0.0, -1.0][rng.randi() % 5],
			"pop": rng.randf() < 0.35, "hold": rng.randf_range(0.05, 0.5), "flip": rng.randf() < 0.25, "grab": rng.randf() < 0.2,
			"lock": rng.randf() < 0.3, "left": rng.randf() < 0.15, "right": rng.randf() < 0.15, "age": 0.0}
	plan.age = float(plan.age) + dt
	inp.clear()
	inp.x = plan.x
	inp.y = plan.y
	inp.pop = plan.pop and plan.age < float(plan.hold)
	inp.flip = plan.flip and plan.age > float(plan.hold) + 0.05 and plan.age < float(plan.hold) + 0.2
	inp.grab = plan.grab and plan.age > float(plan.hold) + 0.1
	inp.lock = plan.lock and plan.age > float(plan.hold)
	inp.left = plan.left
	inp.right = plan.right
	if sim.state == SkaterSim.S.BAIL:
		inp.pop = sim.respawn_ready and rng.randf() < 0.05


## (the rider of camera_test)
func _tester(inp: SimInput, dt: float) -> void:
	var sim := session.sim
	plan.t = float(plan.get("t", 0.0)) - dt
	if plan.t <= 0.0:
		plan = {"t": rng.randf_range(0.35, 1.1), "steer": rng.randf_range(-1.0, 1.0) if rng.randf() < 0.45 else 0.0, "pop": rng.randf() < 0.55, "flip": rng.randf() < 0.35, "lock": rng.randf() < 0.5, "turn": rng.randi_range(-1, 1) if rng.randf() < 0.25 else 0, "hold": rng.randf_range(0.1, 0.35), "grab": rng.randf() < 0.2}
		plan.age = 0.0
	plan.age = float(plan.get("age", 0.0)) + dt
	inp.clear()
	inp.y = 1.0
	inp.x = plan.get("steer", 0.0)
	if sim.state == SkaterSim.S.RIDE:
		var f := sim.fwd
		var r := f.cross(Vector3.UP).normalized()
		var a := sim.wq.sweep(sim.pos + Vector3.UP * 0.8, f * 5.0, 0.3)
		if a < 1.0:
			var lf := sim.wq.sweep(sim.pos + Vector3.UP * 0.8, (f - r).normalized() * 5.0, 0.3)
			var rf := sim.wq.sweep(sim.pos + Vector3.UP * 0.8, (f + r).normalized() * 5.0, 0.3)
			inp.x = 1.0 if rf > lf else -1.0
			inp.y = 0.0
		if plan.get("pop", false):
			inp.pop = plan.age < float(plan.hold)
	elif sim.state == SkaterSim.S.AIR:
		inp.y = 0.0
		inp.x = 0.0
		inp.flip = plan.get("flip", false) and sim.air_t > 0.04 and sim.air_t < 0.2
		inp.grab = plan.get("grab", false) and not plan.get("flip", false)
		inp.lock = plan.get("lock", false) and sim.air_t > 0.1
		inp.left = plan.get("turn", 0) < 0
		inp.right = plan.get("turn", 0) > 0
	elif sim.state == SkaterSim.S.GRIND:
		inp.x = clampf(-sim.bal * 2.0 - sim.bal_v, -1, 1)
		inp.lock = true
	elif sim.state == SkaterSim.S.BAIL:
		inp.pop = sim.respawn_ready and int(sim.time * 20.0) % 2 == 0


# (a fall that nobody presses a key in: how he gets up, walks to his board and is on it again)
const WHYS := ["Looped out of the manual", "Went over the nose", "Landed sideways", "Came down crooked", "Board still turning"]
const GRABS := {"indy": [0, 0], "method": [1, -1], "tail": [0, -1], "melon": [-1, 0], "stale": [-1, -1], "none": [0, 0]}
const TRY := preload("res://tests/bowl_try.gd")


## Where big airs are: every coping with a floor before it, twice, dropped in from its deck (if it has one) and come to from its foot as fast as a pump makes him.
static func bowls(sim: SkaterSim) -> Array:
	var out: Array = []
	for P in sim.edges.polys:
		if P.kind != "coping" or P.length < 2.5:
			continue
		var m: float = P.length * 0.5
		var c: Vector3 = sim.edges.at(P.id, m)[0]
		var o := P.out_at(m)
		if o.length() < 0.5:
			continue
		var foot := TRY._floor(sim.wq, c, o)
		if not foot.is_finite():
			continue
		out.append({"pos": [foot.x, foot.y, foot.z], "dir": [-o.x, -o.y, -o.z], "speed": 9.4, "name": "%s %d, from its foot" % [P.name, P.id]})
		if sim.wq.ray(c - o * 1.4 + Vector3.UP * 0.5, c - o * 1.4 - Vector3.UP * 0.5) and sim.wq.hit_n.y > 0.97 and absf(sim.wq.hit_pos.y - c.y) < 0.12:
			var q: Vector3 = sim.wq.hit_pos
			out.append({"pos": [q.x, q.y, q.z], "dir": [o.x, o.y, o.z], "speed": 4.5, "name": "%s %d, dropped in" % [P.name, P.id]})
	return out


## Somebody who wants big airs: POP held on the wall and let go at the lip, a grab held in every air that lasts.
func _airs(inp: SimInput) -> void:
	var sim := session.sim
	inp.clear()
	if sim.state == SkaterSim.S.RIDE:
		plan.in_air = false
		var up_wall: bool = sim.vel.y > 0.3
		inp.pop = (sim.up.y > 0.30 or up_wall) and TRY._to_lip(sim) > 0.03 and sim.time > 0.3
	elif sim.state == SkaterSim.S.AIR:
		if not plan.get("in_air", false):
			plan.in_air = true
			plan.n = int(plan.get("n", -1)) + 1
		var a: float = sim.air_t
		if sim.vert_air and sim.land_known and a + sim.land_t > 0.8:
			var names: Array = GRABS.keys()
			var d: Array = GRABS[names[(int(plan.n) + int(plan.get("first", 0))) % names.size()]]
			inp.x = float(d[0]) if a > 0.04 and a < 0.20 else 0.0
			inp.y = float(d[1]) if a > 0.04 and a < 0.20 else 0.0
			inp.grab = names[(int(plan.n) + int(plan.get("first", 0))) % names.size()] != "none" and a > 0.10 and sim.land_t > 0.24


## Where the fallen begin: every start, at four speeds.
static func falls(spawns: Array) -> Array:
	var out: Array = []
	for v: float in [1.6, 2.5, 3.5, 5.0]:
		for sp: Dictionary in spawns:
			var q := sp.duplicate()
			q.speed = v
			out.append(q)
	return out
