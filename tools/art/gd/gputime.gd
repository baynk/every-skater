extends SceneTree
## What a picture costs the graphics card, in the real game, at places of saved tapes, in the game's own settings for a window of that size (ArtDirector.setup_viewport).
## At each place the same picture is drawn over and over while no time goes by, as fast as the card can (RenderingServer.force_draw without waiting for a screen): the time from one
## to the next is the card's, as long as the processor's part (given beside it) is smaller. viewport_get_measured_render_time_gpu, which would say it directly, is 0 on Metal (Godot 4.7.2).
## godot --embedded -d --ignore-error-breaks --fixed-fps 60 --resolution 1920x1080 --path game -s ABS/tools/art/gd/gputime.gd -- --nosave=1 --warm=0 --places=ABS.json --tapes_at=DIR --times=OUT.json [--draws=100]
## Other programs on the card make every number larger, never smaller: the quarter-fastest is given beside the median.

var places: Array = []
var dir := ""
var out := ""
var draws := 100
var rows: Array = []
var i := -1
var waited := 0
var tape := ""
var mode := {}                         ## a way of smoothing edges (aa.gd), or nothing: the game's own


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--places="):
			places = JSON.parse_string(FileAccess.get_file_as_string(a.substr(9)))
		elif a.begins_with("--tapes_at="):
			dir = a.substr(11)
		elif a.begins_with("--times="):
			out = a.substr(8)
		elif a.begins_with("--draws="):
			draws = int(a.substr(8))
		elif a.begins_with("--mode="):
			mode = JSON.parse_string(a.substr(7))
	places.sort_custom(func(a, b): return a.tape < b.tape or a.tape == b.tape and a.t < b.t)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _process(_dt: float) -> bool:
	var m := current_scene
	waited += 1
	if waited > 60 * 400:
		print("gave up waiting")
		return _done()
	if m == null or m.get("session") == null or m.session == null or m.mode == "load":
		return false
	if i < 0:
		if not mode.is_empty():
			(load(get_script().resource_path.get_base_dir().path_join("aa.gd")) as GDScript).put(root, mode)
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		i = 0
	if i >= places.size():
		return _done()
	var q: Dictionary = places[i]
	if tape != q.tape:
		if m.mode != "title" and tape == "":
			return false
		tape = q.tape
		waited = 0
		m.play_tape(dir.path_join(tape + ".json"))
		return false
	if m.mode != "run":
		return false
	var left: int = int(round(q.t * 60.0)) - int(m.session.play_i / 6)
	RenderingServer.render_loop_enabled = left < 24
	if left > 0:
		return false
	_measure(q)
	i += 1
	waited = 0
	return false


func _measure(q: Dictionary) -> void:
	var rid := root.get_viewport_rid()
	var ms := PackedFloat32Array()
	var gpu := PackedFloat32Array()
	var cpu := PackedFloat32Array()
	var last := 0
	for k in draws:
		RenderingServer.force_draw(false, 1.0 / 60.0)
		var now := Time.get_ticks_usec()
		# (the first few: what gathers over pictures; from then on one picture comes out as fast as the card can make them: two are under way at most)
		if k >= 16:
			ms.append((now - last) / 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu())
		last = now
	ms.sort()
	gpu.sort()
	cpu.sort()
	var info := func(t: int, w: int) -> int: return RenderingServer.viewport_get_render_info(rid, t, w)
	rows.append({"name": q.name, "ms_q1": snappedf(ms[ms.size() / 4], 0.01), "ms_median": snappedf(ms[ms.size() / 2], 0.01), "ms_min": snappedf(ms[0], 0.01), "gpu_by_engine": snappedf(gpu[gpu.size() / 2], 0.01), "cpu_median": snappedf(cpu[cpu.size() / 2], 0.01),
		"draws": info.call(0, 2) + info.call(1, 2), "tris_m": snappedf((info.call(0, 1) + info.call(1, 1)) / 1e6, 0.01), "window": [root.size.x, root.size.y], "scale": snappedf(root.scaling_3d_scale, 0.001), "mode": root.scaling_3d_mode, "taa": root.use_taa})
	print(rows[-1].name, " ", rows[-1].ms_q1, " ", rows[-1].ms_median, " cpu ", rows[-1].cpu_median)


func _done() -> bool:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, " "))
	f.close()
	quit()
	return true
