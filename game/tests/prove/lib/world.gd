extends RefCounted
## The level as the proving programs see it: every collision triangle with the object it belongs to, every
## grind edge, and questions that do not go through the code under test (own rays, own masks).
##
## Layer 1 is what the game has: the same triangles, two-sided, with "surf" and "group".
## Layer 2 holds the same triangles one-sided, so that a ray on mask 2 only meets a face from behind.
## Faces of the level are wound outwards ((b-a)x(c-a) points to the open side), so a point whose nearest
## face in a direction is seen from behind is inside something or under the ground.

const EPS := 0.002

var node: Node3D
var edges := EdgeSet.new()
var meta := {}
var tris := PackedVector3Array()        # three points per triangle
var tri_obj := PackedInt32Array()
var objects: Array = []                 # {name, zone, surf, group}
var chunks: Array = []                  # {start, count, surf, group}
var space: PhysicsDirectSpaceState3D
var lo := Vector3.ZERO
var hi := Vector3.ZERO
var key := ""                           # changes when the level changes

var _ray := PhysicsRayQueryParameters3D.new()
var _back := PhysicsRayQueryParameters3D.new()
var _shape := PhysicsShapeQueryParameters3D.new()
var _spheres := {}
var _cap := CapsuleShape3D.new()
var _box := BoxShape3D.new()
var extra: Array = []                   # ground outside the areas of meta that can be rolled to and is closed off: part of the place
var open_extra: Array = []              # the same, but it goes on for ever: not part of it
var _polys: Array = []                  # play area polygons
var _gx := 0.0                          # a grid over the place: how far the next cell of `extra` is
var _gz := 0.0
var _gw := 0
var _gh := 0
var _gd := PackedFloat32Array()
var _rolled := {}                       # cell -> heights of the ground that can be rolled to there
const CELL := 0.5
const CLOSED := 8.0                     # what can be rolled to further than this from every area is another place


func _init() -> void:
	_ray.collision_mask = 1
	_ray.hit_back_faces = true
	_ray.hit_from_inside = false
	_back.collision_mask = 2
	_back.hit_back_faces = false
	_back.hit_from_inside = false
	_shape.collision_mask = 1
	_shape.margin = 0.0


# ---- reading --------------------------------------------------------------------------------

## Reads col.bin, col.json, edges.json and meta.json from a folder, exactly as game/src/level/level.gd does.
func load_dir(parent: Node, dir: String) -> void:
	if not dir.ends_with("/"):
		dir += "/"
	var col: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "col.json"))
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "meta.json"))
	tris = FileAccess.get_file_as_bytes(dir + "col.bin").to_vector3_array()
	tri_obj.resize(tris.size() / 3)
	tri_obj.fill(-1)
	for o in col.objects:
		var id := objects.size()
		objects.append({"name": o.name, "zone": o.zone, "surf": o.surf, "group": int(o.group)})
		for r in o.ranges:
			for k in range(int(r[0]), int(r[0]) + int(r[1])):
				tri_obj[k] = id
	for c in col.chunks:
		chunks.append({"start": int(c.start), "count": int(c.count), "surf": String(c.surf), "group": int(c.group)})
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "edges.json"))
	for e in list:
		var pts := PackedVector3Array()
		for p in e.pts:
			pts.append(_v3(p))
		var poly := edges.add_polyline(pts, e.kind, e.surf, _v3(e.out), _v3(e.up), e.width, e.closed, e.name, int(e.group))
		poly.set_meta("zone", e.zone)
		if e.has("outs"):
			var outs := PackedVector3Array()
			for o in e.outs:
				outs.append(_v3(o))
			poly.set_meta("outs", outs)
	edges.build()
	key = (FileAccess.get_md5(dir + "col.bin") + FileAccess.get_md5(dir + "edges.json") + FileAccess.get_md5(dir + "meta.json")).md5_text().substr(0, 10)
	_bodies(parent)


