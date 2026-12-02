extends "res://tests/prove/lib/places.gd"
## The provers' ways onto everything, kept on disk between programs (working them out takes half a minute), and the names of
## the districts with the rooms in them.

const KEEPS := ["entries", "by_group", "names", "kinds", "zones", "spots", "_grid", "left_by"]

var left_by := {}                 # entry -> what is under the lip there, where that has a name of its own


func setup_kept(world, dir: String) -> void:
	var key: String = "%s_%s_%s" % [world.key, FileAccess.get_md5("res://tests/prove/lib/places.gd").substr(0, 6), FileAccess.get_md5("res://tests/director/lib/dplaces.gd").substr(0, 4)]
	var path := dir.path_join("places_%s.bin" % key)
	if dir != "" and FileAccess.file_exists(path):
		w = world
		_rng.seed = 1
		var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
		for k: String in KEEPS:
			set(k, d[k])
		_as_booked()
		_as_left()
		return
	setup(world)
	_rng.seed = 1
	left_by = who_is_left()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
		var d := {}
		for k: String in KEEPS:
			d[k] = get(k)
		var f := FileAccess.open(path + ".tmp%d" % OS.get_process_id(), FileAccess.WRITE)
		f.store_buffer(var_to_bytes(d).compress(FileAccess.COMPRESSION_GZIP))
		f.close()
		DirAccess.rename_absolute(path + ".tmp%d" % OS.get_process_id(), path)
	_as_booked()
	_as_left()


## An air out of a wall is booked as what was under the wheels when they left it: where the lip of a wall has a name of its own, that.
func who_is_left() -> Dictionary:
	var out := {}
	var seen := {}
	for e: Dictionary in entries:
		if e.how != "lip" and e.how != "up":
			continue
		var E: Vector3 = e.at
		var d: Vector3 = e.d
		var key := "%d %d %d %d" % [roundi(E.x * 10.0), roundi(E.y * 10.0), roundi(E.z * 10.0), roundi(atan2(d.x, d.z) * 4.0)]
		if not seen.has(key):
			var hit: Dictionary
			if e.how == "lip":
				hit = w.ray(E - d + Vector3.DOWN * 0.3, E + d * 0.6 + Vector3.DOWN * 0.3)
			else:
				hit = w.ray(E - d * 0.3 + Vector3.UP * 0.6, E - d * 0.3 + Vector3.DOWN * 0.8)
			var id: int = w.who_id(hit) if not hit.is_empty() else -1
			seen[key] = int(w.objects[id].group) if id >= 0 else 0
		if seen[key] != 0 and seen[key] != int(e.group):
			out[int(e.id)] = seen[key]
	return out


func _as_left() -> void:
	for id: int in left_by:
		var g: int = left_by[id]
		entries[id].group = g
		if not by_group.has(g):
			by_group[g] = []
		if not (by_group[g] as Array).has(id):
			by_group[g].append(id)


## (the entries of a gap are put down under what the score books them as)
func _as_booked() -> void:
	for e: Dictionary in entries:
		if int(e.group) >= 10000:
			var g := booked_as(int(e.group))
			if g != int(e.group):
				e.group = g
				if not by_group.has(g):
					by_group[g] = []
				by_group[g].append(int(e.id))


## A gap over an obstacle is booked as that obstacle, the same gap by another way as the first of that name (LineScore._gap).
func booked_as(g: int) -> int:
	var gaps: Array = w.meta.get("gaps", [])
	var i := g - 10000
	if i < 0 or i >= gaps.size():
		return g
	for j in i:
		if gaps[j].name == gaps[i].name:
			i = j
			break
	if gaps[i].get("group") != null and int(gaps[i].group) != 0:
		return int(gaps[i].group)
	return 10000 + i


## The ways of an obstacle, by its name; of a gap ("gap Off the Sill") the ways over it.
func ways_of(name: String) -> Array:
	var g := group_named(name)
	if g < 10000:
		return by_group.get(g, [])
	var out: Array = []
	var gaps: Array = w.meta.get("gaps", [])
	for e: Dictionary in entries:
		var i := int(e.get("gap", -1))
		if i >= 0 and "gap " + String(gaps[i].name) == name:
			out.append(int(e.id))
	return out


## The district a place is in: a room by its name, otherwise the district.
func district(p: Vector3) -> String:
	for v: Dictionary in w.meta.get("volumes", []):
		var a: Array = v.box[0]
		var b: Array = v.box[1]
		if p.x > a[0] and p.x < b[0] and p.y > a[1] and p.y < b[1] and p.z > a[2] and p.z < b[2]:
			return v.name
	for z: Dictionary in w.meta.get("zones", []):
		if not z.has("area") or p.y < float(z.get("min", [0, -99, 0])[1]) - 0.5:
			continue
		var poly := PackedVector2Array()
		for q: Array in z.area:
			poly.append(Vector2(q[0], q[1]))
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), poly):
			return z.get("display", z.name)
	return ""


## The middle of a district or a room.
func middle(name: String) -> Vector3:
	for v: Dictionary in w.meta.get("volumes", []):
		if v.name == name:
			return (Vector3(v.box[0][0], v.box[0][1], v.box[0][2]) + Vector3(v.box[1][0], v.box[1][1], v.box[1][2])) * 0.5
	for z: Dictionary in w.meta.get("zones", []):
		if z.get("display", z.name) == name or z.name == name:
			var c := Vector3.ZERO
			for q: Array in z.area:
				c += Vector3(q[0], 0, q[1])
			return c / float(z.area.size())
	return Vector3.INF


## The middle of an obstacle: of the ways onto it.
func middle_of(group: int) -> Vector3:
	return middle_of_ways(by_group.get(group, []))


func middle_of_ways(ids: Array) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for id: int in ids:
		c += entries[id].at
		n += 1
	return c / float(n) if n > 0 else Vector3.INF


func group_named(name: String) -> int:
	for g: int in names:
		if names[g] == name:
			return g
	return 0
