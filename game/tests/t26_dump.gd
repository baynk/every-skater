extends SceneTree
## All the falls of the lab, measured, as JSON and as a table.
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_dump.gd -- --out ABS.json [--only WORD[,WORD]] [--from I] [--to I] [--pop SECS] [--trace]

func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var L: GDScript = load("res://tests/t26_lab.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	var lab: Dictionary = await L.open(holder)
	var out: Array = []
	var only := _arg("--only", "")
	var lo := int(_arg("--from", "0"))
	var hi := int(_arg("--to", "999"))
	var pop := float(_arg("--pop", "-1"))
	for c: Dictionary in L.cases():
		if int(c.id) < lo or int(c.id) > hi:
			continue
		if FileAccess.file_exists(OS.get_environment("T26_STOP")):
			break                    # (put a file there and it ends by itself, with what it has)
		if only != "":
			var hit := false
			for w in only.split(","):
				hit = hit or String(c.name).contains(w)
			if not hit:
				continue
		var rec: Dictionary = await L.stage(lab, c, self, 9.0, pop)
		var m: Dictionary = L.measure(rec, lab.session.sim.wq)
		out.append(m)
		print(line(m))
		if "--trace" in OS.get_cmdline_user_args() and m.fell:
			_trace(rec, m)
		if out.size() % 6 == 0:
			_save(out)
	_save(out)
	quit(0)


func _save(out: Array) -> void:
	var js := _arg("--out", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()


static func line(m: Dictionary) -> String:
	if not m.fell:
		return "%-20s did not fall" % m.name
	return "%-20s %-26s v %.1f dist %.2f spun %4.0f over %.2f rest %.2f rise %.2f lie %.2f down %.2f | flag %.2f up %.2f | knee %.0f snap %.0f%s twitch %.1f%s gap %.3f deep %.3f%s@%.2f (%d) rise %.3f%s | start p %.3f%s v %.1f%s q %.0f | sit %.2f stand %.2f quick %.0f | back %.2f sim %.2f | board %.2f shoe %.2f parked %s | hand %s trunk %s hard %s head %.1f reach %.2f | slam %.2f late %s board late %s" % [m.name, m.why, m.v0, m.dist, m.spun, m.over, m.rest_t, m.rise_t, m.lie, m.down_t, m.flag, m.flag_up, m.knee, m.snap, m.snap_who, m.twitch, m.get("twitch_who", ""), m.gap, m.deep, m.deep_who, m.get("deep_t", 0.0), m.deep_n, m.deep_rise, m.deep_rise_who, m.get("start_p", -1.0), m.get("start_who", ""), m.get("start_v", -1.0), m.get("start_v_who", ""), m.get("start_q", -1.0), m.get("sit", -1.0), m.get("stand", -1.0), m.get("rise_quick", -1.0), m.get("back", -1.0), m.get("sim_off", -1.0), m.board_dist, m.board_shoe, m.parked, m.first.get("hand", []), m.first.get("trunk", []), m.first.get("hard", []), m.head_v, m.get("reach", -1.0), m.slam_t, ("%.3f" % m.slam_late) if m.has("slam_late") else "-", ("%.3f" % m.board_late) if m.has("board_late") else "-"]


func _trace(rec: Dictionary, m: Dictionary) -> void:
	var t0: float = rec.note.bail.t
	for i in range(0, rec.frames.size(), 6):
		var f: Dictionary = rec.frames[i]
		var p: PackedVector3Array = f.p
		print("   %.2f hips (%.2f %.2f %.2f) chest %.2f head %.2f LH %.2f RH %.2f LF %.2f RF %.2f | v %.2f w %.1f %s" % [f.t - t0, p[RiderRig.HIPS].x - (rec.frames[0].p[RiderRig.HIPS] as Vector3).x, p[RiderRig.HIPS].y, p[RiderRig.HIPS].z - (rec.frames[0].p[RiderRig.HIPS] as Vector3).z, p[RiderRig.UCHEST].y, p[22].y, p[RiderRig.LH].y, p[RiderRig.RH].y, p[RiderRig.LF].y, p[RiderRig.RF].y, (f.v[0] as Vector3).length(), (f.v[3] as Vector3).length(), "rising" if f.rising else ""])
	for s: Array in m.sounds:
		print("   sound ", s)
	for s: Array in m.slams:
		print("   slam ", s)
