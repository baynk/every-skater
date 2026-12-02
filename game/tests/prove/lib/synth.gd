extends RefCounted
## Made-up levels with known faults, for testing the checkers. Faces are wound outwards like the real level.

var parts: Array = []
var edges: Array = []
var meta := {"zones": [], "spawns": [], "gaps": [], "groups": {}}
var _cur := {}
var group := 0
var surf := "concrete"


func part(name: String, s := "", g := -1) -> void:
	_cur = {"name": name, "zone": "lot", "surf": surf if s == "" else s, "group": group if g < 0 else g, "tris": PackedVector3Array()}
	parts.append(_cur)


## (b-a)x(c-a) is the open side.
func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	_cur.tris.append_array(PackedVector3Array([a, b, c]))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri(a, b, c)
	tri(a, c, d)


## Level sheet facing up.
func floor_(x0: float, z0: float, x1: float, z1: float, y := 0.0) -> void:
	quad(Vector3(x0, y, z0), Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0))


## `skip` faces are left out: "top" "bottom" "xn" "xp" "zn" "zp".
func box(mn: Vector3, mx: Vector3, skip: Array = []) -> void:
	var v := [Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)]
	var q := {"zn": [0, 3, 2, 1], "zp": [4, 5, 6, 7], "bottom": [0, 1, 5, 4], "top": [3, 7, 6, 2], "xn": [0, 4, 7, 3], "xp": [1, 2, 6, 5]}
	for f in q:
		if not skip.has(f):
			var i: Array = q[f]
			quad(v[i[0]], v[i[1]], v[i[2]], v[i[3]])


## Edges round the top of a box.
func box_edges(mn: Vector3, mx: Vector3, name := "", kind := "ledge") -> void:
	var a := Vector3(mn.x, mx.y, mn.z)
	var b := Vector3(mx.x, mx.y, mn.z)
	var c := Vector3(mx.x, mx.y, mx.z)
	var d := Vector3(mn.x, mx.y, mx.z)
	for e in [[a, b, Vector3(0, 0, -1)], [b, c, Vector3(1, 0, 0)], [c, d, Vector3(0, 0, 1)], [d, a, Vector3(-1, 0, 0)]]:
		edge([e[0], e[1]], e[2], name, kind)


func edge(pts: Array, out: Vector3, name := "", kind := "ledge") -> void:
	edges.append({"pts": PackedVector3Array(pts), "kind": kind, "surf": _cur.surf, "out": out, "up": Vector3.UP, "width": 0.0, "closed": false, "group": group, "name": name})


## Round bar along a straight line, eight sides, capped, with its edge on top.
func bar(p: Vector3, q: Vector3, r := 0.03, with_edge := true, name := "") -> void:
	var t := (q - p).normalized()
	var side := t.cross(Vector3.UP).normalized()
	var up := side.cross(t).normalized()
	var n := 8
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var o0 := (side * cos(a0) + up * sin(a0)) * r
		var o1 := (side * cos(a1) + up * sin(a1)) * r
		quad(p + o0, q + o0, q + o1, p + o1)
		tri(p, p + o0, p + o1)
		tri(q, q + o1, q + o0)
	if with_edge:
		edges.append({"pts": PackedVector3Array([p + Vector3.UP * r, q + Vector3.UP * r]), "kind": "rail", "surf": _cur.surf, "out": Vector3.ZERO, "up": Vector3.UP, "width": r * 2.0, "closed": false, "group": group, "name": name})


## Round and upright from a to b, n sides, with a lid.
func tube(a: Vector3, b: Vector3, r: float, n := 16) -> void:
	for k in n:
		var t0 := TAU * k / n
		var t1 := TAU * (k + 1) / n
		var o0 := Vector3(cos(t0), 0, sin(t0)) * r
		var o1 := Vector3(cos(t1), 0, sin(t1)) * r
		quad(a + o0, b + o0, b + o1, a + o1)
		tri(b, b + o1, b + o0)


## Bank rising along +x from x0 to x1, between z0 and z1, from y0 to y1.
func slope_x(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	quad(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0))


## Quarter pipe rising along +x from x0, radius r, angle deg; returns the lip point (x, y).
func quarter_x(x0: float, z0: float, z1: float, r: float, deg: float, seg := 40) -> Vector2:
	var last := Vector2(x0, 0)
	for i in seg:
		var a := deg_to_rad(deg) * (i + 1) / seg
		var q := Vector2(x0 + r * sin(a), r * (1.0 - cos(a)))
		slope_x(last.x, q.x, z0, z1, last.y, q.y)
		last = q
	return last


func world(parent: Node):
	var w = load("res://tests/prove/lib/world.gd").new()
	w.load_parts(parent, parts, edges, meta)
	return w
