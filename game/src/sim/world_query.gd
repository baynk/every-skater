class_name WorldQuery
extends RefCounted
## Thin, allocation-light wrapper over Jolt queries against the level (layer 1).

const BESIDE := Vector3(0.00031, 0.00013, 0.00023)

var space: PhysicsDirectSpaceState3D
var hit_pos := Vector3.ZERO
var hit_n := Vector3.UP
var hit_surf := ""
var hit_group := 0               # obstacle number of what was hit, 0 for plain ground
var hit_col: Object = null
var queries := 0

var _ray := PhysicsRayQueryParameters3D.new()
var _shape := PhysicsShapeQueryParameters3D.new()
var _spheres := {}
var _capsules := {}
var _surf_cache := {}


func _init(world: World3D, mask := 1) -> void:
	space = world.direct_space_state
	_ray.collision_mask = mask
	_ray.hit_back_faces = true
	_ray.hit_from_inside = false
	_shape.collision_mask = mask
	_shape.margin = 0.0


func _note(col: Object) -> void:
	hit_col = col
	if col == null:
		hit_surf = ""
		hit_group = 0
		return
	var id := col.get_instance_id()
	if not _surf_cache.has(id):
		_surf_cache[id] = [col.get_meta("surf", "concrete"), int(col.get_meta("group", 0))]
	var c: Array = _surf_cache[id]
	hit_surf = c[0]
	hit_group = c[1]


## True if something lies between a and b. The normal always faces a.
func ray(a: Vector3, b: Vector3) -> bool:
	queries += 1
	_ray.from = a
	_ray.to = b
	var r := space.intersect_ray(_ray)
	if r.is_empty():
		# exactly on the line where the triangles of two bodies meet a ray can find neither (the engine keeps each body's
		# corners to steps of that body's size): a hair beside it there is one of them
		_ray.from = a + BESIDE
		_ray.to = b + BESIDE
		r = space.intersect_ray(_ray)
		if r.is_empty():
			return false
	hit_pos = r.position
	hit_n = r.normal
	if hit_n.dot(b - a) > 0.0:
		hit_n = -hit_n
	_note(r.collider)
	return true


## Only the inside of something solid looks from this face towards a (and not the outside of something else that lies against it). The
## level's triangles have their corners counter-clockwise seen from outside; what the engine calls the front is the clockwise side.
func inner(a: Vector3, b: Vector3) -> bool:
	_ray.hit_back_faces = false
	var r := ray(a, b) and not ray(b, a)
	_ray.hit_back_faces = true
	return r


func _sphere(r: float) -> SphereShape3D:
	if not _spheres.has(r):
		var s := SphereShape3D.new()
		s.radius = r
		_spheres[r] = s
	return _spheres[r]


## Sweeps a sphere. Returns the safe fraction (1.0 = free). On a hit fills hit_pos / hit_n.
func sweep(center: Vector3, motion: Vector3, r: float) -> float:
	return _cast(_sphere(r), Transform3D(Basis.IDENTITY, center), motion, center, center, r)


## Sweeps a capsule whose end balls (radius r) sit at a and b.
func sweep_capsule(a: Vector3, b: Vector3, motion: Vector3, r: float) -> float:
	var d := b - a
	var L := d.length()
	return _cast(_capsule(r, L), Transform3D(_along(d / maxf(L, 1e-6)), (a + b) * 0.5), motion, a, b, r)


## What a shape meets on its way. `a`-`b` is the core line of the shape (radius r): the side it is on.
## The engine's own cast sees nothing at all when the shape already touches something at the start, not even the
## wall ahead. So a cast that comes back free is checked where it ends: what is touched there, deeper than it was,
## has been met.
func _cast(shape: Shape3D, at: Transform3D, motion: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	queries += 1
	_shape.shape = shape
	_shape.transform = at
	_shape.motion = motion
	var f := space.cast_motion(_shape)
	_shape.motion = Vector3.ZERO
	if f.is_empty() or f[0] >= 1.0:
		_shape.transform = Transform3D(at.basis, at.origin + motion)
		queries += 1
		var end := space.get_rest_info(_shape)
		if end.is_empty():
			return 1.0
		var c: Vector3 = end.point
		var was := _nearest(a, b, c) - c
		var n: Vector3 = end.normal
		if n.dot(was) < 0.0:
			n = -n
		var d0 := was.dot(n)
		var d1 := (_nearest(a + motion, b + motion, c) - c).dot(n)
		# along it, away from it, or only just touching it: nothing new
		if n.dot(motion) > -0.02 * motion.length() or d1 > r - 0.001:
			return 1.0
		hit_pos = c
		hit_n = n
		_note(instance_from_id(end.collider_id))
		return clampf((d0 - r) / maxf(d0 - d1, 1e-5), 0.0, 1.0)
	var info := {}
	# the touching shape sometimes finds nothing to touch (it only grazed): a little further, then it is free
	for k: float in [0.0, 0.004, 0.012]:
		_shape.transform = Transform3D(at.basis, at.origin + motion * f[1] + motion.normalized() * k)
		queries += 1
		info = space.get_rest_info(_shape)
		if not info.is_empty():
			break
	if info.is_empty():
		return 1.0
	hit_pos = info.point
	hit_n = info.normal
	# the normal faces the core line as it was before the move
	var away := _nearest(a, b, hit_pos) - hit_pos
	if hit_n.dot(away) < 0.0:
		hit_n = -hit_n
	_note(instance_from_id(info.collider_id))
	return f[0]


func _nearest(a: Vector3, b: Vector3, p: Vector3) -> Vector3:
	var ab := b - a
	var l := ab.length_squared()
	if l < 1e-9:
		return a
	return a + ab * clampf((p - a).dot(ab) / l, 0.0, 1.0)


func _along(y: Vector3) -> Basis:
	var x := y.cross(Vector3.FORWARD)
	if x.length_squared() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


func _capsule(r: float, core: float) -> CapsuleShape3D:
	var key := Vector2i(roundi(r * 1000.0), roundi(core * 1000.0))
	if not _capsules.has(key):
		var s := CapsuleShape3D.new()
		s.radius = r
		s.height = roundi(core * 1000.0) / 1000.0 + 2.0 * r
		_capsules[key] = s
	return _capsules[key]


## Deepest overlap of a sphere at rest; true if touching, fills hit_pos / hit_n.
func touch(center: Vector3, r: float) -> bool:
	queries += 1
	_shape.shape = _sphere(r)
	_shape.transform = Transform3D(Basis.IDENTITY, center)
	_shape.motion = Vector3.ZERO
	var info := space.get_rest_info(_shape)
	if info.is_empty():
		return false
	hit_pos = info.point
	var away := center - hit_pos
	hit_n = away.normalized() if away.length_squared() > 1e-8 else Vector3(info.normal)
	_note(instance_from_id(info.collider_id))
	return true


## The same for a capsule: hit_n points from the surface to its core line.
func touch_capsule(a: Vector3, b: Vector3, r: float) -> bool:
	queries += 1
	var d := b - a
	var L := d.length()
	_shape.shape = _capsule(r, L)
	_shape.transform = Transform3D(_along(d / maxf(L, 1e-6)), (a + b) * 0.5)
	_shape.motion = Vector3.ZERO
	var info := space.get_rest_info(_shape)
	if info.is_empty():
		return false
	hit_pos = info.point
	var away := _nearest(a, b, hit_pos) - hit_pos
	hit_n = away.normalized() if away.length_squared() > 1e-8 else Vector3(info.normal)
	_note(instance_from_id(info.collider_id))
	return true
