extends SceneTree
## Where an edge of the level stops being one: places along it, and past its ends (as far as a board reaches), where the ground beside it comes up all at once, high enough
## to be in the way of a truck that hangs beside the edge in a slide (its wheels are 85 mm below the edge). A board that slides along there has to be up there from one
## picture to the next.
##
##   nice -n 15 godot --headless --path work/snap/NAME -s $PWD/tools/measure/edges_outside.gd -- [/path/out.txt] < /dev/null
##
## A line for each: edge, where along it (m from its first point), which way that is uphill, the ground outside before and after it (mm under the top of the edge).

const LIE := preload("res://src/anim/board_lie.gd")
const STEP := 0.04
const HANG := 0.085              # m: so far under the edge the wheels of a board are that lies on it
const RISE := 0.045              # m in STEP: more than a wheel rolls over
const OUT := [0.10, 0.22]


func _initialize() -> void:
	_run()


func _run() -> void:
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var wq := WorldQuery.new(root.world_3d)
	var txt := "where a truck that hangs beside an edge is in the way of a step in the ground there (tools/measure/edges_outside.gd)\n"
	txt += "edge, length, where along it and towards which end it is in the way, the ground beside it before > after (mm under the edge), how far out\n\n"
	var n := 0
	var bad := {}
	for P: EdgeSet.Poly in lv.edges.polys:
		if P.length < 0.6:
			continue
		n += 1
		for o: float in OUT:
			var was := NAN
			var over := 0.0 if P.closed else 0.34
			var x := 0.02 - over
			while x <= P.length - 0.02 + over:
				var p := LIE.line_at(P, x)
				var out := P.out_at(clampf(x, 0.0, P.length))
				if out == Vector3.ZERO:
					break
				var at := p + out * o
				var h := -9.0
				if wq.ray(at + Vector3(0, 0.30, 0), at - Vector3(0, 0.40, 0)):
					h = wq.hit_pos.y - p.y
				if not is_nan(was) and absf(h - was) > RISE and maxf(h, was) > -HANG and maxf(h, was) < 0.28:
					var key := "%d %d" % [P.id, roundi(x / 0.12)]
					var up := h > was
					# (past an end only what is in the way of who comes from the edge)
					if not bad.has(key) and not (x < 0.0 and up) and not (x > P.length and not up):
						bad[key] = "%4d %-26s %-7s %5.2f m   at %5.2f towards %s   %5.0f > %5.0f mm   %.2f m out   %s" % [P.id, P.name, P.kind, P.length, x, "its end  " if up else "its start", minf(h, was) * 1000.0, maxf(h, was) * 1000.0, o, "PAST ITS END" if x < 0.0 or x > P.length else ""]
				was = h
				x += STEP
	for k: String in bad:
		txt += bad[k] + "\n"
	txt += "\n%d places on %d edges looked at\n" % [bad.size(), n]
	print(txt)
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		var f := FileAccess.open(a[0], FileAccess.WRITE)
		f.store_string(txt)
	quit()
