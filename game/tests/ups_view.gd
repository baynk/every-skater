extends SceneTree
## Where he gets up again, in the place itself: from every start, thrown down twice while he rolls: how far from where he lay, whether the
## picture goes dark on the way, and whether he is in it and nothing stands between, from the first picture on.
##   godot --headless --fixed-fps 60 --path game -s res://tests/ups_view.gd -- --nosave [--json ABS.json]

const WATCHED := 24               # pictures looked at after he is up

var main: Node
var rows: Array = []
var far_said: Variant = null


func _initialize() -> void:
	_run.call_deferred()


func _f(n: int) -> void:
	for i in n:
		await process_frame


func _chest() -> Vector3:
	var an: RiderAnimator = main.session.anim
	return an.global_transform * an.skel.get_bone_global_pose(an.rig.idx[RiderRig.CHEST]).origin


func _run() -> void:
	await process_frame
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 4000:
		if main.mode == "title":
			break
		await process_frame
	main.coach.known = {}
	main.go("practice")
	await _f(10)
	main.session.happened.connect(func(e: Dictionary) -> void:
		if e.e == "respawn":
			far_said = e.get("far"))
	var wq := WorldQuery.new((main as Node3D).get_world_3d())
	for sp: Dictionary in main.stage.meta.get("spawns", []):
		for turn: float in [0.0, 0.55]:
			var d := Vector3(sp.dir[0], 0.0, sp.dir[2]).rotated(Vector3.UP, turn).normalized()
			main.session.place_at({"pos": sp.pos, "dir": [d.x, 0.0, d.z], "speed": 5.0})
			main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
			await _f(60 if turn == 0.0 else 40)
			var s: Session = main.session
			if s.sim.state != SkaterSim.S.BAIL:
				main.test_bail()
			far_said = null
			var lay := _chest()
			var dark := 0.0
			for i in 60 * 7:
				await process_frame
				dark = maxf(dark, main.cut.darkness())
				if s.sim.state != SkaterSim.S.BAIL:
					break
				lay = _chest()
			var up: bool = s.sim.state != SkaterSim.S.BAIL
			# (the tick has put him there, the picture is yet to be drawn)
			await process_frame
			var gap := _chest().distance_to(lay)
			var flat := Vector2(_chest().x - lay.x, _chest().z - lay.z).length()
			var bad: Array = []
			for i in WATCHED:
				var cam: FilmerCam = s.cam
				var c := _chest()
				var p: Vector3 = cam.global_transform.affine_inverse() * c
				var hh := tan(deg_to_rad(cam.fov) * 0.5)
				var u := Vector2(p.x / maxf(-p.z, 0.01) / (hh * 16.0 / 9.0), p.y / maxf(-p.z, 0.01) / hh)
				var what := ""
				if p.z > -0.5 or absf(u.x) > 0.7 or absf(u.y) > 0.9:
					what = "not in it"
				elif wq.ray(cam.global_position, c):
					what = "hidden"
				if what != "":
					bad.append([i, what, snappedf(u.x, 0.01), snappedf(u.y, 0.01)])
				dark = maxf(dark, main.cut.darkness())
				await process_frame
			rows.append({"start": sp.id, "turn": turn, "far": far_said, "m": snappedf(gap, 0.01), "flat": snappedf(flat, 0.01), "dark": dark, "unseen": bad, "up": up})
			print(JSON.stringify(rows[-1]))
	var out := {"falls": rows.size(), "up": rows.filter(func(r): return r.up).size(), "went_dark": rows.filter(func(r): return float(r.dark) > 0.0).size(), "unseen": rows.filter(func(r): return not (r.unseen as Array).is_empty()).size(),
		"far": rows.filter(func(r): return r.far == true).size(), "metres_most": rows.map(func(r): return r.m).max(), "flat_most": rows.map(func(r): return r.flat).max(), "rows": rows}
	print("falls %d, up %d, dark %d, not seen %d, far %d, most %.2f m, level %.2f m" % [out.falls, out.up, out.went_dark, out.unseen, out.far, out.metres_most, out.flat_most])
	var a := OS.get_cmdline_user_args()
	if a.find("--json") >= 0:
		var fa := FileAccess.open(a[a.find("--json") + 1], FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()
	quit(0)
