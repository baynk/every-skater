extends SceneTree
## t26w's number (from how he is drawn there is a way to where he is told to lie) for more places than the test looks at: --rem R of every fourteenth, --seed S. A line for every fall.
##   godot --headless --fixed-fps 60 --path game -s res://tests/rate_lies.gd -- --out ABS.json --rem 3 [--seed 0] [--mod 14]
func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var w = load("res://tests/t26_where.gd").new()
	w.opts = {"seed": _arg("--seed", "0")}
	var holder := Node3D.new()
	root.add_child(holder)
	await w.open(holder, self)
	var s: Session = w.session
	var of := {}
	w.seen = func(_s: Session, c: Dictionary) -> void:
		var f: Fall = s.fall
		if not f.active or f.walk != null or s.sim.state != SkaterSim.S.BAIL or f.t < 0.10:
			return
		if not of.has(c.id):
			of[c.id] = {"id": int(c.id), "name": c.name, "way": c.way, "pics": 0, "bad": 0, "out": 0, "first": [], "far": 0.0}
		var row: Dictionary = of[c.id]
		row.pics += 1
		var drawn: Vector3 = s.anim.global_transform * s.anim.rig.g[RiderRig.HIPS].origin
		var told: Vector3 = s.sim.lies_at
		if told.is_finite() and s.sim.wq.ray(drawn, told + Vector3.UP * 0.03):
			row.bad += 1
			# (of these: over the border of the place, where he is told to lie inside it by the decision of round 6)
			row.out += int(f.has_method("in_place") and not f.in_place(drawn, 1.0))
			row.far = maxf(row.far, drawn.distance_to(told))
			if (row.first as Array).is_empty() or row.bad % 20 == 0:
				row.first.append([snappedf(f.t, 0.01), f.rising, str(drawn.snapped(Vector3.ONE * 0.01)), str(told.snapped(Vector3.ONE * 0.01)), str(s.sim.wq.hit_pos.snapped(Vector3.ONE * 0.01)), str(f.lies_at().snapped(Vector3.ONE * 0.01)), str(f.part_pos(0).snapped(Vector3.ONE * 0.01)), str(f._shown.snapped(Vector3.ONE * 0.01)), f.in_place(drawn, 1.0) if f.has_method("in_place") else true])
	for c: Dictionary in w.cases():
		if int(c.id) % int(_arg("--mod", "14")) == int(_arg("--rem", "3")):
			await w.play(c, 2.6)
	w.seen = Callable()
	var fa := FileAccess.open(_arg("--out", ""), FileAccess.WRITE)
	fa.store_string(JSON.stringify(of.values(), " "))
	fa.close()
	print("falls ", of.size())
	quit(0)
