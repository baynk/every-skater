extends Node3D
## Other people: a few who look on from where nobody can ride (tools/art/people.py: CAST says who, what they do and where). They turn their heads after him, and some clap when
## a line near them was worth something. Only looked at: nothing is in anybody's way. art: ArtDirector, whose `him` is where he is.

const RES := "res://art/props/people.res"
const SEES := 34.0                     ## so far off they look after him
const TURN := 1.05                     ## so far a head turns (radians)
const HEARS := 48.0                    ## so far off a good line is seen
const CASTS := 44.0                    ## so far from him they throw shadows (from there on, only what is right under them is dark)
const WORTH := 1500                    ## what a line must be worth

var art: Node3D
var mats: Array[ShaderMaterial] = []
var all: Array = []                    ## {node, e, t, look, glad, g}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "People"
	_rng.seed = 7
	if not ResourceLoader.exists(RES):
		return
	var r: Resource = load(RES)
	var bones := ImageTexture.create_from_image(r.bones)
	var foot := PlaneMesh.new()
	foot.size = Vector2(0.95, 0.62)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://art/shaders/people_foot.gdshader")
	foot.material = fm
	for k in r.meshes.size():
		var e: Dictionary = r.info[k]
		var m := MeshInstance3D.new()
		m.name = String(e.id)
		m.mesh = r.meshes[k]
		var a := ImageTexture.create_from_image(r.colours[k])
		var n := ImageTexture.create_from_image(r.bumps[k])
		for s in m.mesh.get_surface_count():
			var sm := ShaderMaterial.new()
			sm.shader = load("res://art/shaders/people_cards.gdshader" if m.mesh.surface_get_name(s) == "cards" else "res://art/shaders/people.gdshader")
			sm.set_shader_parameter("bones", bones)
			sm.set_shader_parameter("colour", a)
			sm.set_shader_parameter("bumps", n)
			sm.set_shader_parameter("neck", int(e.neck))
			sm.set_shader_parameter("neck_at", Vector3(e.neck_at[0], e.neck_at[1], e.neck_at[2]))
			m.set_surface_override_material(s, sm)
			mats.append(sm)
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		m.custom_aabb = AABB(Vector3(-0.9, -0.2, -0.9), Vector3(1.8, 2.4, 1.8))
		m.visibility_range_end = float(e.get("far", 120.0))                ## (who stands where only few places look to is not drawn from afar)
		m.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(e.yaw))), Vector3(e.at[0], e.at[1], e.at[2]))
		add_child(m)
		# what throws the shadow: the same figure, coarse (a fifth of the triangles, and the sun's shadow draws them four times)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h := MeshInstance3D.new()
		h.name = "Shade"
		h.mesh = coarse(m.mesh, COARSE)
		for s in h.mesh.get_surface_count():
			for q in m.mesh.get_surface_count():
				if m.mesh.surface_get_name(q) == h.mesh.surface_get_name(s):
					h.set_surface_override_material(s, m.get_surface_override_material(q))
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		h.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		h.custom_aabb = m.custom_aabb
		h.visibility_range_end = m.visibility_range_end
		m.add_child(h)
		var f := MeshInstance3D.new()
		f.mesh = foot
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.visibility_range_end = 60.0
		f.position = Vector3(0, float(e.get("seat", 0.0)) + 0.018, 0.04 if float(e.get("seat", 0.0)) == 0.0 else -0.02)
		if e.has("seat"):
			f.scale = Vector3(0.75, 1.0, 0.75)
		m.add_child(f)
		all.append({"node": m, "shade": h, "e": e, "t": _rng.randf() * float(e.clips.does.rows), "look": 0.0, "glad": -1.0, "g": 0.0, "wait": 0.0})
		_tell(all[-1], r.fps)
	_fps = r.fps


var _fps := 15.0


const COARSE := 0.05                   ## metres


## The same mesh with points that lie together made one (which keeps what it knows of its bones), without what is only hair.
static func coarse(mesh: ArrayMesh, cell: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		if mesh.surface_get_name(s) == "cards":
			continue
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var first := {}
		var to := PackedInt32Array()
		to.resize(v.size())
		for i in v.size():
			var k := Vector3i((v[i] / cell).round())
			if not first.has(k):
				first[k] = i
			to[i] = first[k]
		var t := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			var a := to[ix[i]]
			var b := to[ix[i + 1]]
			var c := to[ix[i + 2]]
			if a != b and b != c and a != c:
				t.append_array([a, b, c])
		arr[Mesh.ARRAY_INDEX] = t
		var own := mesh.surface_get_format(s) & ~(Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_INDEX)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, own & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_name(out.get_surface_count() - 1, mesh.surface_get_name(s))
	return out


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	step(minf(dt, 0.1), art.him if art != null and is_instance_valid(art) and "him" in art else Vector3.INF)


func step(dt: float, he: Vector3) -> void:
	for b: Dictionary in all:
		var m: MeshInstance3D = b.node
		b.t = fposmod(b.t + dt * _fps, float(b.e.clips.does.rows))
		var want := 0.0
		if he.is_finite():
			var d := m.transform.basis.inverse() * (he - m.position)
			var flat := Vector2(d.x, d.z).length()
			var h: MeshInstance3D = b.shade
			if h.visible != (flat < CASTS + (2.0 if h.visible else 0.0)):
				h.visible = not h.visible
			var a := atan2(d.x, d.z)
			if flat < SEES and absf(a) < 1.9:
				want = clampf(a, -TURN, TURN) * (1.0 - smoothstep(1.5, 1.9, absf(a)))
		b.look = lerpf(b.look, want, 1.0 - exp(-dt * 2.6))
		if b.wait > 0.0:
			b.wait -= dt
			if b.wait <= 0.0:
				b.glad = 0.0
		if b.glad >= 0.0:
			b.glad += dt * _fps
			var n := float(b.e.clips.glad.rows)
			b.g = smoothstep(0.0, 8.0, b.glad) * (1.0 - smoothstep(n - 9.0, n - 1.0, b.glad))
			if b.glad >= n - 1.0:
				b.glad = -1.0
				b.g = 0.0
		_tell(b, _fps)


func _tell(b: Dictionary, _f: float) -> void:
	var c: Dictionary = b.e.clips
	var m: MeshInstance3D = b.node
	m.set_instance_shader_parameter("clip", Vector4(c.does.row, c.does.rows, b.t, b.look * (1.0 - 0.5 * b.g)))
	if c.has("glad"):
		m.set_instance_shader_parameter("glad", Vector4(c.glad.row, c.glad.rows, maxf(b.glad, 0.0), b.g))


## A line was worth so much, here.
func saw(worth: int, at: Vector3) -> void:
	if worth < WORTH:
		return
	for b: Dictionary in all:
		if b.e.clips.has("glad") and b.glad < 0.0 and b.wait <= 0.0 and (b.node as Node3D).position.distance_to(at) < HEARS:
			b.wait = _rng.randf_range(0.25, 0.9)
