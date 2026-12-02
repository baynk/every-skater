extends "res://tests/cloth_audit.gd"
## What the cloth's work on the graphics card costs, in microseconds, whatever else the machine does: the same frame's work is given to it many
## times over, so that it and not the processor sets the pace, and the difference between many and none is divided by how many. Needs a window:
##   godot --path game --resolution 320x180 --disable-vsync -s res://tests/cloth_gpu.gd -- [--many 40] [--rounds 10]
## Numbers from different runs are only comparable when the machine does the same beside them: run two copies in turns.

var many := 40
var rounds := 10


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--many":
				many = int(a[i + 1])
			"--rounds":
				rounds = int(a[i + 1])
	super._initialize()


func _run() -> void:
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	sim.reset(Vector3(-5, 0, 36), Vector3(0, 0, -1), 4.0, 7)
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var cam3 := Camera3D.new()
	root.add_child(cam3)
	cam3.global_position = Vector3(-5, 60, 36)
	cam3.make_current()
	var inp := SimInput.new()
	for f in 40:
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
		an.update(1.0 / 60.0, 1.0)
		await process_frame
	var c: ClothSim = (an.skel.get_node("Dress") as Hero).cloth
	RenderingServer.frame_pre_draw.disconnect(c.run)
	var fr := c._fr.to_byte_array()
	var steps := c.steps
	var got: Array = []
	var last: Array = [0.0, 0.0]
	for r in rounds:
		var med: Array = []
		for k: int in [0, many]:
			var d: Array = []
			for f in 60:
				var t := Time.get_ticks_usec()
				for j in k:
					RenderingServer.call_on_render_thread(c._dispatch.bind(fr, steps, j % 2))
				await process_frame
				if f >= 10:
					d.append(Time.get_ticks_usec() - t)
			d.sort()
			med.append(float(d[d.size() / 2]))
		last = med
		got.append((med[1] - med[0]) / many)
	got.sort()
	var o: Array = []
	OS.execute("sysctl", ["-n", "vm.loadavg"], o)
	print("cloth on the graphics card: %.0f us a frame (%d steps), least %.0f, most %.0f of %d rounds; a frame without %.0f us, with %d of them %.0f us; load %s" % [got[got.size() / 2], steps, got[0], got[-1], rounds, last[0], many, last[1], String(o[0]).strip_edges()])
	quit(0)
