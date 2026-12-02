extends SceneTree
## Falls in the real game, from the first screen on, keys as a hand presses them (main's question of Nov 27: "does a key held or pressed turn the hop-on
## into a cut?"): run mode, HUD on, the real place. PUSH is held down all the time, also through the falls; A and D now and then; and, with --pops 1,
## Space as somebody presses it who is about to jump, whatever he is doing. He goes until he falls; every time he rolls again: was it a cut, after how
## long, why, and which keys were pressed in the time between.
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_flow.gd -- --nosave [--pops 0|1] [--runs 3] [--json ABS.json]

var main: Node
var drive: Node
var rows: Array = []
var down := {}
var pressed := {}
var fell := {}
var rng := RandomNumberGenerator.new()


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


func _f(n := 1) -> void:
	for i in n:
		await process_frame


func _tap(k: String) -> void:
	drive.send_key(k, true)
	await _f(4)
	drive.send_key(k, false)
	await _f(2)


func _until(mode: String, limit: int) -> bool:
	for i in limit:
		if main.drive_state().mode == mode:
			return true
		await process_frame
	return false


func _key(k: String, on: bool) -> void:
	if bool(down.get(k, false)) == on:
		return
	down[k] = on
	drive.send_key(k, on)
	if on:
		pressed[k] = int(pressed.get(k, 0)) + 1


func _run() -> void:
	await process_frame
	var pops := opt("pops", "0") == "1"
	rng.seed = 4711
	drive = root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	await _until("title", 2400)
	await _f(30)
	await _tap("enter")
	if await _until("howto", 60):
		await _f(20)
		await _tap("enter")
	await _until("run", 120)
	var s: Session = main.session
	s.happened.connect(func(e: Dictionary):
		if e.e == "bail":
			fell = {"t": s.sim.time, "why": e.why, "at": s.sim.pos}
			pressed = {}
		elif e.e == "respawn" and not fell.is_empty():
			var cut: bool = s.since_put < 0.02
			rows.append({"why": fell.why, "down": snappedf(s.sim.time - float(fell.t), 0.01), "cut": cut, "why_not": s.fall.why_not if cut else "", "rose": s.fall.rising or s.fall.walk != null, "keys": pressed.duplicate(), "at": [snappedf(fell.at.x, 0.1), snappedf(fell.at.y, 0.1), snappedf(fell.at.z, 0.1)], "up": s.fall.is_up(), "asked": s.sim.bail_t < 4.0})
			print("%-28s down %.2f %s %s keys %s at %s" % [fell.why, rows[-1].down, "cut" if cut else "goes on", rows[-1].why_not, rows[-1].keys, rows[-1].at])
			fell = {})
	var next := 0
	var turn := ""
	for k in int(opt("runs", "3")):
		_key("w", true)
		for i in 60 * 118:
			await process_frame
			if main.drive_state().mode != "run":
				break
			# (a hand: a little to one side now and then, for a third of a second to a second)
			if i >= next:
				if turn != "":
					_key(turn, false)
					turn = ""
					next = i + rng.randi_range(20, 150)
				else:
					turn = "a" if rng.randf() < 0.5 else "d"
					_key(turn, true)
					next = i + rng.randi_range(18, 60)
			if pops:
				# (he loads and jumps every two seconds or so, on the ground or not)
				var m := i % 126
				_key("space", m > 90 and m < 108)
				_key("j", m > 112 and m < 118)
		for key: String in down.keys():
			_key(key, false)
		if main.drive_state().mode != "run":
			await _f(200)
			await _tap("enter")
			if not await _until("run", 400):
				break
	var hops := rows.filter(func(r: Dictionary) -> bool: return not r.cut).size()
	var soon := rows.filter(func(r: Dictionary) -> bool: return r.cut and int(r.keys.get("space", 0)) > 0 and r.down < 4.0).size()
	print("=== %d falls, %d on foot to the board and on, %d cuts of which %d before he was up with Space pressed" % [rows.size(), hops, rows.size() - hops, soon])
	var f := FileAccess.open(opt("json", ""), FileAccess.WRITE) if opt("json", "") != "" else null
	if f:
		f.store_string(JSON.stringify(rows))
	quit(0)
