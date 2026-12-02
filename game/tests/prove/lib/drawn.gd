extends RefCounted
## What the game draws of the place, beside what is solid there (lib/world.gd). What is drawn within reach of somebody who
## rides and is not solid is ridden through; what is solid there and not drawn is an invisible wall.
##
## Within reach: at most `HIGH` over ground that can be rolled to, and not inside anything. Points are laid over every
## triangle, one for every `step` x `step` of it and one for every smaller one.

const LAYER := 4                        # the drawn triangles, as a body of their own
const NEAR := 0.05                      # a picture this far from what is solid is let pass
const OVER := 0.056                     # and so is what is drawn this far over something solid (a step that wheels roll over)
const LINE := 0.025                     # a line that can be ground may be this far from anything drawn
const RADII := [0.0025, 0.005, 0.0075, 0.01, 0.0125, 0.015, 0.02, 0.025, 0.03, 0.04, 0.05, 0.06, 0.08, 0.1, 0.15, 0.2, 0.3, 0.5, 0.8]
const HIGH := 2.0
const LOW := 0.3
const PAST := 0.3                       # and so far past the border of the place: the near side of a wall that stands on it, not what is behind it
const ROOM := 0.25                      # something solid closer than this in front of it: nobody gets at it

# slots of what gives way or is no body: plants (and all that the art's own table calls plants), what is painted or lies on
# a surface, water, light ("litter": drifts of fallen leaves, up to 11 cm high at the foot of a wall, drawn and not solid on purpose: leaves
# give way; from the 26th of November on)
const SOFT := ["leaf", "cluster", "ivy", "spruce", "shrub", "grass", "weed", "dandelion", "nettle", "fern", "stain", "crack", "wear", "paint", "water", "glow", "treecard", "litter"]

var w
var node: Node3D
var parts: Array = []                   # {name, slot, tris}
var space: PhysicsDirectSpaceState3D
var plants := {}

var _ray := PhysicsRayQueryParameters3D.new()
var _shape := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	_ray.collision_mask = LAYER
	_ray.hit_back_faces = true
	_ray.hit_from_inside = false
	_shape.margin = 0.0


## The picture as the game makes it: the art's world and, of every placed model, the nearest of its kinds, in all its places.
static func read() -> Array:
	var out: Array = []
	var r: Resource = load("res://art/world/world.res")
	for i in r.meshes.size():
		_add(out, r.meshes[i], r.names[i], [Transform3D.IDENTITY])
	r = load("res://art/props/props.res")
	out.append_array(of_props(r.meshes, Array(r.names), r.get_meta("groups")))
	return out


static func of_props(meshes: Array, names: Array, groups: Array) -> Array:
	var out: Array = []
	for g: Dictionary in groups:
		var i := names.find(g.lods[0][0])
		var xf: Array = []
		for x: Array in g.xforms:
			xf.append(Transform3D(Basis(Vector3(x[0], x[3], x[6]), Vector3(x[1], x[4], x[7]), Vector3(x[2], x[5], x[8])), Vector3(x[9], x[10], x[11])))
		_add(out, meshes[i], String(g.get("name", names[i])), xf)
	return out


static func _add(out: Array, m: ArrayMesh, name: String, xf: Array) -> void:
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var t := PackedVector3Array()
		if a[Mesh.ARRAY_INDEX] != null and a[Mesh.ARRAY_INDEX].size() > 0:
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			t.resize(ix.size())
			for k in ix.size():
				t[k] = v[ix[k]]
		else:
			t = v
		for x: Transform3D in xf:
			out.append({"name": name, "slot": m.surface_get_name(s).get_slice("~", 0), "tris": t if x == Transform3D.IDENTITY else x * t})


func setup(world, list: Array, parent: Node) -> void:
	w = world
	parts = list
	node = Node3D.new()
	parent.add_child(node)
	for i in parts.size():
		# (strips that the shader makes wide as it draws them have no width here, and no body can be made of them)
		var t := PackedVector3Array()
		var all: PackedVector3Array = parts[i].tris
		for k in range(0, all.size(), 3):
			if (all[k + 1] - all[k]).cross(all[k + 2] - all[k]).length_squared() > 1e-14:
				t.append(all[k])
				t.append(all[k + 1])
				t.append(all[k + 2])
		# (not too many triangles in one body)
		for from in range(0, t.size(), 60000):
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(t.slice(from, mini(from + 60000, t.size())))
			var cs := CollisionShape3D.new()
			cs.shape = sh
			var b := StaticBody3D.new()
			b.collision_layer = LAYER
			b.collision_mask = 0
			b.add_child(cs)
			node.add_child(b)


## Call after two physics frames.
func ready() -> void:
	space = node.get_world_3d().direct_space_state


func soft(slot: String) -> bool:
	if plants.has(slot):
		return true
	for k: String in SOFT:
		if slot.contains(k):
			return true
	return false


