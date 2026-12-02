extends RefCounted
## Ways onto every obstacle, worked out from the level's own files and its collision: where to come from, which
## way, and what is met there. Nothing about the level is written down here.
##
## An entry: {id, how, group, poly, s, at (what is met), d (horizontal direction of travel), take (metres before
## `at` where the straight part must begin), run (metres of clear straight ground before that), gate (its far
## end), h (height of `at` over the run-up), yaw, gap}
## how: grind (ollie onto an edge), lip (up a transition to its coping), up (up any slope and out of it),
##      pad (ollie onto a flat top), wall (onto a wall), gap (off a take-off towards a landing), over (a jump over it)

const G := 9.81
const V := 6.4                                  # cruise
const CELL := 8.0
const OVER_H := 0.62                             # what is higher, or wider, is not jumped over
const OVER_W := 2.4

var w
var entries: Array = []
var by_group := {}                              # spot -> [entry ids]
var names := {}                                 # spot -> name
var kinds := {}                                 # group -> kind
var zones := {}                                 # group -> zone
var spots: Array = []                           # all obstacle numbers there are
var _grid := {}
var _rng := RandomNumberGenerator.new()


func setup(world) -> void:
	w = world
	_rng.seed = 1
	for k in w.meta.get("groups", {}):
		var g: Dictionary = w.meta.groups[k]
		names[int(k)] = g.get("name", str(k))
		kinds[int(k)] = g.get("kind", "")
		zones[int(k)] = g.get("zone", "")
		spots.append(int(k))
	for p: EdgeSet.Poly in w.edges.polys:
		if p.group != 0 and not names.has(p.group):
			names[p.group] = p.name
			kinds[p.group] = p.kind
			spots.append(p.group)
	var gaps: Array = w.meta.get("gaps", [])
	for i in gaps.size():
		names[10000 + i] = "gap " + String(gaps[i].name)
		kinds[10000 + i] = "gap"
	for p: EdgeSet.Poly in w.edges.polys:
		_grinds(p)
		_slappies(p)
		if p.kind == "coping":
			_lips(p)
	var patches: Array = w.patches()
	_surfaces(patches)
	for p: EdgeSet.Poly in w.edges.polys:
		if p.group != 0:
			var x := 0.5
			while x < p.length:
				var a: Array = w.edges.at(p.id, x)
				var n := flat(Vector3(a[1])).cross(Vector3.UP)
				if n != Vector3.ZERO:
					for deg: float in [0.0, 180.0, 24.0, 156.0]:
						_over(p.group, a[0], n.rotated(Vector3.UP, deg_to_rad(deg)))
				x += clampf(p.length / 5.0, 0.8, 3.0)
	for i in gaps.size():
		_gap(i, gaps[i])
	for i in entries.size():
		var e: Dictionary = entries[i]
		e.id = i
		if not by_group.has(e.group):
			by_group[e.group] = []
		by_group[e.group].append(i)
		var key := Vector2i(floori(e.gate.x / CELL), floori(e.gate.z / CELL))
		if not _grid.has(key):
			_grid[key] = PackedInt32Array()
		_grid[key].append(i)


func name_of(spot: int) -> String:
	return names.get(spot, "spot %d" % spot)


func _add(e: Dictionary) -> void:
	e.r = e.d.cross(Vector3.UP)
	entries.append(e)


# ---- ground -----------------------------------------------------------------------------------

## Ground under a point, within `a` above and `b` below: {} or {position, normal, ...}
func ground(p: Vector3, a := 0.6, b := 0.8) -> Dictionary:
	var h: Dictionary = w.ray(p + Vector3.UP * a, p + Vector3.DOWN * b)
	return h


## Clear, rideable ground going back from q against d: [length, far end].
func runway(q: Vector3, d: Vector3, most := 9.0, rough := 0.28) -> Array:
	var p := q
	var run := 0.0
	var step := 0.5
	while run < most:
		var n := p - d * step
		var h := ground(n, 0.55, 0.65)
		if h.is_empty() or h.normal.y < 0.86 or absf(h.position.y - p.y) > rough:
			break
		var a := Vector3.UP * 0.30
		var b := Vector3.UP * 1.05
		if not (w.clear(p + a, h.position + a) and w.clear(p + b, h.position + b)):
			break
		p = h.position
		run += step
	return [run, p]


