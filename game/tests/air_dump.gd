extends SceneTree
## Big airs of a halfpipe, whole, as numbers for tools/anim/air_style.py and tools/anim/big_air_keys.py draft: for every case (grab, turn, stance) the joints in the world, the board, and what the measures of a grab say. Cases: GRABS=a,b TURNS=-1,0,1 OUT=ABS.json; SIDES=bk,fr,fk: which way a straight air comes round (a regular's backside, frontside, to fakie), each to a file of its own (OUT_bk.json ...)
const A := preload("res://tests/air_audit.gd")
const TOUCH := preload("res://tests/touch_audit.gd")
const J := {"HIPS": RiderRig.HIPS, "CHEST": RiderRig.UCHEST, "NECK": RiderRig.NECK, "HEAD": RiderRig.HEAD, "LUA": RiderRig.LUA, "LLA": RiderRig.LLA, "LH": RiderRig.LH, "RUA": RiderRig.RUA, "RLA": RiderRig.RLA, "RH": RiderRig.RH, "LUL": RiderRig.LUL, "LLL": RiderRig.LLL, "LF": RiderRig.LF, "RUL": RiderRig.RUL, "RLL": RiderRig.RLL, "RF": RiderRig.RF}


func _initialize() -> void:
	_run.call_deferred()


func _qa(q: Quaternion) -> Array:
	return [q.x, q.y, q.z, q.w]


func _knee(an: RiderAnimator) -> float:
	var s := 0.0
	for i in 2:
		var a := an.rig.g[RiderRig.LUL if i == 0 else RiderRig.RUL].origin
		var b := an.rig.g[RiderRig.LLL if i == 0 else RiderRig.RLL].origin
		var c := an.rig.g[RiderRig.LF if i == 0 else RiderRig.RF].origin
		s += rad_to_deg((a - b).angle_to(c - b)) * 0.5
	return s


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
	var sp := float(OS.get_environment("SPEED")) if OS.has_environment("SPEED") else 8.5
	for side: String in (OS.get_environment("SIDES").split(",") if OS.has_environment("SIDES") else PackedStringArray([""])):
		var all := {}
		for g: String in OS.get_environment("GRABS").split(","):
			for tn: String in OS.get_environment("TURNS").split(","):
				var sim := SkaterSim.new()
				sim.setup(wq, es)
				sim.goofy = false
				sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), sp, 7)
				var an := RiderAnimator.new()
				holder.add_child(an)
				an.setup(sim, Hero.build())
				an.teleport()
				var who := A.Piper.new()
				who.grab = "indy" if g in ["lien", "nose", "mute", "crail"] else ("" if g == "none" else g)
				who.turn = int(tn)
				var inp := SimInput.new()
				var fr: Array = []
				var ta := -1.0
				var done := false
				for f in 300:
					for i in 2:
						sim.push_rest = 99.0
						who.tick(sim, inp)
						if g in ["lien", "nose", "mute", "crail"] and sim.grab_id == "indy":
							sim.grab_id = g
						sim.tick(inp, 1.0 / 120.0)
						if side != "" and sim.state == SkaterSim.S.AIR and sim.vert_air and sim.air_t < 0.06:
							# (which way round he comes)
							sim.auto_turn_dir = {"bk": 1, "fr": -1, "fk": 0}[side]
							sim.auto_turn = 180.0 if sim.auto_turn_dir != 0 else 0.0
						an.record_tick()
						for e in sim.events:
							an.on_event(e)
						sim.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if sim.state == SkaterSim.S.BAIL:
						break
					if sim.state == SkaterSim.S.AIR and sim.vert_air and sim.pos.y > A.PIPE.y - 0.3:
						if ta < 0.0:
							ta = f / 60.0
						var d := {"t": f / 60.0 - ta, "land_t": sim.land_t if sim.land_known else -1.0, "gw": an.grab_w, "down": 1.0 if sim.grab_id != "" else 0.0, "knee": _knee(an)}
						var c := an.global_transform
						for j: String in J:
							var q: Vector3 = c * (an.rig.g[J[j]] as Transform3D).origin
							d[j] = [q.x, q.y, q.z]
						var b: Transform3D = an.board_xf
						for e: Array in [["B0", -0.40], ["B1", 0.40]]:
							var q: Vector3 = b * Vector3(0, RiderAnimator.DECK, e[1])
							d[e[0]] = [q.x, q.y, q.z]
						if sim.grab_id != "" or an.grab_w > 0.02:
							var h: Array = TOUCH.parts(an.rig)["hand l" if an.grab_hand == 0 else "hand r"]
							var to: Vector3 = an.C * (an.board_local * an.grab_point)
							d["gap"] = maxf(0.0, (h[1] as Vector3).distance_to(to) - float(h[2]))
							var w: Vector3 = c * to
							d["GP"] = [w.x, w.y, w.z]
						d["q"] = [_qa(an.qh), _qa(an.qc), _qa(Quaternion(an.C.basis.orthonormalized())), _qa(an.Bq), _qa(Quaternion(an.board_local.basis.orthonormalized()))]
						d["h"] = [an.hd_end.x, an.hd_end.y, an.hd_end.z, an.board_local.origin.x, an.board_local.origin.y, an.board_local.origin.z]
						d["sim"] = [sim.spin_v, sim.spin_total, sim.auto_turn, sim.auto_turn_dir, sim.vel.x, sim.vel.y, sim.vel.z, sim.land_n.x, sim.land_n.y, sim.land_n.z]
						d["lp"] = [sim.land_pos.x, sim.land_pos.y, sim.land_pos.z]
						var hb := (an.rig.g[RiderRig.HEAD] as Transform3D).basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse()
						d["hq"] = _qa(Quaternion((c.basis * hb).orthonormalized()))
						d["fp"] = [an.frame_pos.x, an.frame_pos.y, an.frame_pos.z]
						fr.append(d)
					elif ta > 0.0 and sim.state != SkaterSim.S.AIR and f / 60.0 - ta > 0.4:
						done = true
						break
				var T: float = float(fr[-1].t) if fr.size() > 0 else 0.0
				all["%s %s" % [g, tn]] = {"T": T, "frames": fr, "done": done}
				an.queue_free()
				await process_frame
		FileAccess.open(OS.get_environment("OUT").replace(".json", "_%s.json" % side) if side != "" else OS.get_environment("OUT"), FileAccess.WRITE).store_string(JSON.stringify(all))
		print("DUMP cases %d" % all.size())
	var rest := {}
	var pan := RiderAnimator.new()
	holder.add_child(pan)
	var ps := SkaterSim.new()
	ps.setup(wq, es)
	pan.setup(ps, Hero.build())
	for j: String in J:
		var q: Vector3 = (pan.rig.rest_g[J[j]] as Transform3D).origin
		rest[j] = [q.x, q.y, q.z]
	for e: Array in [["SPINE", RiderRig.SPINE], ["MCHEST", RiderRig.CHEST], ["LSH", RiderRig.LSH], ["RSH", RiderRig.RSH]]:
		var q: Vector3 = (pan.rig.rest_g[e[1]] as Transform3D).origin
		rest[e[0]] = [q.x, q.y, q.z]
	rest["sole_shift"] = pan.rig.sole_shift
	FileAccess.open(OS.get_environment("OUT").replace(".json", "_rest.json"), FileAccess.WRITE).store_string(JSON.stringify(rest))
	quit(0)
