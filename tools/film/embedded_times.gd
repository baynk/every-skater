extends SceneTree
## What the engine says about 300 pictures of a saved run drawn without a window (tools/film/embedded_times.py). Only to know whether it is drawn at
## full speed or paced: no evidence for the frame rate of the game.
var n := 0
var t0 := 0
var last := 0
var took: PackedFloat32Array = []
var cpu: PackedFloat32Array = []
var gpu: PackedFloat32Array = []


func _initialize() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	RenderingServer.frame_post_draw.connect(_drawn)


func _drawn() -> void:
	var now := Time.get_ticks_usec()
	if current_scene != null and "mode" in current_scene and str(current_scene.mode) == "run":
		n += 1
		if n == 60:
			t0 = now
		if n > 60:
			took.append((now - last) / 1000.0)
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	last = now
	if n == 360:
		_say(now)
		quit()
	# nobody may wait for ever
	if Time.get_ticks_msec() > 100000:
		print("TIMES too late, at picture ", n)
		quit(1)


func _say(now: int) -> void:
	print("TIMES 300 pictures in %.2f s" % ((now - t0) / 1e6))
	for k in [["from picture to picture", took], ["the viewport on the CPU", cpu], ["the viewport on the GPU", gpu]]:
		var a: PackedFloat32Array = k[1]
		a.sort()
		print("TIMES %s, ms: median %.2f, 95 %% under %.2f, most %.2f" % [k[0], a[a.size() / 2], a[int(a.size() * 0.95)], a[-1]])
	print("TIMES Performance: %d fps, process %.2f ms, %d draw calls, %.2f million primitives, video memory %d MB" % [Performance.get_monitor(Performance.TIME_FPS), 1000.0 * Performance.get_monitor(Performance.TIME_PROCESS),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("TIMES display %s, window %s, vsync %d, 3D scaling mode %d (4: MetalFX temporal) at %.2f, sound driver %s" % [DisplayServer.get_name(), root.size, DisplayServer.window_get_vsync_mode(), root.scaling_3d_mode, root.scaling_3d_scale,
		AudioServer.get_driver_name()])