## Is that ground somebody can roll to, or something low on it (nobody begins on a roof)?
func rolls_there(p: Vector3) -> bool:
	return w._rolled.is_empty() or w.above_the_ground(p) < 1.6


static func flat(v: Vector3) -> Vector3:
	var h := Vector3(v.x, 0, v.z)
	return h.normalized() if h.length() > 1e-5 else Vector3.ZERO


## Seconds from an ollie of v0 (what a stone would need to go as high, as a jump is told) to a height h above the take-off,
## coming down; -1 when it does not get there. The board is brought up by legs: the simulation says how that goes.
static func flight(v0: float, h: float) -> float:
	return SkaterSim.jump_down(v0, h)


## The smallest jump that has the board at height h or more, `half` seconds before and after it is highest (m/s, as jumps are told).
static func jump_over(h: float, half: float) -> float:
	var lo := 0.0
	var hi := 12.0
	for i in 18:
		var v := 0.5 * (lo + hi)
		var t := 0.5 * SkaterSim.jump_of(v).y
		if SkaterSim.jump_y(v, t + half) >= h and SkaterSim.jump_y(v, maxf(t - half, 0.0)) >= h:
			hi = v
		else:
			lo = v
	return hi


# ---- edges ------------------------------------------------------------------------------------

func _grinds(P: EdgeSet.Poly) -> void:
	if P.length < 0.9 or P.group == 0:
		return
	var out := 0
	var most := 36
	var step := clampf(P.length / 4.0, 1.2, 4.0)
	for dirn: int in [1, -1]:
		var x := 0.4
		while x < maxf(P.length - minf(1.4, P.length * 0.5), 0.41) and out < most:
			var s := x if dirn > 0 else P.length - x
			x += step
			var a: Array = w.edges.at(P.id, s)
			var E: Vector3 = a[0]
			var t: Vector3 = Vector3(a[1]) * dirn
			var th := flat(t)
			if th == Vector3.ZERO:
				continue
			var side := th.cross(Vector3.UP)
			var o: Vector3 = P.out_at(s)
			var ways: Array = []
			if o == Vector3.ZERO:
				for sg: float in [1.0, -1.0]:
					ways.append([side * sg, 12.0])
					ways.append([side * sg, 25.0])
				ways.append([side, 0.0])
			else:
				ways.append([flat(o), 14.0])
				ways.append([flat(o), 28.0])
				ways.append([flat(o), 0.0])
				ways.append([flat(o) * -1.0, 14.0])     # over the top of it
			for wy: Array in ways:
				var th2: float = deg_to_rad(wy[1])
				var d: Vector3 = (th * cos(th2) - Vector3(wy[0]) * sin(th2)).normalized()
				var e := _ollie_to(E, d)
				if e.is_empty():
					continue
				e.merge({"how": "grind", "group": P.group, "poly": P.id, "s": s, "dir": dirn, "t": t, "out": o, "yaw": wy[1], "kind": P.kind, "left": P.length - x + step})
				_add(e)
				out += 1


## Low kerbs: rolled at along their length with LOCK held, no ollie.
func _slappies(P: EdgeSet.Poly) -> void:
	if P.length < 1.2 or P.group == 0:
		return
	var made := 0
	for dirn: int in [1, -1]:
		var x := 0.6
		while x < P.length - 0.8 and made < 10:
			var s := x if dirn > 0 else P.length - x
			x += clampf(P.length / 4.0, 1.5, 4.0)
			var a: Array = w.edges.at(P.id, s)
			var E: Vector3 = a[0]
			var t := flat(Vector3(a[1]) * dirn)
			var o := flat(P.out_at(s))
			if t == Vector3.ZERO or o == Vector3.ZERO:
				continue
			var h := ground(E + o * 0.35, 0.05, 0.4)
			if h.is_empty() or h.normal.y < 0.95 or E.y - h.position.y < 0.05 or E.y - h.position.y > 0.185:
				continue
			var th := deg_to_rad(17.0)
			var d := (t * cos(th) - o * sin(th)).normalized()
			var hb := ground(E - d * 1.4, 0.3, 0.6)
			if hb.is_empty() or hb.normal.y < 0.93:
				continue
			var rw := runway(hb.position, d, 8.0)
			if rw[0] < 2.5:
				continue
			_add({"how": "slappy", "group": P.group, "poly": P.id, "s": s, "at": E, "d": d, "take": 1.4, "run": rw[0], "gate": rw[1], "h": E.y - h.position.y, "out": o, "yaw": 17.0, "kind": P.kind, "from": hb.position, "t": t})
			made += 1


