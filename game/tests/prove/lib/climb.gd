extends RefCounted
## Looks on purpose for a way on to a bough of a tree. A try: he begins somewhere on the ground (or a bank) within `FAR` of the tree, as fast as anybody ever was there and no faster, and
## makes up to four moves one after the other: each goes for something (a ramp, a wall, an edge, a corner, a seam, or the tree itself), jumps so far before it after so long a crouch, and
## does in the air what it does (LOCK for a wall or an edge, a spin, a flip, a grab, the stick). What comes nearest to a bough is kept and bred. Deterministic: a seed, a round.

const DT := 1.0 / 120.0
const FAR := 25.0
const MOST := 840                               # ticks of a try, at most
const POOL := 48

var w
var b                                           # boughs.gd
var sim: SkaterSim
var inp := SimInput.new()
var reach := {}                                 # 2 m cells -> the most height and speed together anybody had there (tools/prove/could.py's grid); {}: `speed` everywhere
var speed := 7.0
var floors: Array = []                          # per tree: [{p, n}]
var aims: Array = []                            # per tree: [Vector3]
var _fresh: Array = []
var tape := PackedByteArray()


func setup(world, boughs, reach_ := {}, speed_ := 7.0, lists := {}) -> void:
	w = world
	b = boughs
	reach = reach_
	speed = speed_
	sim = SkaterSim.new()
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(sim)
	_fresh = sim.save()
	var all_floors: Array = []
	var all_aims: Array = []
	if lists.is_empty():
		for q: Dictionary in w.patches():
			var n: Vector3 = q.n
			if not w.in_play(q.p, 0.0):
				continue
			if n.y > 0.7 and w.above_the_ground(q.p) < 0.5 and not w.inside(q.p + n * 0.3):
				all_floors.append({"p": q.p, "n": n})
			if n.y < 0.95 and n.y > -0.4:
				all_aims.append(q.p)
	else:
		all_floors = lists.floors.duplicate()
		for q: Dictionary in w.patches():
			# (banks and ramps to begin on too)
			var n: Vector3 = q.n
			if n.y > 0.7 and n.y <= 0.97 and w.in_play(q.p, 0.0) and w.above_the_ground(q.p) < 0.5 and not w.inside(q.p + n * 0.3):
				all_floors.append({"p": q.p, "n": n})
				all_aims.append(q.p)
		for k: String in lists.spots:
			if k in ["wall", "corner", "border", "edge", "stairs"]:
				for q: Dictionary in lists.spots[k]:
					all_aims.append(q.p)
		for q: Dictionary in lists.edges:
			all_aims.append(q.p)
	for t: Dictionary in b.trees:
		floors.append(all_floors.filter(func(q): return Vector2(q.p.x - t.foot.x, q.p.z - t.foot.z).length() < FAR and w.room(q.p + q.n * 0.01, q.n)))
		var a: Array = all_aims.filter(func(p): return Vector2(p.x - t.foot.x, p.z - t.foot.z).length() < FAR)
		aims.append(a)


## The most speed on the ground there.
func allowed(p: Vector3) -> float:
	if reach.is_empty():
		return speed
	var c := Vector2i(int(floor(p.x * 0.5)), int(floor(p.z * 0.5)))
	var most := -1e9
	for x in range(-3, 4):
		for z in range(-3, 4):
			if x * x + z * z <= 10:
				most = maxf(most, float(reach.get(c + Vector2i(x, z), -1e9)))
	return sqrt(maxf(2.0 * SkaterSim.G * (most - p.y), 0.0)) if most > p.y else 0.0


