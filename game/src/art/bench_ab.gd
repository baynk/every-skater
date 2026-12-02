extends SceneTree
## What each part of the picture costs, measured so that other work on the machine matters little: the parts are switched off in turn,
## round and round, in one process, and the quarter-fastest frame of each is compared with the frame of the whole.
## godot --path game --resolution 2560x1440 --disable-vsync -s res://src/art/bench_ab.gd -- --out ABS.json --views ABS.json --only a,b [--rounds 10] [--frames 12] [--parts ssao,shadow,...] [--sub 5120x2880]  (--sub: draw into a texture of that size through setup_viewport, the way the full screen does it, without taking the screen)

var out := ""
var views: Array = []
var only := PackedStringArray()
var parts := PackedStringArray()
var rounds := 10
var frames := 12
var sub := Vector2i.ZERO
var mode := ""
var scale := 0.0
var bias := NAN
var stage: Node3D
var cam: Camera3D
var art: Node3D
var vp: Viewport
var ready_ := false
var v := -1
var k := 0
var r := 0
var n := 0
var last := 0
var t := {}
var rows: Array = []
var names: Array[String] = ["all"]
const SKIP := 5


func _initialize() -> void:
	get_root().add_child.call_deferred((load("res://src/art/painter.gd") as GDScript).new())
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--out": out = a[i + 1]
			"--views": views = JSON.parse_string(FileAccess.get_file_as_string(a[i + 1]))
			"--only": only = a[i + 1].split(",")
			"--parts": parts = a[i + 1].split(",")
			"--rounds": rounds = int(a[i + 1])
			"--frames": frames = int(a[i + 1])
			"--mode": mode = a[i + 1]
			"--bias": bias = float(a[i + 1])
			"--scale": scale = float(a[i + 1])
			"--sub": sub = Vector2i(int(a[i + 1].get_slice("x", 0)), int(a[i + 1].get_slice("x", 1)))
	if only.size() > 0:
		views = views.filter(func(q): return Array(only).any(func(o): return q.name.contains(o)))
	_go.call_deferred()


func _go() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	vp = get_root()
	stage = Node3D.new()
	get_root().add_child(stage)
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 900.0
	stage.add_child(cam)
	cam.current = true
	var A: GDScript = load("res://src/art/art_director.gd")
	art = await A.dress(stage)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.use_taa = false
	if sub.x > 0:
		var sv := SubViewport.new()
		sv.size = sub
		sv.world_3d = get_root().find_world_3d()
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		get_root().add_child(sv)
		cam.reparent(sv)
		cam.current = true
		get_root().disable_3d = true
		vp = sv
		A.setup_viewport(vp)
		for c in get_root().get_children():
			if c is CanvasLayer:
				c.visible = false
	if mode != "":
		vp.use_taa = mode.contains("taa")
		vp.msaa_3d = Viewport.MSAA_2X if mode.contains("msaa2") else Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if mode.contains("smaa") else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_mode = {"msaa2+mfxs": Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "smaa+mfxs": Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "taa": Viewport.SCALING_3D_MODE_BILINEAR, "none": Viewport.SCALING_3D_MODE_BILINEAR, "mfxt": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, "taa+mfxs": Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "fsr2": Viewport.SCALING_3D_MODE_FSR2, "taa+fsr1": Viewport.SCALING_3D_MODE_FSR}[mode]
	if scale > 0.0:
		vp.scaling_3d_scale = scale
	if not is_nan(bias):
		A.set_mip(bias)
	for p in PARTS:
		if parts.is_empty() or Array(parts).has(p):
			names.append(p)
	for p in parts:
		if p.begins_with("slot:") or p.begins_with("cut:") or p.begins_with("inc:"):
			names.append(p)
		elif p == "slots":
			var all := {}
			for q in art.mesh_nodes:
				for s in q.mesh.get_surface_count():
					all["slot:" + q.mesh.surface_get_name(s).get_slice("~", 0)] = true
			names.append_array(all.keys())
	print("render size ", vp.get_visible_rect().size, " window ", DisplayServer.window_get_size(), " scale ", vp.scaling_3d_scale, " mode ", vp.scaling_3d_mode)
	ready_ = true


const PARTS := ["ssao", "ssao_low", "shadow", "sun", "shadow_2k", "two_splits", "far90", "blend", "soft_low", "shafts", "aniso8", "aniso4", "aniso1", "ambient", "aerial", "glow", "fog", "leaves", "plants", "probes", "props", "ivy", "unshaded", "grade", "reflect", "vol", "flat", "casters", "world", "far", "air"]
var _kept := []
var plain := StandardMaterial3D.new()


func _hide(words: Array) -> void:
	for q in art.find_children("*", "Node3D", true, false):
		if q.visible and words.any(func(w): return String(q.name).begins_with(w)):
			q.visible = false
			_kept.append(q)


var _was := {}
var _var := {}


## A world shader with one block cut out of the text: "cut:NAME" drops what stands between  //[NAME  and  //NAME]  in a copy of world.gdshaderinc;
## "inc:ABS_PATH" takes another file in its place.
func _cut(p: String) -> void:
	var inc := FileAccess.get_file_as_string("res://art/shaders/world.gdshaderinc")
	if p.begins_with("inc:"):
		inc = FileAccess.get_file_as_string(p.substr(4))
	for nm in (p.substr(4).split("+") if p.begins_with("cut:") else PackedStringArray()):
		var a := inc.find("//[" + nm)
		var b := inc.find("//" + nm + "]")
		assert(a >= 0 and b > a)
		inc = inc.substr(0, a) + inc.substr(b)
	for m: ShaderMaterial in art._solid:
		var path := m.shader.resource_path
		if path == "":
			continue
		var key := p + path
		if not _var.has(key):
			var sh := Shader.new()
			sh.code = FileAccess.get_file_as_string(path).replace("#include \"res://art/shaders/world.gdshaderinc\"", inc)
			_var[key] = sh


