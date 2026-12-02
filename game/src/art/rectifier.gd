extends Node3D
## The works' mercury-arc rectifier, that still runs (it makes the cranes' current): a glass bulb with six arms over a pool of mercury on which the arc's bright foot dances, in a tiled cell behind bars in
## the wall over against the draft trench. The wall is cut there (tools/art/cuts.py; what is solid is as it was). Only looked at.
## It burns low while nobody is there. Who comes down the trench wakes it: it flares up (`struck`), burns high and violet while he is before it, and flares once more as he passes; what is
## in the dark place is seen by its light then, and so is he (`on_him`). Never more than three rises of its light in a second.
## Whoever makes sounds: it hums at SOUND (twice the mains, and a soft crackle that follows `level`, 0.6..1.4, as loud as `power`, 0.5 at rest and 1.25 when he is there); `struck(place, hard)`
## is a relay's clack and the arc drawn out with a snap, hard 0..1.

signal struck(at: Vector3, hard: float)

const LO := Vector3(28.00, 0.70, 9.5)
const HI := Vector3(30.20, 2.02, 9.5)
const FACE := 9.5                      ## the wall's face; the cell lies behind it
const BACK := 10.36
const POOL := Vector3(28.86, 0.985, 9.93)        ## the middle of the mercury
const POOL_R := 0.046
const SOUND := Vector3(28.86, 1.3, 9.9)
const REACH := 46.0                    ## so far off anybody sees its light
const MID := Vector3(28.86, 1.36, 9.93)          ## where its light comes from, on the whole

var grille: MeshInstance3D
var cell: MeshInstance3D
var bars: Array[float] = []
var level := 1.0
var spot_at := POOL
var glow: ShaderMaterial
var glass: ShaderMaterial
var mats: Array[ShaderMaterial] = []
var out_: SpotLight3D
var in_: OmniLight3D
var fill: OmniLight3D
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _v := Vector2.ZERO
var _arms := PackedFloat32Array([0.9, 0.3, 0.5, 0.1, 0.4, 0.2])
var _want := PackedFloat32Array([0.9, 0.3, 0.5, 0.1, 0.4, 0.2])
var _next := 0.0
var _dip := 0.0
var him := Vector3.INF                 ## his hips
var wake := 0.0                        ## 0 nobody is there, 1 he is (and it burns high for a while when he has gone)
var here := 0.0                        ## 1 he is before it now (for the eye)
var surge := 0.0                       ## how much of a flare is left
var power := IDLE                      ## what all of it comes to
var beam: ShaderMaterial
var _seen := [false, false]            ## he has been noticed: from afar, close by
var _since := 9.0
var _slow := Vector2.ZERO
var _spark := 1.0

const IDLE := 0.5
const AWAKE := 1.25
const COMES := 12.5                    ## so near he is noticed
const PASSES := 5.2
const GONE := 17.0
const ROOM_LO := Vector3(20.0, -2.0, -6.0)           ## the dark place: where he is if he is there
const ROOM_HI := Vector3(43.0, 2.4, 12.0)
const SWITCH := Vector3(29.83, 1.36, 10.2)           ## the knife switches' contacts

# what the parts are made of (UV2.x)
enum {TILE, IRON, PORCELAIN, SLATE, COPPER, CABLE, GREEN, STONE, CHROME}


func _init() -> void:
	name = "Rectifier"
	_rng.seed = 5
	var solid := ShaderMaterial.new()
	solid.shader = load("res://art/shaders/cell.gdshader")
	solid.set_shader_parameter("lo", Vector3(LO.x, LO.y, FACE))
	solid.set_shader_parameter("hi", Vector3(HI.x, HI.y, BACK))
	mats.append(solid)
	cell = _mesh("Cell", _cell(), solid)
	grille = _mesh("Grille", _grille(), solid)
	grille.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY           # its light comes out in stripes (the bars one sees are the place's own iron: tools/art/cuts.py)
	glass = ShaderMaterial.new()
	glass.shader = load("res://art/shaders/bulb.gdshader")
	mats.append(glass)
	_mesh("Glass", _glass(), glass)
	glow = ShaderMaterial.new()
	glow.shader = load("res://art/shaders/arc.gdshader")
	glow.set_shader_parameter("pool", POOL)
	var hull := BoxMesh.new()
	hull.size = Vector3(1.0, 1.06, 0.80)
	var g := _mesh("Glow", hull, glow)
	g.position = Vector3(POOL.x, 1.42, 9.93)
	g.extra_cull_margin = 0.1
	beam = ShaderMaterial.new()
	beam.shader = load("res://art/shaders/beam.gdshader")
	for q: Array in [["src", MID], ["lo", BEAM_LO], ["hi", BEAM_HI], ["open_lo", Vector2(LO.x, LO.y)], ["open_hi", Vector2(HI.x, HI.y)], ["face", FACE], ["spacing", (HI.x - LO.x) / roundi((HI.x - LO.x) / SPACING)]]:
		beam.set_shader_parameter(q[0], q[1])
	var air := BoxMesh.new()
	air.size = BEAM_HI - BEAM_LO
	_mesh("Beam", air, beam).position = (BEAM_LO + BEAM_HI) * 0.5
	_lights()
	step(0.0)