## {samples in reach, bad: [{who object, p, m2 it stands for, off how far the picture is, high over the ground}]}
func solid_not_drawn(step := 0.18, shard := 0, shards := 1) -> Dictionary:
	var r := {"samples": 0, "bad": []}
	for t in w.tris.size() / 3:
		if t % shards != shard:
			continue
		var a: Vector3 = w.tris[t * 3]
		var b: Vector3 = w.tris[t * 3 + 1]
		var c: Vector3 = w.tris[t * 3 + 2]
		if not _near_the_ground(a, b, c):
			continue
		var cr := (b - a).cross(c - a)
		var area := cr.length() * 0.5
		if area < 1e-8:
			continue
		var n := cr.normalized()
		var count := maxi(1, ceili(area / (step * step)))
		for k in count:
			var p := _point(a, b, c, k, count, t)
			if not _in_reach(p + n * 0.02, -LOW):
				continue
			r.samples += 1
			_ray.from = p + n * NEAR
			_ray.to = p - n * NEAR
			if not space.intersect_ray(_ray).is_empty() or _ball(p, NEAR, LAYER):
				continue
			if not w.clear(p + n * 0.012, p + n * ROOM) or w.inside(p + n * 0.015):
				continue
			r.bad.append({"who": w.label(w.tri_obj[t]), "p": p, "m2": area / count, "off": _off(p, LAYER), "high": w.above_the_ground(p + Vector3.UP * 0.02)})
	return r


## {samples in reach, soft: samples of soft things in reach, bad: [{who "part [slot]", p, m2, off how far anything solid is, high}]}
func drawn_not_solid(step := 0.18, shard := 0, shards := 1) -> Dictionary:
	var r := {"samples": 0, "soft": 0, "bad": []}
	for part: Dictionary in parts:
		var tris: PackedVector3Array = part.tris
		var gives := soft(part.slot)
		for t in tris.size() / 3:
			if t % shards != shard:
				continue
			var a := tris[t * 3]
			var b := tris[t * 3 + 1]
			var c := tris[t * 3 + 2]
			if not _near_the_ground(a, b, c):
				continue
			var area := (b - a).cross(c - a).length() * 0.5
			var count := maxi(1, ceili(area / (step * step)))
			for k in count:
				var p := _point(a, b, c, k, count, t)
				if not _in_reach(p, OVER):
					continue
				if gives:
					r.soft += 1
					continue
				r.samples += 1
				if _ball(p, OVER, 1) or w.inside(p):
					continue
				r.bad.append({"who": "%s [%s]" % [part.name, part.slot], "p": p, "m2": area / count, "off": _off(p, 1), "high": w.above_the_ground(p + Vector3.UP * 0.02)})
	return r


## Every line that can be ground, is it drawn where it is? {points, lines, off: how far off the picture is for half of the
## points [0], for 95 in 100 [1]; most, bad: [{who line, p, m2 metres of it, off, high}]}
func lines_not_drawn(step := 0.25) -> Dictionary:
	var r := {"points": 0, "lines": 0, "off": [0.0, 0.0], "most": 0.0, "bad": []}
	var all := PackedFloat32Array()
	for P: EdgeSet.Poly in w.edges.polys:
		var n := maxi(1, ceili(P.length / step))
		var any := false
		for k in n:
			var p: Vector3 = w.edges.at(P.id, P.length * (k + 0.5) / n)[0]
			if not w.in_play(p, PAST):
				continue
			any = true
			var off: float = RADII[-1]
			for x: float in RADII:
				if _ball(p, x, LAYER):
					off = x
					break
			all.append(off)
			if off > LINE + 0.0001:
				r.bad.append({"who": P.name if P.name != "" else "%s without a name" % P.kind, "p": p, "m2": P.length / n, "off": off, "high": minf(w.above_the_ground(p + Vector3.UP * 0.02), 99.0)})
		r.lines += int(any)
	all.sort()
	r.points = all.size()
	if r.points > 0:
		r.off = [all[r.points / 2], all[mini(r.points - 1, int(r.points * 0.95))]]
		r.most = all[-1]
	return r


## Points over a triangle, evenly and always the same.
static func _point(a: Vector3, b: Vector3, c: Vector3, k: int, count: int, t: int) -> Vector3:
	if count == 1:
		return (a + b + c) / 3.0
	var u := fposmod(0.5 + 0.7548776662466927 * (k + 1) + 0.137 * (t % 7), 1.0)
	var v := fposmod(0.5 + 0.5698402909980532 * (k + 1) + 0.271 * (t % 5), 1.0)
	if u + v > 1.0:
		u = 1.0 - u
		v = 1.0 - v
	return a + (b - a) * u + (c - a) * v


## Any of it in the place at all? (so that far hills cost nothing)
func _near_the_ground(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var mn := a.min(b).min(c)
	var mx := a.max(b).max(c)
	if mx.x < w.lo.x or mx.z < w.lo.z or mn.x > w.hi.x or mn.z > w.hi.z or mx.y < w.lo.y or mn.y > w.hi.y:
		return false
	return mx.x - mn.x > 8.0 or mx.z - mn.z > 8.0 or w.in_play(a) or w.in_play(b) or w.in_play(c)


func _in_reach(p: Vector3, least: float) -> bool:
	if not w.in_play(p, PAST):
		return false
	var h: float = w.above_the_ground(p)
	return h > least and h < HIGH


func _ball(p: Vector3, r: float, mask: int) -> bool:
	_shape.collision_mask = mask
	_shape.shape = w.sphere(r)
	_shape.transform = Transform3D(Basis.IDENTITY, p)
	return not space.intersect_shape(_shape, 1).is_empty()


## How far the nearest triangle of that layer is (0.8: as far or further).
func _off(p: Vector3, mask: int) -> float:
	var lo := 0.0
	var hi := 0.8
	if not _ball(p, hi, mask):
		return hi
	while hi - lo > 0.005:
		var m := snappedf((lo + hi) * 0.5, 0.0025)
		if m <= lo or m >= hi:
			break
		if _ball(p, m, mask):
			hi = m
		else:
			lo = m
	return hi
