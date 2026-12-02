extends SceneTree
## The line at an edge and its sign in a run that was played: every time the line came, for how long, what the sign said of it (and for how long nothing), why nothing, and whether a jump would have taken the edge at any time of it.
## (The eighth fresh person: "about 17 of 47 prompts had no sign at all; then I did not know which edge was meant".)
##   godot --headless --fixed-fps 60 --path game -s res://tests/edge_log.gd -- --nosave --of ABS.json [--secs 130] [--show 1]

var main: Node
var eps: Array = []
var cur := {}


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
	main.play_tape(opt("of", ""))
	main.tape_wait = 0.0
	var hud: Control = main.hud
	var n := 0
	while not main.session.score.over and n < 60 * 1300 and main.session.play_i < main.session.playing.size() - 2:
		n += 1
		await process_frame
		_look(hud, n / 60.0)
		if n / 60.0 > float(opt("secs", "100000")):
			break
	_end()
	_say()
	quit(0)


func _look(hud: Control, t: float) -> void:
	var p: Variant = hud.prompts
	var sim: SkaterSim = main.session.sim
	var pc: Control = hud._pieces["prompt"] if hud._pieces.has("prompt") else null
	var there: bool = pc != null and pc.visible and pc.modulate.a > 0.4 and p.say.has("parts") and not p.say.is_empty() and p.say.get("parts", [])[0] is Dictionary
	var key := "%d/%d/%s" % [int(p.say.get("poly", -1)), int(p.say.get("hand", 0)), str(p.say.get("id", ""))] if there else ""
	if key == "":
		_end()
		return
	if cur.is_empty() or cur.key != key:
		_end()
		cur = {"key": key, "t": t, "dur": 0.0, "words": {}, "none": 0.0, "why": {}, "takes": 0.0, "v": Vector2(sim.vel.x, sim.vel.z).length(), "bail": false, "state": ""}
	cur.dur += 1.0 / 60.0
	var w: String = hud.sign.word
	if w == "":
		cur.none += 1.0 / 60.0
		var said: String = hud.why_not.said if hud.why_not.said != "" else ("takes" if p.takes else "-")
		cur.why[said] = float(cur.why.get(said, 0.0)) + 1.0 / 60.0
	else:
		cur.words[w] = float(cur.words.get(w, 0.0)) + 1.0 / 60.0
	if p.takes:
		cur.takes += 1.0 / 60.0


func _end() -> void:
	if not cur.is_empty() and cur.dur > 0.15:
		eps.append(cur)
	cur = {}


func _say() -> void:
	var none := eps.filter(func(e): return e.words.is_empty())
	var ever := eps.filter(func(e): return e.takes > 0.0)
	print("edges: the line came %d times; never a sign in %d of them (%.0f %%); would be taken at some time in %d; a line stood %.2f s in the middle" % [eps.size(), none.size(), 100.0 * none.size() / maxf(1.0, eps.size()), ever.size(), _mid(eps.map(func(e): return e.dur))])
	var whys := {}
	for e: Dictionary in none:
		var top := ""
		for k: String in e.why:
			if top == "" or float(e.why[k]) > float(e.why[top]):
				top = k
		whys[top] = int(whys.get(top, 0)) + 1
	print("edges: of these without a sign: %s; their line stood %.2f s in the middle" % [str(whys), _mid(none.map(func(e): return e.dur))])
	if opt("show", "0") == "1":
		for e: Dictionary in eps:
			print("  %.1f s: %s for %.2f s, %.1f m/s; sign %s; none %.2f s %s; takes %.2f s" % [e.t, e.key, e.dur, e.v, _r(e.words), e.none, _r(e.why), e.takes])


func _r(d: Dictionary) -> String:
	var o := []
	for k: String in d:
		o.append("%s %.2f" % [k, d[k]])
	return "{" + ", ".join(o) + "}"


func _mid(a: Array) -> float:
	a.sort()
	return a[a.size() / 2] if not a.is_empty() else 0.0