func _mesh(n: String, m: Mesh, mat: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.name = n
	i.mesh = m
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	i.visibility_range_end = 60.0
	add_child(i)
	return i


# ---- its light

const LIGHT := Color(0.74, 0.79, 1.0)
const FRESH := Color(0.64, 0.66, 1.0)
const VIOLET := Color(0.57, 0.51, 1.0)               ## burning quietly
const BEAM_LO := Vector3(22.5, -0.62, -1.0)
const BEAM_HI := Vector3(35.5, 2.24, 9.49)


func _lights() -> void:
	out_ = SpotLight3D.new()
	out_.name = "Out"
	out_.light_color = LIGHT
	out_.spot_range = 17.0
	out_.spot_attenuation = 1.15                                 # (at the bars it would burn whoever comes near)
	out_.spot_angle = 62.0
	out_.spot_angle_attenuation = 0.55
	out_.light_specular = 0.6
	out_.shadow_enabled = true
	out_.shadow_bias = 0.025
	out_.shadow_normal_bias = 0.7
	out_.shadow_blur = 3.6
	out_.shadow_opacity = 0.66                                   # (the glass about the arc's foot glows as well: no bar's shadow is dark; darker ones lay on the ceiling like a stencil)
	out_.position = MID
	out_.rotation = Vector3(-0.26, 0.0, 0.0)                      # (it looks along -z, out of the wall, a little down)
	add_child(out_)
	in_ = OmniLight3D.new()
	in_.name = "In"
	in_.light_color = LIGHT
	in_.omni_range = 1.5
	in_.omni_attenuation = 1.2
	in_.light_specular = 0.8
	in_.position = MID + Vector3(0, 0.02, 0)
	add_child(in_)
	fill = OmniLight3D.new()
	fill.name = "Fill"
	fill.light_color = FRESH
	fill.omni_range = 9.0
	fill.omni_attenuation = 1.6
	fill.light_specular = 0.0
	fill.position = Vector3(POOL.x, 0.9, 8.55)
	add_child(fill)
	for l: Light3D in [out_, in_, fill]:
		l.distance_fade_enabled = true
		l.distance_fade_begin = 34.0
		l.distance_fade_shadow = 26.0
		l.distance_fade_length = 10.0


func _process(dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null:
		return
	if look(c.global_position):
		step(minf(dt, 0.1))


## Whoever looks on is there: is it near enough to burn?
func look(eye: Vector3) -> bool:
	var near := eye.distance_to(POOL) < REACH
	for l: Light3D in [out_, in_, fill]:
		l.visible = near
	return near


## He comes, passes, goes.
func feel(dt: float) -> void:
	var d := him.distance_to(MID) if him.is_finite() and AABB(ROOM_LO, ROOM_HI - ROOM_LO).has_point(him) else INF
	var want := 1.0 - smoothstep(9.0, 14.0, d)
	wake = lerpf(wake, want, 1.0 - exp(-dt * (6.0 if want > wake else 0.45)))
	here = lerpf(here, want, 1.0 - exp(-dt * 4.0))
	surge *= exp(-dt * 3.6)
	_since += dt
	for k in 2:
		if d < (COMES if k == 0 else PASSES) and not _seen[k] and _since > 0.55:
			_seen[k] = true
			_since = 0.0
			surge = maxf(surge, 1.0)
			_throw(1.0)
			struck.emit(SWITCH, 1.0 if k == 0 else 0.7)
	if d > GONE:
		_seen = [false, false]
	# while he is before it a spark now and then, as the arc jumps from arm to arm
	_spark -= dt
	if _spark <= 0.0:
		_spark = _rng.randf_range(0.25, 0.7)
		if d < 8.0:
			_throw(0.25)
	power = lerpf(IDLE, AWAKE, wake) + FLARE * surge


## 1 it is in the middle of what is seen, 0 behind one's back.
func seen_by(c: Camera3D) -> float:
	return smoothstep(-0.25, 0.55, (-c.global_transform.basis.z).dot((MID - c.global_position).normalized()))


## Sparks from the knife switches' contacts.
func _throw(hard: float) -> void:
	var art := get_parent()
	if art != null and "fx" in art and art.fx != null:
		art.fx.arced(SWITCH + Vector3(0.17 * (_rng.randi() % 3 - 1), 0, 0), Vector3(-0.15, 0.15, -1.0), hard)


## What of its light comes back from floor and walls on whoever rides at p: a light for him alone (art_director.gd).
func on_him(p: Vector3) -> Color:
	if not AABB(ROOM_LO, ROOM_HI - ROOM_LO).has_point(p):
		return Color.BLACK
	var k := (1.0 - smoothstep(3.5, 9.5, p.distance_to(MID))) * power * level * HIM
	var c := VIOLET.lerp(LIGHT, clampf(surge, 0.0, 1.0) * 0.6)
	return Color(c.r * k, c.g * k, c.b * k)


func step(dt: float) -> void:
	_t += dt
	feel(dt)
	# the arc's foot runs about on the mercury, as if it fled from itself
	_v += Vector2(_rng.randfn(), _rng.randfn()) * 2.6 * sqrt(maxf(dt, 0.0))
	_v *= exp(-dt * 7.0)
	var q := Vector2(spot_at.x - POOL.x, spot_at.z - POOL.z) + _v * dt
	if q.length() > POOL_R * 0.92:
		q = q.normalized() * POOL_R * 0.92
		_v = _v.bounce(-q.normalized()) * 0.7
	spot_at = Vector3(POOL.x + q.x, POOL.y, POOL.z + q.y)
	# the arms take turns
	_next -= dt
	if _next <= 0.0:
		_next = _rng.randf_range(0.05, 0.22)
		for k in 6:
			_want[k] = pow(_rng.randf(), 1.6)
		if _rng.randf() < 0.10:
			_dip = 1.0
	for k in 6:
		_arms[k] = lerpf(_arms[k], _want[k], 1.0 - exp(-dt * 16.0))
	_dip *= exp(-dt * 7.0)
	var busy := 0.0
	for k in 6:
		busy += _arms[k] / 6.0
	var want := 0.86 + 0.42 * (busy - 0.38) + 0.05 * sin(_t * 41.0) + 0.04 * sin(_t * 67.0 + 1.3) - 0.20 * _dip
	level = clampf(lerpf(level, want, 1.0 - exp(-dt * 26.0)), 0.6, 1.25)
	if out_ == null:
		return
	var hot := clampf(surge, 0.0, 1.0)
	out_.light_energy = OUT * level * power
	in_.light_energy = IN * level * power
	fill.light_energy = FILL * level * power
	out_.light_color = VIOLET.lerp(LIGHT, 0.10 + 0.45 * hot)
	in_.light_color = out_.light_color
	fill.light_color = VIOLET.lerp(FRESH, hot)
	# the stripes tremble with the arc's foot, and when it is drawn out they wander over the floor with it
	_slow = _slow.lerp(q * (1.0 + 2.2 * wake), 1.0 - exp(-dt * 3.5))
	out_.position = MID + Vector3(q.x + _slow.x, 0.0, q.y * 0.4)
	beam.set_shader_parameter("src", out_.position)
	var tint := Vector3(out_.light_color.r, out_.light_color.g, out_.light_color.b) * level * power
	beam.set_shader_parameter("col", tint)
	glow.set_shader_parameter("spot", spot_at)
	glow.set_shader_parameter("level", level * minf(0.35 + 0.65 * power, 1.9))
	glow.set_shader_parameter("arms_a", Vector3(_arms[0], _arms[1], _arms[2]))
	glow.set_shader_parameter("arms_b", Vector3(_arms[3], _arms[4], _arms[5]))
	glass.set_shader_parameter("level", level * minf(power, 1.9))


const OUT := 5.6
const IN := 0.30
const FILL := 0.6
const FLARE := 0.95
const HIM := 0.62


# ---- what it is built of

const SPACING := 0.0880
const THICK := 0.0160
const RAILS := [1.13, 1.60]


func _grille() -> ArrayMesh:
	var st := _begin()
	var n := roundi((HI.x - LO.x) / SPACING)
	for k in range(1, n):
		var x := LO.x + k * (HI.x - LO.x) / n
		bars.append(x)
		_tube(st, [Vector3(x, LO.y, FACE + THICK * 0.5), Vector3(x, HI.y, FACE + THICK * 0.5)], THICK * 0.5, IRON, 8)
	for y: float in RAILS:
		_box(st, Vector3(LO.x, y - 0.018, FACE + 0.002), Vector3(HI.x, y + 0.018, FACE + 0.012), IRON)
	# the frame, and that of a door in it, with its lock
	for q: Array in [[LO.x, LO.y, LO.x + 0.045, HI.y], [HI.x - 0.045, LO.y, HI.x, HI.y], [LO.x, LO.y, HI.x, LO.y + 0.045], [LO.x, HI.y - 0.045, HI.x, HI.y], [29.42, LO.y, 29.45, HI.y]]:
		_box(st, Vector3(q[0], q[1], FACE + 0.0005), Vector3(q[2], q[3], FACE + 0.030), IRON)
	_box(st, Vector3(29.36, 1.32, FACE + 0.001), Vector3(29.50, 1.42, FACE + 0.05), IRON)
	st.index()
	return st.commit()


func _cell() -> ArrayMesh:
	var st := _begin()
	var a := Vector3(LO.x, LO.y, FACE + 0.001)
	var b := Vector3(HI.x, HI.y, BACK)
	# five sides, seen from within
	_quad(st, Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3(0, 0, -1), TILE)
	_quad(st, Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3(1, 0, 0), TILE)
	_quad(st, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(-1, 0, 0), TILE)
	_quad(st, Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3(0, 1, 0), STONE)
	_quad(st, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3(0, -1, 0), STONE)
	# the stand: an iron table on brown insulators
	var y := 0.835
	for sx: float in [-0.30, 0.30]:
		for sz: float in [-0.20, 0.20]:
			_lathe(st, Vector3(POOL.x + sx, LO.y, POOL.z + sz), [[0.050, 0.0], [0.050, 0.02], [0.034, 0.03], [0.048, 0.045], [0.034, 0.06], [0.048, 0.075], [0.030, 0.09], [0.030, 0.12]], PORCELAIN)
	for sz: float in [-0.20, 0.20]:
		_box(st, Vector3(POOL.x - 0.36, y - 0.03, POOL.z + sz - 0.02), Vector3(POOL.x + 0.36, y, POOL.z + sz + 0.02), GREEN)
	for sx: float in [-0.30, 0.30]:
		_box(st, Vector3(POOL.x + sx - 0.02, y - 0.028, POOL.z - 0.2), Vector3(POOL.x + sx + 0.02, y - 0.002, POOL.z + 0.2), GREEN)
	# a ring that holds the bulb, on three posts
	for k in 3:
		var e := TAU * k / 3.0 + 0.5
		var p := POOL + Vector3(cos(e) * 0.215, 0, sin(e) * 0.215)
		_tube(st, [Vector3(p.x, y, p.z), Vector3(p.x, 1.145, p.z)], 0.009, GREEN, 8)
	_ring(st, Vector3(POOL.x, 1.145, POOL.z), 0.215, 0.010, GREEN)
	# the cathode's cap under the pool, and its cable
	_lathe(st, Vector3(POOL.x, 0.86, POOL.z), [[0.0, 0.0], [0.030, 0.0], [0.034, 0.02], [0.034, 0.055], [0.026, 0.06]], COPPER)
	_tube(st, [Vector3(POOL.x, 0.865, POOL.z), Vector3(POOL.x + 0.10, 0.845, POOL.z + 0.1), Vector3(POOL.x + 0.45, 0.80, POOL.z + 0.22), Vector3(POOL.x + 0.78, 0.86, BACK - 0.06), Vector3(POOL.x + 0.82, 1.05, BACK - 0.035)], 0.016, CABLE, 8)
	# the arms' ends: graphite in copper caps, each with its lead up to a bar on the back wall
	for k in 6:
		var e := _arm(k)
		_lathe(st, e[2] + Vector3(0, -0.07, 0), [[0.0, 0.0], [0.020, 0.0], [0.030, 0.014], [0.030, 0.05]], COPPER)
		var x := POOL.x - 0.45 + 0.18 * k
		var m := (e[2] + Vector3(x, 1.86, BACK - 0.05)) * 0.5 + Vector3(signf(e[2].x - POOL.x) * 0.10, -0.14, 0.0)
		m.z = minf(m.z + 0.08, BACK - 0.05)
		_tube(st, [e[2] + Vector3(0, -0.065, 0), e[2] + Vector3((e[2].x - POOL.x) * 0.12, -0.115, (e[2].z - POOL.z) * 0.05), m, Vector3(x, 1.80, BACK - 0.05)], 0.0085, CABLE, 6)
		_lathe(st, Vector3(x, 1.80, BACK - 0.05), [[0.016, 0.0], [0.024, 0.012], [0.016, 0.024], [0.024, 0.036], [0.016, 0.05]], PORCELAIN)
	_box(st, Vector3(POOL.x - 0.56, 1.855, BACK - 0.066), Vector3(POOL.x + 0.56, 1.89, BACK - 0.034), COPPER)
	# the panel: slate, two meters, knife switches
	_box(st, Vector3(29.56, 0.93, BACK - 0.10), Vector3(30.10, 1.82, BACK - 0.06), SLATE)
	for q: Array in [[29.70, 1.64], [29.96, 1.64]]:
		_disc(st, Vector3(q[0], q[1], BACK - 0.10), 0.085, 0.03, IRON, STONE)
	for k in 3:
		var x := 29.66 + 0.17 * k
		_box(st, Vector3(x - 0.014, 1.14, BACK - 0.135), Vector3(x + 0.014, 1.42, BACK - 0.118), COPPER)
		for yy: float in [1.12, 1.40]:
			_box(st, Vector3(x - 0.02, yy, BACK - 0.125), Vector3(x + 0.02, yy + 0.045, BACK - 0.098), COPPER)
		_tube(st, [Vector3(x, 1.16, BACK - 0.135), Vector3(x, 1.13, BACK - 0.20)], 0.011, PORCELAIN, 8)
	st.index()
	return st.commit()


## An arm of the bulb: where it leaves, its knee, its end.
static func _arm(k: int) -> Array[Vector3]:
	var e := TAU * (k + 0.5) / 6.0
	var d := Vector3(cos(e), 0, sin(e) * 0.86)
	return [POOL + d * 0.12 + Vector3(0, 0.245, 0), POOL + d * 0.315 + Vector3(0, 0.235, 0), POOL + d * 0.345 + Vector3(0, 0.085, 0)]


func _glass() -> ArrayMesh:
	var st := _begin()
	_lathe(st, Vector3(POOL.x, 0.915, POOL.z), [[0.026, 0.0], [0.050, 0.012], [0.062, 0.05], [0.060, 0.10], [0.054, 0.16], [0.075, 0.21], [0.120, 0.265], [0.148, 0.31], [0.140, 0.36], [0.150, 0.42], [0.196, 0.50], [0.228, 0.60], [0.232, 0.70], [0.205, 0.80], [0.150, 0.88], [0.080, 0.925], [0.030, 0.945], [0.012, 0.985], [0.0, 0.990]], 0, 36)
	for k in 6:
		var e := _arm(k)
		var c: Array = []
		for i in 9:
			var t := i / 8.0
			c.append(e[0].lerp(e[1], t).lerp(e[1].lerp(e[2], t), t))
		_tube(st, c, 0.036, 0, 14)
	st.index()
	return st.commit()


# ---- shapes

func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _tri(st: SurfaceTool, p: Array, n: Array, m: int) -> void:
	var g: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
	var turn := g.dot(n[0] + n[1] + n[2]) < 0.0
	for k: int in ([0, 1, 2] if not turn else [0, 2, 1]):
		st.set_normal(n[k])
		st.set_uv(Vector2(p[k].x + p[k].z, p[k].y))
		st.set_uv2(Vector2(m, 0))
		st.add_vertex(p[k])


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, m: int) -> void:
	_tri(st, [a, b, c], [n, n, n], m)
	_tri(st, [a, c, d], [n, n, n], m)


func _box(st: SurfaceTool, a: Vector3, b: Vector3, m: int) -> void:
	for ax in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = s
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var q: Array[Vector3] = []
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var p := Vector3.ZERO
				p[ax] = b[ax] if s > 0.0 else a[ax]
				p[u] = b[u] if c[0] else a[u]
				p[v] = b[v] if c[1] else a[v]
				q.append(p)
			_quad(st, q[0], q[1], q[2], q[3], n, m)


func _tube(st: SurfaceTool, pts: Array, r: float, m: int, sides := 10) -> void:
	var rings: Array = []
	var nor: Array = []
	var u := Vector3.ZERO
	for i in pts.size():
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		u = (u - t * u.dot(t)).normalized() if u.length() > 0.1 else t.cross(Vector3.RIGHT if absf(t.x) < 0.8 else Vector3.UP).normalized()
		var v := t.cross(u)
		var ring: Array = []
		var rn: Array = []
		for s in sides + 1:
			var d := u * cos(TAU * s / sides) + v * sin(TAU * s / sides)
			ring.append(pts[i] + d * r)
			rn.append(d)
		rings.append(ring)
		nor.append(rn)
	for i in pts.size() - 1:
		for s in sides:
			_tri(st, [rings[i][s], rings[i][s + 1], rings[i + 1][s + 1]], [nor[i][s], nor[i][s + 1], nor[i + 1][s + 1]], m)
			_tri(st, [rings[i][s], rings[i + 1][s + 1], rings[i + 1][s]], [nor[i][s], nor[i + 1][s + 1], nor[i + 1][s]], m)


func _ring(st: SurfaceTool, c: Vector3, r: float, w: float, m: int) -> void:
	var pts: Array = []
	for k in 25:
		pts.append(c + Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0)) * r)
	_tube(st, pts, w, m, 8)