## A made-up level, for testing the checkers. `parts`: [{name, zone, surf, group, tris}]; edges as dictionaries
## like in edges.json but with real vectors.
func load_parts(parent: Node, parts: Array, edge_list: Array, m := {}) -> void:
	for p in parts:
		var id := objects.size()
		objects.append({"name": p.name, "zone": p.get("zone", "lot"), "surf": p.surf, "group": int(p.get("group", 0))})
		var t: PackedVector3Array = p.tris
		chunks.append({"start": tris.size() / 3, "count": t.size() / 3, "surf": p.surf, "group": int(p.get("group", 0))})
		tris.append_array(t)
		for k in t.size() / 3:
			tri_obj.append(id)
	for e in edge_list:
		var poly := edges.add_polyline(e.pts, e.kind, e.surf, e.out, e.get("up", Vector3.UP), e.get("width", 0.0), e.get("closed", false), e.get("name", ""), int(e.get("group", 0)))
		poly.set_meta("zone", "lot")
		if e.has("outs"):
			poly.set_meta("outs", e.outs)
	edges.build()
	meta = m
	key = "made"
	_bodies(parent)


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _bodies(parent: Node) -> void:
	node = Node3D.new()
	parent.add_child(node)
	for c in chunks:
		var f := tris.slice(int(c.start) * 3, (int(c.start) + int(c.count)) * 3)
		for layer in [1, 2]:
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = layer == 1
			sh.set_faces(f)
			var cs := CollisionShape3D.new()
			cs.shape = sh
			var b := StaticBody3D.new()
			b.collision_layer = layer
			b.collision_mask = 0
			b.set_meta("surf", c.surf)
			b.set_meta("group", c.group)
			b.set_meta("start", c.start)
			b.set_meta("count", c.count)
			b.add_child(cs)
			node.add_child(b)
	lo = Vector3.INF
	hi = -Vector3.INF
	for p in tris:
		lo = lo.min(p)
		hi = hi.max(p)
	for z in meta.get("zones", []):
		if z.get("area", []).size() > 2:
			var poly := PackedVector2Array()
			for a in z.area:
				poly.append(Vector2(a[0], a[1]))
			_polys.append(poly)


## Call after two physics frames.
func ready() -> void:
	space = node.get_world_3d().direct_space_state
	if not _polys.is_empty():
		_roll_out()


## The areas of meta leave strips and corners out. Rolls over the ground from the starts (a step of 0.6 m up, any
## drop, not into the water) and adds what it finds outside the areas, if it is closed off within 8 m of them.
func _roll_out() -> void:
	var a := Vector2.INF
	var b := -Vector2.INF
	for poly: PackedVector2Array in _polys:
		for q in poly:
			a = a.min(q)
			b = b.max(q)
	a -= Vector2.ONE * (CLOSED + 4.0)
	b += Vector2.ONE * (CLOSED + 4.0)
	_gx = a.x
	_gz = a.y
	_gw = int(ceil((b.x - a.x) / CELL))
	_gh = int(ceil((b.y - a.y) / CELL))
	var inside_ := PackedByteArray()             # 1: in an area
	inside_.resize(_gw * _gh)
	for poly: PackedVector2Array in _polys:
		var lo2 := Vector2.INF
		var hi2 := -Vector2.INF
		for q in poly:
			lo2 = lo2.min(q)
			hi2 = hi2.max(q)
		for iz in range(maxi(0, int((lo2.y - _gz) / CELL)), mini(_gh, int((hi2.y - _gz) / CELL) + 1)):
			for ix in range(maxi(0, int((lo2.x - _gx) / CELL)), mini(_gw, int((hi2.x - _gx) / CELL) + 1)):
				if inside_[iz * _gw + ix] == 0 and Geometry2D.is_point_in_polygon(Vector2(_gx + (ix + 0.5) * CELL, _gz + (iz + 0.5) * CELL), poly):
					inside_[iz * _gw + ix] = 1
	var far := _distance(inside_)
	var found := PackedByteArray()               # 1: rolled to, outside the areas
	found.resize(_gw * _gh)
	var seen := {}
	var todo: Array = []
	for s in meta.get("spawns", []):
		todo.append(Vector3(s.pos[0], float(s.pos[1]) + 0.3, s.pos[2]))
	# (x, z) of the cells' middles, a little off, so that no ray runs along a seam
	var queue: Array = []
	for p: Vector3 in todo:
		var ix := int((p.x - _gx) / CELL)
		var iz := int((p.z - _gz) / CELL)
		var h := ray(p, p + Vector3.DOWN * 3.0)
		if not h.is_empty():
			queue.append([ix, iz, float(h.position.y)])
			_roll(ix, iz, float(h.position.y))
	var at := 0
	while at < queue.size():
		var q: Array = queue[at]
		at += 1
		var y: float = q[2]
		var c := Vector3(_gx + (q[0] + 0.5) * CELL + 0.013, y + 0.35, _gz + (q[1] + 0.5) * CELL + 0.017)
		for k in 4:
			var ix: int = q[0] + [1, -1, 0, 0][k]
			var iz: int = q[1] + [0, 0, 1, -1][k]
			if ix < 1 or iz < 1 or ix >= _gw - 1 or iz >= _gh - 1 or far[iz * _gw + ix] > CLOSED + 2.0:
				continue
			var c2 := Vector3(_gx + (ix + 0.5) * CELL + 0.013, y + 0.35, _gz + (iz + 0.5) * CELL + 0.017)
			if not clear(c, c2):
				c2.y += 0.6
				if not clear(c, c + Vector3.UP * 0.6) or not clear(c + Vector3.UP * 0.6, c2):
					continue
			var h := ray(c2, c2 + Vector3.DOWN * 30.0)
			if h.is_empty() or in_water(h.position):
				continue
			var y2: float = h.position.y
			var key_ := Vector3i(ix, iz, int(round(y2 / 0.4)))
			if seen.has(key_):
				continue
			seen[key_] = true
			queue.append([ix, iz, y2])
			_roll(ix, iz, y2)
			if inside_[iz * _gw + ix] == 0:
				found[iz * _gw + ix] = 1
	# one piece after another: closed or not?
	var add := PackedByteArray()
	add.resize(_gw * _gh)
	extra = []
	open_extra = []
	for i in found.size():
		if found[i] != 1:
			continue
		var piece: Array = [i]
		found[i] = 2
		var k := 0
		var most := 0.0
		var lo3 := Vector2.INF
		var hi3 := -Vector2.INF
		while k < piece.size():
			var j: int = piece[k]
			k += 1
			most = maxf(most, far[j])
			var m := Vector2(_gx + (j % _gw) * CELL, _gz + (j / _gw) * CELL)
			lo3 = lo3.min(m)
			hi3 = hi3.max(m + Vector2.ONE * CELL)
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var o: int = j + dx + dz * _gw
					if o >= 0 and o < found.size() and found[o] == 1:
						found[o] = 2
						piece.append(o)
		var told := {"m2": snappedf(piece.size() * CELL * CELL, 0.1), "from": [lo3.x, lo3.y], "to": [hi3.x, hi3.y]}
		if most > CLOSED:
			open_extra.append(told)
		else:
			if float(told.m2) >= 1.0:
				extra.append(told)
			for j: int in piece:
				add[j] = 1
	_gd = _distance(add)