## Where an ollie that comes down on E, travelling along d, has to start, if there is ground and room for it.
func _ollie_to(E: Vector3, d: Vector3) -> Dictionary:
	var near := E - d * 3.0
	var h: Dictionary = w.ray(near + Vector3.UP * 1.2, near + Vector3.DOWN * 3.2)
	if h.is_empty() or h.normal.y < 0.86:
		return {}
	var take := 0.0
	var H := 0.0
	for it in 2:
		H = E.y - h.position.y
		if H > 0.80 or H < -2.6:
			return {}
		var T := flight(3.75 if H < 0.6 else 4.15, H)
		if T < 0.0:
			return {}
		take = V * T
		near = E - d * take
		h = w.ray(near + Vector3.UP * 1.2, near + Vector3.DOWN * 3.2)
		if h.is_empty() or h.normal.y < 0.90:
			return {}
	var q: Vector3 = h.position
	# the way through the air
	var mid := (q + E) * 0.5 + Vector3.UP * (0.45 + maxf(0.0, -H) * 0.2)
	mid.y = maxf(mid.y, maxf(q.y, E.y) + 0.30)
	for b: float in [0.25, 0.95]:
		var u := Vector3.UP * b
		if not (w.clear(q + u, mid + u) and w.clear(mid + u, E + u)):
			return {}
	var rw := runway(q, d, 9.0)
	if rw[0] < 2.5:
		return {}
	return {"at": E, "d": d, "take": take, "run": rw[0], "gate": rw[1], "h": E.y - q.y, "from": q}


func _lips(P: EdgeSet.Poly) -> void:
	if P.group == 0:
		return
	var step := clampf(P.length / 10.0, 1.2, 3.0)
	var s := minf(0.6, P.length * 0.5)
	while s < P.length - 0.3:
		var E: Vector3 = w.edges.at(P.id, s)[0]
		var o := flat(P.out_at(s))
		if o != Vector3.ZERO:
			for yaw: float in [0.0, 28.0, -28.0, 50.0, -50.0]:
				var back := o.rotated(Vector3.UP, deg_to_rad(yaw))
				var b := _base(E, back, o)
				if b.is_empty():
					continue
				var rw := runway(b.p, -back, 10.0, 0.5)
				var dist := Vector2(b.p.x - E.x, b.p.z - E.z).length()
				_add({"how": "lip", "group": P.group, "poly": P.id, "s": s, "at": E, "d": -back, "take": dist, "run": rw[0], "gate": rw[1], "h": E.y - b.p.y, "out": o, "yaw": yaw, "kind": P.kind, "from": b.p})
		s += step


## Foot of the transition under a lip, going out along `back`.
func _base(E: Vector3, back: Vector3, o: Vector3) -> Dictionary:
	var dist := 0.25
	var last := {}
	while dist < 5.0:
		var q := E + back * dist
		var h: Dictionary = w.ray(q + Vector3.UP * 0.1, q + Vector3.DOWN * 4.5)
		if h.is_empty() or h.normal.dot(o) < -0.2:
			break
		last = h
		if h.normal.y > 0.94:
			break
		dist += 0.1
	if last.is_empty() or E.y - last.position.y < 0.22:
		return {}
	return {"p": last.position, "n": last.normal}


# ---- surfaces ---------------------------------------------------------------------------------