## Turned about the upright through c: [radius, height] from below.
func _lathe(st: SurfaceTool, c: Vector3, prof: Array, m: int, sides := 18) -> void:
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		var slope := Vector2(b[1] - a[1], a[0] - b[0]).normalized()
		var sa := slope
		var sb := slope
		if i > 0:
			sa = (slope + Vector2(a[1] - prof[i - 1][1], prof[i - 1][0] - a[0]).normalized()).normalized()
		if i + 2 < prof.size():
			sb = (slope + Vector2(prof[i + 2][1] - b[1], b[0] - prof[i + 2][0]).normalized()).normalized()
		for s in sides:
			var q: Array = []
			var n: Array = []
			for k: Array in [[s, a, sa], [s + 1, a, sa], [s + 1, b, sb], [s, b, sb]]:
				var d := Vector3(cos(TAU * k[0] / sides), 0, sin(TAU * k[0] / sides))
				q.append(c + d * k[1][0] + Vector3.UP * k[1][1])
				n.append((d * k[2].x + Vector3.UP * k[2].y).normalized())
			if a[0] > 1e-5:
				_tri(st, [q[0], q[1], q[2]], [n[0], n[1], n[2]], m)
			if b[0] > 1e-5:
				_tri(st, [q[0], q[2], q[3]], [n[0], n[2], n[3]], m)


## A round meter on a wall that looks along -z.
func _disc(st: SurfaceTool, c: Vector3, r: float, depth: float, rim: int, face: int) -> void:
	var f := c + Vector3(0, 0, -depth)
	for s in 24:
		var a := Vector3(cos(TAU * s / 24.0), sin(TAU * s / 24.0), 0)
		var b := Vector3(cos(TAU * (s + 1) / 24.0), sin(TAU * (s + 1) / 24.0), 0)
		_quad(st, c + a * r, c + b * r, f + b * r, f + a * r, (a + b).normalized(), rim)
		_quad(st, f + a * r, f + b * r, f + b * r * 0.88, f + a * r * 0.88, Vector3(0, 0, -1), rim)
		_tri(st, [f + Vector3(0, 0, 0.004), f + a * r * 0.88 + Vector3(0, 0, 0.004), f + b * r * 0.88 + Vector3(0, 0, 0.004)], [Vector3(0, 0, -1), Vector3(0, 0, -1), Vector3(0, 0, -1)], face)