func _set_part(p: String, off: bool) -> void:
	if p.begins_with("cut:") or p.begins_with("inc:"):
		if off and not _var.has(p):
			_cut(p)
			_var[p] = true
		for m: ShaderMaterial in art._solid:
			if off:
				_was[m] = m.shader
				m.shader = _var[p + m.shader.resource_path]
			elif _was.has(m):
				m.shader = _was[m]
		return
	if p.begins_with("slot:"):
		for q in art.mesh_nodes:
			for s in q.mesh.get_surface_count():
				if q.mesh.surface_get_name(s).get_slice("~", 0) == p.substr(5):
					q.set_surface_override_material(s, plain if off else null)
		return
	match p:
		"ssao": art.env.ssao_enabled = not off
		"ssao_low": RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW if off else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
		"shadow": art.sun.shadow_enabled = not off
		"sun": art.sun.visible = not off
		"shadow_2k": RenderingServer.directional_shadow_atlas_set_size(2048 if off else 4096, true)
		"two_splits": art.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if off else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		"far90": art.sun.directional_shadow_max_distance = 90.0 if off else 130.0
		"blend": art.sun.directional_shadow_blend_splits = not off
		"soft_low": RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if off else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
		"aniso8": vp.anisotropic_filtering_level = Viewport.ANISOTROPY_8X if off else Viewport.ANISOTROPY_16X
		"aniso4": vp.anisotropic_filtering_level = Viewport.ANISOTROPY_4X if off else Viewport.ANISOTROPY_16X
		"aniso1": vp.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED if off else Viewport.ANISOTROPY_16X
		"glow": art.env.glow_enabled = not off
		"fog": art.env.fog_enabled = not off
		"ambient": art.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if off else Environment.AMBIENT_SOURCE_SKY
		"aerial": art.env.fog_aerial_perspective = 0.0 if off else 0.55
		"grade": art.env.adjustment_enabled = not off
		"reflect": art.env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if off else Environment.REFLECTION_SOURCE_SKY
		"vol":
			for m in art.mats.values():
				if m is ShaderMaterial and m.get_shader_parameter("art_vol_on") != null:
					m.set_shader_parameter("art_vol_on", not off)
		"flat":
			for q in art.mesh_nodes:
				q.material_override = plain if off else null
		"probes":
			for q in art.find_children("*", "ReflectionProbe", true, false):
				q.visible = not off
		"unshaded": vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED if off else Viewport.DEBUG_DRAW_DISABLED
		_:
			if off:
				_hide({"shafts": ["Shaft", "Motes"], "leaves": ["Leaves", "Fallen"], "plants": ["Plants", "Trees"], "props": ["Props"], "ivy": ["x_skin_ivy"], "casters": ["Casters"], "world": ["World"], "far": ["Far"], "air": ["Wind", "Birds", "Motes"]}[p])
			else:
				for q in _kept:
					q.visible = true
				_kept.clear()


func _process(_d: float) -> bool:
	if not ready_:
		return false
	var now := Time.get_ticks_usec()
	if v < 0:
		return _next_view()
	if n > 0:
		n -= 1
		if n < frames:
			t[names[k]].append((now - last) / 1000.0)
		last = now
		if n > 0:
			return false
		if k > 0:
			_set_part(names[k], false)
		k += 1
		if k >= names.size():
			k = 0
			r += 1
			if r >= rounds:
				_row()
				return _next_view()
		if k > 0:
			_set_part(names[k], true)
		n = frames + SKIP
	return false


func _next_view() -> bool:
	v += 1
	if v >= views.size():
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows, " "))
		f.close()
		quit()
		return true
	var q: Dictionary = views[v]
	cam.fov = q.fov
	cam.look_at_from_position(Vector3(q.pos[0], q.pos[1], q.pos[2]), Vector3(q.look[0], q.look[1], q.look[2]), Vector3.UP)
	for a in names:
		t[a] = PackedFloat32Array()
	k = 0
	r = 0
	n = frames + 40
	last = Time.get_ticks_usec()
	return false


func _row() -> void:
	var row := {"name": views[v].name}
	var base := 0.0
	var s := ""
	for a in names:
		t[a].sort()
		var q: float = t[a][int(t[a].size() * 0.25)]
		if a == "all":
			base = q
			row["all"] = snappedf(q, 0.01)
			row["all_median"] = snappedf(t[a][t[a].size() / 2], 0.01)
			s += "%s %.2f (median %.2f)" % [views[v].name, q, row.all_median]
		else:
			row[a] = snappedf(base - q, 0.01)
			s += "  %s %.2f" % [a, base - q]
	for q in ["VISIBLE", "SHADOW"]:
		var ty := Viewport.RENDER_INFO_TYPE_VISIBLE if q == "VISIBLE" else Viewport.RENDER_INFO_TYPE_SHADOW
		s += "  %s %d draws %.2f M triangles" % [q, vp.get_render_info(ty, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), vp.get_render_info(ty, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6]
	rows.append(row)
	print(s)
