extends Node3D
## Looks at the map without the game: sun, sky, plain colours. For people: fly with WASD, Q/E, mouse (right
## button), Shift to go faster, F to draw the grind edges, C to draw collision only. For scripts:
##   godot --path game res://level/level_view.tscn --resolution 1600x900 -- --shots=ABS.json --out=ABS_DIR [--figures]
## ABS.json is a list of {name, pos:[x,y,z], look:[x,y,z], fov}; saves OUT/name.png for each and quits.

const SUN_AZ := 232.0
const SUN_EL := 23.0

var level: Level
var cam: Camera3D
var lines: MeshInstance3D
var solid: MeshInstance3D
var yaw := 0.0
var pitch := -0.2
var looking := false


func _ready() -> void:
	level = Level.new()
	level.auto_load = false
	add_child(level)
	level.load_level()
	_light()
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 600.0
	add_child(cam)
	cam.make_current()
	var s := level.spawn("start")
	cam.position = s.pos + Vector3(0, 1.6, 0) - s.dir * 3.0
	yaw = atan2(-s.dir.x, -s.dir.z)
	var opt := _options()
	if opt.has("figures"):
		_figures()
	if opt.has("edges"):
		_draw_edges()
	if opt.has("collision"):
		_draw_collision()
	if opt.has("shots"):
		_shoot(opt)


func _options() -> Dictionary:
	var d := {}
	for a in OS.get_cmdline_user_args():
		var k := a.trim_prefix("--").split("=", true, 1)
		d[k[0]] = k[1] if k.size() > 1 else "1"
	return d


static func sun_dir(az: float, el: float) -> Vector3:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))


func _light() -> void:
	var sd: Dictionary = level.meta.get("sun", {"azimuth": SUN_AZ, "elevation": SUN_EL})
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -sun_dir(sd.azimuth, sd.elevation), Vector3.UP)
	sun.light_energy = 2.0
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.32, 0.44, 0.60)
	pm.sky_horizon_color = Color(0.80, 0.79, 0.76)
	pm.ground_horizon_color = Color(0.58, 0.55, 0.50)
	pm.ground_bottom_color = Color(0.22, 0.20, 0.18)
	sky.sky_material = pm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	we.environment = env
	add_child(we)


## A 1.75 m figure on a board at every spawn, for scale.
func _figures() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.25, 0.15)
	for s in level.meta.spawns:
		var body := MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = 0.2
		c.height = 1.65
		body.mesh = c
		body.material_override = m
		body.position = Level.v3(s.pos) + Vector3(0, 0.10 + 0.825, 0)
		add_child(body)
		var board := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.21, 0.02, 0.80)
		board.mesh = b
		board.material_override = m
		add_child(board)
		board.look_at_from_position(Level.v3(s.pos) + Vector3(0, 0.09, 0), Level.v3(s.pos) + Vector3(0, 0.09, 0) + Level.v3(s.dir), Vector3.UP)


func _draw_edges() -> void:
	if lines:
		lines.visible = not lines.visible
		return
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var tint := {"ledge": Color(1, 0.55, 0.1), "rail": Color(1, 0.1, 0.2), "coping": Color(0.1, 0.8, 1), "kerb": Color(1, 1, 0.2)}
	for p: EdgeSet.Poly in level.edges.polys:
		im.surface_set_color(tint.get(p.kind, Color.WHITE))
		for i in p.pts.size() - 1:
			im.surface_add_vertex(p.pts[i] + Vector3(0, 0.01, 0))
			im.surface_add_vertex(p.pts[i + 1] + Vector3(0, 0.01, 0))
	im.surface_end()
	lines = MeshInstance3D.new()
	lines.mesh = im
	add_child(lines)


## Collision alone, coloured by surface.
func _draw_collision() -> void:
	if solid:
		solid.visible = not solid.visible
		level.get_node("Visuals").visible = not solid.visible
		return
	var tint := {"smooth": Color(0.6, 0.6, 0.6), "concrete": Color(0.5, 0.48, 0.44), "brick": Color(0.5, 0.25, 0.2), "granite": Color(0.45, 0.47, 0.5), "tile": Color(0.5, 0.6, 0.55),
		"wood": Color(0.5, 0.35, 0.2), "steel": Color(0.25, 0.3, 0.4), "rough": Color(0.3, 0.3, 0.25), "leaves": Color(0.5, 0.35, 0.1), "grass": Color(0.3, 0.4, 0.2), "gravel": Color(0.5, 0.45, 0.4)}
	var am := ArrayMesh.new()
	for b: StaticBody3D in level.bodies:
		var f: PackedVector3Array = ((b.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces()
		var nrm := PackedVector3Array()
		nrm.resize(f.size())
		for i in range(0, f.size(), 3):
			var n := (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).normalized()
			nrm[i] = n
			nrm[i + 1] = n
			nrm[i + 2] = n
		# the engine draws clockwise faces
		for i in range(0, f.size(), 3):
			var t := f[i + 1]
			f[i + 1] = f[i + 2]
			f[i + 2] = t
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = f
		arr[Mesh.ARRAY_NORMAL] = nrm
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := StandardMaterial3D.new()
		var c: Color = tint.get(String(b.get_meta("surf")), Color.MAGENTA)
		if int(b.get_meta("group")) > 0:
			c = c.lerp(Color.from_hsv(fmod(int(b.get_meta("group")) * 0.381966, 1.0), 0.6, 0.8), 0.45)
		mat.albedo_color = c
		am.surface_set_material(am.get_surface_count() - 1, mat)
	solid = MeshInstance3D.new()
	solid.mesh = am
	add_child(solid)
	level.get_node("Visuals").visible = false


func _shoot(opt: Dictionary) -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(opt.shots))
	var out: String = opt.get("out", "user://")
	DirAccess.make_dir_recursive_absolute(out)
	for i in 12:
		await get_tree().process_frame
	for s in list:
		cam.fov = float(s.get("fov", 60.0))
		cam.look_at_from_position(Level.v3(s.pos), Level.v3(s.look), Vector3.UP)
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var fn := out.path_join(String(s.name) + ".png")
		img.save_png(fn)
		print("saved ", fn)
	get_tree().quit()


# ---- flying -------------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		looking = e.pressed
	elif e is InputEventMouseMotion and looking:
		yaw -= e.relative.x * 0.004
		pitch = clampf(pitch - e.relative.y * 0.004, -1.5, 1.5)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F:
			_draw_edges()
		elif e.keycode == KEY_C:
			_draw_collision()
		elif e.keycode == KEY_ESCAPE:
			get_tree().quit()


func _process(dt: float) -> void:
	if _options().has("shots"):
		return
	cam.basis = Basis.from_euler(Vector3(pitch, yaw, 0))
	var v := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		v -= cam.basis.z
	if Input.is_key_pressed(KEY_S):
		v += cam.basis.z
	if Input.is_key_pressed(KEY_A):
		v -= cam.basis.x
	if Input.is_key_pressed(KEY_D):
		v += cam.basis.x
	if Input.is_key_pressed(KEY_E):
		v.y += 1.0
	if Input.is_key_pressed(KEY_Q):
		v.y -= 1.0
	cam.position += v * dt * (24.0 if Input.is_key_pressed(KEY_SHIFT) else 8.0)