func _surfaces(patches: Array) -> void:
	var ups := {}
	var walls := {}
	var tops := {}
	for p: Dictionary in patches:
		var obj: Dictionary = w.objects[p.o]
		var g := int(obj.group)
		if g == 0:
			continue
		var n: Vector3 = p.n
		if n.y > 0.12 and n.y < 0.975:
			_take(ups, g, p, 1.2, 60)
		elif absf(n.y) <= 0.12:
			_take(walls, g, p, 1.4, 60)
			_take(ups, g, p, 1.2, 60)
		elif n.y >= 0.975:
			_take(tops, g, p, 0.9, 60)
	for g: int in ups:
		var made := 0
		for p: Dictionary in ups[g]:
			if made >= 60:
				break
			made += _up(g, p)
	for g: int in walls:
		var made := 0
		for p: Dictionary in walls[g]:
			if made >= 30:
				break
			made += _wall(g, p)
	for g: int in tops:
		var made := 0
		for p: Dictionary in tops[g]:
			if made >= 40:
				break
			made += _pad(g, p)
		for p: Dictionary in tops[g].slice(0, 12):
			for k in 8:
				_over(g, p.p, Vector3(cos(TAU * k / 8.0 + 0.11), 0, sin(TAU * k / 8.0 + 0.11)))


## Keeps patches of a group that are not close to one another.
func _take(store: Dictionary, g: int, p: Dictionary, apart: float, most: int) -> void:
	if not store.has(g):
		store[g] = []
	var list: Array = store[g]
	if list.size() >= most * 4:
		return
	for q: Dictionary in list:
		if q.p.distance_squared_to(p.p) < apart * apart:
			return
	list.append(p)


## Along the surface from p, up (sg 1) or down (-1) its slope until it ends or lies flat: [end, normal there, steps, flat].
func _march(p: Vector3, n: Vector3, sg: float) -> Array:
	var steps := 0
	while steps < 70:
		var up := (Vector3.UP - n * n.y)
		if up.length() < 0.2:
			return [p, n, steps, true]
		var m := p + up.normalized() * 0.1 * sg
		var h: Dictionary = w.ray(m + n * 0.22, m - n * 0.22)
		if h.is_empty():
			return [p, n, steps, false]
		var hn: Vector3 = h.normal
		if hn.y < -0.05 or hn.angle_to(n) > 0.7 or hn.dot(n) < 0.0:
			return [p, n, steps, hn.y > 0.97]
		p = h.position
		n = hn
		steps += 1
		if n.y > 0.975 and steps > 1:
			return [p, n, steps, true]
	return [p, n, steps, false]


func _up(g: int, p: Dictionary) -> int:
	var n: Vector3 = p.n
	var h: Dictionary = w.ray(p.p + n * 0.15, p.p - n * 0.15)
	if h.is_empty():
		return 0
	var c := _march(h.position, n, 1.0)
	var b := _march(h.position, n, -1.0)
	var crest: Vector3 = c[0]
	var foot: Vector3 = b[0]
	var dh := crest.y - foot.y
	if dh < 0.22 or dh > 5.0 or not b[3]:
		return 0
	var u := -flat(n)
	if u == Vector3.ZERO:
		return 0
	var made := 0
	for yaw: float in [0.0, 30.0, -30.0]:
		var d := u.rotated(Vector3.UP, deg_to_rad(yaw))
		var rw := runway(foot, d, 10.0, 0.5)
		var dist := Vector2(crest.x - foot.x, crest.z - foot.z).length()
		var line_at := foot + d * (dist / maxf(cos(deg_to_rad(yaw)), 0.3))
		line_at.y = crest.y
		_add({"how": "up", "group": g, "poly": -1, "s": 0.0, "at": line_at, "d": d, "take": dist, "run": rw[0], "gate": rw[1], "h": dh, "out": -u, "yaw": yaw, "kind": kinds.get(g, ""), "from": foot, "steep": rad_to_deg(acos(clampf(Vector3(c[1]).y, -1.0, 1.0))) if not c[3] else 0.0})
		made += 1
	return made


