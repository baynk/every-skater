extends RefCounted
## How far it is to a place for somebody on a board, round walls and down drops: the ground in cells of half a metre, from cell to
## cell where one can roll (any drop up to four metres; up slopes, hardly up steps), and the distance from everywhere to a goal.

const CELL := 0.5
const DROP := 4.0
const UP := 0.46                  # metres up in a cell, at most (43 degrees)
const STEP_UP := 2.5              # what a step up costs (m)

var w
var pos := PackedVector3Array()   # of each node
var up_y := PackedFloat32Array()  # its ground's normal
var by_cell := {}                 # Vector2i -> nodes
var from_ := []                   # node -> PackedInt32Array of nodes it can be come to from
var cost_ := []                   # node -> PackedFloat32Array, the same order
var fields := {}                  # goal -> distances


func setup_kept(world, dir: String) -> void:
	w = world
	var path := dir.path_join("ways_%s_%s.bin" % [w.key, FileAccess.get_md5("res://tests/director/lib/ways.gd").substr(0, 6)])
	if dir != "" and FileAccess.file_exists(path):
		var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
		pos = d.pos
		up_y = d.up_y
		from_ = d.from
		cost_ = d.cost
		for i in pos.size():
			var c := _cell(pos[i])
			if not by_cell.has(c):
				by_cell[c] = PackedInt32Array()
			by_cell[c].append(i)
		return
	setup(world)
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
		var f := FileAccess.open(path + ".tmp%d" % OS.get_process_id(), FileAccess.WRITE)
		f.store_buffer(var_to_bytes({"pos": pos, "up_y": up_y, "from": from_, "cost": cost_}).compress(FileAccess.COMPRESSION_GZIP))
		f.close()
		DirAccess.rename_absolute(path + ".tmp%d" % OS.get_process_id(), path)


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _at(c: Vector2i, y: float) -> int:
	for i: int in by_cell.get(c, PackedInt32Array()):
		if absf(pos[i].y - y) < 0.45:
			return i
	return -1


func _node(c: Vector2i, p: Vector3, n: float) -> int:
	var i := pos.size()
	pos.append(p)
	up_y.append(n)
	from_.append(PackedInt32Array())
	cost_.append(PackedFloat32Array())
	if not by_cell.has(c):
		by_cell[c] = PackedInt32Array()
	by_cell[c].append(i)
	return i


func setup(world) -> void:
	w = world
	var queue: Array = []
	for s in w.meta.get("spawns", []):
		var p := Vector3(s.pos[0], float(s.pos[1]) + 0.3, s.pos[2])
		var h: Dictionary = w.ray(p, p + Vector3.DOWN * 3.0)
		if not h.is_empty() and _at(_cell(p), h.position.y) < 0:
			queue.append(_node(_cell(p), h.position, absf(h.normal.y)))
	var k := 0
	while k < queue.size():
		var i: int = queue[k]
		k += 1
		var a := pos[i]
		var ca := _cell(a)
		for q: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var cb := ca + q
			# the middle of the cell, a little off, so that no ray runs along a seam
			var bx := (cb.x + 0.5) * CELL + 0.013
			var bz := (cb.y + 0.5) * CELL + 0.017
			var lift := 0.40
			var c := a + Vector3.UP * lift
			var c2 := Vector3(bx, a.y + lift, bz)
			if not w.clear(c, c2):
				# over something low, or up a slope
				c2.y += 0.5
				if not w.clear(c, c + Vector3.UP * 0.5) or not w.clear(c + Vector3.UP * 0.5, c2):
					continue
			var h: Dictionary = w.ray(c2, c2 + Vector3.DOWN * (DROP + 1.0))
			if h.is_empty() or w.in_water(h.position):
				continue
			var y2: float = h.position.y
			var dy := y2 - a.y
			if dy > UP or dy < -DROP:
				continue
			# room for somebody
			if not w.clear(h.position + Vector3.UP * 0.3, h.position + Vector3.UP * 1.5):
				continue
			var n: float = absf(h.normal.y)
			var j := _at(cb, y2)
			if j < 0:
				j = _node(cb, h.position, n)
				queue.append(j)
			var flat_ := Vector2(bx - a.x, bz - a.z).length()
			var cost := flat_
			if dy > 0.04:
				if n > 0.985 and up_y[i] > 0.985:
					cost += STEP_UP
				else:
					cost += dy * 2.0
					if n < 0.72:
						cost += 6.0
			elif dy < -0.6:
				cost += 1.0
			from_[j].append(i)
			cost_[j].append(cost)


