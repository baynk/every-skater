extends SceneTree
## Many starts of t05's falls (t26_sweep.gd):   -- NAME[,NAME] N SEED [--json FILE]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	root.add_child(st)
	await st.build()
	var s := Session.new()
	root.add_child(s)
	s.setup(st, Hero.build())
	var w: RefCounted = (load("res://tests/t26_sweep.gd") as GDScript).new()
	var rows: Array = []
	for name: String in a[0].split(","):
		for k in int(a[1]):
			var r: Dictionary = await w.fall(self, s, name, k, a[2])
			r.name = "%s %d%s" % [name, k, "g" if k % 2 == 1 else ""]
			rows.append(r)
	print("%d falls, up %d; joints apart over .035 m: %d, over .02: %d; turned over 22 degrees in a picture: %d, over 18: %d; put back %d times in %d falls" % [rows.size(), rows.filter(func(x): return x.rose).size(),
		rows.filter(func(x): return x.gap > 0.035).size(), rows.filter(func(x): return x.gap > 0.02).size(), rows.filter(func(x): return x.turn > 22.0).size(), rows.filter(func(x): return x.turn > 18.0).size(),
		rows.reduce(func(m, x): return m + x.put_back, 0), rows.filter(func(x): return x.put_back > 0).size()])
	var why := {}
	for r: Dictionary in rows:
		if not r.rose:
			why[r.name.get_slice(" ", 0) + " " + r.stays] = why.get(r.name.get_slice(" ", 0) + " " + r.stays, 0) + 1
	print("  did not get up: ", why)
	rows.sort_custom(func(x, y): return x.gap > y.gap)
	for r: Dictionary in rows.slice(0, 12):
		print("  apart %.3f  %-10s part %d at %.3f s   put back %d" % [r.gap, r.name, r.part, r.at, r.put_back])
	rows.sort_custom(func(x, y): return x.turn > y.turn)
	for r: Dictionary in rows.slice(0, 12):
		print("  turn %.1f  %-10s %s at %.3f s of the getting up" % [r.turn, r.name, r.bone, r.rise_at])
	var j := a.find("--json")
	if j >= 0:
		FileAccess.open(a[j + 1], FileAccess.WRITE).store_string(JSON.stringify(rows))
	quit(0)