## The heights of all level ground that can be rolled to, one for each cell of it.
func level_heights() -> Array:
	var out: Array = []
	for k: int in _rolled:
		for y: float in _rolled[k]:
			var same := 0
			for o: int in [1, -1, _gw, -_gw]:
				for y2: float in _rolled.get(k + o, PackedFloat32Array()):
					if absf(y2 - y) < 0.06:
						same += 1
						break
			if same >= 3:
				out.append(y)
	return out


func _roll(ix: int, iz: int, y: float) -> void:
	var k := iz * _gw + ix
	if not _rolled.has(k):
		_rolled[k] = PackedFloat32Array()
	_rolled[k].append(y)


## How far above ground that can be rolled to (the highest at or under p, up to a metre to the side); INF: none near.
func above_the_ground(p: Vector3) -> float:
	var ix := int(floor((p.x - _gx) / CELL))
	var iz := int(floor((p.z - _gz) / CELL))
	var best := -INF
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			for y: float in _rolled.get((iz + dz) * _gw + ix + dx, PackedFloat32Array()):
				if y <= p.y + 0.3:
					best = maxf(best, y)
	return p.y - best if best > -INF else INF


## Distance (m, over cells) to the next cell that is set.
func _distance(m: PackedByteArray) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(m.size())
	for i in m.size():
		d[i] = 0.0 if m[i] != 0 else 1e6
	for pass_ in 2:
		for n in m.size():
			var i := n if pass_ == 0 else m.size() - 1 - n
			if d[i] == 0.0:
				continue
			var s := 1 if pass_ == 0 else -1
			var x := i % _gw
			var best := d[i]
			if x - s >= 0 and x - s < _gw:
				best = minf(best, d[i - s] + CELL)
			var r := i - s * _gw
			if r >= 0 and r < m.size():
				best = minf(best, d[r] + CELL)
				if x - 1 >= 0:
					best = minf(best, d[r - 1] + CELL * 1.4142)
				if x + 1 < _gw:
					best = minf(best, d[r + 1] + CELL * 1.4142)
			d[i] = best
	return d


func free_node() -> void:
	node.queue_free()


# ---- questions --------------------------------------------------------------------------------

## First thing between a and b ({} if nothing), whatever side it is seen from.
func ray(a: Vector3, b: Vector3) -> Dictionary:
	_ray.from = a
	_ray.to = b
	return space.intersect_ray(_ray)


func clear(a: Vector3, b: Vector3) -> bool:
	_ray.from = a
	_ray.to = b
	return space.intersect_ray(_ray).is_empty()


## Distance to the first face met from p going along d when that face is seen from behind, else -1.
func behind_at(p: Vector3, d: Vector3, dist := 60.0) -> float:
	_back.from = p
	_back.to = p + d * dist
	var b := space.intersect_ray(_back)
	if b.is_empty():
		return -1.0
	var db := p.distance_to(b.position)
	_ray.from = p
	_ray.to = p + d * maxf(db - EPS, 0.0)
	return db if space.intersect_ray(_ray).is_empty() else -1.0


func seen_from_behind(p: Vector3, d: Vector3, dist := 60.0) -> bool:
	return behind_at(p, d, dist) >= 0.0