## The distance from everywhere to these places (m of rolling); 1e6 where one cannot get there from.
func field(key: String, goals: Array, reach := 1.5) -> PackedFloat32Array:
	if fields.has(key):
		return fields[key]
	var d := PackedFloat32Array()
	d.resize(pos.size())
	d.fill(1e6)
	# (a heap of [distance, node])
	var heap: Array = []
	for g: Vector3 in goals:
		for i in pos.size():
			if absf(pos[i].x - g.x) < reach and absf(pos[i].z - g.z) < reach and absf(pos[i].y - g.y) < 1.4:
				d[i] = 0.0
				heap.append([0.0, i])
	while not heap.is_empty():
		var top: Array = heap[0]
		var lastq: Array = heap.pop_back()
		if not heap.is_empty():
			heap[0] = lastq
			var x := 0
			while true:
				var l := 2 * x + 1
				if l >= heap.size():
					break
				if l + 1 < heap.size() and heap[l + 1][0] < heap[l][0]:
					l += 1
				if heap[x][0] <= heap[l][0]:
					break
				var tmp: Array = heap[x]
				heap[x] = heap[l]
				heap[l] = tmp
				x = l
		var i: int = top[1]
		if top[0] > d[i] + 1e-3:      # (they are kept in 32 bits)
			continue
		var fr: PackedInt32Array = from_[i]
		var co: PackedFloat32Array = cost_[i]
		for m in fr.size():
			var j := fr[m]
			var nd: float = top[0] + co[m]
			if nd < d[j] - 1e-4:
				d[j] = nd
				heap.append([nd, j])
				var x := heap.size() - 1
				while x > 0:
					var p := (x - 1) / 2
					if heap[p][0] <= heap[x][0]:
						break
					var tmp: Array = heap[p]
					heap[p] = heap[x]
					heap[x] = tmp
					x = p
	fields[key] = d
	return d


## The node under p (the nearest at or under it, up to a cell to the side); -1: none.
func under(p: Vector3) -> int:
	var c := _cell(p)
	var best := -1
	var bd := 1e9
	for dx in [0, 1, -1]:
		for dz in [0, 1, -1]:
			for i: int in by_cell.get(c + Vector2i(dx, dz), PackedInt32Array()):
				if pos[i].y > p.y + 0.5:
					continue
				var q := Vector2(pos[i].x - p.x, pos[i].z - p.z).length() + 1.5 * absf(p.y - pos[i].y)
				if q < bd:
					bd = q
					best = i
	return best


func dist(d: PackedFloat32Array, p: Vector3) -> float:
	var i := under(p)
	return d[i] if i >= 0 else 1e6


## The place so many metres on the way from p to the goal; less far on when it cannot be seen from p.
func on_the_way(d: PackedFloat32Array, p: Vector3, metres: float) -> Vector3:
	var i := under(p)
	if i < 0 or d[i] > 1e5:
		return Vector3.INF
	var want := maxf(d[i] - metres, 0.0)
	var guard := 0
	var last := pos[i]
	var told := d[i]
	while d[i] > want and guard < 200:
		guard += 1
		var c := _cell(pos[i])
		var best := -1
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				for j: int in by_cell.get(c + Vector2i(dx, dz), PackedInt32Array()):
					# (is there a way from i to j?)
					var k: int = (from_[j] as PackedInt32Array).find(i)
					if k >= 0 and d[j] < d[i] and (best < 0 or d[j] + (cost_[j] as PackedFloat32Array)[k] < d[best] + 0.001):
						if best < 0 or d[j] < d[best]:
							best = j
		if best < 0:
			break
		i = best
		if told - d[i] > 0.8 or d[i] <= want:
			told = d[i]
			if not w.clear(p + Vector3.UP * 0.45, pos[i] + Vector3.UP * 0.45) or not w.clear(p + Vector3.UP * 1.0, pos[i] + Vector3.UP * 1.0):
				break
			last = pos[i]
	return last
