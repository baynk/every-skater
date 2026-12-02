extends SceneTree
## Does the sign keep its word? A run that was played is played again with the whole screen; while the sign at an edge says "now", every tenth of a second the keys it asks for are pressed in a copy of the simulation
## (at once, or 0.15 / 0.3 s later, as people do; held 0.12 or 0.2 s), and what came of it is written, with what there is to know of the moment.
##   godot --headless --fixed-fps 60 --path game -s res://tests/promise.gd -- --nosave --of ABS.json --out ABS_out.json [--every 6] [--secs 1e9]
## (The fresh player of round 6: "the game says now, I do what it says, and it is a miss".)

const Prompts := preload("res://src/ui/prompts.gd")
const Recipes := preload("res://src/ui/recipes.gd")
const Aim := preload("res://src/game/aim_help.gd")

var main: Node
var rows: Array = []
var usec := 0
var sims := 0
var looker: RefCounted = (load("res://src/ui/ahead.gd") as GDScript).new()
var stood := 0.0
var ahead_usec := 0
var aheads := 0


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
	if opt("grinds", "") != "":
		main.hud.prompts.kept = {"n": 1}
	main.play_tape(opt("of", ""))
	main.tape_wait = 0.0
	var every := int(opt("every", "6"))
	var n := 0
	while not main.session.score.over and n < 60 * 1300 and main.session.play_i < main.session.playing.size() - 2:
		n += 1
		await process_frame
		var hud: Hud = main.hud
		var sim: SkaterSim = main.session.sim
		if sim.time > float(opt("secs", "1000000")):
			break
		stood += 1.0 / 60.0 if hud.sign.word == "now" and sim.state == SkaterSim.S.RIDE else 0.0
		if n % every != 0 or sim.state != SkaterSim.S.RIDE or hud.sign.word != "now" or sim.loading or sim.pop_wait >= 0.0:
			continue
		rows.append(_try(sim, hud))
	var f := FileAccess.open(opt("out", ""), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	print("promise: now stood %.2f s; " % stood + "%d moments; %d simulations, %.2f ms each" % [rows.size(), sims, usec / 1000.0 / maxi(sims, 1)] + ", a look ahead %.2f ms" % (ahead_usec / 1000.0 / maxi(aheads, 1)))
	quit(0)


func _try(sim: SkaterSim, hud: Hud) -> Dictionary:
	var say: Dictionary = hud.prompts.say
	var poly := int(say.get("poly", -1))
	var side := int(say.get("side", 1))
	var id := String(say.get("id", ""))
	var e: Dictionary = Prompts.of(sim, poly, side) if poly >= 0 else {}
	var rel := Vector3(sim.pos.x - (e.at as Vector3).x, 0.0, sim.pos.z - (e.at as Vector3).z) if not e.is_empty() else Vector3.ZERO
	var keys: Array = Recipes.stick(id, side) if id in Recipes.GRINDS else []
	var r := {"t": sim.time, "id": id, "poly": poly, "takes": hud.prompts.takes, "age": hud.prompts._takes_t, "v": Vector2(sim.vel.x, sim.vel.z).length(), "beside": rel.length(), "h": (e.at as Vector3).y - sim.pos.y if not e.is_empty() else 0.0,
		"closing": -sim.vel.dot(rel.normalized()) if rel.length() > 0.02 else 0.0, "up": sim.up.y, "manual": sim.manual, "since_land": sim.since_land, "rubs": hud.rubs_t, "stumble": sim.stumble_t, "x": sim._in.x if sim._in != null else 0.0, "y": sim._in.y if sim._in != null else 0.0,
		"pos": [sim.pos.x, sim.pos.y, sim.pos.z], "res": {}}
	var here := sim.save()
	# (what a look ahead costs a picture: the dearest of its pieces)
	var t2 := Time.get_ticks_usec()
	looker.call("begin", sim)
	var most := float(Time.get_ticks_usec() - t2)
	r["piece_begin"] = most / 1000.0
	while looker.call("busy"):
		t2 = Time.get_ticks_usec()
		looker.call("step")
		most = maxf(most, float(Time.get_ticks_usec() - t2))
	r["piece_most"] = most / 1000.0
	for secs in [0.0, 0.1, 0.2, 0.3]:
		var t1 := Time.get_ticks_usec()
		r["ahead_%.1f" % secs] = _ahead(sim, here, secs, poly)
		ahead_usec += Time.get_ticks_usec() - t1
		aheads += 1
	for late in [0.0, 0.15, 0.3]:
		for hold_ in [0.12, 0.2]:
			var t0 := Time.get_ticks_usec()
			r.res["%.2f/%.2f" % [late, hold_]] = _sim(sim, here, keys, late, hold_)
			usec += Time.get_ticks_usec() - t0
			sims += 1
	return r


## Would a jump take it, so many seconds from now, if he rolls on as he does (the stick as it is)?
func _ahead(sim: SkaterSim, here: Variant, secs: float, poly: int) -> int:
	var s := SkaterSim.new()
	s.setup(sim.wq, sim.edges)
	s.water = sim.water
	s.restore(here)
	s.events.clear()
	var inp := SimInput.new()
	if sim._in != null:
		inp.copy_from(sim._in)
	inp.pop = false
	inp.lock = false
	for t in int(round(secs * 120.0)):
		s.tick(inp, 1.0 / 120.0)
		s.events.clear()
		if s.state != SkaterSim.S.RIDE or s.stumble_t > 0.0:
			return 0
	var a := Aim.new()
	a.setup(s)
	var q: Dictionary = a.would_take()
	return 0 if q.is_empty() else (1 if int(q.poly) == poly else 2)


func _sim(sim: SkaterSim, here: Variant, keys: Array, late: float, hold_: float) -> Array:
	var s := SkaterSim.new()
	s.setup(sim.wq, sim.edges)
	s.water = sim.water
	s.restore(here)
	s.events.clear()
	var aim := Aim.new()
	aim.setup(s)
	var out := []
	var x0: float = sim._in.x if sim._in != null else 0.0
	var y0: float = sim._in.y if sim._in != null else 0.0
	for t in 300:
		var inp := SimInput.new()
		var secs := t / 120.0
		if secs < late:
			inp.x = x0
			inp.y = y0
		else:
			inp.pop = secs < late + hold_
			inp.lock = true
			for k: String in keys:
				match k:
					"fwd": inp.y = 1.0
					"back": inp.y = -1.0
					"left": inp.x = -1.0
					"right": inp.x = 1.0
		aim.hands(inp, false)
		s.tick(inp, 1.0 / 120.0)
		for e in s.events:
			if e.e in ["lock", "bail", "land", "brush", "bump", "missed", "pop", "roll_off", "clip", "aim", "stumble", "no_pop", "wall"]:
				out.append([snappedf(secs, 0.01), e.e, str(e.get("type", e.get("why", e.get("kind", "")))), e.get("poly", -1)])
		s.events.clear()
		if out.any(func(q): return q[1] in ["lock", "bail", "wall"] or q[1] == "land" and q[0] > late):
			break
	return out
