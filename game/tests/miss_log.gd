extends SceneTree
## In a run that was played: every jump with L down where an edge was near, what came of it, and what was said (the sim's "missed", or the sign's knowledge at the jump). The last critic: "L hides the failure, often with no word why".
##   godot --headless --fixed-fps 60 --path game -s res://tests/miss_log.gd -- --nosave --of ABS.json [--show 1]

var main: Node
var cur := {}
var all: Array = []


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 20000:
		if main.mode == "title":
			break
		await process_frame
	main.scores.runs = 1
	main.play_tape(opt("of", ""))
	main.tape_wait = 0.0
	var n := 0
	main.session.happened.connect(_ev)
	while not main.session.score.over and n < 60 * 1300 and main.session.play_i < main.session.playing.size() - 2:
		n += 1
		await process_frame
		# (what is said of it comes as he lands, or a moment after)
		for c: Dictionary in all.slice(-1) if not all.is_empty() else []:
			if main.session.sim.time - float(c.get("end", 0.0)) < 0.6 and not main.hud.tell.is_empty() and not c.has("told"):
				c["told"] = main.hud.tell.text
	var near := all.filter(func(x): return x.get("near", false))
	var locked := all.filter(func(x): return x.got == "lock")
	var told := all.filter(func(x): return x.got != "lock" and x.has("told"))
	print("jumps with L down %d (near an edge by the screen %d): on an edge %d, not %d; of these with a word %d, without %d" % [all.size(), near.size(), locked.size(), all.size() - locked.size(), told.size(), all.size() - locked.size() - told.size()])
	if opt("show", "0") == "1":
		for x: Dictionary in all:
			if x.got != "lock":
				print("  %.1f s: %s%s; %s; the simulation: %s" % [x.t, x.got, "" if x.get("near", false) else " (no edge by the screen)", x.get("told", "nothing said"), x.get("sim", "-")])
	quit(0)


func _ev(e: Dictionary) -> void:
	var t: float = main.session.sim.time
	if e.e == "air" and e.get("kind", "") == "pop":
		if not cur.is_empty():
			all.append(cur)
		cur = {}
		if main.session.inp.lock:
			cur = {"t": t, "got": "land", "held": true, "near": main.hud.prompts.at_edge_t < 1.6 and not main.hud.prompts._seen.is_empty()}
	elif e.e == "lock" and not cur.is_empty():
		cur.got = "lock"
	elif e.e in ["bail", "wall"] and not cur.is_empty():
		cur.got = e.e
	elif e.e == "land" and not cur.is_empty() and t - float(cur.t) < 2.0:
		cur["end"] = t
		all.append(cur)
		cur = {}
	elif e.e == "missed" and not all.is_empty():
		all[-1]["sim"] = String(e.get("why", ""))
