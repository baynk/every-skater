extends SceneTree
## The board from a few sides: godot --path game -s res://tests/board_view.gd -- --out ABS.png
var out := ""


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--out":
			out = a[i + 1]
	run()


func run() -> void:
	await process_frame
	var W := 1600
	var H := 1000
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	if ResourceLoader.exists("res://art/shaders/sky.gdshader"):
		sm.shader = load("res://art/shaders/sky.gdshader")
		sm.set_shader_parameter("pano", load("res://art/sky/sky.res"))
		sm.set_shader_parameter("gain", 1.0)
		sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.36, 0.38)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.0
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-38, 35, 0)
	vp.add_child(sun)
	var xs := [[Vector3(-0.95, 0.3, 0.2), Vector3(0, 0, 0)], [Vector3(0.0, 0.3, 0.2), Vector3(0, 60, 0)], [Vector3(0.95, 0.3, 0.2), Vector3(0, 90, 0)],
		[Vector3(-0.95, -0.35, 0.2), Vector3(0, 90, 180)], [Vector3(0.0, -0.35, 0.2), Vector3(50, 70, 150)], [Vector3(0.95, -0.35, 0.2), Vector3(100, 0, 90)]]
	for x in xs:
		var b := Board.new()
		vp.add_child(b)
		b.build()
		b.position = x[0]
		b.rotation_degrees = x[1]
	var cam := Camera3D.new()
	cam.fov = 34.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.55, 2.9), Vector3(0, 0.02, 0.1))
	cam.current = true
	for i in 12:
		await process_frame
	vp.get_texture().get_image().save_png(out)
	quit()
