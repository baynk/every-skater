class_name TestKit
extends RefCounted
## Plain shapes for headless physics tests. Everything is triangles in static bodies,
## exactly like the real level, so the tests exercise the same queries.

var root: Node3D
var tris := {}          # surf -> PackedVector3Array
var tris_group := {}    # surf|group -> PackedVector3Array, what collision is built from
var group := 0          # obstacle number given to whatever is added next
var edges: Array = []   # dictionaries for EdgeSet.add_polyline


func _init(parent: Node3D) -> void:
	root = Node3D.new()
	root.name = "TestWorld"
	parent.add_child(root)


func tri(surf: String, a: Vector3, b: Vector3, c: Vector3) -> void:
	if not tris.has(surf):
		tris[surf] = PackedVector3Array()
	tris[surf].append_array(PackedVector3Array([a, b, c]))
	var key := "%s|%d" % [surf, group]
	if not tris_group.has(key):
		tris_group[key] = PackedVector3Array()
	# the level's triangles (tools/level: corners counter-clockwise seen from outside) are the other way round than what is drawn here;
	# what an engine calls the front of a triangle is the clockwise side: what is met here is as it is there
	tris_group[key].append_array(PackedVector3Array([a, c, b]))


func quad(surf: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri(surf, a, b, c)
	tri(surf, a, c, d)


func plane(surf: String, x0: float, z0: float, x1: float, z1: float, y := 0.0) -> void:
	quad(surf, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1))


func box(surf: String, mn: Vector3, mx: Vector3, grind := true) -> void:
	var a := Vector3(mn.x, mx.y, mn.z)
	var b := Vector3(mx.x, mx.y, mn.z)
	var c := Vector3(mx.x, mx.y, mx.z)
	var d := Vector3(mn.x, mx.y, mx.z)
	var a0 := Vector3(mn.x, mn.y, mn.z)
	var b0 := Vector3(mx.x, mn.y, mn.z)
	var c0 := Vector3(mx.x, mn.y, mx.z)
	var d0 := Vector3(mn.x, mn.y, mx.z)
	quad(surf, a, b, c, d)
	quad(surf, a0, b0, b, a)
	quad(surf, b0, c0, c, b)
	quad(surf, c0, d0, d, c)
	quad(surf, d0, a0, a, d)
	if grind:
		for e in [[a, b, Vector3(0, 0, -1)], [b, c, Vector3(1, 0, 0)], [c, d, Vector3(0, 0, 1)], [d, a, Vector3(-1, 0, 0)]]:
			edges.append({"pts": PackedVector3Array([e[0], e[1]]), "kind": "ledge", "surf": surf, "out": e[2], "up": Vector3.UP, "width": 0.0, "group": group})


## Round bar along a polyline (collision as an octagonal tube) with posts.
func rail(surf: String, pts: PackedVector3Array, r := 0.025, posts := true) -> void:
	for i in pts.size() - 1:
		var p := pts[i]
		var q := pts[i + 1]
		var t := (q - p).normalized()
		var side := t.cross(Vector3.UP).normalized()
		var up := side.cross(t).normalized()
		for k in 8:
			var a0 := TAU * k / 8.0
			var a1 := TAU * (k + 1) / 8.0
			var o0 := side * cos(a0) * r + up * sin(a0) * r
			var o1 := side * cos(a1) * r + up * sin(a1) * r
			quad(surf, p + o0, p + o1, q + o1, q + o0)
	if posts:
		for p in [pts[0], pts[pts.size() - 1]]:
			_post(surf, p, r)
	var tp := PackedVector3Array()
	for p in pts:
		tp.append(p + Vector3.UP * r)
	edges.append({"pts": tp, "kind": "rail", "surf": surf, "out": Vector3.ZERO, "up": Vector3.UP, "width": r * 2.0, "group": group})


func _post(surf: String, top: Vector3, r: float) -> void:
	var y0 := 0.0
	for k in 6:
		var a0 := TAU * k / 6.0
		var a1 := TAU * (k + 1) / 6.0
		var o0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var o1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		quad(surf, Vector3(top.x, y0, top.z) + o0, Vector3(top.x, y0, top.z) + o1, top + o1, top + o0)