# a little off the axes, so that a ray does not run along a seam of the mesh
const DIRS := [Vector3(0.0113, 0.99991, 0.0071), Vector3(0.0097, -0.99992, -0.0083), Vector3(0.9962, 0.02, 0.0848), Vector3(-0.9971, 0.013, 0.0749), Vector3(0.0611, 0.017, 0.998), Vector3(-0.0523, 0.011, -0.9986)]


## Inside something solid, or under the ground. A face seen from behind is a vote. A sheet seen from behind less
## than 1.4 m overhead is enough: nobody fits under it. Higher up it may be a roof made of one sheet: then what is
## below must be missing or seen from behind as well, or two sides. With nothing seen from behind overhead it
## takes three votes from close by (one-sheet windows are seen from behind from within a room).
func inside(p: Vector3) -> bool:
	var d_up := behind_at(p, DIRS[0])
	var v_down := behind_at(p, DIRS[1]) >= 0.0
	if d_up >= 0.0:
		if d_up < 1.4 or v_down or void_below(p):
			return true
		var sides := 0
		for i in range(2, 6):
			sides += int(behind_at(p, DIRS[i]) >= 0.0)
		return sides >= 2
	var votes := int(v_down)
	for i in range(2, 6):
		votes += int(behind_at(p, DIRS[i], 4.0) >= 0.0)
	return votes >= 3


## No level left below. `u` is the board's normal: on a steep sheet the side ridden on counts, not the one behind it.
func below_world(p: Vector3, u := Vector3.UP) -> bool:
	return p.y < lo.y - 0.3 or void_below(p + u * 0.3)


## Nothing at all under this point (three rays a few millimetres apart: one alone can slip through a seam).
func void_below(p: Vector3) -> bool:
	for o: Vector3 in [Vector3(0.0031, 0, 0.0047), Vector3(-0.0043, 0, 0.0029), Vector3(0.0013, 0, -0.0053)]:
		if not clear(p + o, p + o + Vector3(0.11, -80, 0.07)):
			return false
	return true


## Ground within `deep` under p along -u on two opposite sides of it, 4 mm away: p is over a seam, not past an edge.
func ground_near(p: Vector3, u: Vector3, deep := 0.03) -> bool:
	var a := u.cross(Vector3(0.31, 0.21, 0.93)).normalized() * 0.004
	var b := u.cross(a)
	for o: Vector3 in [a, b, (a + b) * 0.7, (a - b) * 0.7]:
		if not clear(p + o + u * 0.2, p + o - u * deep) and not clear(p - o + u * 0.2, p - o - u * deep):
			return true
	return false


## Looks down every `step` metres all over the play area: {n columns, empty those with nothing in them, at some of them}.
func columns(step := 0.25) -> Dictionary:
	var r := {"n": 0, "empty": 0, "at": []}
	var z := lo.z + step * 0.37
	while z < hi.z:
		var x := lo.x + step * 0.41
		while x < hi.x:
			var p := Vector3(x, hi.y + 1.0, z)
			if in_play(p, 0.0):
				r.n += 1
				if void_below(p):
					r.empty += 1
					if r.at.size() < 12:
						r.at.append(Vector3(x, 0, z))
			x += step
		z += step
	return r


func sphere(r: float) -> SphereShape3D:
	if not _spheres.has(r):
		var s := SphereShape3D.new()
		s.radius = r
		_spheres[r] = s
	return _spheres[r]


## Does a ball overlap anything?
func touches(c: Vector3, r: float) -> bool:
	_shape.shape = sphere(r)
	_shape.transform = Transform3D(Basis.IDENTITY, c)
	_shape.motion = Vector3.ZERO
	return not space.get_rest_info(_shape).is_empty()


func touches_capsule(a: Vector3, b: Vector3, r: float) -> bool:
	return not _capsule_rest(a, b, r).is_empty()


func _capsule_rest(a: Vector3, b: Vector3, r: float) -> Dictionary:
	var d := b - a
	var L := d.length()
	_cap.radius = r
	_cap.height = L + 2.0 * r
	var y := d / maxf(L, 1e-6)
	_shape.shape = _cap
	_shape.transform = Transform3D(Basis.IDENTITY if y.y > 0.9999 else Basis(Quaternion(Vector3.UP, y)), (a + b) * 0.5)
	_shape.motion = Vector3.ZERO
	return space.get_rest_info(_shape)


## What a board-shaped box (size) at c with axes b meets when it moves by m: {} or {point, normal, collider}.
func box_meets(size: Vector3, b: Basis, c: Vector3, m: Vector3) -> Dictionary:
	_box.size = size
	_shape.shape = _box
	_shape.transform = Transform3D(b, c)
	_shape.motion = Vector3.ZERO
	var r: Dictionary = space.get_rest_info(_shape)
	if r.is_empty() and m.length_squared() > 1e-10:
		_shape.motion = m
		var f := space.cast_motion(_shape)
		_shape.motion = Vector3.ZERO
		if not f.is_empty() and f[0] < 1.0:
			for k: float in [0.0, 0.004, 0.012]:
				_shape.transform = Transform3D(b, c + m * f[1] + m.normalized() * k)
				r = space.get_rest_info(_shape)
				if not r.is_empty():
					break
	return r