func _wall(g: int, p: Dictionary) -> int:
	var n: Vector3 = flat(p.n)
	var made := 0
	if n == Vector3.ZERO:
		return 0
	var q: Vector3 = p.p + n * 0.7
	var h := ground(q, 0.0, 2.2)
	if h.is_empty() or h.normal.y < 0.93:
		return 0
	var y0: float = h.position.y
	if p.p.y - y0 < 0.4 or p.p.y - y0 > 1.9:
		return 0
	var W := Vector3(p.p.x, y0 + 0.75, p.p.z)
	var th := n.cross(Vector3.UP)
	for sg: float in [1.0, -1.0]:
		var t := th * sg
		# wall to ride on, 1.2 m further, and where the body is
		var good := true
		for ahead: float in [0.0, 0.6, 1.2, 1.8]:
			for hh: float in [0.3, 1.1]:
				var m := W + t * ahead + Vector3.UP * hh
				var k: Dictionary = w.ray(m + n * 0.5, m - n * 0.3)
				if k.is_empty() or absf(k.normal.y) > 0.3 or k.normal.dot(n) < 0.85:
					good = false
		if not good:
			continue
		for deg: float in [24.0, 36.0]:
			var d := (t * cos(deg_to_rad(deg)) - n * sin(deg_to_rad(deg))).normalized()
			var take := V * 0.30
			var base := W - d * (take + 0.3)
			var hb := ground(base, 0.8, 1.4)
			if hb.is_empty() or absf(hb.position.y - y0) > 0.3:
				continue
			var rw := runway(hb.position, d, 8.0)
			if rw[0] < 2.5:
				continue
			# the way through the air, and the wall for the first third of a second of the ride
			var free := true
			for b: Array in [[0.35, 0.16], [0.95, 0.24]]:
				var c0: Vector3 = hb.position + Vector3.UP * float(b[0])
				var c1: Vector3 = W + n * 0.45 + Vector3.UP * (float(b[0]) - 0.15)
				if w.sweep(c0, c1 - c0, b[1]) < 1.0 or w.sweep(c1, t * 2.0, b[1]) < 1.0:
					free = false
			if not free:
				continue
			_add({"how": "wall", "group": g, "poly": -1, "s": 0.0, "at": W, "d": d, "take": take, "run": rw[0], "gate": rw[1], "h": 0.75, "out": n, "t": t, "yaw": deg, "kind": kinds.get(g, ""), "from": hb.position})
			made += 1
	return made


func _pad(g: int, p: Dictionary) -> int:
	var top: Vector3 = p.p
	var made := 0
	for k in 8:
		var d := Vector3(cos(TAU * k / 8.0 + 0.11), 0, sin(TAU * k / 8.0 + 0.11))
		# back to where the top ends
		var x := 0.0
		var q := top
		var edge := Vector3.ZERO
		while x < 5.0:
			x += 0.1
			var m := top - d * x
			var h := ground(m, 0.4, 0.04)
			if h.is_empty() or h.normal.y < 0.97:
				edge = q
				break
			q = h.position
		if edge == Vector3.ZERO:
			continue
		# room on it to roll
		var len := 0.0
		while len < 6.0:
			var m2 := edge + d * (len + 0.2)
			var h2 := ground(m2, 0.3, 0.06)
			if h2.is_empty() or h2.normal.y < 0.97:
				break
			len += 0.2
		if len < 1.2:
			continue
		var E := edge + d * minf(0.55, len * 0.4)
		var e := _ollie_to(E, d)
		if e.is_empty() or e.h < 0.04:
			continue
		e.merge({"how": "pad", "group": g, "poly": -1, "s": 0.0, "out": -d, "yaw": 0.0, "kind": kinds.get(g, ""), "len": len})
		_add(e)
		made += 1
	return made


# ---- over things --------------------------------------------------------------------------------

var _overs := {}                                 # group -> how many ways over it

