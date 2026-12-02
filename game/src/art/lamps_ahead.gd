extends Node3D
## Bulkhead lamps in the draft trench and before the rectifier. They are off; who comes down there meets an old relay chain: one after the other goes on ahead of him, warm against the
## arc's violet, and some seconds after he has gone they go out again. Their rings are the place's own (tools/art/lamps.py, AHEAD); here are the glass and the light. Nothing one can touch.
## Whoever makes sounds: `lit(k, place)` is a relay's click and the tick of a cold lamp; `out(k, place)` its fall.

signal lit(k: int, at: Vector3)
signal out(k: int, at: Vector3)

const CEILING := 2.25
const AT: Array[Vector3] = [Vector3(29.0, CEILING, -3.2), Vector3(27.3, CEILING, -1.0), Vector3(30.7, CEILING, -1.0), Vector3(26.7, CEILING, 1.6), Vector3(31.4, CEILING, 1.6),
	Vector3(26.9, CEILING, 4.6), Vector3(31.0, CEILING, 4.8), Vector3(28.4, CEILING, 7.0), Vector3(32.2, CEILING, 7.6), Vector3(35.2, CEILING, 7.6)]
const COLOR := Color(1.0, 0.80, 0.65)
const NEAR := 5.8                      ## so near one wants to burn
const GONE := 6.8
const APART := 0.11                    ## and the chain takes so long for each
const LASTS := 0.9                     ## it burns so long after he is gone
const LO := Vector3(19.0, -2.0, -9.0)
const HI := Vector3(43.0, 2.4, 12.0)
const ENERGY := 1.7
const GLASS := 3.6

var him := Vector3.INF
var t := 0.0
var _on: Array[float] = []             ## since when (below 0: it does not burn)
var _off: Array[float] = []            ## since when he is gone from it
var _b: Array[float] = []
var _next := 0.0
var _spots: Array[SpotLight3D] = []
var _mats: Array[ShaderMaterial] = []


func _init() -> void:
	name = "LampsAhead"
	var g := _glass()
	for k in AT.size():
		_on.append(-1.0)
		_off.append(0.0)
		_b.append(0.0)
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/glow.gdshader")
		m.set_shader_parameter("glow_col", Vector3(COLOR.r, COLOR.g, COLOR.b))
		m.set_shader_parameter("energy", 0.0)
		_mats.append(m)
		var i := MeshInstance3D.new()
		i.name = "Glass%d" % k
		i.mesh = g
		i.material_override = m
		i.position = AT[k]
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		i.visibility_range_end = 40.0
		add_child(i)
		var s := SpotLight3D.new()
		s.name = "Lamp%d" % k
		s.position = AT[k] + Vector3.DOWN * 0.06
		s.rotation = Vector3(-PI * 0.5, 0, 0)
		s.spot_range = 5.0
		s.spot_angle = 58.0
		s.spot_angle_attenuation = 1.5
		s.spot_attenuation = 1.3
		s.light_color = COLOR
		s.light_specular = 0.7
		s.light_energy = 0.0
		s.visible = false
		s.distance_fade_enabled = true
		s.distance_fade_begin = 26.0
		s.distance_fade_length = 8.0
		add_child(s)
		_spots.append(s)


func _glass() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [Vector2(0.119, 0.010), Vector2(0.110, 0.030), Vector2(0.084, 0.038), Vector2(0.045, 0.0420), Vector2(0.004, 0.0430)]
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		var n := Vector2(b.y - a.y, a.x - b.x).normalized()
		for s in 20:
			var q: Array = []
			var nn: Array = []
			for c: Array in [[s, a], [s + 1, a], [s + 1, b], [s, b]]:
				var e := Vector3(cos(TAU * c[0] / 20.0), 0, sin(TAU * c[0] / 20.0))
				q.append(e * c[1].x + Vector3.DOWN * c[1].y)
				nn.append((e * n.x + Vector3.DOWN * n.y).normalized())
			for f: Array in [[0, 1, 2], [0, 2, 3]]:
				var g: Vector3 = (q[f[2]] - q[f[0]]).cross(q[f[1]] - q[f[0]])
				for j: int in (f if g.dot(nn[0] + nn[2]) > 0.0 else [f[0], f[2], f[1]]):
					st.set_normal(nn[j])
					st.set_color(Color.BLACK)
					st.add_vertex(q[j])
	st.index()
	return st.commit()


func _process(dt: float) -> void:
	step(minf(dt, 0.1))


func how_bright(k: int) -> float:
	return _b[k]


func step(dt: float) -> void:
	t += dt
	var there := him.is_finite() and AABB(LO, HI - LO).has_point(him)
	# the next of the chain: the nearest to him that wants to burn and does not
	var best := -1
	var most := INF
	for k in AT.size():
		var d := Vector2(AT[k].x - him.x, AT[k].z - him.z).length() if there else INF
		if d > GONE:
			_off[k] += dt
		else:
			_off[k] = 0.0
		if _on[k] < 0.0 and d < NEAR and d < most:
			best = k
			most = d
		if _on[k] >= 0.0:
			_on[k] += dt
			if _off[k] > LASTS:
				_on[k] = -1.0
				out.emit(k, AT[k])
	if best >= 0 and t >= _next:
		_next = t + APART
		_on[best] = 0.0
		lit.emit(best, AT[best])
	for k in AT.size():
		var want := 0.0
		if _on[k] >= 0.0:
			# the filament catches and burns: it only gets lighter (one that falters, ten of them one after the other, would flicker)
			want = 1.0
		_b[k] = lerpf(_b[k], want, 1.0 - exp(-dt * (14.0 if want > 0.0 else 4.0)))
		if _b[k] < 0.004 and want == 0.0:
			_b[k] = 0.0
		var l := _spots[k]
		if l.visible != (_b[k] > 0.0):
			l.visible = _b[k] > 0.0
		if _b[k] > 0.0 or l.light_energy > 0.0:
			l.light_energy = ENERGY * _b[k]
			_mats[k].set_shader_parameter("energy", GLASS * _b[k])
