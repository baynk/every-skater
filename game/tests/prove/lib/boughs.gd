extends RefCounted
## The trees of a level and the boughs that one could stand on: every up-facing face of a tree's wood more than `over` metres over its foot, as points 15 cm apart. How near somebody
## comes to one, is he over one, does anything of him touch the wood up there, does it go into it. The wood over that height is a body of its own on a layer of its own, so the game's
## own questions are not in it.

const LAYER := 1 << 18
const BEHIND := 1 << 19                         # the same wood, seen from behind only
const STAND := 0.5                              # up.y of a face one could stand on

var w
var over := 2.0
var trees: Array = []                           # {foot, tops: PackedVector3Array, lo, hi, tris: n, wood: n of triangles up there}
var _space: PhysicsDirectSpaceState3D
var _ray := PhysicsRayQueryParameters3D.new()
var _in := PhysicsRayQueryParameters3D.new()
var _q := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()


func setup(world, over_ := 2.0, name := "Tree") -> void:
	w = world
	over = over_
	_ray.collision_mask = LAYER
	_ray.hit_back_faces = true
	_in.collision_mask = BEHIND
	_in.hit_back_faces = false
	_in.hit_from_inside = false
	_q.collision_mask = LAYER
	_q.shape = _ball
	var all: Array = []                             # [a, b, c]
	var low := 1e9
	for k in w.tris.size() / 3:
		var o: int = w.tri_obj[k]
		if o >= 0 and w.objects[o].name == name:
			all.append([w.tris[k * 3], w.tris[k * 3 + 1], w.tris[k * 3 + 2]])
	# their feet: what is near the lowest of the wood around it
	var feet: Array = []
	var by_low := all.duplicate()
	by_low.sort_custom(func(a, b): return minf(a[0].y, minf(a[1].y, a[2].y)) < minf(b[0].y, minf(b[1].y, b[2].y)))
	for t: Array in by_low:
		var m: Vector3 = (t[0] + t[1] + t[2]) / 3.0
		var y := minf(t[0].y, minf(t[1].y, t[2].y))
		if feet.is_empty():
			low = y
		if y > low + 1.0:
			break
		var near := false
		for f: Vector3 in feet:
			near = near or Vector2(f.x - m.x, f.z - m.z).length() < 2.5
		if not near:
			feet.append(Vector3(m.x, y, m.z))
	for f: Vector3 in feet:
		trees.append({"foot": f, "tops": PackedVector3Array(), "lo": Vector3.INF, "hi": -Vector3.INF, "tris": 0, "wood": 0, "_up": PackedVector3Array()})
	for t: Array in all:
		var m: Vector3 = (t[0] + t[1] + t[2]) / 3.0
		var best := 0
		for i in trees.size():
			if Vector2(trees[i].foot.x - m.x, trees[i].foot.z - m.z).length() < Vector2(trees[best].foot.x - m.x, trees[best].foot.z - m.z).length():
				best = i
		var tr: Dictionary = trees[best]
		tr.tris += 1
		if maxf(t[0].y, maxf(t[1].y, t[2].y)) < tr.foot.y + over - 0.3:
			continue
		tr.wood += 1
		tr._up.append_array(PackedVector3Array(t))
		var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
		if n.y < STAND or m.y < tr.foot.y + over - 0.3:
			continue
		_sample(tr, t[0], t[1], t[2])
	var node := Node3D.new()
	w.node.add_child(node)
	for tr: Dictionary in trees:
		if tr._up.size() > 0:
			var body := StaticBody3D.new()
			body.collision_layer = LAYER
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(tr._up)
			cs.shape = sh
			body.add_child(cs)
			node.add_child(body)
			# (one-sided, as in world.gd: a ray meets it only from inside the wood)
			var back := StaticBody3D.new()
			back.collision_layer = BEHIND
			back.collision_mask = 0
			var cb := CollisionShape3D.new()
			var sb := ConcavePolygonShape3D.new()
			sb.backface_collision = false
			sb.set_faces(tr._up)
			cb.shape = sb
			back.add_child(cb)
			node.add_child(back)
		tr.erase("_up")
		for p: Vector3 in tr.tops:
			tr.lo = tr.lo.min(p)
			tr.hi = tr.hi.max(p)
	_space = w.node.get_world_3d().direct_space_state
	trees = trees.filter(func(t): return t.tops.size() > 0)