## From a point on top of something along d: where level ground lies again, and what of it was highest on the way.
## [metres, the ground there, the highest] or [].
func _past(E: Vector3, d: Vector3) -> Array:
	var x := 0.0
	var top := E.y
	while x < OVER_W + 0.1:
		x += 0.1
		var m := E + d * x
		var h: Dictionary = w.ray(m + Vector3.UP * 0.7, m + Vector3.DOWN * 1.4)
		if h.is_empty():
			return []
		if h.normal.y > 0.95 and E.y - h.position.y >= 0.05:
			var n := m + d * 0.4
			var h2: Dictionary = w.ray(n + Vector3.UP * 0.7, n + Vector3.DOWN * 1.4)
			if not h2.is_empty() and absf(h2.position.y - h.position.y) < 0.04:
				return [x, h.position, top]
		top = maxf(top, h.position.y)
	return []


## A jump over what E is the top of, highest over the middle of it, if it is low and narrow and there is ground on both sides.
func _over(g: int, E: Vector3, d: Vector3) -> void:
	if int(_overs.get(g, 0)) >= 24:
		return
	var a := _past(E, -d)
	if a.is_empty():
		return
	var b := _past(E, d)
	if b.is_empty():
		return
	var top: float = maxf(a[2], b[2])
	var from_y: float = a[1].y
	var wide: float = a[0] + b[0]
	var dy: float = b[1].y - from_y
	if top - from_y < 0.05 or top - from_y > OVER_H or wide > OVER_W or dy > 0.12 or dy < -0.7:
		return
	var half := wide * 0.5 + 0.4
	# the jump that has the board 14 cm over the top of it all the way across
	var jump := jump_over(top - from_y + 0.14, half / V)
	if jump * jump / (2.0 * G) > 0.84:
		return
	var h := jump * jump / (2.0 * G) - 0.14
	var M := E + d * ((float(b[0]) - float(a[0])) * 0.5)
	M.y = top
	var up_t := 0.5 * SkaterSim.jump_of(jump).y
	var take := V * up_t
	var q0 := M - d * take
	var q: Dictionary = w.ray(Vector3(q0.x, from_y + 0.5, q0.z), Vector3(q0.x, from_y - 0.5, q0.z))
	if q.is_empty() or q.normal.y < 0.95 or absf(q.position.y - from_y) > 0.12:
		return
	var down := V * (flight(jump, dy) - up_t)
	for more: float in [0.0, 1.2]:
		var l0 := M + d * (down + more)
		var l: Dictionary = w.ray(Vector3(l0.x, from_y + dy + 0.5, l0.z), Vector3(l0.x, from_y + dy - 0.5, l0.z))
		if l.is_empty() or l.normal.y < 0.9:
			return
	var end := M + d * down
	end.y = from_y + dy
	for u: float in [0.25, 0.95]:
		var v := Vector3.UP * u
		var high := Vector3(M.x, from_y + h + 0.14, M.z)
		if not (w.clear(q.position + v, high + v) and w.clear(high + v, end + v)):
			return
	var rw := runway(q.position, d, 9.0)
	if rw[0] < 2.5:
		return
	_add({"how": "over", "group": g, "poly": -1, "s": 0.0, "at": M, "d": d, "take": take, "run": rw[0], "gate": rw[1], "h": h - 0.02, "out": -d, "yaw": 0.0, "kind": kinds.get(g, ""), "from": q.position, "wide": wide})
	_overs[g] = int(_overs.get(g, 0)) + 1


# ---- gaps -------------------------------------------------------------------------------------

