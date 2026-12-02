class_name EdgeSet
extends RefCounted
## Every line the trucks or deck can ride: ledges, kerbs, coping, rails. Read from the level.

class Poly:
	var id := 0
	var pts: PackedVector3Array
	var cum: PackedFloat32Array
	var kind := "ledge"
	var surf := "concrete"
	var out := Vector3.ZERO      # horizontal direction facing away from the solid (zero for rails)
	var up := Vector3.UP
	var width := 0.0
	var closed := false
	var length := 0.0
	var name := ""
	var group := 0               # obstacle number, for scoring
	var outs: PackedVector3Array # curved edges: the open side at every point

	## A bar: nothing solid to either side. (A coping that runs all round something has no way out of its own, only one at every point: until
	## Nov 27 the seven of them were taken for bars, and nobody could stand on them.)
	func bar() -> bool:
		return out == Vector3.ZERO and outs.is_empty()


	## Horizontal direction away from the solid at arc length s; zero for rails.
	func out_at(s: float) -> Vector3:
		if outs.is_empty():
			return out
		var n := cum.size()
		var i := clampi(cum.bsearch(s) - 1, 0, n - 2)
		while i < n - 2 and s > cum[i + 1]:
			i += 1
		while i > 0 and s < cum[i]:
			i -= 1
		var l := cum[i + 1] - cum[i]
		var f := 0.0 if l < 1e-6 else clampf((s - cum[i]) / l, 0.0, 1.0)
		var o := outs[i].lerp(outs[mini(i + 1, outs.size() - 1)], f)
		o.y = 0.0
		return o.normalized() if o.length() > 0.01 else out

const CELL := 2.0

var polys: Array[Poly] = []
var seg_poly: PackedInt32Array = []
var seg_index: PackedInt32Array = []
var seg_a: PackedVector3Array = []
var seg_b: PackedVector3Array = []
var _grid := {}


func add_polyline(pts: PackedVector3Array, kind: String, surf: String, out: Vector3, up := Vector3.UP, width := 0.0, closed := false, name := "", group := 0) -> Poly:
	var p := Poly.new()
	p.id = polys.size()
	p.pts = pts
	p.kind = kind
	p.surf = surf
	p.out = out
	p.up = up
	p.width = width
	p.closed = closed
	p.name = name
	p.group = group
	var c := PackedFloat32Array([0.0])
	for i in pts.size() - 1:
		c.append(c[-1] + pts[i].distance_to(pts[i + 1]))
	p.cum = c
	p.length = c[-1]
	polys.append(p)
	return p


func build() -> void:
	seg_poly.clear()
	seg_index.clear()
	seg_a.clear()
	seg_b.clear()
	_grid.clear()
	for p in polys:
		if p.outs.is_empty() and p.has_meta("outs"):
			p.outs = p.get_meta("outs")
		for i in p.pts.size() - 1:
			var id := seg_poly.size()
			seg_poly.append(p.id)
			seg_index.append(i)
			seg_a.append(p.pts[i])
			seg_b.append(p.pts[i + 1])
			var mn := p.pts[i].min(p.pts[i + 1])
			var mx := p.pts[i].max(p.pts[i + 1])
			for gx in range(floori((mn.x - 0.6) / CELL), floori((mx.x + 0.6) / CELL) + 1):
				for gz in range(floori((mn.z - 0.6) / CELL), floori((mx.z + 0.6) / CELL) + 1):
					var key := Vector2i(gx, gz)
					if not _grid.has(key):
						_grid[key] = PackedInt32Array()
					_grid[key].append(id)


## Segment ids whose cells touch the point (0.6 m slack).
func near(p: Vector3) -> PackedInt32Array:
	var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	return _grid.get(key, PackedInt32Array())


## Segment ids in cells along a horizontal box.
func in_box(mn: Vector3, mx: Vector3) -> PackedInt32Array:
	var out := PackedInt32Array()
	var seen := {}
	for gx in range(floori(mn.x / CELL), floori(mx.x / CELL) + 1):
		for gz in range(floori(mn.z / CELL), floori(mx.z / CELL) + 1):
			var key := Vector2i(gx, gz)
			if _grid.has(key):
				for id in _grid[key]:
					if not seen.has(id):
						seen[id] = true
						out.append(id)
	return out


static func closest_t(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var d := ab.length_squared()
	if d < 1e-10:
		return 0.0
	return clampf((p - a).dot(ab) / d, 0.0, 1.0)


## Point and forward tangent at arc length s.
func at(poly: int, s: float) -> Array:
	var p := polys[poly]
	var n := p.cum.size()
	var i := clampi(p.cum.bsearch(s) - 1, 0, n - 2)
	while i < n - 2 and s > p.cum[i + 1]:
		i += 1
	while i > 0 and s < p.cum[i]:
		i -= 1
	var l := p.cum[i + 1] - p.cum[i]
	var f := 0.0 if l < 1e-6 else (s - p.cum[i]) / l
	return [p.pts[i].lerp(p.pts[i + 1], clampf(f, 0.0, 1.0)), (p.pts[i + 1] - p.pts[i]).normalized(), i]
