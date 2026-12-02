class_name Level
extends Node3D
## The map. Reads what tools/level/build.py wrote: collision (one static body per surface, obstacle and
## 20 m chunk, meta "surf" and "group"), grind edges, names and places, and the visual meshes.

const DIR := "res://level/"
const CELL := 2.0

@export var visuals := true          ## off in headless runs whatever this says
@export var auto_load := true

var dir := DIR                       ## where the files are; tests look at other builds too

var edges := EdgeSet.new()
var meta := {}
var col := {}
var bodies: Array[StaticBody3D] = []
var load_ms := 0.0

var _tris := PackedByteArray()
var _grid := {}
var _areas := {}


func _ready() -> void:
	if auto_load and bodies.is_empty():
		load_level()


func load_level() -> void:
	var t := Time.get_ticks_usec()
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "meta.json"))
	_load_collision()
	_load_edges()
	if visuals and DisplayServer.get_name() != "headless":
		_load_visuals()
	load_ms = (Time.get_ticks_usec() - t) / 1000.0


static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ---- collision ----------------------------------------------------------------------------

func _load_collision() -> void:
	col = JSON.parse_string(FileAccess.get_file_as_string(dir + "col.json"))
	_tris = FileAccess.get_file_as_bytes(dir + "col.bin")
	var top := Node3D.new()
	top.name = "Collision"
	add_child(top)
	for c in col.chunks:
		var a := int(c.start) * 36
		var b := a + int(c.count) * 36
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(_tris.slice(a, b).to_vector3_array())
		var cs := CollisionShape3D.new()
		cs.shape = sh
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surf", String(c.surf))
		body.set_meta("group", int(c.group))
		body.set_meta("start", int(c.start))
		body.set_meta("count", int(c.count))
		body.add_child(cs)
		top.add_child(body)
		bodies.append(body)


# ---- grind edges --------------------------------------------------------------------------

func _load_edges() -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "edges.json"))
	for e in list:
		var pts := PackedVector3Array()
		for p in e.pts:
			pts.append(v3(p))
		var poly := edges.add_polyline(pts, e.kind, e.surf, v3(e.out), v3(e.up), e.width, e.closed, e.name, int(e.group))
		poly.set_meta("zone", e.zone)
		if e.has("outs"):                # curved edges: the open side at every point
			var outs := PackedVector3Array()
			for o in e.outs:
				outs.append(v3(o))
			poly.set_meta("outs", outs)
		if e.has("joins"):               # [at the start, at the end]: [poly, 0 its start or 1 its end] or null
			poly.set_meta("joins", e.joins)
	edges.build()


# ---- looks --------------------------------------------------------------------------------

func _load_visuals() -> void:
	var top := Node3D.new()
	top.name = "Visuals"
	add_child(top)
	if not DirAccess.dir_exists_absolute(dir + "vis"):        # (in the pack of a released game there are none: the place is drawn by world.res)
		return
	for f in DirAccess.get_files_at(dir + "vis"):
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if not n.ends_with(".glb") or top.has_node(n.get_basename()):
			continue
		var node: Node = null
		if ResourceLoader.exists(dir + "vis/" + n):
			var ps: PackedScene = load(dir + "vis/" + n)
			if ps:
				node = ps.instantiate()
		if node == null:                  # not imported yet: read the file itself
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(dir + "vis/" + n, st) == OK:
				node = doc.generate_scene(st)
		if node:
			node.name = n.get_basename()
			top.add_child(node)


# ---- places -------------------------------------------------------------------------------

func spawn(spawn_name: String) -> Dictionary:
	for s in meta.spawns:
		if s.name == spawn_name or s.get("id", "") == spawn_name:
			return {"name": s.name, "zone": s.zone, "pos": v3(s.pos), "dir": v3(s.dir)}
	return {}


func group_name(group: int) -> String:
	var g: Dictionary = meta.groups.get(str(group), {})
	return g.get("name", "")


func group_kind(group: int) -> String:
	var g: Dictionary = meta.groups.get(str(group), {})
	return g.get("kind", "")


## The place a point is in: {name, zone, reverb}. Closed rooms first, then areas of the plan. Empty outside.
func place_at(p: Vector3) -> Dictionary:
	for v in meta.get("volumes", []):
		if AABB(v3(v.box[0]), v3(v.box[1]) - v3(v.box[0])).has_point(p):
			return {"name": v.name, "zone": v.zone, "reverb": v.reverb}
	var q := Vector2(p.x, p.z)
	var best := {}
	for z in meta.zones:
		if not _areas.has(z.name):
			var poly := PackedVector2Array()
			for a in z.area:
				poly.append(Vector2(a[0], a[1]))
			_areas[z.name] = poly
		if _areas[z.name].size() > 2 and Geometry2D.is_point_in_polygon(q, _areas[z.name]):
			best = {"name": z.display, "zone": z.name, "reverb": z.get("reverb", "open")}
			if z.name != "channel" and z.name != "outfall":
				return best
	return best


## Display name of the part of the map a point is in ("" outside).
func zone_at(p: Vector3) -> String:
	return place_at(p).get("name", "")


# ---- for tests and tools --------------------------------------------------------------------

## Name of the piece of collision nearest to a point (slow: looks through triangles).
func object_at(p: Vector3, n := Vector3.ZERO) -> String:
	if _grid.is_empty():
		_index()
	var best := 0.05
	var id := -1
	for k in _grid.get(Vector3i((p / CELL).floor()), PackedInt32Array()):
		var t := _tris.slice(k * 36, k * 36 + 36).to_vector3_array()
		var m := (t[1] - t[0]).cross(t[2] - t[0])
		if m.length_squared() < 1e-16:
			continue
		m = m.normalized()
		var d := absf((p - t[0]).dot(m))
		if n != Vector3.ZERO:
			d += (1.0 - absf(m.dot(n))) * 0.05
		if d < best and _inside(p, t):
			best = d
			id = k
	if id < 0:
		return ""
	for o in col.objects:
		for r in o.ranges:
			if id >= int(r[0]) and id < int(r[0]) + int(r[1]):
				return o.name
	return ""


static func _inside(p: Vector3, t: PackedVector3Array) -> bool:
	var n := (t[1] - t[0]).cross(t[2] - t[0])
	for i in 3:
		var a := t[i]
		var b := t[(i + 1) % 3]
		if (b - a).cross(p - a).dot(n) < -0.02 * n.length() * (b - a).length():
			return false
	return true


func _index() -> void:
	for k in int(col.tris):
		var t := _tris.slice(k * 36, k * 36 + 36).to_vector3_array()
		var mn := (t[0].min(t[1]).min(t[2]) / CELL).floor()
		var mx := (t[0].max(t[1]).max(t[2]) / CELL).floor()
		for x in range(int(mn.x), int(mx.x) + 1):
			for y in range(int(mn.y), int(mx.y) + 1):
				for z in range(int(mn.z), int(mx.z) + 1):
					var key := Vector3i(x, y, z)
					if not _grid.has(key):
						_grid[key] = PackedInt32Array()
					_grid[key].append(k)