## Nearest surface point of anything the ball overlaps: {} or {point, normal, collider}.
func rest(c: Vector3, r: float) -> Dictionary:
	_shape.shape = sphere(r)
	_shape.transform = Transform3D(Basis.IDENTITY, c)
	_shape.motion = Vector3.ZERO
	var d := space.get_rest_info(_shape)
	if d.is_empty():
		return {}
	return {"point": d.point, "normal": d.normal, "collider": instance_from_id(d.collider_id)}


## How far a ball gets along a motion (fraction, 1 = all the way).
func sweep(c: Vector3, motion: Vector3, r: float) -> float:
	_shape.shape = sphere(r)
	_shape.transform = Transform3D(Basis.IDENTITY, c)
	_shape.motion = motion
	var f := space.cast_motion(_shape)
	return 1.0 if f.is_empty() else f[0]


## Room for a standing skater with the wheels at p?
func room(p: Vector3, up := Vector3.UP, low := false) -> bool:
	if touches(p + up * 0.17, 0.11) or touches(p + up * 0.80, 0.20):
		return false
	if not low and touches(p + up * 1.25, 0.17):
		return false
	# legs and back: nobody stands where they overlap something
	if touches_capsule(p + up * 0.27, p + up * (0.85 if low else 1.25), 0.11):
		return false
	# a ball whose middle is exactly on a face touches nothing: look across as well
	var a := up.cross(Vector3(0.31, 0.21, 0.93)).normalized() * 0.2
	var b := up.cross(a)
	for h: float in [0.17, 0.80]:
		var c := p + up * h
		if not (clear(c - a, c + a) and clear(c - b, c + b)):
			return false
	return clear(p + up * 0.17, p + up * (0.95 if low else 1.4))


## Is somebody who stands there inside nothing? (room() for starts asks for 20 cm to both sides of the feet as well;
## who has got up 17 cm beside a kerb stands there all right)
func stands(p: Vector3, up := Vector3.UP) -> bool:
	if touches(p + up * 0.17, 0.11) or touches(p + up * 0.80, 0.20) or touches_capsule(p + up * 0.27, p + up * 0.85, 0.11):
		return false
	var a := up.cross(Vector3(0.31, 0.21, 0.93)).normalized() * 0.1
	var b := up.cross(a)
	for h: float in [0.17, 0.80]:
		var c := p + up * h
		if not (clear(c - a, c + a) and clear(c - b, c + b)):
			return false
	return clear(p + up * 0.17, p + up * 0.95)


## And for the whole board, pointing along f?
func room_board(p: Vector3, up: Vector3, f: Vector3) -> bool:
	var c := p + up * 0.165
	for s: float in [1.0, -1.0]:
		var q := c + f * (0.22 * s)
		if not clear(c, q + f * (0.11 * s)) or touches(q, 0.10):
			return false
	# (the nose has come the way the tail is going: what is in the way of it there cannot be beside the tail)
	return sweep(c - f * 0.22, f * 0.44, 0.10) >= 1.0


func in_play(p: Vector3, slack := 3.0) -> bool:
	if _polys.is_empty():
		return true
	var q := Vector2(p.x, p.z)
	for poly: PackedVector2Array in _polys:
		# (the engine's answer is wrong at single points in the middle of a polygon: before somebody is out, it is asked once more)
		if Geometry2D.is_point_in_polygon(q, poly) or within(q, poly):
			return true
	if not _gd.is_empty():
		var ix := int(floor((p.x - _gx) / CELL))
		var iz := int(floor((p.z - _gz) / CELL))
		if ix >= 0 and iz >= 0 and ix < _gw and iz < _gh and _gd[iz * _gw + ix] <= maxf(slack, 0.0):
			return true
	if slack <= 0.0:
		return false
	for poly: PackedVector2Array in _polys:
		for i in poly.size():
			var c := Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()])
			if c.distance_to(q) < slack:
				return true
	return false


## Even and odd: how many sides a line from q along x crosses.
static func within(q: Vector2, poly: PackedVector2Array) -> bool:
	var odd := false
	var b := poly[poly.size() - 1]
	for a: Vector2 in poly:
		if (a.y > q.y) != (b.y > q.y) and q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x:
			odd = not odd
		b = a
	return odd


