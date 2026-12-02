extends SceneTree
## What the sun sees of the place: how far from it, for every direction it shines in (an orthogonal picture from where it stands, trees and roofs and all). The game asks it whether
## somebody stands in the sun (ArtDirector.sunlit); col.bin knows no roofs and no trees.
##   godot --embedded ... --path game -s tools/art/gd/sundepth.gd        writes res://art/light/sun_depth.res (1536 x 1536, 10 cm a dot)

const N := 1536
const SIZE := 154.0
const BACK := 130.0
const MID := Vector3(8.0, 2.0, -2.0)


func _initialize() -> void:
	root.add_child((load("res://src/art/painter.gd") as GDScript).new())
	_go.call_deferred()


func _go() -> void:
	var A: GDScript = load("res://src/art/art_director.gd")
	var stage := Node3D.new()
	root.add_child(stage)
	var art: Node3D = await A.dress(stage)
	for n: Node in art.find_children("*", "Node3D", true, false):
		if n.name in [&"Pigeons", &"People", &"Wind leaves", &"Birds", &"Gulls"] or String(n.name).begins_with("Motes") or String(n.name).begins_with("Shaft"):
			n.visible = false
	var d: Vector3 = A.sun_dir()
	var sv := SubViewport.new()
	sv.size = Vector2i(N, N)
	sv.use_hdr_2d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(sv)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = SIZE
	c.near = 1.0
	c.far = BACK * 2.4
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(1, 1, 1)
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	c.environment = e
	sv.add_child(c)
	c.look_at_from_position(MID + d * BACK, MID, Vector3.UP)
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	q.mesh.size = Vector2(SIZE * 1.2, SIZE * 1.2)
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;\nuniform sampler2D dt : hint_depth_texture, filter_nearest;\nvoid fragment() {\n\tvec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(dt, SCREEN_UV).x, 1.0);\n\tALBEDO = vec3(-v.z / v.w / 400.0);\n\tALPHA = 1.0;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = 100
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(q)
	q.position = Vector3(0, 0, -2.0)
	for i in 40:
		await process_frame
	var im := sv.get_texture().get_image()
	print("format ", im.get_format(), " ", im.get_size(), " at the middle ", im.get_pixel(N / 2, N / 2))
	var out := Image.create(N, N, false, Image.FORMAT_RF)
	var lo := INF
	var hi := 0.0
	for y in N:
		for x in N:
			var v := im.get_pixel(x, y).r * 400.0
			out.set_pixel(x, y, Color(v, 0, 0))
			lo = minf(lo, v)
			hi = maxf(hi, v)
	var b := c.global_transform.basis
	out.set_meta("eye", c.global_position)
	out.set_meta("right", b.x)
	out.set_meta("up", b.y)
	out.set_meta("along", -b.z)
	out.set_meta("size", SIZE)
	print("from ", lo, " to ", hi, " ", error_string(ResourceSaver.save(out, "res://art/light/sun_depth.res", ResourceSaver.FLAG_COMPRESS)))
	quit()