## Quarter pipe rising along +dir from base line centre `base`, width along `side`.
## arc_deg = 90 is vert. Deck behind it. Returns lip height.
func quarter(surf: String, base: Vector3, dir: Vector3, width: float, radius: float, arc_deg: float, deck := 2.0, vert := 0.0, seg := 48) -> float:
	var side := dir.cross(Vector3.UP).normalized()
	var prof: Array[Vector2] = []
	for i in seg + 1:
		var a := deg_to_rad(arc_deg) * i / seg
		prof.append(Vector2(radius * sin(a), radius * (1.0 - cos(a))))
	if vert > 0.0:
		prof.append(prof[-1] + Vector2(0, vert))
	var h := prof[-1].y
	for i in prof.size() - 1:
		var p0 := base + dir * prof[i].x + Vector3.UP * prof[i].y
		var p1 := base + dir * prof[i + 1].x + Vector3.UP * prof[i + 1].y
		quad(surf, p0 - side * width * 0.5, p0 + side * width * 0.5, p1 + side * width * 0.5, p1 - side * width * 0.5)
	var lip := base + dir * prof[-1].x + Vector3.UP * h
	var l0 := lip - side * width * 0.5
	var l1 := lip + side * width * 0.5
	quad(surf, l0, l1, l1 + dir * deck, l0 + dir * deck)
	# back and sides so nothing is hollow
	quad(surf, l0 + dir * deck, l1 + dir * deck, l1 + dir * deck - Vector3.UP * h, l0 + dir * deck - Vector3.UP * h)
	for s: float in [-1.0, 1.0]:
		for i in prof.size() - 1:
			var p0 := base + dir * prof[i].x + Vector3.UP * prof[i].y + side * width * 0.5 * s
			var p1 := base + dir * prof[i + 1].x + Vector3.UP * prof[i + 1].y + side * width * 0.5 * s
			var q0 := base + dir * prof[i].x + side * width * 0.5 * s
			var q1 := base + dir * prof[i + 1].x + side * width * 0.5 * s
			quad(surf, p0, p1, q1, q0)
		var d0: Vector3 = lip + side * width * 0.5 * s
		quad(surf, d0, d0 + dir * deck, d0 + dir * deck - Vector3.UP * h, d0 - Vector3.UP * h)
	edges.append({"pts": PackedVector3Array([l0, l1]), "kind": "coping", "surf": surf, "out": -dir, "up": Vector3.UP, "width": 0.0, "group": group})
	return h


## Flat bank rising along dir.
func bank(surf: String, base: Vector3, dir: Vector3, width: float, height: float, deg: float, deck := 3.0) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var run := height / tan(deg_to_rad(deg))
	var l := base - side * width * 0.5
	var r := base + side * width * 0.5
	var lt := l + dir * run + Vector3.UP * height
	var rt := r + dir * run + Vector3.UP * height
	quad(surf, l, r, rt, lt)
	if deck > 0.0:
		quad(surf, lt, rt, rt + dir * deck, lt + dir * deck)
		quad(surf, lt + dir * deck, rt + dir * deck, rt + dir * deck - Vector3.UP * height, lt + dir * deck - Vector3.UP * height)
	for p in [[l, lt], [r, rt]]:
		var b0: Vector3 = p[0]
		var t0: Vector3 = p[1]
		tri(surf, b0, t0, t0 - Vector3.UP * height)


## Stairs descending along dir from top edge centre `top`.
func stairs(surf: String, top: Vector3, dir: Vector3, width: float, n: int, rise := 0.15, run := 0.32) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	for i in n:
		var y := top.y - rise * i
		var p := Vector3(top.x, y, top.z) + dir * run * i
		var a := p - side * width * 0.5
		var b := p + side * width * 0.5
		quad(surf, a, b, b - Vector3.UP * rise, a - Vector3.UP * rise)
		if i < n - 1:
			var a1 := a - Vector3.UP * rise
			var b1 := b - Vector3.UP * rise
			quad(surf, a1, b1, b1 + dir * run, a1 + dir * run)


func commit() -> void:
	for key: String in tris_group:
		var surf := key.get_slice("|", 0)
		var body := StaticBody3D.new()
		body.name = "col_" + key.replace("|", "_")
		body.set_meta("surf", surf)
		body.set_meta("group", int(key.get_slice("|", 1)))
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(tris_group[key])
		sh.backface_collision = true
		var cs := CollisionShape3D.new()
		cs.shape = sh
		body.add_child(cs)
		root.add_child(body)
