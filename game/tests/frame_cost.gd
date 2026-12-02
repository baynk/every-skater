extends SceneTree
## What a picture costs the processor, part by part: the simulation's two ticks, the body, the clothes, the camera, the sound, the film
## of what was drawn. On a Mac that is busy with other things every part is now and then kept waiting; the tenth of all pictures in which
## it was quickest (p10) and the middle of them are told, and the first is what it costs on a quiet one (as near as can be had here).
##   godot --headless --fixed-fps 60 --path game -s res://tests/frame_cost.gd -- [--frames 900] [--only bot] [--json ABS]
## No picture is drawn (no window): the drawing itself is not in it.

var session: Session
var stage: LevelStage
var rng := RandomNumberGenerator.new()
var plan := {}


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _wander(inp: SimInput, dt: float) -> void:
	var sim := session.sim
	plan.t = float(plan.get("t", 0.0)) - dt
	if plan.t <= 0.0:
		plan = {"t": rng.randf_range(0.35, 1.1), "steer": rng.randf_range(-1.0, 1.0) if rng.randf() < 0.45 else 0.0, "pop": rng.randf() < 0.55,
			"flip": rng.randf() < 0.5, "grab": rng.randf() < 0.3, "lock": rng.randf() < 0.5, "hold": rng.randf_range(0.06, 0.4)}
	plan.age = float(plan.get("age", 0.0)) + dt
	inp.clear()
	inp.push = true
	inp.x = plan.get("steer", 0.0)
	match sim.state:
		SkaterSim.S.RIDE:
			if plan.get("pop", false):
				inp.pop = plan.age < float(plan.hold)
		SkaterSim.S.AIR:
			inp.x = 0.0
			inp.flip = plan.get("flip", false) and sim.air_t > 0.04 and sim.air_t < 0.2
			inp.grab = plan.get("grab", false) and not plan.get("flip", false) and not (sim.land_known and sim.land_t < 0.26)
			inp.lock = plan.get("lock", false) and sim.air_t > 0.1
		SkaterSim.S.GRIND:
			inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1, 1)
			inp.lock = true
		SkaterSim.S.BAIL:
			inp.pop = sim.respawn_ready and int(sim.time * 20.0) % 2 == 0


func _run() -> void:
	await process_frame
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	rng.seed = 77
	session.begin(stage.meta.spawns[0], 9999.0)
	session.listening = false
	session.ext = _wander
	session.set_process(false)
	session.set_physics_process(false)
	var n := int(_arg("--frames", "900"))
	var parts := {"ticks": [], "fall": [], "body": [], "camera": [], "film": [], "sound": [], "place": [], "all": []}
	var dt := 1.0 / 60.0
	for f in n:
		var t: Array[int] = [Time.get_ticks_usec()]
		session._physics_process(1.0 / 120.0)
		session._physics_process(1.0 / 120.0)
		t.append(Time.get_ticks_usec())
		if session.fall.active:
			session.fall.show_body(1.0)
			if session.anim.rig.dress != null:
				session.anim.rig.dress.dress(dt)
			t.append(Time.get_ticks_usec())
			t.append(t[-1])
			session.cam.update_fall(dt, session.fall.focus(1.0))
		else:
			t.append(Time.get_ticks_usec())
			session.anim.update(dt, 1.0)
			session.fall.sample(dt)
			t.append(Time.get_ticks_usec())
			session.cam.tube = stage.tube_at(session.sim.pos)
			var gx: Transform3D = session.anim.global_transform
			session.cam.update(dt, session.anim.frame_pos, session.sim.up, gx * session.anim.rig.bone_global(RiderRig.HEAD).origin, gx * session.anim.rig.bone_global(RiderRig.CHEST).origin)
		t.append(Time.get_ticks_usec())
		session.film.record(1.0)
		session.run_log.look()
		t.append(Time.get_ticks_usec())
		session.sound.update(dt)
		t.append(Time.get_ticks_usec())
		session._room(dt)
		t.append(Time.get_ticks_usec())
		var names: Array[String] = ["ticks", "fall", "body", "camera", "film", "sound", "place"]
		for i in names.size():
			parts[names[i]].append((t[i + 1] - t[i]) / 1000.0)
		parts.all.append((t[-1] - t[0]) / 1000.0)
		if f % 4 == 3:
			await process_frame
	var out := {"frames": n, "load": "see uptime"}
	print("milliseconds a picture, %d pictures        p10   middle     p90" % n)
	for k: String in parts:
		var a: Array = parts[k]
		a.sort()
		var q := func(x: float) -> float: return a[mini(a.size() - 1, int(x * a.size()))]
		out[k] = [snappedf(q.call(0.1), 0.001), snappedf(q.call(0.5), 0.001), snappedf(q.call(0.9), 0.001)]
		print("  %-10s                              %7.3f  %7.3f  %7.3f" % [k, out[k][0], out[k][1], out[k][2]])
	if _arg("--json", "") != "":
		var fa := FileAccess.open(_arg("--json", ""), FileAccess.WRITE)
		fa.store_string(JSON.stringify(out))
		fa.close()
	Buses.leave(self, 0)