func _gap(i: int, g: Dictionary) -> void:
	if not g.has("from_box"):
		_gap_from_group(i, g)
		return
	var fb: Array = g.from_box
	var to := _target(g)
	if to.is_empty():
		return
	var made := 0
	for k in 60:
		if made >= 14:
			break
		var p := Vector3(_rng.randf_range(fb[0][0], fb[1][0]), fb[1][1], _rng.randf_range(fb[0][2], fb[1][2]))
		var h: Dictionary = w.ray(p, Vector3(p.x, fb[0][1] - 0.4, p.z))
		if h.is_empty() or h.normal.y < 0.85:
			continue
		var tg: Vector3 = to[_rng.randi() % to.size()]
		var d := flat(tg - h.position)
		# mostly square to the box's nearer face
		if _rng.randf() < 0.7:
			d = Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z))
		var q: Vector3 = h.position
		var x := 0.0
		var lip := Vector3.ZERO
		while x < 8.0:
			x += 0.1
			var m: Vector3 = h.position + d * x
			m.y = q.y
			var hh := ground(m, 0.4, 0.12)
			if hh.is_empty() or hh.normal.y < 0.6:
				lip = q
				break
			if hh.position.x < fb[0][0] or hh.position.x > fb[1][0] or hh.position.z < fb[0][2] or hh.position.z > fb[1][2]:
				lip = q
				break
			q = hh.position
		if lip == Vector3.ZERO:
			continue
		var rw := runway(lip - d * 0.3 + Vector3.UP * 0.05, d, 9.0)
		if rw[0] < 2.5:
			continue
		_add({"how": "gap", "group": 10000 + i, "poly": -1, "s": 0.0, "at": lip, "d": d, "take": 0.3, "run": rw[0], "gate": rw[1], "h": 0.0, "out": -d, "yaw": 0.0, "kind": "gap", "from": lip, "to": tg, "gap": i})
		made += 1


func _target(g: Dictionary) -> Array:
	var out: Array = []
	if g.has("to_box"):
		var tb: Array = g.to_box
		for k in 12:
			out.append(Vector3(_rng.randf_range(tb[0][0], tb[1][0]), tb[0][1], _rng.randf_range(tb[0][2], tb[1][2])))
	elif int(g.get("to_group", 0)) != 0:
		out = _points_of(int(g.to_group))
	return out


func _points_of(group: int) -> Array:
	var out: Array = []
	for p: EdgeSet.Poly in w.edges.polys:
		if p.group == group:
			for k in 4:
				out.append(w.edges.at(p.id, p.length * (k + 0.5) / 4.0)[0])
	var ids := {}
	for o in w.objects.size():
		if int(w.objects[o].group) == group:
			ids[o] = true
	if not ids.is_empty():
		var k := 0
		for t in w.tri_obj.size():
			if ids.has(w.tri_obj[t]):
				k += 1
				if k % 97 == 1 and out.size() < 40:
					out.append(w.tris[t * 3])
	return out


## Off one obstacle to another: its own ways up that head for the other one.
func _gap_from_group(i: int, g: Dictionary) -> void:
	var to := _target(g)
	if to.is_empty():
		return
	var mid := Vector3.ZERO
	for t: Vector3 in to:
		mid += t
	mid /= to.size()
	var from := int(g.get("from_group", 0))
	var made := 0
	for e: Dictionary in entries.duplicate():
		if e.group != from or not (e.how in ["lip", "up", "grind", "pad"]):
			continue
		if flat(mid - e.at).dot(e.d) < (0.75 if e.how in ["lip", "up"] else 0.2):
			continue
		var c: Dictionary = e.duplicate()
		c.group = 10000 + i
		c.gap = i
		c.over = true
		c.base_group = from
		c.r = e.d.cross(Vector3.UP)
		entries.append(c)
		made += 1
		if made >= 30:
			break


# ---- choosing ---------------------------------------------------------------------------------

## The way to go from p for somebody heading along f: where there is most room to roll, rather ahead than behind.
func roomy(p: Vector3, f: Vector3, far := 14.0) -> Vector3:
	var best := f
	var bw := -1.0
	for k in 16:
		var d := f.rotated(Vector3.UP, TAU * k / 16.0)
		var room := far
		for h: float in [0.35, 0.95]:
			var a := p + Vector3.UP * h
			var q: Dictionary = w.ray(a, a + d * far)
			if not q.is_empty():
				room = minf(room, a.distance_to(q.position))
		# ground to roll on
		var rw := runway(p, -d, minf(room, 7.0), 0.5)
		room = minf(room, float(rw[0]) + (far - 7.0 if rw[0] >= minf(room, 7.0) - 0.5 else 0.0))
		var wt := room * (1.0 + 0.45 * d.dot(f))
		if wt > bw:
			bw = wt
			best = d
	return best


