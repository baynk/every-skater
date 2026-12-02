extends Node3D
## Dust and water the game throws up. ArtDirector.current.fx.landed(...) and so on; every call is cheap and nothing is simulated on the CPU.

const N := 224
const NW := 1200
const NG := 256
const GROUND := {"brick": Color(0.34, 0.275, 0.235), "tile": Color(0.34, 0.31, 0.265), "leaves": Color(0.26, 0.19, 0.13), "wood": Color(0.34, 0.28, 0.21), "bark": Color(0.34, 0.28, 0.21), "": Color(0.40, 0.387, 0.367)}

var mm: MultiMesh
var mat: ShaderMaterial
var now := 0.0
var _k := 0
var _rng := RandomNumberGenerator.new()
var _owed := 0.0
var _fell_n := 0
var _fell_at := -9.0
var thrown := {"puff": 0, "grain": 0, "spark": 0}        ## how much of each so far
var puff_from := PackedVector3Array()  ## where each puff was thrown, and how far from there it reaches
var puff_reach := PackedFloat32Array()
var grit_from := PackedVector3Array()  ## where each grain or spark was thrown, and when
var grit_when := PackedFloat32Array()
var grit_at := PackedVector3Array()    ## where it is now, and how fast
var grit_vel := PackedVector3Array()
var grit_end := PackedFloat32Array()   ## when it is out
var gm: MultiMesh                      ## grains and sparks in the air: flown here, one by one, a few dozen at most
var gmat: ShaderMaterial
var _g := 0
var _gshape: Array[Vector3] = []       ## half as wide as it is, 0 a grain or 1 a spark, length drawn per m/s
var _gcol: Array[Vector3] = []
var _gbright := PackedFloat32Array()
var _stamp := 0
var _grit: MultiMeshInstance3D
var _grit_until := 0.5
var _grind_at := -9.0
var _spark_owed := 0.0
var _grain_owed := 0.0
var _dust_owed := 0.0
var wm: MultiMesh                      ## water in the air
var wmat: ShaderMaterial
var water: ShaderMaterial              ## the river's surface (ArtDirector sets it)
var splashes: Array = []               ## the last few: {at, hard, t}
var _w := 0
var _wet: MultiMeshInstance3D
var _wet_until := 0.5                  ## nothing in the air any more after this: not drawn (the first half second makes the pipelines)
var _hits := PackedVector4Array()


func _init() -> void:
	name = "Fx"
	_rng.seed = 11
	puff_from.resize(N)
	puff_reach.resize(N)
	grit_from.resize(NG)
	grit_when.resize(NG)
	grit_at.resize(NG)
	grit_vel.resize(NG)
	grit_end.resize(NG)
	_gshape.resize(NG)
	_gcol.resize(NG)
	_gbright.resize(NG)
	mat = ShaderMaterial.new()
	mat.shader = load("res://art/shaders/dust.gdshader")
	var q := QuadMesh.new()
	q.material = mat
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = N
	for i in N:
		mm.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	_drawn(mm)
	gmat = ShaderMaterial.new()
	gmat.shader = load("res://art/shaders/grit.gdshader")
	var g := QuadMesh.new()
	g.material = gmat
	gm = MultiMesh.new()
	gm.transform_format = MultiMesh.TRANSFORM_3D
	gm.use_custom_data = true
	gm.mesh = g
	gm.instance_count = NG
	for i in NG:
		gm.set_instance_custom_data(i, Color(-1, 1, 0, 0))
	_grit = _drawn(gm)
	wmat = ShaderMaterial.new()
	wmat.shader = load("res://art/shaders/splash.gdshader")
	var w := QuadMesh.new()
	w.material = wmat
	wm = MultiMesh.new()
	wm.transform_format = MultiMesh.TRANSFORM_3D
	wm.use_custom_data = true
	wm.mesh = w
	wm.instance_count = NW
	for i in NW:
		wm.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	_wet = _drawn(wm)


func _drawn(m: MultiMesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 300, 800))
	add_child(node)
	return node


func _process(dt: float) -> void:
	now += dt
	mat.set_shader_parameter("now", now)
	_grit.visible = now < _grit_until
	if _grit.visible:
		_fly(dt)
	_wet.visible = now < _wet_until
	if _wet.visible:
		wmat.set_shader_parameter("now", now)
	if not _hits.is_empty() and water != null:
		while not _hits.is_empty() and now - _hits[0].z > 9.0:
			_hits.remove_at(0)
			_send()
		water.set_shader_parameter("now", now)


