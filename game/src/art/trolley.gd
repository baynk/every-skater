extends Node3D
## The works' tram: a small electric engine that draws two flat wagons over the viaduct now and then, out of the wood and into it again. Only looked at. Whoever makes sounds: `rolls` says when it
## moves, `at` where its middle is, `speed` how fast.

const DECK := 15.4                     ## the viaduct's upper face
const Z := 20.5                        ## its middle
const FROM := -236.0                   ## its copies end in the woods (tools/art/land.py: viaduct)
const TO := 250.0
const LONG := 19.0                     ## engine and wagons
const SPEED := 3.6
const WAIT := 38.0                     ## out of sight, before it comes back

var t := 0.0
var dir := 1.0
var wait := 0.0
var rolls := true
var speed := SPEED
var at := Vector3.ZERO
var mat: ShaderMaterial


func _init() -> void:
	name = "Trolley"
	mat = ShaderMaterial.new()
	mat.shader = load("res://art/shaders/trolley.gdshader")
	var m := MeshInstance3D.new()
	m.mesh = train()
	m.mesh.surface_set_material(0, mat)
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	# (a run begins with it in the trees on the left: in sight after ten seconds)
	t = 118.0
	_put()


func _process(dt: float) -> void:
	step(minf(dt, 0.1))


func step(dt: float) -> void:
	if wait > 0.0:
		wait -= dt
		rolls = false
		if wait <= 0.0:
			dir = -dir
			t = 0.0
			rolls = true
		return
	t += dt * SPEED
	if t >= TO - FROM:
		t = TO - FROM
		wait = WAIT
	_put()


func _put() -> void:
	var x := FROM + t if dir > 0.0 else TO - t
	at = Vector3(x, DECK, Z)
	position = at
	rotation.y = 0.0 if dir > 0.0 else PI
	visible = absf(x - 8.0) < 250.0