## What the game tells a skater of the place, as session.gd does: the water, and what kind of thing each obstacle is.
func tell(sim: SkaterSim) -> void:
	sim.water = meta.get("water", [])
	if "kinds" in sim:
		var k := {}
		for g in meta.get("groups", {}):
			k[int(g)] = String(meta.groups[g].get("kind", ""))
		sim.set("kinds", k)


## In the water (below its surface)?
func in_water(p: Vector3) -> bool:
	for q in meta.get("water", []):
		if p.y < float(q.level) and p.x > float(q.min[0]) and p.x < float(q.max[0]) and p.z > float(q.min[1]) and p.z < float(q.max[1]):
			return true
	return false


func over_water(p: Vector3) -> bool:
	for q in meta.get("water", []):
		if p.x > float(q.min[0]) and p.x < float(q.max[0]) and p.z > float(q.min[1]) and p.z < float(q.max[1]):
			return true
	return false


# ---- names --------------------------------------------------------------------------------

## Object a ray result belongs to: nearest triangle of the body that was hit.
func who(hit: Dictionary) -> String:
	var id := who_id(hit)
	return "?" if id < 0 else label(id)


func who_id(hit: Dictionary) -> int:
	if hit.is_empty() or hit.get("collider") == null:
		return -1
	var p: Vector3 = hit.get("position", hit.get("point", Vector3.ZERO))
	var b: Object = hit.collider
	var s := int(b.get_meta("start", 0))
	var n := int(b.get_meta("count", 0))
	var best := 1e9
	var id := -1
	for k in range(s, s + n):
		var d := tri_dist2(p, tris[k * 3], tris[k * 3 + 1], tris[k * 3 + 2])
		if d < best:
			best = d
			id = k
	return tri_obj[id] if id >= 0 else -1


func label(obj: int) -> String:
	var o: Dictionary = objects[obj]
	return "%s/%s" % [o.zone, o.name]


## What it is for a person: number and name of the obstacle it is part of, or what it is called in the file.
func thing(obj: int) -> String:
	var g := str(objects[obj].group)
	var names: Dictionary = meta.get("groups", {})
	return "%s %s" % [g, names[g].name] if names.has(g) else label(obj)