## Nothing in the air and nothing on the water.
func clear() -> void:
	for i in N:
		mm.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	for i in NG:
		_gbright[i] = 0.0
		gm.set_instance_custom_data(i, Color(-1, 1, 0, 0))
	for i in NW:
		wm.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	thrown = {"puff": 0, "grain": 0, "spark": 0}
	splashes.clear()
	_hits.clear()
	_send()
	_grit_until = now
	_wet_until = now


func tint(surface: String) -> Color:
	for k in GROUND:
		if k != "" and surface.contains(k):
			return GROUND[k]
	return GROUND[""]


func puff(p: Vector3, v: Vector3, size: float, secs: float, thick: float, col: Color, rise := 0.06) -> void:
	thrown.puff += 1
	_k = (_k + 1) % N
	puff_from[_k] = p
	puff_reach[_k] = v.length() / 4.5 + 0.5 * size * 1.95
	mm.set_instance_transform(_k, Transform3D(Basis(v, Vector3(size, rise, 0), Vector3(0, 0, 1)), p))
	mm.set_instance_custom_data(_k, Color(now, secs, _rng.randf(), thick))
	mm.set_instance_color(_k, col)


## All four wheels come down. hard 0..1 (1 = a drop of two metres or more). fwd = the way the board points.
func landed(p: Vector3, n: Vector3, v: Vector3, hard: float, surface := "", fwd := Vector3.ZERO) -> void:
	var c := tint(surface)
	var f := (fwd if fwd.length() > 0.1 else v).slide(n).normalized()
	for e: float in [-0.22, 0.22]:
		for i in int(2 + 3 * hard):
			var a := _rng.randf() * TAU
			var t := n.cross(f).normalized() if f.length() > 0.1 else Vector3.RIGHT
			var d := (f * cos(a) + t * sin(a)) * _rng.randf_range(0.4, 1.6) * (0.5 + hard)
			puff(p + f * e + n * 0.06 + d * 0.04, d + v * 0.25 + n * 0.15, _rng.randf_range(0.18, 0.38) * (0.7 + 0.6 * hard), _rng.randf_range(0.5, 1.1) * (0.7 + 0.6 * hard), _rng.randf_range(0.035, 0.085) * (0.35 + 0.65 * hard), c)


## Wheels or a tail scraping sideways: call every frame while it lasts. hard 0..1.
func scraped(p: Vector3, v: Vector3, dt: float, hard := 0.6, surface := "") -> void:
	_owed += dt * 46.0 * hard
	var c := tint(surface)
	while _owed > 1.0:
		_owed -= 1.0
		var d := Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.5, _rng.randfn()) * 0.22
		puff(p + d * 0.12 + Vector3.UP * 0.02, v * _rng.randf_range(0.15, 0.4) + d, _rng.randf_range(0.10, 0.22), _rng.randf_range(0.45, 1.0), _rng.randf_range(0.08, 0.20) * (0.5 + 0.5 * hard), c)


## Trucks or deck along an edge: call every frame while it lasts. `at`: where they touch it (one place to three). Iron on steel throws sparks, iron on
## stone takes grains and a breath of dust off it, wood gives nothing.
func grinding(p: Vector3, v: Vector3, dt: float, surface := "", at := PackedVector3Array()) -> void:
	var sp := v.length()
	if sp < 0.5 or surface.contains("wood") or surface == "bark" or surface.contains("leaves"):
		return
	if at.is_empty():
		at = PackedVector3Array([p])
	var iron := surface.contains("steel") or surface.contains("rail") or surface.contains("coping")
	var f := v / sp
	# never even: it bites, lets go and bites again, and most of all where it begins
	var bite := 0.35 + 0.65 * absf(sin(now * 23.0) * sin(now * 37.0 + 1.3)) * 2.0
	if now - _grind_at > 0.25:
		bite += clampf(sp / 6.0, 0.2, 1.2) * 0.10 / maxf(dt, 0.001)
	_grind_at = now
	_spark_owed += dt * (105.0 if iron else 5.0) * pow(clampf((sp - 1.2) / 5.0, 0.0, 1.5), 1.5) * bite
	while _spark_owed > 1.0:
		_spark_owed -= 1.0
		var o := at[_rng.randi() % at.size()]
		var w := v * _rng.randf_range(0.15, 0.85) + f.cross(Vector3.UP) * _rng.randfn() * 0.20 * sp + Vector3.UP * (_rng.randfn() * 0.45 + 0.5) - f * 0.2
		_grit_at(o + Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.012, w, _rng.randf_range(0.0009, 0.0021), 1.0, 0.017, _rng.randf_range(0.14, 0.46), _rng.randf_range(3.0, 9.0), Color.WHITE)
		thrown.spark += 1
	if iron:
		return
	var c := tint(surface)
	_grain_owed += dt * 78.0 * clampf(sp / 6.0, 0.15, 1.4) * bite
	while _grain_owed > 1.0:
		_grain_owed -= 1.0
		var o := at[_rng.randi() % at.size()]
		var w := v * _rng.randf_range(0.1, 0.6) + Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.5 + Vector3.UP * _rng.randf_range(-0.2, 1.3)
		_grit_at(o + Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.02, w, _rng.randf_range(0.0009, 0.0026), 0.0, 0.004, _rng.randf_range(0.22, 0.50), 1.0, c * _rng.randf_range(0.3, 1.0))
		thrown.grain += 1
	_dust_owed += dt * 15.0 * clampf(sp / 6.0, 0.2, 1.3) * bite
	while _dust_owed > 1.0:
		_dust_owed -= 1.0
		var o := at[_rng.randi() % at.size()]
		var d := Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.4, _rng.randfn()) * 0.16
		puff(o + d * 0.1, v * _rng.randf_range(0.05, 0.25) + d, _rng.randf_range(0.09, 0.18), _rng.randf_range(0.4, 0.9), _rng.randf_range(0.10, 0.22), c)