## It runs along +x, its middle at 0, the rails' top at y 0. COLOR its colours (alpha: how rough).
static func train() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(a: Vector3, b: Vector3, c: Color, taper := Vector2.ZERO) -> void:
		# taper: how far the upper edges stand in, along and across
		var p: Array[Vector3] = []
		for k in 8:
			var top := (k & 2) != 0
			var q := Vector3(b.x if k & 1 else a.x, b.y if top else a.y, b.z if k & 4 else a.z)
			if top:
				q.x += taper.x if not (k & 1) else -taper.x
				q.z += taper.y if not (k & 4) else -taper.y
			p.append(q)
		for f: Array in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]:
			var nn := (p[f[2]] - p[f[0]]).cross(p[f[1]] - p[f[0]]).normalized()
			var mid := (p[f[0]] + p[f[2]]) / 2.0 - (a + b) / 2.0
			var turn := nn.dot(mid) < 0.0
			if turn:
				nn = -nn
			for k: int in ([0, 1, 2, 0, 2, 3] if not turn else [0, 2, 1, 0, 3, 2]):
				st.set_normal(nn)
				st.set_color(c)
				st.add_vertex(p[f[k]])
	var wheel := func(x: float, z: float, r: float, c: Color) -> void:
		for i in 16:
			var a := TAU * i / 16.0
			var b := TAU * (i + 1) / 16.0
			var s := signf(z)
			var o := Vector3(x, r, z)
			var tri: Array[Vector3] = [o, o + Vector3(cos(a), sin(a), 0) * r, o + Vector3(cos(b), sin(b), 0) * r]
			for k: int in ([0, 2, 1] if s > 0.0 else [0, 1, 2]):
				st.set_normal(Vector3(0, 0, s))
				st.set_color(c)
				st.add_vertex(tri[k])
	var green := Color(0.040, 0.088, 0.070, 0.45)
	var cream := Color(0.42, 0.38, 0.29, 0.6)
	var black := Color(0.018, 0.018, 0.019, 0.7)
	var steel := Color(0.085, 0.082, 0.080, 0.5)
	var rust := Color(0.115, 0.058, 0.034, 0.9)
	var wood := Color(0.165, 0.118, 0.070, 0.9)
	var glass := Color(0.020, 0.026, 0.030, 0.08)
	var lamp := Color(0.60, 0.52, 0.36, 0.3)
	# the engine: frame, two hoods, a cab between them, its bow on the roof
	box.call(Vector3(4.2, 0.42, -0.95), Vector3(9.3, 0.80, 0.95), black)
	box.call(Vector3(4.35, 0.80, -0.78), Vector3(5.85, 1.62, 0.78), green, Vector2(0.10, 0.16))
	box.call(Vector3(7.65, 0.80, -0.78), Vector3(9.15, 1.62, 0.78), green, Vector2(0.10, 0.16))
	box.call(Vector3(5.85, 0.80, -0.98), Vector3(7.65, 1.72, 0.98), green)
	box.call(Vector3(5.90, 1.72, -0.95), Vector3(7.60, 2.42, 0.95), cream)
	for z: float in [-1.0, 1.0]:
		for x: float in [6.05, 6.80]:
			box.call(Vector3(x, 1.80, 0.945 * z - 0.012), Vector3(x + 0.62, 2.34, 0.945 * z + 0.012), glass)
	for x: float in [5.89, 7.61]:
		for z: float in [-0.80, 0.12]:
			box.call(Vector3(x - 0.012, 1.80, z), Vector3(x + 0.012, 2.34, z + 0.68), glass)
	box.call(Vector3(5.70, 2.42, -1.06), Vector3(7.80, 2.52, 1.06), steel, Vector2(0.05, 0.22))
	for x: float in [4.33, 9.17]:
		box.call(Vector3(x - 0.06, 1.30, -0.13), Vector3(x + 0.06, 1.52, 0.13), lamp)
		box.call(Vector3(x - 0.16, 0.50, -0.72), Vector3(x + 0.16, 0.70, 0.72), steel)
	# two bars up to the wire and the bow
	for z: float in [-0.5, 0.5]:
		box.call(Vector3(6.70, 2.52, z - 0.02), Vector3(6.75, 3.30, z + 0.02), steel)
	box.call(Vector3(6.66, 3.28, -0.72), Vector3(6.79, 3.33, 0.72), steel)
	for x: float in [5.1, 8.4]:
		for z: float in [-0.72, 0.72]:
			wheel.call(x, z, 0.36, rust)
	# two flat wagons: one with squared timber under a chain, one with a spare rack and two drums
	for w in 2:
		var x0 := 3.55 - 6.6 * w
		box.call(Vector3(x0 - 5.9, 0.55, -0.98), Vector3(x0, 0.78, 0.98), rust)
		box.call(Vector3(x0 - 5.9, 0.78, -0.94), Vector3(x0, 0.84, 0.94), wood)
		box.call(Vector3(x0 - 0.02, 0.56, -0.10), Vector3(x0 + 0.70, 0.68, 0.10), black)
		for x: float in [x0 - 4.9, x0 - 1.0]:
			for z: float in [-0.72, 0.72]:
				wheel.call(x, z, 0.32, rust)
		if w == 0:
			for r in 3:
				for k in 5 - r:
					var z0 := -0.80 + 0.17 * r + k * 0.33
					var l := 0.12 * ((k * 7 + r * 3) % 4)
					box.call(Vector3(x0 - 5.6 + l, 0.86 + 0.28 * r, z0), Vector3(x0 - 0.35 - l * 0.5, 1.12 + 0.28 * r, z0 + 0.30), wood.lerp(Color(0.10, 0.075, 0.050, 0.9), ((k * 5 + r * 2) % 5) / 5.0))
			for x: float in [x0 - 4.4, x0 - 1.6]:
				for z: float in [-0.95, 0.95]:
					box.call(Vector3(x - 0.05, 0.60, z - 0.04), Vector3(x + 0.05, 1.75, z + 0.04), steel)
		else:
			for k in 9:
				box.call(Vector3(x0 - 5.4, 0.86 + 0.02 * (k % 2), -0.72 + 0.17 * k), Vector3(x0 - 2.4, 0.94 + 0.02 * (k % 2), -0.66 + 0.17 * k), rust)
			box.call(Vector3(x0 - 5.2, 0.96, -0.76), Vector3(x0 - 5.05, 1.06, 0.76), rust)
			box.call(Vector3(x0 - 2.8, 0.96, -0.76), Vector3(x0 - 2.65, 1.06, 0.76), rust)
			for k in 2:
				box.call(Vector3(x0 - 1.75 + 0.80 * k, 0.86, -0.30 + 0.28 * k), Vector3(x0 - 1.20 + 0.80 * k, 1.74, 0.26 + 0.28 * k), Color(0.052, 0.110, 0.108, 0.5), Vector2(0.03, 0.03))
	st.index()
	return st.commit()
