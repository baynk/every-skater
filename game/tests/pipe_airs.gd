extends SceneTree
## Airs of a halfpipe, as joints in the form of tape_airs.gd (for tools/anim/tape_sticks.py and tape_measure.py), three or four of them in a few seconds: for looking at a change of the body at once.
##   CASES="name:speed:turn:grab:way,..." OUT=ABS.json godot --headless --fixed-fps 60 --path SNAP -s res://tests/pipe_airs.gd        (turn -1, 0, 1; grab or none; way bk, fr, fk or -)
const A := preload("res://tests/air_audit.gd")
const TOUCH := preload("res://tests/touch_audit.gd")
const J := {"HIPS": RiderRig.HIPS, "CHEST": RiderRig.UCHEST, "NECK": RiderRig.NECK, "HEAD": RiderRig.HEAD, "LUA": RiderRig.LUA, "LLA": RiderRig.LLA, "LH": RiderRig.LH, "RUA": RiderRig.RUA, "RLA": RiderRig.RLA, "RH": RiderRig.RH, "LUL": RiderRig.LUL, "LLL": RiderRig.LLL, "LF": RiderRig.LF, "RUL": RiderRig.RUL, "RLL": RiderRig.RLL, "RF": RiderRig.RF}


func _initialize() -> void:
	_run.call_deferred()


static func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 1e-4), snappedf(p.y, 1e-4), snappedf(p.z, 1e-4)]


func _run() -> void:
	await process_frame
	var holder := Node3D.new()
	root.add_child(holder)
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.pipe_kit(k)
	k.commit()
	await physics_frame
	await physics_frame
	var wq := WorldQuery.new(root.get_world_3d())
	var es := EdgeSet.new()
	for e in k.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var airs: Array = []
	var n := 0
	for cs: String in OS.get_environment("CASES").split(","):
		var c := cs.split(":")
		var sim := SkaterSim.new()
		sim.setup(wq, es)
		sim.goofy = false
		sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), float(c[1]), 7)
		var an := RiderAnimator.new()
		holder.add_child(an)
		an.setup(sim, Hero.build())
		an.teleport()
		var g: String = c[3]
		var way: String = c[4]
		if OS.get_environment("TAKE") != "":
			an.big.take_told = int(OS.get_environment("TAKE"))
		if way != "-":
			an.lip_told = {"bk": 1, "fr": -1, "fk": 0}[way]
		var who := A.Piper.new()
		var put := g in ["lien", "nose", "mute", "crail"] and c.size() < 6
		who.grab = "indy" if put else ("" if g == "none" else g)
		who.turn = int(c[2])
		var inp := SimInput.new()
		var fr: Array = []
		var lip := -1
		var down := -1
		for f in 300:
			for i in 2:
				sim.push_rest = 99.0
				who.tick(sim, inp)
				if put and sim.grab_id == "indy":
					sim.grab_id = g
				sim.tick(inp, 1.0 / 120.0)
				if way != "-" and sim.state == SkaterSim.S.AIR and sim.vert_air and sim.air_t < 0.06:
					sim.auto_turn_dir = {"bk": 1, "fr": -1, "fk": 0}[way]
					sim.auto_turn = 180.0 if way != "fk" else 0.0
				an.record_tick()
				for e in sim.events:
					an.on_event(e)
				sim.events.clear()
			an.update(1.0 / 60.0, 1.0)
			var air: bool = sim.state == SkaterSim.S.AIR and (sim.vert_air or c.size() > 5)
			if air and lip < 0 and sim.vel.y > 2.0:
				lip = f
			if lip >= 0 and down < 0 and not air:
				down = f
			if down >= 0 and f > down + 36:
				break
			var w := an.global_transform
			var row := {"t": f / 60.0 + 10.0 * n, "st": int(sim.state), "land_t": sim.land_t if sim.land_known else -1.0, "air_t": sim.air_t, "va": 1 if sim.vert_air else 0, "gw": an.grab_w, "g": sim.grab_id, "fl": sim.flip_id, "spin": sim.spin_total, "spv": sim.spin_v, "bw": an.big.w, "load": 0}
			for j: String in J:
				row[j] = _v(w * (an.rig.g[J[j]] as Transform3D).origin)
			var hb := (an.rig.g[RiderRig.HEAD] as Transform3D).basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse()
			row["HF"] = _v((w.basis * hb) * Vector3.BACK)
			row["CF"] = _v(w.basis * (an.qc * Vector3.BACK))
			row["PF"] = _v(w.basis * (an.qh * Vector3.BACK))
			var bt := an.board.global_transform
			row["B0"] = _v(bt * Vector3(0, RiderAnimator.DECK, -0.40))
			row["B1"] = _v(bt * Vector3(0, RiderAnimator.DECK, 0.40))
			row["BX"] = _v(bt.basis.x)
			row["up"] = _v(sim.up)
			row["vel"] = _v(sim.vel)
			row["gap"] = -1.0
			if OS.get_environment("INSIDE") != "":
				row["in"] = TOUCH.inside(an.rig, an.board.transform).filter(func(q): return float(q[1]) > 0.02).map(func(q): return [q[0], snappedf(q[1], 1e-3)])
			if sim.grab_id != "":
				var hh: Array = TOUCH.parts(an.rig)["hand l" if an.grab_hand == 0 else "hand r"]
				row["gap"] = maxf(0.0, (hh[1] as Vector3).distance_to(an.C * (an.board_local * an.grab_point)) - float(hh[2]))
			# (a filmer behind him and below, as the game's)
			var at := Vector3(sim.pos.x + 0.6, lerpf(1.3, sim.pos.y, 0.45), A.PIPE.z + 1.6)
			var z := (at - (sim.pos + Vector3(0, 0.6, 0))).normalized()
			var x := Vector3.UP.cross(z).normalized()
			row["cam"] = [_v(at), _v(x), _v(z.cross(x)), _v(z), 62.0]
			fr.append(row)
		if lip >= 0 and down > lip:
			var n0 := mini(lip, 60)
			airs.append({"t0": lip / 60.0 + 10.0 * n, "frames": fr.slice(lip - n0), "n0": n0, "T": (down - lip) / 60.0, "flip": "", "grab": g if g != "none" else "", "spin": sim.spin_total, "va": 1, "auto": 0.0 if way == "fk" else 180.0, "name": cs})
		an.queue_free()
		n += 1
	FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE).store_string(JSON.stringify({"airs": airs, "total": 0, "was": 0}))
	for a: Dictionary in airs:
		print("AIR %s t0 %.2f T %.2f" % [a.name, a.t0, a.T])
	quit(0)
