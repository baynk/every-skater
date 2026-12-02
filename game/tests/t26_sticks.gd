extends SceneTree
## All falls of the lab: joints every few pictures (stick figures are drawn of them: tools/falls/stick.py) and t26t's numbers, in one run without a graphics processor.
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_sticks.gd -- --out ABS.json
func _initialize() -> void:
	_run.call_deferred()
func _arg(a_: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(a_)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d
func _run() -> void:
	await process_frame
	var Lab: GDScript = load("res://tests/t26_lab.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	var lab: Dictionary = await Lab.open(holder)
	var wq: WorldQuery = lab.session.sim.wq
	var all_ := []
	for c: Dictionary in Lab.cases():
		var rec: Dictionary = await Lab.stage(lab, c, self)
		var m: Dictionary = Lab.measure(rec, wq)
		if not m.fell or bool(m.get("walked", false)):
			continue
		var fr: Array = rec.frames
		var e: Dictionary = rec.note.bail
		var dir := Vector3(e.vel.x, 0, e.vel.z)
		dir = dir.normalized() if dir.length() > 0.3 else Vector3.FORWARD
		var rows := []
		for i in range(0, fr.size(), 5):
			var f: Dictionary = fr[i]
			if float(f.t) > float(e.t) + 2.6:
				break
			var pts := []
			for k in (f.p as PackedVector3Array).size():
				var p: Vector3 = f.p[k]
				pts.append([snappedf(p.dot(dir), 0.01), snappedf(p.y, 0.01)])
			var h: Vector3 = f.p[RiderRig.HIPS]
			var g := h.y - 2.0
			if wq.ray(h + Vector3.UP * 0.1, h + Vector3.DOWN * 3.0):
				g = wq.hit_pos.y
			var b: Transform3D = f.board
			rows.append({"t": snappedf(float(f.t) - float(e.t), 0.01), "up": f.rising, "p": pts, "g": snappedf(g, 0.01), "b": [snappedf(b.origin.dot(dir), 0.01), snappedf(b.origin.y, 0.01), snappedf((b.basis.z).dot(dir), 0.01), snappedf(b.basis.z.y, 0.01)]})
		all_.append({"name": m.name, "why": m.why, "v0": m.v0, "kind": m.kind, "spun": m.get("spun", -1.0), "long": m.get("long", -1.0), "laid": m.get("laid", -1.0), "share": m.get("laid_share", -1.0), "lies": m.get("lies_pics", 0), "hb": m.get("hands_b", -1.0), "ha": m.get("hands_a", -1.0), "fb": m.get("feet_b", -1.0), "fa": m.get("feet_a", -1.0), "dist": m.get("dist", -1.0), "m": {"stand": m.get("stand", -1), "rise_t": m.get("rise_t", -1), "head_v": m.get("head_v", 0), "hand_high": m.get("hand_high", 0), "foot_high": m.get("foot_high", 0), "lie": m.get("lie", 0), "hard": m.get("hard", 0), "sit": m.get("sit", 0), "sit0": m.get("sit0", 0), "leg_up": m.get("leg_up", 0), "leg_stiff": m.get("leg_stiff", 0), "upside": m.get("upside", 0), "twitch": m.get("twitch", 0), "deep": m.get("deep", 0), "deep_rise": m.get("deep_rise", 0), "posed": m.get("posed", 0), "flag": m.get("flag", 0), "rise_quick": m.get("rise_quick", 0), "board_in": m.get("board_in", 0), "start_p": m.get("start_p", 0)}, "pics": rows})
	var out := FileAccess.open(_arg("--out", ""), FileAccess.WRITE)
	out.store_string(JSON.stringify({"par": Array(lab.session.anim.rig.parent), "falls": all_}))
	out.close()
	print("dumped ", all_.size())
	quit(0)