static func tri_dist2(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var mn := a.min(b).min(c)
	var mx := a.max(b).max(c)
	var q := p.clamp(mn, mx)
	var d0 := p.distance_squared_to(q)
	if d0 > 0.04:
		return d0 + 1.0
	var r := Geometry3D.get_closest_point_to_segment(p, a, b)
	var best := p.distance_squared_to(r)
	r = Geometry3D.get_closest_point_to_segment(p, b, c)
	best = minf(best, p.distance_squared_to(r))
	r = Geometry3D.get_closest_point_to_segment(p, c, a)
	best = minf(best, p.distance_squared_to(r))
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-16:
		n = n.normalized()
		var h := (p - a).dot(n)
		var f := p - n * h
		if (b - a).cross(f - a).dot(n) >= 0.0 and (c - b).cross(f - b).dot(n) >= 0.0 and (a - c).cross(f - c).dot(n) >= 0.0:
			best = minf(best, h * h)
	return best


# ---- patches --------------------------------------------------------------------------------

## Every triangle put into patches of about `cell` x `cell` metres by object, facing and place. Big triangles
## are cut up first. Outside the play area patches are `far` metres across. Each patch: {o object, p target
## point, n normal, a area, v a mesh corner of the target triangle, e the middle of one of its sides, d the
## direction of that side, t triangle, k number of triangles}. Every triangle is in at least one patch.
func patches(cell := 1.0, far := 4.0) -> Array:
	var ids := {}
	var area := PackedFloat64Array()
	var sum := PackedVector3Array()
	var count := PackedInt32Array()
	var sub_patch := PackedInt32Array()
	var sub_tri := PackedInt32Array()
	var sub_c := PackedVector3Array()
	var n_tri := tris.size() / 3
	for k in n_tri:
		var a := tris[k * 3]
		var b := tris[k * 3 + 1]
		var c := tris[k * 3 + 2]
		var nn := (b - a).cross(c - a)
		var len2 := nn.length()
		if len2 < 1e-12:
			continue
		var n := nn / len2
		var obj := tri_obj[k]
		var longest := maxf(a.distance_squared_to(b), maxf(b.distance_squared_to(c), c.distance_squared_to(a)))
		var sz := cell
		if longest > 2.0 * cell * cell:
			var m := (a + b + c) / 3.0
			if far > cell and not (in_play(m) or in_play(a, 0.0) or in_play(b, 0.0) or in_play(c, 0.0)):
				sz = far
		elif far > cell and objects[obj].zone == "bounds" and not in_play(a):
			sz = far
		var qn := (n * 2.0).round()
		var base := (obj << 9) | ((int(qn.x) + 2) << 6) | ((int(qn.y) + 2) << 3) | (int(qn.z) + 2)
		base = (base << 1) | int(sz > cell)
		var lim := 2.0 * sz * sz
		if longest <= lim:
			_put(ids, area, sum, count, sub_patch, sub_tri, sub_c, base, (a + b + c) / 3.0, len2 * 0.5, k, sz)
			continue
		var stack: Array = [[a, b, c]]
		while not stack.is_empty():
			var q: Array = stack.pop_back()
			var x: Vector3 = q[0]
			var y: Vector3 = q[1]
			var z: Vector3 = q[2]
			var l0 := x.distance_squared_to(y)
			var l1 := y.distance_squared_to(z)
			var l2 := z.distance_squared_to(x)
			if maxf(l0, maxf(l1, l2)) <= lim:
				_put(ids, area, sum, count, sub_patch, sub_tri, sub_c, base, (x + y + z) / 3.0, (y - x).cross(z - x).length() * 0.5, k, sz)
			elif l0 >= l1 and l0 >= l2:
				var m := (x + y) * 0.5
				stack.append([x, m, z])
				stack.append([m, y, z])
			elif l1 >= l2:
				var m := (y + z) * 0.5
				stack.append([x, y, m])
				stack.append([x, m, z])
			else:
				var m := (z + x) * 0.5
				stack.append([x, y, m])
				stack.append([m, y, z])
	# the target of each patch is the piece nearest its middle
	var np := area.size()
	var best := PackedFloat32Array()
	best.resize(np)
	best.fill(1e9)
	var pick := PackedInt32Array()
	pick.resize(np)
	for s in sub_patch.size():
		var i := sub_patch[s]
		var d := sub_c[s].distance_squared_to(sum[i] / area[i])
		if d < best[i]:
			best[i] = d
			pick[i] = s
	var out: Array = []
	out.resize(np)
	for i in np:
		var s := pick[i]
		var k := sub_tri[s]
		var a := tris[k * 3]
		var b := tris[k * 3 + 1]
		var c := tris[k * 3 + 2]
		var p := sub_c[s]
		# nearest corner and nearest side of the triangle, for hitting seams exactly
		var v := a
		for q: Vector3 in [b, c]:
			if q.distance_squared_to(p) < v.distance_squared_to(p):
				v = q
		var e := a
		var dir := b - a
		var ed := 1e9
		for s2: Array in [[a, b], [b, c], [c, a]]:
			var q := Geometry3D.get_closest_point_to_segment(p, s2[0], s2[1])
			if q.distance_squared_to(p) < ed:
				ed = q.distance_squared_to(p)
				e = q
				dir = s2[1] - s2[0]
		# of a big triangle the corner and the side can be far from this patch: those belong to other patches
		if v.distance_squared_to(p) > 2.25 * cell * cell:
			v = p
		if e.distance_squared_to(p) > 2.25 * cell * cell:
			e = p
		out[i] = {"i": i, "o": tri_obj[k], "p": p, "n": (b - a).cross(c - a).normalized(), "a": area[i], "v": v, "e": e, "d": dir.normalized(), "t": k, "k": count[i]}
	return out


## Places along every open border of the mesh (sides that only one triangle has, after joining corners within
## 0.1 mm): that is where a crack or a hole would be. About one per metre and object. {o, p point on the
## border, n normal of the face, out direction in the face that leads off it, d along the border, i}
func borders(cell := 1.0) -> Array:
	var vid := {}
	var ids := PackedInt32Array()
	ids.resize(tris.size())
	for k in tris.size():
		var q := (tris[k] * 10000.0).round()
		var key_ := Vector3i(q)
		var id: int = vid.get(key_, -1)
		if id < 0:
			id = vid.size()
			vid[key_] = id
		ids[k] = id
	vid.clear()
	var count := {}
	for k in tris.size() / 3:
		for j in 3:
			var a := ids[k * 3 + j]
			var b := ids[k * 3 + (j + 1) % 3]
			var e := (mini(a, b) << 32) | maxi(a, b)
			count[e] = int(count.get(e, 0)) + 1
	var out: Array = []
	var have := {}
	for k in tris.size() / 3:
		for j in 3:
			var a := ids[k * 3 + j]
			var b := ids[k * 3 + (j + 1) % 3]
			if count[(mini(a, b) << 32) | maxi(a, b)] != 1:
				continue
			var pa := tris[k * 3 + j]
			var pb := tris[k * 3 + (j + 1) % 3]
			var pc := tris[k * 3 + (j + 2) % 3]
			var len := pa.distance_to(pb)
			if len < 0.004:
				continue
			var n := (pb - pa).cross(pc - pa).normalized()
			if n == Vector3.ZERO:
				continue
			var d := (pb - pa) / len
			var o := d.cross(n)
			var steps := maxi(1, int(round(len / cell)))
			for m in steps:
				var p := pa + d * (len * (m + 0.5) / steps)
				var g := Vector3i((p / cell).floor())
				var dq := Vector3i((o * 1.4).round())
				var hk := [tri_obj[k], g, dq]
				if have.has(hk):
					continue
				have[hk] = true
				if not in_play(p):
					continue
				out.append({"i": out.size(), "o": tri_obj[k], "p": p, "n": n, "out": o, "d": d, "t": k})
	return out


## The seams of everything that can be rolled on: where two triangles meet (or a corner of one lies in the side of another) and
## the ground goes on. {i, o, p (exactly on it), d (exactly along it), n}, one every `every` metres of every side of at least `least`.
func seams(least := 0.8, every := 4.0) -> Array:
	var sides := {}
	for t in tris.size() / 3:
		var v := [tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2]]
		var n: Vector3 = (v[1] - v[0]).cross(v[2] - v[0]).normalized()
		if n.y < 0.5:
			continue
		for k in 3:
			var a: Vector3 = v[k]
			var b: Vector3 = v[(k + 1) % 3]
			if a.distance_to(b) < least:
				continue
			var key := [a, b] if a < b else [b, a]
			if not sides.has(key):
				sides[key] = [t, n, 0]
			sides[key][2] += 1
	var out: Array = []
	for key: Array in sides:
		var a: Vector3 = key[0]
		var b: Vector3 = key[1]
		var n: Vector3 = sides[key][1]
		var l := a.distance_to(b)
		var steps := maxi(1, int(l / every))
		var side := (b - a).cross(n).normalized() * 0.004
		for m in steps:
			var p := a + (b - a) * ((m + 0.5) / steps)
			if a.x == b.x:
				p.x = a.x
			if a.z == b.z:
				p.z = a.z
			if a.y == b.y:
				p.y = a.y
			# the ground goes on at the same height on both sides of it
			if clear(p + side + n * 0.05, p + side - n * 0.005) or clear(p - side + n * 0.05, p - side - n * 0.005):
				continue
			if not in_play(p):
				continue
			out.append({"i": out.size(), "o": tri_obj[int(sides[key][0])], "p": p, "d": (b - a).normalized() * (1.0 if out.size() % 2 == 0 else -1.0), "n": n})
	return out


