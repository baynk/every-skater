extends MultiMeshInstance3D
## Pigeons: three companies of them. They walk about and peck in quiet places, go up together when he comes near, and come down in another quiet place.
## They are only looked at: nothing is in their way and they are in nobody's. art: ArtDirector, whose `him` is where he is.

## Quiet, level, open places (found by rule: level, nothing within 1.4 m, hardly anybody rides there)
const SPOTS := [Vector3(-27.1, 5.0, -45.3), Vector3(7.78, 5.0, -29.76), Vector3(39.66, 0.4, 24.67), Vector3(-1.89, 3.2, 34.93), Vector3(50.67, 0.4, 23.82), Vector3(-26.06, 2.6, -5.44), Vector3(-38.26, 0.4, 26.04),
	Vector3(-7.29, 5.0, -33.48), Vector3(-30.05, 5.0, -25.08), Vector3(-14.97, 0.4, 15.08), Vector3(3.42, 0.4, 23.2), Vector3(-33.44, 2.6, 7.94), Vector3(1.92, 5.0, -49.27), Vector3(-13.66, 2.6, -5.37), Vector3(20.08, 3.2, 35.01)]
## What stands higher than they fly (x, z, width, depth)
const HIGH := [Rect2(-5.5, -21.5, 51.0, 27.0), Rect2(-37.5, -60.0, 12.0, 9.0)]
const COMPANIES := 3
const EACH := 6

var art: Node3D
var birds: Array = []                  ## {c, at, p, dir, t, from, to, secs, wait, walk}
var at := PackedInt32Array()           ## where each company is
var _rng := RandomNumberGenerator.new()
var mat: ShaderMaterial
var shade: MultiMeshInstance3D          ## what throws their shadows: the same birds with a fifth of the triangles


func _init() -> void:
	_rng.seed = 12
	name = "Pigeons"
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = body()
	multimesh.instance_count = COMPANIES * EACH
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(Vector3(-60, -5, -65), Vector3(135, 40, 110))
	mat = ShaderMaterial.new()
	mat.shader = load("res://art/shaders/pigeon.gdshader")
	multimesh.mesh.surface_set_material(0, mat)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade = MultiMeshInstance3D.new()
	shade.name = "Shade"
	shade.multimesh = MultiMesh.new()
	shade.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shade.multimesh.use_custom_data = true
	shade.multimesh.mesh = body(true)
	shade.multimesh.mesh.surface_set_material(0, mat)
	shade.multimesh.instance_count = COMPANIES * EACH
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shade.custom_aabb = custom_aabb
	add_child(shade)
	var first := [7, 5, 2]
	for c in COMPANIES:
		at.append(first[c])
		for i in EACH:
			var a := _rng.randf() * TAU
			var p: Vector3 = SPOTS[first[c]] + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.2, 1.2)
			birds.append({"c": c, "p": p, "dir": _rng.randf() * TAU, "t": -1.0, "from": p, "to": p, "secs": 1.0, "wait": _rng.randf() * 3.0, "walk": 0.0, "go": -1.0, "kind": _rng.randf()})
	_show()


## Does the straight way between two places go over what stands higher than they fly?
static func blocked(a: Vector3, b: Vector3) -> bool:
	for r: Rect2 in HIGH:
		for k in 33:
			var q := a.lerp(b, k / 32.0)
			if r.has_point(Vector2(q.x, q.z)):
				return true
	return false


## Another quiet place for a company: none of the others is there, nothing high lies on the way, and it is far from him.
func elsewhere(c: int, from: Vector3, he: Vector3) -> int:
	var best := -1
	var far := -1.0
	for k in 10:
		var i := _rng.randi() % SPOTS.size()
		if at.has(i) or blocked(from, SPOTS[i]):
			continue
		var d := (SPOTS[i] as Vector3).distance_to(he) if he.is_finite() else 10.0
		d = minf(d, 40.0) + _rng.randf() * 10.0 - 0.2 * from.distance_to(SPOTS[i])
		if d > far:
			far = d
			best = i
	return best


func _process(dt: float) -> void:
	var he: Vector3 = art.him if art != null and is_instance_valid(art) and "him" in art else Vector3.INF
	if not is_visible_in_tree():
		return
	var c := get_viewport().get_camera_3d()
	step(dt, he, c.global_position if c != null else Vector3.INF)


var _was := Vector3.INF
const AWAY := 1.25                     ## so far they keep from him and from whoever looks on


