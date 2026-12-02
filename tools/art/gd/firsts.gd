extends SceneTree
## What is made the first time it is seen. The game itself plays a tape back; every picture's time is written down beside what the renderer had to make for it.
##   godot --path GAME --windowed --resolution 1920x1080 -s /abs/tools/art/gd/firsts.gd -- --tape=/abs/run.json --tape_tail=1.5 --nosave=1 --windowed=1 --firsts=/abs/OUT.json
## --hide=Props,Leaves hides those parts of the place (what they bring is then missing from the counts), --secs=5 leaves five seconds into the ride.
## Read with tools/art/firsts.py. Counters: pipelines for canvas, for meshes when they come, for surfaces when they come, in the middle of drawing (a hitch), specialised in the background.

var out := ""
var hide := PackedStringArray()
var secs := 0.0
var run_at := 0
var last := 0
var t_process := 0
var t_physics := 0
var physics_us := 0
var ticks := 0
var t_pre := 0
var t_post := 0
var rows: Array = []
var there_for := 0
var after := 200


class Clock extends Node:
	var top: SceneTree
	var end := false

	func _init(last: bool) -> void:
		end = last
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = (1 << 19) if last else -(1 << 20)
		process_physics_priority = process_priority

	func _process(_dt: float) -> void:
		if end:
			top.t_process = Time.get_ticks_usec()
		else:
			top.tick()

	func _physics_process(_dt: float) -> void:
		if end:
			top.physics_us += Time.get_ticks_usec() - top.t_physics
			top.ticks += 1
		else:
			top.t_physics = Time.get_ticks_usec()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--firsts="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--hide="):
			hide = a.get_slice("=", 1).split(",")
		elif a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--after="):
			after = int(a.get_slice("=", 1))
	get_root().add_child.call_deferred((load("res://src/art/painter.gd") as GDScript).new())
	for e: bool in [false, true]:
		var c := Clock.new(e)
		c.top = self
		get_root().add_child.call_deferred(c)
	RenderingServer.frame_pre_draw.connect(func() -> void: t_pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: t_post = Time.get_ticks_usec())
	change_scene_to_file.call_deferred("res://src/main.tscn")


var director: GDScript


## How far what is made beforehand is (0..1); -1: there is no place yet.
func art() -> float:
	if director == null:
		director = load("res://src/art/art_director.gd")
	return director.current.warmed if director.current != null and is_instance_valid(director.current) else -1.0


## With --canaries: in every fourth picture of the loading a box with a shader of its own is put in, hidden; once the run is there they are shown, one after the other, before the
## camera. One that needs a pipeline in the picture that shows it was put in before something changed how the picture is made.
var canaries: Array = []
var shown := -1
var found: Array = []


func canary(mode: String) -> void:
	if mode == "boot" and rows.size() % 4 == 0:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nuniform float never_seen_%d_%d;\nvoid fragment() { ALBEDO = vec3(0.5); }\n" % [int(Time.get_unix_time_from_system()), rows.size()]
		var m := ShaderMaterial.new()
		m.shader = sh
		var b := MeshInstance3D.new()
		b.mesh = BoxMesh.new()
		b.mesh.size = Vector3.ONE * 0.1
		b.material_override = m
		b.visible = false
		get_root().add_child(b)
		canaries.append([rows.size(), b])
	elif mode == "run":
		var i := (Time.get_ticks_usec() - run_at) / 200000
		if i != shown and i < canaries.size() and get_root().get_camera_3d() != null:
			var n := Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
			if shown >= 0:
				found.append([canaries[shown][0], n])
			shown = i
			var b: MeshInstance3D = canaries[i][1]
			var c := get_root().get_camera_3d()
			b.global_position = c.global_position - c.global_basis.z * 2.0
			b.visible = true
			print("CANARY ", canaries[i][0], " shown, draw pipelines so far ", n)


## With --one: what was shown for the first time in this picture.
func what() -> String:
	if director == null or not OS.get_cmdline_user_args().has("--one"):
		return ""
	var g: GeometryInstance3D = director.showing
	if g == null or not is_instance_valid(g):
		return ""
	var mesh: Mesh = g.mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null else null)
	var m: Material = g.material_override if g.material_override != null else (mesh.surface_get_material(0) if mesh != null and mesh.get_surface_count() > 0 else null)
	return "%s %s %s" % [g.get_class(), g.name, (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else str(m)]


func tick() -> void:
	var now := Time.get_ticks_usec()
	var m := current_scene
	var mode: String = str(m.get("mode")) if m != null and m.get("mode") != null else ""
	var p := Vector3.ZERO
	var st := -1
	if m != null and m.get("session") != null and is_instance_valid(m.session) and m.session.get("sim") != null:
		p = m.session.sim.pos
		st = m.session.sim.state
	var vp := get_root().get_viewport_rid()
	rows.append([now, (now - last) / 1000.0 if last > 0 else 0.0,
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(vp),
		# the picture before this one: its scripts, its drawing, the wait for the screen; and the simulation's ticks for this one
		(t_process - last) / 1000.0, (t_post - t_pre) / 1000.0, (now - t_post) / 1000.0, physics_us / 1000.0, ticks,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, mode, st, snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1), art(), what(), director.progress if director != null and director.get("progress") != null else 0.0])
	if OS.get_cmdline_user_args().has("--canaries"):
		canary(mode)
	last = now
	physics_us = 0
	ticks = 0
	if mode == "run" and run_at == 0:
		run_at = now
	if secs > 0.0 and run_at > 0 and now - run_at > secs * 1e6:
		if OS.get_cmdline_user_args().has("--tree"):
			for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
				if not String(g.get_path()).contains("/Art/"):
					var mt: Array = []
					if g is MeshInstance3D and g.mesh != null:
						for i in g.mesh.get_surface_count():
							var q: Material = g.get_active_material(i)
							mt.append((q as ShaderMaterial).shader.resource_path if q is ShaderMaterial else str(q))
					print("TREE ", g.get_path(), " ", g.get_class(), " shadow ", g.cast_shadow, " seen ", g.is_visible_in_tree(), " ", mt)
		quit()
	if not hide.is_empty() and m != null:
		for n: Node in m.find_children("*", "Node", true, false):
			if n is Node3D and n.visible and Array(hide).any(func(w: String) -> bool: return String(n.name).begins_with(w)):
				n.visible = false
	if rows.size() == 2:
		RenderingServer.viewport_set_measure_render_time(vp, true)
	# --there: without a tape, till the place is there and two seconds on
	if OS.get_cmdline_user_args().has("--there") and director != null and director.there and director.current != null and director.current.warmed >= 1.0:
		there_for += 1
		if there_for > after:
			quit()


func _finalize() -> void:
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify({"columns": ["us", "ms", "canvas", "mesh", "surface", "draw", "special", "process_ms", "cpu_ms", "gpu_ms", "scripts_ms", "draw_ms", "wait_ms", "sim_ms", "ticks", "tex_mb", "buf_mb", "mode", "state", "x", "y", "z", "warmed", "showing", "progress"], "rows": rows}))
		f.close()
