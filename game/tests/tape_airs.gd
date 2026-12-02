extends SceneTree
## The airs of saved runs (tapes the game plays), picture by picture, as joints: for tools/anim/tape_sticks.py (stick figures of two states of the body beside each other, from the game's own camera
## and from the side) and for measures. The whole game without its looks: stage, session, filmer.
##   godot --headless --fixed-fps 60 --path SNAP -s res://tests/tape_airs.gd -- --out ABSDIR --tapes A.json,B.json [--from S --to S] [--least 0.55] [--all 0]
## One file per tape: ABSDIR/NAME.json: {"airs": [{t0, T, kind, flip, grab, spin, frames: [...]}], "total": ..}. A tape that ends differently from how it did is said so.
const J := {"HIPS": RiderRig.HIPS, "CHEST": RiderRig.UCHEST, "NECK": RiderRig.NECK, "HEAD": RiderRig.HEAD, "LUA": RiderRig.LUA, "LLA": RiderRig.LLA, "LH": RiderRig.LH, "RUA": RiderRig.RUA, "RLA": RiderRig.RLA, "RH": RiderRig.RH, "LUL": RiderRig.LUL, "LLL": RiderRig.LLL, "LF": RiderRig.LF, "RUL": RiderRig.RUL, "RLL": RiderRig.RLL, "RF": RiderRig.RF}
const BEFORE := 60
const AFTER := 54


class After extends Node:
	signal seen

	func _init() -> void:
		process_priority = 1000

	func _process(_d: float) -> void:
		seen.emit()


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


static func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 1e-4), snappedf(p.y, 1e-4), snappedf(p.z, 1e-4)]


func _run() -> void:
	await process_frame
	var stage := LevelStage.new()
	root.add_child(stage)
	await stage.build()
	var late := After.new()
	root.add_child(late)
	var out := _arg("--out", "")
	DirAccess.make_dir_recursive_absolute(out)
	var least := float(_arg("--least", "0.55"))
	var session: Session
	for p in _arg("--tapes", "").split(",", false):
		if session != null:
			root.remove_child(session)
			session.free()
		session = Session.new()
		root.add_child(session)
		session.setup(stage, Hero.build())
		session.cam.make_current()
		await process_frame
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
		session.ext = Callable()
		session.begin(d.at, float(d.get("seconds", 120.0)))
		session.listening = false
		var raw := Marshalls.base64_to_raw(d.tape)
		if d.get("downs") is Array:
			session.call("play", raw, d.downs)
		else:
			session.playing = raw
		var sim := session.sim
		var an := session.anim
		var ring: Array = []
		var airs: Array = []
		var now := {}
		var tail := 0
		var t_from := float(_arg("--from", "0"))
		var t_to := float(_arg("--to", "999"))
		var secs: float = minf(raw.size() / 3 / 120.0, t_to + 1.0)
		# (the body is not worked out on the way to the first air that is asked for)
		var skip := int(maxf(t_from - 6.0, 0.0) * 60.0)
		if skip > 0:
			session.set_process(false)
		for f in int(secs * 60.0):
			await late.seen
			if f < skip:
				continue
			if f == skip and skip > 0:
				session.set_process(true)
				an.teleport()
				continue
			var c := an.global_transform
			var row := {"t": f / 60.0, "st": int(sim.state), "land_t": snappedf(sim.land_t, 1e-4) if sim.land_known else -1.0, "air_t": snappedf(sim.air_t, 1e-4), "va": 1 if sim.vert_air else 0, "gw": snappedf(an.grab_w, 1e-3), "g": sim.grab_id, "fl": sim.flip_id, "spin": snappedf(sim.spin_total, 0.1), "spv": snappedf(sim.spin_v, 0.1), "bw": snappedf(an.big.w, 1e-3), "tk": an.big.get("take") if an.big.get("take") != null else -1, "hq": snappedf(an.hold_q, 1e-3), "load": 1 if sim.loading else 0}
			for j: String in J:
				row[j] = _v(c * (an.rig.g[J[j]] as Transform3D).origin)
			var hb := (an.rig.g[RiderRig.HEAD] as Transform3D).basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse()
			row["HF"] = _v((c.basis * hb) * Vector3.BACK)
			row["CF"] = _v(c.basis * (an.qc * Vector3.BACK))
			row["PF"] = _v(c.basis * (an.qh * Vector3.BACK))
			var bt := an.board.global_transform
			row["B0"] = _v(bt * Vector3(0, RiderAnimator.DECK, -0.40))
			row["B1"] = _v(bt * Vector3(0, RiderAnimator.DECK, 0.40))
			row["BX"] = _v(bt.basis.x)
			row["up"] = _v(sim.up)
			row["vel"] = _v(sim.vel)
			row["cam"] = [_v(session.cam.global_transform.origin), _v(session.cam.global_transform.basis.x), _v(session.cam.global_transform.basis.y), _v(session.cam.global_transform.basis.z), session.cam.fov]
			ring.append(row)
			if ring.size() > BEFORE:
				ring.pop_front()
			var on := sim.state == SkaterSim.S.AIR
			if on and now.is_empty():
				now = {"t0": f / 60.0, "frames": ring.duplicate(), "n0": ring.size() - 1, "flip": "", "grab": "", "spin": 0.0, "va": 0, "auto": 0.0, "up0": row.up}
				tail = AFTER
			elif not now.is_empty():
				now.frames.append(row)
			if not now.is_empty():
				if on and tail == AFTER:
					now.T = f / 60.0 - float(now.t0)
					if sim.flip_id != "":
						now.flip = sim.flip_id
					if sim.grab_id != "":
						now.grab = sim.grab_id
					now.spin = sim.spin_total
					now.auto = maxf(float(now.auto), an.auto_all)
					if sim.vert_air:
						now.va = 1
				else:
					tail -= 1
					if tail <= 0 or on:
						if float(now.get("T", 0.0)) >= least and float(now.t0) >= t_from and float(now.t0) <= t_to:
							airs.append(now)
						now = {}
		FileAccess.open(out.path_join(p.get_file()), FileAccess.WRITE).store_string(JSON.stringify({"airs": airs, "total": session.score.total, "was": d.get("total", -1)}))
		print("TAPE %s airs %d total %s was %s" % [p.get_file(), airs.size(), session.score.total, d.get("total", -1)])
	quit(0)