## he: where he is; eye: where the camera is.
func step(dt: float, he: Vector3, eye := Vector3.INF) -> void:
	dt = minf(dt, 0.1)
	var speed := 0.0
	if he.is_finite() and _was.is_finite() and dt > 0.0:
		speed = minf(he.distance_to(_was) / dt, 14.0)
	_was = he
	var up := PackedInt32Array()
	for b: Dictionary in birds:
		if he.is_finite() and b.t < 0.0 and b.go < 0.0 and absf(he.y - b.p.y) < 4.0 and Vector2(he.x - b.p.x, he.z - b.p.z).length() < 2.6 + 0.30 * speed and not up.has(b.c):
			up.append(b.c)
	for c in up:
		_alarm(c, he)
	for b: Dictionary in birds:
		if b.go >= 0.0:
			b.go -= dt
			if b.go < 0.0:
				b.t = 0.0
		elif b.t >= 0.0:
			b.t += dt
			if b.t >= b.secs:
				b.p = b.to
				b.t = -1.0
				b.wait = _rng.randf_range(0.5, 2.0)
			else:
				var q := _way(b, b.t / b.secs)
				var ahead := _way(b, minf(b.t / b.secs + 0.01, 1.0)) - q
				if ahead.length() > 1e-4:
					b.dir = lerp_angle(b.dir, atan2(ahead.x, ahead.z), 1.0 - exp(-dt * 9.0))
				# around him and around the lens, never through them
				var floor_ := minf((b.from as Vector3).y, (b.to as Vector3).y)
				for turn in 3:                       # off one may be onto the other
					for k: Vector3 in [he, eye]:
						if k.is_finite():
							var d := q - k
							if d.length() < AWAY:
								if d.y < -0.3 and q.y < floor_ + 0.3:
									d.y = 0.0               # under him there is the ground: out to the side
								q = k + (d.normalized() if d.length() > 0.02 else Vector3.UP) * AWAY
								q.y = maxf(q.y, floor_)
				b.p = q
		else:
			b.wait -= dt
			if b.wait < 0.0:
				b.wait = _rng.randf_range(0.6, 3.5)
				b.walk = _rng.randf_range(0.2, 0.9)
				b.dir += _rng.randf_range(-1.6, 1.6)
				# not out of its company
				var home: Vector3 = SPOTS[at[b.c]] - b.p
				if Vector2(home.x, home.z).length() > 1.2:
					b.dir = atan2(home.x, home.z) + _rng.randf_range(-0.5, 0.5)
			if b.walk > 0.0:
				b.walk -= dt
				b.p += Vector3(sin(b.dir), 0, cos(b.dir)) * 0.28 * dt
	_show()


func _alarm(c: int, he: Vector3) -> void:
	var from: Vector3 = SPOTS[at[c]]
	var to := elsewhere(c, from, he)
	if to < 0:
		return
	at[c] = to
	for b: Dictionary in birds:
		if b.c != c or b.t >= 0.0:
			continue
		b.go = _rng.randf_range(0.0, 0.30)
		b.from = b.p
		var a := _rng.randf() * TAU
		b.to = SPOTS[to] + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.2, 1.1)
		var d: Vector3 = b.from - he
		d.y = 0.0
		b.away = (d.normalized() if d.length() > 0.05 else Vector3.RIGHT).rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7))
		b.high = _rng.randf_range(6.5, 10.0)
		b.secs = 3.4 + (b.from as Vector3).distance_to(b.to) / _rng.randf_range(9.0, 11.5)


## Where it is after a share f of its flight.
func _way(b: Dictionary, f: float) -> Vector3:
	var p0: Vector3 = b.from
	var p3: Vector3 = b.to
	var top := maxf(p0.y, p3.y) + float(b.high)
	var p1: Vector3 = p0 + (b.away as Vector3) * 4.0
	p1.y = top
	var p2: Vector3 = p3 + (p0 - p3) * Vector3(1, 0, 1) * 0.18
	p2.y = top
	var g := f * f * (3.0 - 2.0 * f) * 0.55 + f * 0.45
	var u := 1.0 - g
	var q := p0 * u * u * u + p1 * 3.0 * u * u * g + p2 * 3.0 * u * g * g + p3 * g * g * g
	q.y = maxf(q.y, minf(p0.y, p3.y))
	return q


