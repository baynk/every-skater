extends SceneTree
## What the lesson of the edge has to say: the first edge of the first run (the Guide Wall, beside which the first start leads 1.1 m away), with
## hands that begin nobody knows. For every way of doing it, from every distance beside it and begun so far before it: was the edge taken, and for
## how long does he who then does nothing stay on it?
##   godot --headless --fixed-fps 60 --path game -s res://tests/edge_lesson.gd -- [--json ABS]

const DT := 1.0 / 120.0
## name: [steer from, steer to, POP down, LOCK down, POP up (seconds from the beginning)], steer is to the wall
const HANDS := {
	"nothing but POP, LOCK": [0.0, 0.0, 0.0, 0.25, 0.45],
	"leaned to it, tapped at the pop": [0.40, 0.55, 0.0, 0.25, 0.45],
	"leaned to it, held on": [0.40, 9.0, 0.0, 0.25, 0.45],
	"leaned to it 0.2 s before the pop": [0.25, 0.60, 0.0, 0.25, 0.45],
	"leaned to it as he leaves the ground": [0.47, 0.75, 0.0, 0.25, 0.45],
	"leaned to it in the air": [0.60, 0.95, 0.0, 0.25, 0.45],
	"steered to it for 0.25 s first": [0.0, 0.25, 0.25, 0.50, 0.70],
	"steered to it for 0.40 s first": [0.0, 0.40, 0.40, 0.65, 0.85],
	"steered for 0.25 s while crouching": [0.0, 0.25, 0.05, 0.35, 0.55],
	"steered for 0.40 s while crouching": [0.0, 0.40, 0.05, 0.35, 0.55],
	"steered until the pop, let go with it": [0.0, 0.60, 0.15, 0.40, 0.60],
	"steered, and held on": [0.0, 9.0, 0.15, 0.40, 0.60],
}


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
	var out := {}
	# (metres beside the Guide Wall's near edge, which begins at x -7.7 at z -38.1; and how far before its beginning he starts to do it)
	for what: Array in [["the Guide Wall", Vector3(0, 5.0, -38.1), 1.0, -7.7, 9.0], ["the Gauge Rail", Vector3(0, 5.0, -43.5), 1.0, -24.94, -17.1]]:
		for h: String in HANDS:
			var row: Array = []
			for beside: float in [0.1, 0.3, 0.5, 0.6, 0.7, 0.8, 0.9, 1.14]:
				var got := 0
				var n := 0
				var stay := 0.0
				var whys := {}
				for before: float in [4.5, 3.5, 2.5, 1.5, 0.5]:
					for sp: float in [4.2, 5.0]:
						var r := _try(sim, Vector3(float(what[3]) - before, 5.05, what[1].z + beside), sp, HANDS[h])
						n += 1
						got += int(r.lock)
						stay += r.stay
						if not r.lock:
							whys[r.why] = int(whys.get(r.why, 0)) + 1
				row.append([beside, got, n, stay / maxf(1.0, got), whys])
			out["%s, %s" % [what[0], h]] = row
			print("%-16s %-40s %s" % [what[0], h, "  ".join(row.map(func(x): return "%.2f m: %2d of %d (%.1f s)" % [x[0], x[1], x[2], x[3]]))])
			if what[0] == "the Guide Wall":
				print("     at 0.90 m: %s" % str(row[6][4]))
	if _arg("--json", "") != "":
		var fa := FileAccess.open(_arg("--json", ""), FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()
	quit(0)


func _try(sim: SkaterSim, p: Vector3, sp: float, h: Array) -> Dictionary:
	sim.reset(p, Vector3(1, 0, 0), sp, 3)
	var inp := SimInput.new()
	var r := {"lock": false, "stay": 0.0, "why": "nothing"}
	for i in int(6.0 / DT):
		var t := i * DT
		inp.clear()
		inp.x = -1.0 if t >= float(h[0]) and t < float(h[1]) else 0.0
		inp.pop = t >= float(h[2]) and t < float(h[4])
		inp.lock = t >= float(h[3]) and t < float(h[3]) + 1.6
		sim.tick(inp, DT)
		for e in sim.events:
			match e.e:
				"lock":
					if e.kind != "kerb":
						r.lock = true
				"missed":
					r.why = e.why
				"bail", "stumble":
					if not r.lock:
						r.why = "%s %s" % [e.e, e.get("why", "")]
				"land":
					if not r.lock and r.why == "nothing":
						r.why = "landed"
		sim.events.clear()
		if sim.state == SkaterSim.S.GRIND:
			r.stay += DT
		elif r.lock or sim.state == SkaterSim.S.BAIL or t > 2.6:
			break
	return r
