extends SceneTree
## His legs, picture by picture, from when he begins to get up until half a second after he rolls again: hips, knees, ankles, toes, what each foot does
## (tools/falls/legs.py says what is wrong with them, the same for people who were captured).
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_legs.gd -- --out ABS.json [--only "kerb 6.0,ledge 5.6"]   (T26_POSE)

const CASES := ["kerb 6.0", "ledge 5.6", "stairs 3.2", "stairs 5.0", "up bank 5", "down bank 5", "rail 5 left", "handrail left", "coping", "drop in", "flat 6 nose", "flat 4 crooked"]
const BONES := [RiderRig.HIPS, RiderRig.UCHEST, RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.LT, RiderRig.RUL, RiderRig.RLL, RiderRig.RF, RiderRig.RT]


func _initialize() -> void:
	_run.call_deferred()


func _arg(a_: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(a_)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var L: GDScript = load("res://tests/t26_lab.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	var lab: Dictionary = await L.open(holder)
	var s: Session = lab.session
	var names: Array = Array(_arg("--only", ",".join(CASES)).split(","))
	var of := {}
	for c: Dictionary in L.cases():
		of[String(c.name)] = c
	if names.size() == 1 and names[0] == "all":
		names = of.keys()
	var out: Array = []
	var rows: Array = [[]]
	process_frame.connect(func() -> void: rows[0].append(_row(s)))
	await L.stage(lab, of["flat 6 manual"], self, 1.0)
	for nm: String in names:
		rows[0] = []
		var rec: Dictionary = await L.stage(lab, of[nm], self, 9.0)
		var all: Array = rows[0]
		# (from a tenth of a second before he begins to get up)
		var i0 := 0
		while i0 < all.size() and all[i0].k != "up" and all[i0].k != "foot":
			i0 += 1
		var cut: bool = not bool(rec.note.get("up", {}).is_empty()) and bool(rec.note.get("cut", false))
		out.append({"name": nm, "pose": OS.get_environment("T26_POSE"), "cut": cut, "why": String(rec.note.get("why_not", "")), "rows": all.slice(maxi(0, i0 - 6))})
	var rig: RiderRig = s.anim.rig
	var f := FileAccess.open(_arg("--out", "user://legs.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"ul": rig.len_ul[0], "ll": rig.len_ll[0], "ankle": rig.ankle_h, "falls": out}))
	f.close()
	quit(0)


func _row(s: Session) -> Dictionary:
	var f: Fall = s.fall
	var p: Array = []
	for b: int in BONES:
		var o: Vector3 = s.anim.global_transform * (s.anim.rig.g[b] as Transform3D).origin
		p.append_array([snappedf(o.x, 0.0001), snappedf(o.y, 0.0001), snappedf(o.z, 0.0001)])
	var r := {"t": snappedf(s.sim.time, 0.0001), "p": p, "k": "ride"}
	var q: Quaternion = (s.anim.global_transform * (s.anim.rig.g[RiderRig.HIPS] as Transform3D)).basis.orthonormalized().get_rotation_quaternion()
	var hf := q * ((s.anim.rig.rest_g[RiderRig.HIPS] as Transform3D).basis.orthonormalized().get_rotation_quaternion().inverse() * Vector3.BACK)
	r.hf = [snappedf(hf.x, 0.0001), snappedf(hf.y, 0.0001), snappedf(hf.z, 0.0001)]
	var bx := s.anim.board.global_transform
	r.b = [snappedf(bx.origin.x, 0.001), snappedf(bx.origin.y, 0.001), snappedf(bx.origin.z, 0.001)]
	if f.active:
		r.k = "foot" if f.walk != null else ("up" if f.rising else "down")
		r.ft = snappedf(f.t, 0.001)
		if f.walk != null:
			r.mode = f._mode
			r.hop = snappedf(f._hop_t, 0.001)
			r.carry = f._carry
			r.sw = [int(f.walk.feet[0].swing), int(f.walk.feet[1].swing)]
			r.on = [int(f.walk.feet[0].on != null), int(f.walk.feet[1].on != null)]
			r.must = [int(f.walk.feet[0].must != Vector3.INF), int(f.walk.feet[1].must != Vector3.INF)]
			r.fp = [f.walk.feet[0].p.y, f.walk.feet[1].p.y]
	# (the ground under each foot)
	var g: Array = []
	for b: int in [RiderRig.LF, RiderRig.RF]:
		var o: Vector3 = s.anim.global_transform * (s.anim.rig.g[b] as Transform3D).origin
		g.append(snappedf(s.sim.wq.hit_pos.y, 0.001) if s.sim.wq.ray(o + Vector3.UP * 0.25, o - Vector3.UP * 0.6) else -99.0)
	r.g = g
	return r