## A contact opens, an arc is drawn: sparks from p, most of them along n. hard 0..1.
func arced(p: Vector3, n: Vector3, hard: float) -> void:
	for i in int(3 + 42 * hard):
		var w := (n.normalized() + Vector3(_rng.randfn() * 0.5, _rng.randfn() * 0.45 + 0.25, _rng.randfn() * 0.5)).normalized() * _rng.randf_range(0.9, 4.6) * (0.7 + 0.5 * hard)
		_grit_at(p + Vector3(_rng.randfn(), _rng.randfn(), 0) * 0.015, w, _rng.randf_range(0.0016, 0.0038), 1.0, 0.020, _rng.randf_range(0.35, 1.1), _rng.randf_range(6.0, 16.0), Color(0.86, 0.9, 1.0))
		thrown.spark += 1


func _grit_at(p: Vector3, v: Vector3, half: float, kind: float, long: float, secs: float, bright: float, col: Color) -> void:
	_g = (_g + 1) % NG
	grit_from[_g] = p
	grit_when[_g] = now
	grit_at[_g] = p
	grit_vel[_g] = v
	grit_end[_g] = now + secs
	_gshape[_g] = Vector3(half, kind, long)
	_gcol[_g] = Vector3(col.r, col.g, col.b)
	_gbright[_g] = bright
	_grit_until = maxf(_grit_until, now + secs + 0.05)


## Grains and sparks on their way: the air's drag and their weight. What is out is put away once.
func _fly(dt: float) -> void:
	_stamp = (_stamp + 1) % 4096
	gmat.set_shader_parameter("stamp", float(_stamp))
	for i in NG:
		if _gbright[i] <= 0.0:
			continue
		if now >= grit_end[i]:
			_gbright[i] = 0.0
			gm.set_instance_custom_data(i, Color(float(_stamp), 1, 0, 0))
			continue
		var v := grit_vel[i]
		if now > grit_when[i]:
			v *= exp(-dt * (1.6 if _gshape[i].y > 0.5 else 2.2))
			v.y -= 9.81 * dt
			grit_vel[i] = v
			grit_at[i] += v * dt
		gm.set_instance_transform(i, Transform3D(Basis(v, _gshape[i], _gcol[i]), grit_at[i]))
		gm.set_instance_custom_data(i, Color(float(_stamp), clampf((now - grit_when[i]) / maxf(grit_end[i] - grit_when[i], 0.01), 0.0, 0.998), 0.5, _gbright[i]))


## Part of a body comes down, hard 0..1. Concrete hardly dusts: a breath of it under the first blows, no more.
func fell(p: Vector3, hard: float, surface := "") -> void:
	if now - _fell_at > 1.5:
		_fell_n = 0
	if _fell_n >= 5:
		return
	_fell_at = now
	_fell_n += 1
	var c := tint(surface)
	for i in 3:
		var d := Vector3(clampf(_rng.randfn(), -1.5, 1.5), absf(_rng.randfn()) * 0.3, clampf(_rng.randfn(), -1.5, 1.5)) * 0.22
		puff(p + d * 0.25 + Vector3.UP * _rng.randf_range(0.03, 0.09), d, _rng.randf_range(0.14, 0.21), _rng.randf_range(0.5, 0.95), _rng.randf_range(0.22, 0.40) * clampf(hard, 0.4, 1.0), c)