func _move(k: int, rng: RandomNumberGenerator, last := false) -> Dictionary:
	var t: Dictionary = b.trees[k]
	var aim: Vector3
	if last or aims[k].is_empty() or rng.randf() < 0.3:
		aim = t.tops[rng.randi() % t.tops.size()]
	else:
		aim = aims[k][rng.randi() % aims[k].size()] + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	return {"aim": aim, "pop": rng.randf_range(-0.2, 3.0), "load": rng.randi_range(4, 60), "jump": rng.randf() < 0.9, "lock": rng.randf() < 0.5, "wait": rng.randi_range(0, 24), "spin": [0, 0, -1, 1][rng.randi() % 4], "x": [0.0, 0.0, -1.0, 1.0][rng.randi() % 4],
		"y": [0.0, 0.0, 0.0, 1.0, -1.0][rng.randi() % 5], "flip": rng.randf() < 0.1, "grab": rng.randf() < 0.1, "push": rng.randf() < 0.8, "hop": rng.randi_range(8, 80)}


func fresh(k: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary = floors[k][rng.randi() % floors[k].size()] if not floors[k].is_empty() else {"p": b.trees[k].foot, "n": Vector3.UP}
	var moves: Array = []
	var n := rng.randi_range(1, 4)
	for i in n:
		moves.append(_move(k, rng, i == n - 1 and rng.randf() < 0.6))
	return {"p": q.p, "n": q.n, "dir": rng.randf_range(-0.25, 0.25), "speed": allowed(q.p) * sqrt(rng.randf_range(0.1, 1.0)), "moves": moves}


func bred(g: Dictionary, k: int, rng: RandomNumberGenerator) -> Dictionary:
	var h: Dictionary = g.duplicate(true)
	h.speed = clampf(float(h.speed) * rng.randf_range(0.93, 1.07), 0.5, maxf(allowed(h.p), 0.5))
	h.dir = float(h.dir) + rng.randfn(0.0, 0.04)
	if rng.randf() < 0.15:
		# (another place close by)
		for x in 12:
			var q: Dictionary = floors[k][rng.randi() % floors[k].size()]
			if q.p.distance_to(h.p) < 5.0:
				h.p = q.p
				h.n = q.n
				h.speed = minf(float(h.speed), allowed(h.p))
				break
	var m: Dictionary = h.moves[rng.randi() % h.moves.size()]
	match rng.randi() % 9:
		0, 1:
			m.pop = float(m.pop) + rng.randfn(0.0, 0.25)
		2:
			m.load = clampi(int(m.load) + rng.randi_range(-12, 12), 2, 80)
		3:
			m.aim = m.aim + Vector3(rng.randfn(0.0, 0.4), 0, rng.randfn(0.0, 0.4))
		4:
			m.wait = clampi(int(m.wait) + rng.randi_range(-8, 8), 0, 60)
			m.lock = rng.randf() < 0.7
		5:
			m.x = [0.0, -1.0, 1.0][rng.randi() % 3]
			m.y = [0.0, -1.0, 1.0][rng.randi() % 3]
		6:
			m.hop = clampi(int(m.hop) + rng.randi_range(-16, 16), 4, 120)
		7:
			m.spin = [0, -1, 1][rng.randi() % 3]
		8:
			if rng.randf() < 0.4 and h.moves.size() < 4:
				h.moves.insert(rng.randi() % (h.moves.size() + 1), _move(k, rng))
			elif h.moves.size() > 1 and rng.randf() < 0.5:
				h.moves.remove_at(rng.randi() % h.moves.size())
			else:
				h.moves[h.moves.size() - 1] = _move(k, rng, true)
	return h


## A try: {d (the nearest the board came to a bough of tree k), on, head, hips, board (touched a bough), through (something of him went into one), ticks, above (ticks over a bough)}.
func play(g: Dictionary, k: int) -> Dictionary:
	sim.restore(_fresh)
	var n: Vector3 = g.n
	var to: Vector3 = (g.moves[0].aim - g.p).slide(n)
	var dir := (to.normalized() if to.length() > 0.2 else Vector3.RIGHT.slide(n).normalized()).rotated(n, float(g.dir))
	sim.reset(g.p, dir if absf(dir.y) < 0.99 else Vector3.RIGHT, 0.0, 7)
	sim.pos = g.p + n * 0.001
	sim.up = n
	sim.fwd = dir
	sim.vel = dir * float(g.speed)
	sim.grounded = true
	sim._contact_prev = true
	sim.events.clear()
	inp.clear()
	tape = PackedByteArray()
	var r := {"d": 99.0, "on": false, "head": false, "hips": false, "board": false, "through": [], "ticks": 0, "above": 0, "high": -1e9}
	var i := 0
	var air := 0
	var air_before := false
	var since := 0
	var wall := 0
	var was := PackedVector3Array()
	for t in MOST:
		var m: Dictionary = g.moves[mini(i, g.moves.size() - 1)]
		var s := sim.state
		inp.clear()
		if s == SkaterSim.S.BAIL:
			break
		if s == SkaterSim.S.RIDE:
			if air > 6:
				i += 1
				air = 0
				if i >= g.moves.size():
					since = 1
			wall = 0
			var d: Vector3 = m.aim - sim.pos
			d.y = 0.0
			var v := Vector3(sim.vel.x, 0, sim.vel.z)
			var f := v.normalized() if v.length() > 0.5 else Vector3(sim.fwd.x, 0, sim.fwd.z).normalized()
			var side := d.normalized().dot(f.cross(Vector3.UP)) if d.length() > 0.1 else 0.0
			inp.x = clampf(side * 2.5, -1.0, 1.0)
			inp.push = m.push and v.length() < 6.0
			var left := d.dot(f)
			if m.jump:
				inp.pop = left < float(m.pop) + v.length() * int(m.load) * DT and left > float(m.pop)
			inp.lock = m.lock and left < float(m.pop)
			if d.length() > 1.0 and d.normalized().dot(f) < -0.3 and air == 0:
				# (past it: the next)
				i += 1
				if i >= g.moves.size() and since == 0:
					since = 1
		elif s == SkaterSim.S.AIR:
			air += 1
			inp.lock = m.lock and air > int(m.wait)
			inp.x = m.x
			inp.y = m.y
			inp.left = m.spin < 0
			inp.right = m.spin > 0
			inp.flip = m.flip and air > 2 and air < 8
			inp.grab = m.grab and air > 20 and air < 60
			wall = 0
		elif s == SkaterSim.S.WALL or s == SkaterSim.S.GRIND:
			wall += 1
			air = 7
			inp.lock = m.lock
			inp.pop = wall > int(m.hop) - 14 and wall < int(m.hop)
			if wall == int(m.hop):
				i = mini(i + 1, g.moves.size() - 1)
		var bx := clampi(int(round(inp.x * 100.0)) + 128, 28, 228)
		var by := clampi(int(round(inp.y * 100.0)) + 128, 28, 228)
		inp.x = (bx - 128) / 100.0
		inp.y = (by - 128) / 100.0
		tape.append(bx)
		tape.append(by)
		tape.append(inp.bits())
		sim.tick(inp, DT)
		sim.events.clear()
		r.ticks += 1
		# (in the tick in which he falls the board is no longer under him: what he is then is the fall's)
		if sim.state == SkaterSim.S.BAIL:
			break
		_look(r, k, t, was)
		if r.on:
			break
		if since > 0:
			since += 1
			if since > 150:
				break
	return r


## The measures of one tick.
func _look(r: Dictionary, k: int, t: int, was: PackedVector3Array) -> void:
	var tr: Dictionary = b.trees[k]
	var p := sim.pos
	var box := p.distance_to(p.clamp(tr.lo, tr.hi))
	if box > 3.0:
		r.d = minf(r.d, box)
		was.clear()
		return
	if t % 3 == 0 or box < 0.6:
		var q: Array = b.nearest(p, k)
		if int(q[0]) >= 0 and float(q[1]) < float(r.d):
			r.d = float(q[1])
			r.high = p.y
	if t % 2 == 0:
		# (hips and head where guard.gd has them: as low as he crouches, and the legs' share taken off in the air)
		var low := Vector3.ZERO
		if sim.state == SkaterSim.S.AIR:
			low = Vector3.UP * sim.legs_seen()
		var body: PackedVector3Array = [p + sim.up * 0.06, p + sim.up * minf(0.80, sim.head - 0.15) - low, p + sim.up * sim.head - low]
		for j in 3:
			var name: String = ["board", "hips", "head"][j]
			if not r[name] and b.touches(body[j], [0.10, 0.16, 0.11][j]):
				r[name] = true
			if was.size() == 3 and b.crosses(was[j], body[j]):
				r.through.append([t, name])
		was.clear()
		was.append_array(body)
		if b.above(p):
			r.above += 2
	if b.on(sim):
		r.on = true


## What is kept of a try that counts, to be played again.
func kept(g: Dictionary, k: int) -> Dictionary:
	var m: Array = g.moves.map(func(x): return _plain(x))
	return {"tree": k, "g": {"p": _v(g.p), "n": _v(g.n), "dir": g.dir, "speed": g.speed, "moves": m}, "tape": Marshalls.raw_to_base64(tape.compress(FileAccess.COMPRESSION_GZIP))}


func play_kept(d: Dictionary) -> Dictionary:
	return play(unkept(d), int(d.tree))


static func unkept(d: Dictionary) -> Dictionary:
	var g: Dictionary = d.g
	var moves: Array = []
	for x: Dictionary in g.moves:
		var y := x.duplicate()
		y.aim = Vector3(x.aim[0], x.aim[1], x.aim[2])
		y.load = int(x.load)
		y.wait = int(x.wait)
		y.hop = int(x.hop)
		y.spin = int(x.spin)
		moves.append(y)
	return {"p": Vector3(g.p[0], g.p[1], g.p[2]), "n": Vector3(g.n[0], g.n[1], g.n[2]), "dir": float(g.dir), "speed": float(g.speed), "moves": moves}


static func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _plain(x: Dictionary) -> Dictionary:
	var y := x.duplicate()
	y.aim = _v(x.aim)
	return y


## So many tries at tree k: fresh ones and bred ones (of `pool`: [[d, g]]). {tries, ticks, best, pool, on: [kept], touched: {board, hips, head: tries}, through: [...], hist, above, nearest: kept}
func round_of(k: int, tries: int, rng: RandomNumberGenerator, pool: Array) -> Dictionary:
	var row := {"tree": k, "tries": tries, "ticks": 0, "best": 99.0, "on": [], "touched": {"board": 0, "hips": 0, "head": 0}, "through": 0, "through_at": [], "hist": {}, "above": 0}
	var mine: Array = pool.duplicate()
	for n in tries:
		var g: Dictionary
		if mine.size() < 8 or rng.randf() < 0.35:
			g = fresh(k, rng)
		else:
			g = bred(mine[mini(int(mine.size() * rng.randf() * rng.randf()), mine.size() - 1)][1], k, rng)
		if float(g.speed) < 0.5:
			continue
		var r := play(g, k)
		row.ticks += int(r.ticks)
		row.above += int(r.above)
		for x: String in row.touched:
			row.touched[x] += int(r[x])
		if not r.through.is_empty():
			row.through += 1
			if row.through_at.size() < 5:
				row.through_at.append([r.through[0], kept(g, k)])
		var h := "on it" if r.on else ("under 0.25 m" if r.d < 0.25 else ("under 0.5 m" if r.d < 0.5 else ("under 1 m" if r.d < 1.0 else ("under 2 m" if r.d < 2.0 else "further"))))
		row.hist[h] = int(row.hist.get(h, 0)) + 1
		if r.on and row.on.size() < 3:
			row.on.append(kept(g, k))
		if r.d < row.best:
			row.best = r.d
			row.high = r.high
			row.nearest = kept(g, k)
		mine.append([r.d if not r.on else 0.0, g])
		if mine.size() > POOL * 2:
			mine = _best(mine)
	row.pool = _best(mine)
	return row


## The best of them, no more than four from the same place.
static func _best(a: Array) -> Array:
	a.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	var by := {}
	var out: Array = []
	for x: Array in a:
		var c := Vector2i(int(floor(x[1].p.x * 0.5)), int(floor(x[1].p.z * 0.5)))
		if int(by.get(c, 0)) >= 4:
			continue
		by[c] = int(by.get(c, 0)) + 1
		out.append(x)
		if out.size() >= POOL:
			break
	return out
