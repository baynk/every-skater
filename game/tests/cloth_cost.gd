extends SceneTree
## What the moving clothes cost: drawn frames with them and without (they stay as they are) in turns, as fast as they come, and the time
## their part on the processor takes (bones, shapes, the list of work for the GPU).
##   godot --path game --resolution 1920x1080 --disable-vsync -s res://tests/cloth_cost.gd
## Worth nothing unless the machine is quiet (one-minute load under 4): the load is printed beside the result.
const ROUNDS := 12
const FRAMES := 150

var cpu: Array = []
var sim: ClothSim


func _initialize() -> void:
	root.add_child((load("res://src/lot.tscn") as PackedScene).instantiate())
	_go.call_deferred()


func _load() -> String:
	var o: Array = []
	OS.execute("sysctl", ["-n", "vm.loadavg"], o)
	return String(o[0]).strip_edges()


func _timed() -> void:
	var t := Time.get_ticks_usec()
	sim.run()
	if not sim.hold:
		cpu.append(Time.get_ticks_usec() - t)


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _go() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 120:
		await process_frame
	var h: Hero = root.find_child("Dress", true, false)
	sim = h.cloth
	RenderingServer.frame_pre_draw.disconnect(sim.run)
	RenderingServer.frame_pre_draw.connect(_timed)
	_key(KEY_W, true)
	print("load before: ", _load(), "; window ", root.size)
	var on: Array = []
	var off: Array = []
	for r in ROUNDS * 2:
		sim.hold = r % 2 == 1
		var d: Array = []
		for i in FRAMES:
			var t := Time.get_ticks_usec()
			await process_frame
			if i >= 10:
				d.append(Time.get_ticks_usec() - t)
		d.sort()
		(off if sim.hold else on).append(d[d.size() / 2] / 1000.0)
	var diff: Array = []
	for r in ROUNDS:
		diff.append(on[r] - off[r])
	diff.sort()
	on.sort()
	off.sort()
	cpu.sort()
	print("a frame with the clothes %.3f ms, without %.3f ms (medians of %d rounds); difference in the middle %.3f ms, from %.3f to %.3f" % [on[ROUNDS / 2], off[ROUNDS / 2], ROUNDS, diff[ROUNDS / 2], diff[1], diff[ROUNDS - 2]])
	print("on the processor: median %.3f ms, 95 of 100 under %.3f ms (%d frames)" % [cpu[cpu.size() / 2] / 1000.0, cpu[int(cpu.size() * 0.95)] / 1000.0, cpu.size()])
	print("load after: ", _load(), " (no evidence unless the first number is under 4)")
	RenderingServer.frame_pre_draw.disconnect(_timed)
	RenderingServer.frame_pre_draw.connect(sim.run)
	sim.hold = false
	quit()