# ---- water

func _send() -> void:
	if water == null:
		return
	var q := _hits.duplicate()
	q.resize(6)
	water.set_shader_parameter("hits", q)
	water.set_shader_parameter("hit_n", _hits.size())
	water.set_shader_parameter("now", now)             # with them: a clock that stood behind them made the river black for a picture


func _throw(p: Vector3, v: Vector3, size: float, kind: float, secs: float, thick: float, long: float, drag: float, spread: float, level: float, wait := 0.0) -> void:
	_w = (_w + 1) % NW
	_wet_until = maxf(_wet_until, now + wait + secs)
	wm.set_instance_transform(_w, Transform3D(Basis(v, Vector3(size, kind, level), Vector3(long, drag, spread)), p))
	wm.set_instance_custom_data(_w, Color(now + wait, secs, _rng.randf(), thick))


## Something goes into the water at `p` (on its surface) with the speed `v`. hard 0..1.2: 1 is a man from five metres up, 0.3 a foot or a board.
func splash(p: Vector3, v: Vector3, hard: float) -> void:
	for q: Dictionary in splashes:
		if now - float(q.t) < 0.10 and (q.at as Vector3).distance_to(p) < 0.35 and float(q.hard) >= hard:
			return
	splashes.append({"at": p, "hard": hard, "t": now})
	if splashes.size() > 12:
		splashes.remove_at(0)
	# on the surface: rings and white water
	if _hits.size() >= 6:
		_hits.remove_at(0)
	_hits.append(Vector4(p.x, p.z, now, clampf(hard, 0.15, 1.2)))
	_send()
	# in the air. Water goes up where he pushes it away: a ring of thin sheets that leans the way he came and tears into strings and drops, spray
	# with it, then a jet where the hole behind him closes
	var lean := Vector3(v.x, 0, v.z) * 0.14
	var up := 1.2 + 3.1 * hard
	var r0 := 0.07 + 0.20 * hard
	var sheets := int(20 + 96 * hard)
	for i in sheets:
		var a := TAU * (i + _rng.randf_range(-0.5, 0.5)) / sheets
		var d := Vector3(cos(a), 0, sin(a))
		var k := _rng.randf_range(0.30, 1.0)
		var w := d * (0.45 + 1.5 * hard) * _rng.randf_range(0.5, 1.2) * (1.25 - 0.5 * k) + lean + Vector3.UP * up * k
		_throw(p + d * r0 * _rng.randf_range(0.6, 1.1), w, _rng.randf_range(0.014, 0.040) * (0.5 + 0.7 * hard), 1.0, 0.22 + 0.13 * up * k, _rng.randf_range(0.10, 0.34), 0.046, 0.8, 0.4, p.y, _rng.randf() * 0.05)
	for i in int(50 + 260 * hard):
		var a := _rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var k := pow(_rng.randf(), 0.8)
		var w := d * _rng.randf_range(0.2, 2.8) * (0.4 + 0.8 * hard) + lean + Vector3.UP * up * (0.25 + 0.95 * k)
		_throw(p + d * r0 * _rng.randf(), w, _rng.randf_range(0.003, 0.010), 0.0, 0.32 + 0.21 * up * k, _rng.randf_range(0.35, 0.85), 0.016, 0.45, 0.0, p.y, _rng.randf() * 0.06)
	for i in int(5 + 14 * hard):
		var a := _rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		_throw(p + d * r0, d * _rng.randf_range(0.3, 1.2) * (0.4 + hard) + lean + Vector3.UP * up * _rng.randf_range(0.3, 0.9), _rng.randf_range(0.12, 0.26) * (0.5 + 0.7 * hard), 2.0, _rng.randf_range(0.35, 0.75), _rng.randf_range(0.05, 0.11) * minf(hard + 0.3, 1.0), 0.0, 2.4, 2.2, p.y)
	if hard > 0.45:
		for i in int(14 + 16 * hard):
			var w := Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.22 + lean * 0.5 + Vector3.UP * up * _rng.randf_range(0.35, 1.05)
			_throw(p + Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.05, w, _rng.randf_range(0.010, 0.026), 1.0, 0.7, _rng.randf_range(0.14, 0.40), 0.050, 0.6, 0.4, p.y, 0.15 + _rng.randf() * 0.10)