func _show() -> void:
	for i in birds.size():
		var b: Dictionary = birds[i]
		var fly: bool = b.t >= 0.0
		var pitch := 0.0
		if fly:
			var f: float = b.t / b.secs
			pitch = clampf((_way(b, minf(f + 0.02, 1.0)).y - _way(b, f).y) * 0.6, -0.6, 0.8)
		var basis := Basis(Vector3.UP, b.dir) * Basis(Vector3.RIGHT, -pitch)
		multimesh.set_instance_transform(i, Transform3D(basis, b.p))
		shade.multimesh.set_instance_transform(i, Transform3D(basis, b.p))
		# how far its wings are out, its own time, how hard it beats them, which of them it is
		var out := 1.0 if fly else 0.0
		var hard := 0.0
		if fly:
			var f: float = b.t / b.secs
			hard = 1.0 if f < 0.35 or f > 0.90 else 0.35 + 0.35 * sin(f * 25.0 + b.kind * 20.0)
		multimesh.set_instance_custom_data(i, Color(out, b.kind, hard, 1.0 if b.walk > 0.0 else 0.0))
		shade.multimesh.set_instance_custom_data(i, Color(out, b.kind, hard, 1.0 if b.walk > 0.0 else 0.0))


## A pigeon: looks along +z, stands on the ground at y 0. UV.x -1..1 how far out on a wing (0: not a wing), UV.y 1 the head, half the neck (which shines). UV2: of a wing how far from its front edge to its back one, of the body round it and along it. COLOR what it looks like.
## few: for its shadow.
static func body(few := false) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	# rings along a line: [y, z, half its width, half its height, colour, head]
	var loft := func(rows: Array, x0: float, sides: int) -> void:
		var o := v.size()
		if few:
			sides = mini(sides, 5)
			rows = range(rows.size()).filter(func(j: int) -> bool: return j % 3 == 0 or j == rows.size() - 1).map(func(j: int) -> Array: return rows[j])
		for j in rows.size():
			var r: Array = rows[j]
			var a: Array = rows[maxi(j - 1, 0)]
			var b: Array = rows[mini(j + 1, rows.size() - 1)]
			var t := Vector3(0, b[0] - a[0], b[1] - a[1]).normalized()
			var up := t.cross(Vector3.RIGHT).normalized()
			if up.y < 0.0:
				up = -up
			var grow := Vector2((b[2] - a[2]), (b[3] - a[3])) / maxf(Vector2(b[0] - a[0], b[1] - a[1]).length(), 1e-4)
			for i in sides + 1:
				var w := TAU * i / sides
				v.append(Vector3(x0, r[0], r[1]) + Vector3.RIGHT * cos(w) * r[2] + up * sin(w) * r[3])
				var d := (Vector3.RIGHT * cos(w) / maxf(r[2], 1e-4) + up * sin(w) / maxf(r[3], 1e-4)).normalized()
				n.append((d - t * 0.5 * (grow.x + grow.y)).normalized())
				uv.append(Vector2(0.0, r[5]))
				uv2.append(Vector2(w / TAU, r[1] * 10.0))
				col.append(r[4])
		for j in rows.size() - 1:
			for i in sides:
				var a := o + j * (sides + 1) + i
				ix.append_array([a, a + sides + 1, a + 1, a + 1, a + sides + 1, a + sides + 2])
	var grey := Color(0.125, 0.135, 0.150)
	var back := Color(0.165, 0.175, 0.190)
	var breast := Color(0.105, 0.092, 0.102)
	var green := Color(0.040, 0.085, 0.066)
	var purple := Color(0.082, 0.072, 0.090)
	var head := Color(0.078, 0.088, 0.104)
	loft.call([[0.119, -0.152, 0.004, 0.003, back, 0.0], [0.120, -0.140, 0.020, 0.013, back, 0.0], [0.119, -0.105, 0.036, 0.030, back, 0.0], [0.116, -0.060, 0.050, 0.048, grey, 0.0], [0.113, -0.010, 0.057, 0.059, grey, 0.0],
		[0.114, 0.035, 0.056, 0.061, breast, 0.0], [0.122, 0.068, 0.050, 0.055, breast, 0.15], [0.139, 0.091, 0.039, 0.043, purple, 0.5], [0.160, 0.103, 0.031, 0.033, green, 0.5], [0.181, 0.110, 0.0265, 0.0275, green, 0.6],
		[0.198, 0.116, 0.0255, 0.0265, head, 1.0], [0.209, 0.125, 0.0260, 0.0265, head, 1.0], [0.2125, 0.138, 0.0215, 0.0215, head, 1.0], [0.2095, 0.149, 0.0125, 0.0120, head, 1.0], [0.2065, 0.154, 0.0075, 0.0070, Color(0.40, 0.39, 0.37), 1.0],
		[0.2040, 0.160, 0.0052, 0.0050, Color(0.10, 0.09, 0.09), 1.0], [0.1995, 0.1695, 0.0012, 0.0014, Color(0.07, 0.06, 0.06), 1.0]], 0.0, 14)
	var red := Color(0.26, 0.070, 0.055)
	for s: float in [-1.0, 1.0]:
		# an eye, a leg, three toes
		loft.call([[0.2045, 0.1285, 0.0005, 0.0005, Color(0.35, 0.12, 0.03), 1.0], [0.2080, 0.1290, 0.0042, 0.0042, Color(0.35, 0.12, 0.03), 1.0], [0.2115, 0.1285, 0.0005, 0.0005, Color(0.02, 0.02, 0.02), 1.0]], 0.0235 * s, 6)
		loft.call([[0.072, -0.004, 0.0105, 0.0105, grey, 0.0], [0.050, 0.004, 0.0052, 0.0052, red, 0.0], [0.006, 0.010, 0.0040, 0.0040, red, 0.0]], 0.023 * s, 6)
		for k in (0 if few else 3):
			var o := v.size()
			var a := (k - 1) * 0.55
			var tip := Vector3(0.023 * s + sin(a) * 0.030, 0.0015, 0.010 + cos(a) * 0.032)
			var side := Vector3(cos(a), 0, -sin(a)) * 0.0035
			for q: Vector3 in [Vector3(0.023 * s, 0.006, 0.010) - side, Vector3(0.023 * s, 0.006, 0.010) + side, tip]:
				v.append(q)
				n.append(Vector3.UP)
				uv.append(Vector2.ZERO)
				uv2.append(Vector2(0.0, 9.0))
				col.append(red)
			ix.append_array([o, o + 1, o + 2])
	# tail and wings: thin, two-sided, in rows from the body outwards
	var sheet := func(rows: Array, wing: Array, colours: Array, across: int) -> void:
		var o := v.size()
		var cols: Array = [0, across / 2, across - 1] if few else range(across)
		var js: Array = range(rows.size()).filter(func(j: int) -> bool: return not few or j % 3 == 0 or j == rows.size() - 1)
		for j: int in js:
			for i: int in cols:
				v.append(rows[j][i])
				n.append(Vector3(0, 1, 0))
				uv.append(Vector2(wing[j], 0.0))
				uv2.append(Vector2(float(i) / (across - 1), 9.0))
				col.append(colours[j][i])
		var w := cols.size()
		for j in js.size() - 1:
			for i in w - 1:
				var a := o + j * w + i
				ix.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var dark := Color(0.030, 0.031, 0.036)
	var pale := Color(0.30, 0.305, 0.315)
	var mid := Color(0.215, 0.222, 0.235)
	var tail: Array = []
	var tail_c: Array = []
	for r: Array in [[-0.105, 0.026, back], [-0.150, 0.036, grey], [-0.186, 0.042, grey], [-0.190, 0.0425, dark], [-0.215, 0.044, dark], [-0.219, 0.042, pale]]:
		var row: Array = []
		var rc: Array = []
		for i in 5:
			var f := (2 - i) / 2.0
			row.append(Vector3(f * r[1], 0.116 - 0.006 * f * f + 0.10 * (r[0] + 0.105), r[0] + 0.012 * f * f))
			rc.append(r[2])
		tail.append(row)
		tail_c.append(rc)
	sheet.call(tail, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], tail_c, 5)
	for s: float in [-1.0, 1.0]:
		var rows: Array = []
		var rc: Array = []
		var ws: Array = []
		# [how far out, its front edge, its back edge]: arm, wrist, hand; two black bars on the arm, black tips
		for r: Array in [[0.10, 0.075, -0.070], [0.25, 0.082, -0.074], [0.42, 0.092, -0.078], [0.55, 0.094, -0.078], [0.70, 0.070, -0.082], [0.84, 0.030, -0.080], [0.94, -0.012, -0.072], [1.0, -0.045, -0.060]]:
			var x: float = 0.335 * r[0]
			var row: Array = []
			var c5: Array = []
			for i in 7:
				var f := i / 6.0
				row.append(Vector3(x * s, 0.151 - 0.010 * f * f + 0.004 * sin(f * PI), lerpf(r[1], r[2], f)))
				var c := mid.lerp(pale, 0.5 - 0.5 * f)
				if r[0] < 0.5 and (i == 3 or i == 5):
					c = dark
				elif r[0] > 0.6:
					c = mid.lerp(dark, clampf((r[0] - 0.6) * 1.6 + 0.6 * f, 0.0, 1.0))
				elif i == 6:
					c = grey
				c5.append(c)
			rows.append(row)
			rc.append(c5)
			ws.append(s * r[0])
		sheet.call(rows, ws, rc, 7)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
