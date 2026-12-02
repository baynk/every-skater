extends SceneTree
## The first grind of somebody who has never played, from the start he is given (main.NEARER) on the real level: he jumps as the first lesson says,
## and then does what the lesson of the edge says, at whatever moment he has read it. Three hands: leans a fifth of a second before he lets go,
## taps the lean as he lets go, does not lean at all. How often, on what, and how many seconds after the run began?
##   godot --headless --fixed-fps 60 --path game -s res://tests/first_grind.gd -- [--by -0.54,-0.60] [--jumps half,whole] [--json ABS]

const DT := 1.0 / 120.0
const START := Vector3(-33.9863, 5.0, -36.9593)
## the first lesson stands from 0.3 s on, is read for 1.5 s, and Space is held for 0.45 s
const JUMP := [1.8, 2.25]
## the lesson of the edge is there to be read from 2.95 s on; he begins so long after the run began
const FROM := 3.5
const TO := 7.0
const HANDS := {"leans 0.2 s before": [0.25, 0.60], "taps it as he lets go": [0.40, 0.55], "does not lean": [9.0, 9.0]}
## Space down, L, Space up (seconds from when he begins), L is kept for 1.6 s; three jumps
const JUMPS := {"half": [0.0, 0.20, 0.45], "a tap": [0.0, 0.05, 0.15], "whole": [0.0, 0.40, 0.80]}


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var lv := Level.new()
	lv.auto_load = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var names: Dictionary = {}
	for k: String in lv.meta.groups:
		names[int(k)] = lv.meta.groups[k].name
	var out := {}
	for by: String in _arg("--by", "-0.54,-0.60").split(","):
		for h: String in HANDS:
			for j: String in _arg("--jumps", ",".join(PackedStringArray(JUMPS.keys()))).split(","):
				var got := 0
				var n := 0
				var times: Array = []
				var on := {}
				var t0 := FROM
				while t0 <= TO + 0.001:
					var r := attempt(sim, START + Vector3(0, 0, float(by)), t0, HANDS[h], JUMPS[j])
					n += 1
					if r.t > 0.0:
						got += 1
						times.append(r.t)
						var w := String(names.get(int(r.group), r.group))
						on[w] = int(on.get(w, 0)) + 1
					t0 += 0.1
				times.sort()
				out["%s, %s, %s" % [by, h, j]] = [got, n, times, on]
				print("z %s  %-24s %-6s %2d of %d  first %s  middle %s  %s" % [by, h, j, got, n, "%.1f s" % times[0] if got > 0 else "-", "%.1f s" % times[got / 2] if got > 0 else "-", str(on)])
	if _arg("--json", "") != "":
		var fa := FileAccess.open(_arg("--json", ""), FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()
	quit(0)


## One try: the first jump, and then this hand with this jump, begun t0 seconds after the run. When, and on what, or t -1.
static func attempt(sim: SkaterSim, p: Vector3, t0: float, lean: Array, jump: Array) -> Dictionary:
	sim.reset(p, Vector3(1, 0, 0), 4.6, 3)
	var inp := SimInput.new()
	for i in int((t0 + 3.0) / DT):
		var t := i * DT
		var u := t - t0
		inp.clear()
		inp.pop = t >= JUMP[0] and t < JUMP[1] or u >= float(jump[0]) and u < float(jump[2])
		inp.lock = u >= float(jump[1]) and u < float(jump[1]) + 1.6
		# (a lean begins and ends with the pop: so long before and after it as it says)
		inp.x = -1.0 if u >= float(jump[2]) - (0.45 - float(lean[0])) and u < float(jump[2]) + (float(lean[1]) - 0.45) else 0.0
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "lock" and e.get("kind", "") != "coping":
				sim.events.clear()
				return {"t": t, "group": int(e.get("group", 0))}
		sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			break
	return {"t": -1.0, "group": 0}