## The low ends of the sides of banks and transitions: points on the side of a slope just outside which there is level ground
## `lo` to `hi` lower. {i, o, p (on it), n (of the slope), out (away from the slope, level), h (how much lower)}
func low_sides(lo := 0.03, hi := 0.25, every := 0.06, apart := 0.2) -> Array:
	var out: Array = []
	var have := {}
	for t in tris.size() / 3:
		var v := [tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2]]
		var n: Vector3 = (v[1] - v[0]).cross(v[2] - v[0]).normalized()
		if n.y < 0.2 or n.y > 0.985:
			continue
		for k in 3:
			var a: Vector3 = v[k]
			var b: Vector3 = v[(k + 1) % 3]
			var l := a.distance_to(b)
			if l < 0.01:
				continue
			var o := ((b - a) / l).cross(n)
			var side := Vector3(o.x, 0, o.z)
			if side.length() < 0.3:
				continue
			side = side.normalized()
			var steps := maxi(1, int(round(l / every)))
			for m in steps:
				var p := a + (b - a) * ((m + 0.5) / steps)
				var q := p + side * 0.05
				var h := ray(q + Vector3.UP * 0.03, q - Vector3.UP * (hi + 0.01))
				if h.is_empty() or h.normal.y < 0.9:
					continue
				var by: float = p.y - h.position.y
				if by < lo or by > hi or not in_play(p, 0.0):
					continue
				# (one of so many that are close to each other and look the same way)
				var key := [Vector3i((p / apart).floor()), Vector2i(roundi(side.x * 2.0), roundi(side.z * 2.0)), int(by / 0.08)]
				if have.has(key):
					continue
				have[key] = true
				out.append({"i": out.size(), "o": tri_obj[t], "p": p, "n": n, "out": side, "h": by})
	return out


func _put(ids: Dictionary, area: PackedFloat64Array, sum: PackedVector3Array, count: PackedInt32Array, sub_patch: PackedInt32Array, sub_tri: PackedInt32Array, sub_c: PackedVector3Array, base: int, c: Vector3, a: float, k: int, sz: float) -> void:
	var g := (c / sz).floor()
	var id := (base << 33) | ((int(g.x) + 1024) << 22) | ((int(g.y) + 1024) << 11) | (int(g.z) + 1024)
	var i: int = ids.get(id, -1)
	if i < 0:
		i = area.size()
		ids[id] = i
		area.append(0.0)
		sum.append(Vector3.ZERO)
		count.append(0)
	a = maxf(a, 1e-9)
	area[i] += a
	sum[i] += c * a
	count[i] += 1
	sub_patch.append(i)
	sub_tri.append(k)
	sub_c.append(c)
