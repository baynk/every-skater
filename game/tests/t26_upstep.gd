extends SceneTree
## How far an ankle, a knee and the hips go from one picture (of 20 a second) to the next while he comes up: the largest of each, and at which time.
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_upstep.gd
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	var Lab: GDScript = load("res://tests/t26_lab.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	var lab: Dictionary = await Lab.open(holder)
	var all_a := []
	var all_k := []
	var all_h := []
	for c: Dictionary in Lab.cases():
		if not c.name in ["flat 6 nose", "flat 8 crooked", "flat 8 manual", "flat 6 sideways", "ledge 7.0", "kerb 6.0", "drop 1.5 at 7", "stairs 5.0", "rail 8 left", "flat 4 flip"]:
			continue
		for at: float in [0.3, 0.8, 1.2]:
			var rec: Dictionary = await Lab.stage(lab, c, self, 9.0, at, 80)
			if rec.frames.is_empty() or rec.after.size() < 66:
				continue
			var ch: bool = rec.note.get("chain", false)
			var t0: float = rec.after[0].t
			var best := [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]
			for i in range(3, 69):
				if i >= rec.after.size():
					break
				var a: Dictionary = rec.after[i - 3]
				var b: Dictionary = rec.after[i]
				# (against the hips' own way over the ground is not taken off: what one sees)
				for k in [[0, RiderRig.LF], [0, RiderRig.RF], [1, RiderRig.LLL], [1, RiderRig.RLL], [2, RiderRig.HIPS]]:
					var d := (b.p[k[1]] as Vector3).distance_to(a.p[k[1]])
					if d > best[k[0]][0]:
						best[k[0]] = [d, float(b.t) - t0]
			if ch:
				all_a.append(best[0][0])
				all_k.append(best[1][0])
				all_h.append(best[2][0])
			print("%-18s at %.1f %s ankle %.2f at %.2f  knee %.2f at %.2f  hips %.2f at %.2f" % [c.name, at, "chain" if ch else "  -  ", best[0][0], best[0][1], best[1][0], best[1][1], best[2][0], best[2][1]])
	for x: Array in [all_a, all_k, all_h]:
		x.sort()
	print("n %d  ankle mid %.3f most %.3f | knee mid %.3f most %.3f | hips mid %.3f most %.3f" % [all_a.size(), all_a[all_a.size() / 2], all_a[-1], all_k[all_k.size() / 2], all_k[-1], all_h[all_h.size() / 2], all_h[-1]])
	quit(0)
