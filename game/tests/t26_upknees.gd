extends SceneTree
## How far apart his knees are (across, as his hips look) while he steps on to his board: the largest, and for how long more than 0.6 m, of each who gets up by the chain.
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_upknees.gd
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	var Lab: GDScript = load("res://tests/t26_lab.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	var lab: Dictionary = await Lab.open(holder)
	var most := []
	var long := []
	for c: Dictionary in Lab.cases():
		if not c.name in ["flat 6 nose", "flat 8 crooked", "flat 8 manual", "flat 6 sideways", "ledge 7.0", "kerb 6.0", "drop 1.5 at 7", "stairs 5.0", "rail 8 left", "flat 4 flip"]:
			continue
		for at: float in [0.3, 0.8, 1.2]:
			var rec: Dictionary = await Lab.stage(lab, c, self, 9.0, at, 80)
			if rec.after.size() < 66 or not rec.note.get("chain", false):
				continue
			var m := 0.0
			var n := 0
			for i in range(22, 66):
				var f: Dictionary = rec.after[i]
				var d: Vector3 = (f.p[RiderRig.LLL] as Vector3) - f.p[RiderRig.RLL]
				d.y = 0
				var s := d.length()
				m = maxf(m, s)
				n += int(s > 0.6)
			most.append(m)
			long.append(n)
			print("%-18s at %.1f  most %.2f  n %d" % [c.name, at, m, n])
	var total := 0
	for x: int in long:
		total += x
	most.sort()
	print("n %d  knees apart: middle %.2f most %.2f  pictures over 0.6 m %d" % [most.size(), most[most.size() / 2], most[-1], total])
	quit(0)