func _sample(tr: Dictionary, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := maxi(1, int(ceil(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.15)))
	n = mini(n, 12)
	for i in n + 1:
		for j in n + 1 - i:
			tr.tops.append(a + (b - a) * (float(i) / n) + (c - a) * (float(j) / n))


## [tree, metres to the nearest point one could stand on, that point]; [-1, 99, ...] when no tree is within `far`.
func nearest(p: Vector3, only := -1, far := 6.0) -> Array:
	var best := far
	var at := Vector3.INF
	var which := -1
	for i in trees.size():
		if only >= 0 and i != only:
			continue
		var t: Dictionary = trees[i]
		var q: Vector3 = p.clamp(t.lo, t.hi)
		if q.distance_to(p) >= best:
			continue
		var d2 := best * best
		for x: Vector3 in t.tops:
			var d := x.distance_squared_to(p)
			if d < d2:
				d2 = d
				at = x
				which = i
		best = sqrt(d2)
	return [which, best if which >= 0 else 99.0, at]


## Is the board over one of them (a hand's breadth beside it counts), and not under it?
func above(p: Vector3) -> bool:
	for t: Dictionary in trees:
		if p.x < t.lo.x - 0.5 or p.x > t.hi.x + 0.5 or p.z < t.lo.z - 0.5 or p.z > t.hi.z + 0.5 or p.y < t.lo.y - 0.1:
			continue
		for x: Vector3 in t.tops:
			if Vector2(x.x - p.x, x.z - p.z).length_squared() < 0.12 and p.y >= x.y - 0.03:
				return true
	return false


func near_any(p: Vector3, far := 2.0) -> bool:
	for t: Dictionary in trees:
		if p.x > t.lo.x - far and p.x < t.hi.x + far and p.z > t.lo.z - far and p.z < t.hi.z + far and p.y > t.lo.y - far and p.y < t.hi.y + far:
			return true
	return false


func touches(p: Vector3, r: float) -> bool:
	_ball.radius = r
	_q.transform = Transform3D(Basis.IDENTITY, p)
	return not _space.intersect_shape(_q, 1).is_empty()


func crosses(a: Vector3, b: Vector3) -> bool:
	if a.distance_squared_to(b) < 1e-8:
		return false
	_ray.from = a
	_ray.to = b
	return not _space.intersect_ray(_ray).is_empty()


## Does he skate on one: stand, roll or grind on it, or ride its wood as a wall? (A tree is nothing to skate on: main, Nov 29.)
func on(sim: SkaterSim) -> bool:
	if not near_any(sim.pos, 1.0):
		return false
	if sim.state == SkaterSim.S.WALL:
		return touches(sim.pos, 0.3)
	if not (sim.state == SkaterSim.S.RIDE and sim.grounded or sim.state == SkaterSim.S.GRIND):
		return false
	_ray.from = sim.pos + sim.up * 0.12
	_ray.to = sim.pos - sim.up * 0.14
	var h := _space.intersect_ray(_ray)
	return not h.is_empty() and Vector3(h.normal).y > 0.2


## Is that point in the wood of a tree up there, and how thick is it there (m)? 0: it is not.
func in_wood(p: Vector3) -> float:
	var least := 9.0
	var sides := 0
	for d: Vector3 in [Vector3(1, 0.013, 0.021), Vector3(0.017, 1, 0.011), Vector3(0.019, 0.023, 1)]:
		var two := [0.0, 0.0]
		var both := true
		for k in 2:
			var u := d.normalized() * (1.0 if k == 0 else -1.0)
			_in.from = p
			_in.to = p + u * 0.8
			var h := _space.intersect_ray(_in)
			if h.is_empty():
				both = false
				break
			two[k] = Vector3(h.position).distance_to(p)
		if both:
			sides += 1
			least = minf(least, two[0] + two[1])
	return least if sides >= 2 else 0.0