## Can this skater get on the straight line to it, roughly?
## (up_y: how flat the ground is where they are; on a slope nobody can push)
func fits(e: Dictionary, p: Vector3, f: Vector3, sp: float, up_y := 1.0) -> bool:
	var rel: Vector3 = e.at - p
	var D: float = rel.x * e.d.x + rel.z * e.d.z
	var lat: float = rel.x * e.r.x + rel.z * e.r.z
	var need: float = float(e.take) + (sp * 0.45 + 0.4 if e.how in ["grind", "pad", "gap", "wall", "over"] else 0.3)
	var left: float = D - need
	if left < 0.0 or left > 24.0:
		return false
	if absf(lat) > left * 0.75 + 0.2:
		return false
	var dy: float = p.y - e.from.y
	if dy < -2.4 or dy > 3.4:
		return false
	# what he has or can push up to on the way (on a slope nobody can push), and the drop before it, has to carry
	# him there (and to the top)
	var vv := sp * sp
	if up_y > 0.965:
		vv = maxf(vv, minf(7.2 * 7.2, vv + 2.4 * left))
	var v2 := vv + 2.0 * G * dy
	if dy < -0.3 and v2 < (4.0 if e.how in ["lip", "up"] else 16.0):
		return false
	if e.how == "lip" or e.how == "up":
		if v2 < 2.0 * G * float(e.h) * 1.12:
			return false
	var a := rad_to_deg(f.angle_to(e.d))
	if a > 35.0 + minf(70.0, left * 9.0):
		return false
	# straight on: enough run-up is not needed when the skater is already on the line
	var far: float = float(e.take) + float(e.run) + 0.5
	var gate: Vector3 = e.gate
	if D <= far:
		# alongside the run-up: where the line would be joined
		gate = e.from - e.d * maxf(left * 0.5, 0.0)
		gate.y = e.from.y if absf(dy) < 0.3 else p.y
	if not w.clear(p + Vector3.UP * 0.95, gate + Vector3.UP * 0.95):
		return false
	if absf(dy) < 0.8 and not w.clear(p + Vector3.UP * 0.4, gate + Vector3.UP * 0.4):
		return false
	if strict >= 1.0 or _rng.randf() < strict:
		return rollable(p, gate, vv)
	return true


var strict := 0.75                               # how often the way to it has to be ground that can be rolled on


## Ground all the way from p to q that a board can be rolled over, with the speed (squared) there is?
func rollable(p: Vector3, q: Vector3, vv: float) -> bool:
	var d := flat(q - p)
	var L := Vector2(q.x - p.x, q.z - p.z).length()
	var at := p
	var x := 0.0
	while x + 0.6 < L:
		x += 0.6
		var n := Vector3(p.x + d.x * x, at.y, p.z + d.z * x)
		var h := ground(n, 0.55, 0.6)
		if h.is_empty() or h.normal.y < 0.72 or absf(h.position.y - at.y) > 0.16 + 0.6 * sqrt(maxf(0.0, 1.0 - h.normal.y * h.normal.y)) / maxf(h.normal.y, 0.3):
			return false
		if vv + 2.0 * G * (p.y - h.position.y) < 1.5:
			return false
		for b: float in [0.28, 1.0]:
			var u := Vector3.UP * b
			if not w.clear(at + u, h.position + u):
				return false
		at = h.position
	return absf(at.y - q.y) < 0.8


## Entries this skater could go for now, at most n, tried in random order.
func reachable(p: Vector3, f: Vector3, sp: float, rng: RandomNumberGenerator, n := 10, looks := 220, up_y := 1.0) -> Array:
	var pool := PackedInt32Array()
	var cx := floori(p.x / CELL)
	var cz := floori(p.z / CELL)
	for x in range(cx - 3, cx + 4):
		for z in range(cz - 3, cz + 4):
			var key := Vector2i(x, z)
			if _grid.has(key):
				pool.append_array(_grid[key])
	var out: Array = []
	if pool.is_empty():
		return out
	for k in looks:
		var e: Dictionary = entries[pool[rng.randi() % pool.size()]]
		if fits(e, p, f, sp, up_y):
			out.append(e)
			if out.size() >= n:
				break
	return out
