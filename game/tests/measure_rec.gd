extends SceneTree
## Records what was drawn, picture by picture at 60 a second, for tools/measure/ours_all.py: every joint of the solved skeleton, the board, the
## simulation's state, the camera, and what stood on the screen; and everything that happened, with its time. It judges nothing.
##   godot --headless --fixed-fps 60 --path GAME -s ABS/game/tests/measure_rec.gd -- --out ABS_PREFIX --run ABS.json      a run on the real place, in the whole game (menus, HUD, filmer)
##   godot --headless --fixed-fps 60 --path GAME -s ABS/game/tests/measure_rec.gd -- --out ABS_PREFIX --lot a|b|c           scripted moves on a test lot (the shapes of measure_ours.gd), with its body, filmer and falls
## Writes PREFIX.bin (float32, little endian, a row a picture) and PREFIX.json ({cols, rows, events, meta}).

const JOINTS := [["hips", RiderRig.HIPS], ["neck", RiderRig.NECK], ["head", RiderRig.HEAD], ["lsh", RiderRig.LUA], ["rsh", RiderRig.RUA], ["lel", RiderRig.LLA], ["rel", RiderRig.RLA],
	["lha", RiderRig.LH], ["rha", RiderRig.RH], ["lhi", RiderRig.LUL], ["rhi", RiderRig.RUL], ["lkn", RiderRig.LLL], ["rkn", RiderRig.RLL], ["lan", RiderRig.LF], ["ran", RiderRig.RF], ["lto", RiderRig.LT], ["rto", RiderRig.RT]]
const PIECES := ["score", "clock", "number", "rows", "places", "paid", "paid_b", "out", "note", "meter", "fell", "tell", "coach", "keyline"]

var opt := {"out": "", "run": "", "lot": "", "seed": "1"}
var session: Session
var main: Node
var hud: Hud
var rows := PackedFloat32Array()
var n_rows := 0
var events: Array = []
var meta := {}
var play := 0
var rolling := false
var last_name := ""
var last_note := ""
var last_worth := -1
var last_shown := -1
var eye: Eye


class Eye:
	extends Node
	var f: Callable
	func _process(_dt: float) -> void:
		f.call()


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _cols() -> Array:
	var c: Array = ["t", "play", "st"]
	for n: String in ["up", "fwd", "vel", "pos", "board", "board_y", "board_z", "cam", "cam_x", "cam_y", "cam_z"]:
		for k: String in ["x", "y", "z"]:
			c.append(n + "." + k)
	c.append_array(["fov", "cuts", "since_cut", "falling", "push_t", "manual", "loading", "con0", "con1", "att0", "att1", "planted"])
	for j: Array in JOINTS:
		for k: String in ["x", "y", "z"]:
			c.append(j[0] + "." + k)
	for k: String in ["x", "y", "z"]:
		c.append("top." + k)
	for p: String in PIECES:
		c.append("h_" + p)
	c.append_array(["a_line", "a_meter", "a_note", "a_keyline", "a_idle"])
	return c


func _v(v: Vector3) -> void:
	rows.append(v.x)
	rows.append(v.y)
	rows.append(v.z)


## One picture, after everything in it has been worked out (the last node to be asked).
func _look() -> void:
	if not rolling or session == null or not session.running or session.ticks == last_shown:
		return
	last_shown = session.ticks
	var sim := session.sim
	var an := session.anim
	var frac := snappedf(Engine.get_physics_interpolation_fraction(), 1.0 / 4096.0)
	var t := (session.ticks - 1 + frac) / 120.0
	rows.append(t)
	rows.append(play)
	rows.append(sim.state)
	_v(sim.up)
	_v(sim.fwd)
	_v(sim.vel)
	_v(sim.pos)
	var bx := an.board.global_transform if an.board.is_inside_tree() else an.board_xf
	_v(bx.origin)
	_v(bx.basis.y.normalized())
	_v(bx.basis.z.normalized())
	var c := session.cam
	var cx := c.global_transform
	_v(cx.origin)
	_v(cx.basis.x)
	_v(cx.basis.y)
	_v(cx.basis.z)
	rows.append(c.fov)
	rows.append(c.cuts)
	rows.append(session.since_cut)
	rows.append(float(session.fall.active))
	rows.append(sim.push_t)
	rows.append(sim.manual)
	rows.append(float(sim.loading))
	rows.append(float(an.contact[0]))
	rows.append(float(an.contact[1]))
	rows.append(an.ft_att[0])
	rows.append(an.ft_att[1])
	rows.append(float(an.planted))
	var X := an.global_transform
	var g := an.rig.g
	for j: Array in JOINTS:
		_v(X * g[j[1]].origin)
	_v(X * (g[RiderRig.HEAD].origin + (g[RiderRig.HEAD].basis * an.rig.rest_g[RiderRig.HEAD].basis.inverse()) * Vector3(0, 0.22, 0)))
	if hud != null:
		# (since round 4 a place has no piece of its own, and a goal is a large word beside him, "call": it is the banner; older games are recorded as before)
		var call: Control = hud._pieces.get("call")
		var goal: bool = call != null and call.visible and hud.get("big") is Dictionary and String((hud.get("big") as Dictionary).get("text", "")) in ["Goal done", "Line found"]
		for p: String in PIECES:
			var q: Control = hud._pieces.get(p) if p != "note" or not goal else call
			rows.append(q.modulate.a if q != null and q.visible and hud.visible else 0.0)
		var line := 0.0
		if (hud._pieces["rows"] as Control).visible:
			line += hud._rows_rect().get_area()
		if (hud._pieces["number"] as Control).visible:
			line += hud._number_rect().get_area()
		if hud._pieces.has("places") and (hud._pieces["places"] as Control).visible:
			line += (hud.call("_places_rect") as Rect2).get_area()
		rows.append(line)
		rows.append(hud._meter.get_area())
		var note := (hud._pieces["note"] as Control).visible and not hud.notices.is_empty()
		rows.append(float(hud.call("call_area")) if goal else (hud._note_rect(hud.notices[0], hud._place).get_area() if note else 0.0))
		rows.append(hud._keyline_rect(false).get_area() if (hud._pieces["keyline"] as Control).visible else 0.0)
		rows.append(_idle())
		var shown := (hud._pieces["rows"] as Control).visible and (hud._pieces["rows"] as Control).modulate.a > 0.5
		var nm := String(hud._trick().get("name", "")) if shown else ""
		if nm != last_name:
			last_name = nm
			events.append({"e": "hud_name", "t": t, "name": nm, "play": play})
		var nt := (String(hud.notices[0].text) + "|" + String(hud.notices[0].sub)) if note else ""
		if goal:
			nt = "%s|%s" % [(hud.get("big") as Dictionary).get("sub", ""), (hud.get("big") as Dictionary).get("text", "")]
		# what the figure of the line says (since round 4 it is what the line is worth, multiplied)
		var num: Control = hud._pieces["number"]
		var worth := int((num.get("key") as Array)[0]) if num.visible and num.modulate.a > 0.3 and num.get("key") is Array else -1
		if worth != last_worth:
			last_worth = worth
			events.append({"e": "hud_worth", "t": t, "value": worth, "play": play})
		if nt != last_note:
			last_note = nt
			events.append({"e": "hud_note", "t": t, "name": nt, "play": play})
	else:
		for k in PIECES.size() + 5:
			rows.append(0.0)
	n_rows += 1


## The boxes the game keeps for what is always there: what it says itself (round 4: Hud.SCORE_BOX and CLOCK_BOX and the small line of the key), else the
## ones of round 3. (The boxes of the ink alone are smaller, 1.24 % against 2.0 to 2.9 %: the games' were drawn round each thing, "an upper bound", so ours are too.)
func _idle() -> float:
	if hud.has_method("idle_area"):
		return hud.idle_area()
	return 360.0 * 112.0 + 200.0 * 76.0 + (hud._keyline_rect(false).get_area() if (hud._pieces["keyline"] as Control).visible else 0.0)


func _happened(e: Dictionary) -> void:
	if not rolling:
		return
	var d := {"t": session.ticks / 120.0, "play": play, "up_now": [session.sim.up.x, session.sim.up.y, session.sim.up.z], "pos_now": [session.sim.pos.x, session.sim.pos.y, session.sim.pos.z], "flip_id": session.sim.flip_id}
	for k: String in e:
		if k == "t" or k == "over":
			continue
		d[k] = [e[k].x, e[k].y, e[k].z] if e[k] is Vector3 else e[k]
	events.append(d)


func _scored(f: Dictionary) -> void:
	if not rolling:
		return
	var d := {"e": "score", "t": session.ticks / 120.0, "play": play}
	for k: String in f:
		d[k] = f[k]
	events.append(d)


func _save() -> void:
	var f := FileAccess.open(opt.out + ".bin", FileAccess.WRITE)
	f.store_buffer(rows.to_byte_array())
	f.close()
	f = FileAccess.open(opt.out + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"cols": _cols(), "rows": n_rows, "events": events, "meta": meta}))
	f.close()
	print("%d pictures, %d events -> %s" % [n_rows, events.size(), opt.out])


func _listen() -> void:
	session.happened.connect(_happened)
	session.scored.connect(_scored)
	eye = Eye.new()
	eye.process_priority = 100000
	eye.f = _look
	root.add_child(eye)


func _run() -> void:
	# (without a window the picture is 64 by 64, and what stands on the screen would be laid out for a square)
	root.size = Vector2i(1920, 1080)
	await process_frame
	if String(opt.run) != "":
		await _place()
	else:
		await _lot()
	_save()
	quit(0)


# ---- the place: a tape, in the whole game ------------------------------------------------------------

func _place() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(opt.run))
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "")
	main.set("save_scores", false)
	root.add_child(main)
	for i in 6000:
		if main.mode == "title" and main.session != null and main.session.embodied:
			break
		await process_frame
	for i in 10:
		await process_frame
	# (not a first run: no lessons over it)
	main.scores.runs = 5
	session = main.session
	hud = main.hud
	_listen()
	main.play_tape(opt.run)
	main.tape_wait = -1.0
	rolling = true
	last_shown = -1
	var n_ticks: int = session.playing.size() / 3
	for i in int(n_ticks / 2) + 600:
		await process_frame
		if main.mode != "run" or session.ticks > n_ticks + 60:
			break
	rolling = false
	var p := session.sim.pos
	meta = {"tape": String(opt.run).get_file(), "said": int(d.total), "total": session.score.total, "same": session.score.total == int(d.total), "ticks": session.ticks, "tape_ticks": n_ticks,
		"end": [p.x, p.y, p.z], "said_end": d.get("end", []), "seconds": float(d.seconds), "hud_size": [hud.size.x, hud.size.y], "fps": 60,
		"lines": session.score.lines.map(func(l): return {"value": l.value, "mult": l.mult, "n": l.items.size()})}
	print("%s: %d (said %d)%s, hud %s" % [meta.tape, meta.total, meta.said, "" if meta.same else " NOT THE SAME", hud.size])


# ---- the test lot ------------------------------------------------------------------------------------

class LotStage:
	extends Stage
	func build() -> void:
		var kit := TestKit.new(self)
		kit.plane("concrete", -80, -120, 80, 60)
		kit.box("granite", Vector3(20.0, 0, -16), Vector3(20.6, 0.42, 1), true)
		kit.rail("steel", PackedVector3Array([Vector3(30, 0.40, 1), Vector3(30, 0.40, -14)]))
		kit.quarter("concrete", Vector3(-20, 0, -30), Vector3(0, 0, -1), 24, 2.4, 86.0, 3.0)
		kit.box("concrete", Vector3(-38.0, 0, 0), Vector3(-30.0, 1.6, 12), true)
		kit.box("concrete", Vector3(-58.0, 0, 0), Vector3(-50.0, 3.0, 12), true)
		kit.box("brick", Vector3(50.0, 0, -30), Vector3(51.0, 4.0, 30), false)
		kit.commit()
		for e in kit.edges:
			edges.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
		edges.build()
		meta = {"spawns": [], "groups": {}, "gaps": [], "zones": [], "title_cams": []}
		await get_tree().physics_frame
		await get_tree().physics_frame


var script_now: Array = []
var script_k := 0
var mash := false


func _hand(inp: SimInput, _dt: float) -> void:
	var t := session.ticks / 120.0
	while script_k < script_now.size() and float(script_now[script_k][0]) <= t + 1e-6:
		inp.set(script_now[script_k][1], script_now[script_k][2])
		script_k += 1
	if mash and session.sim.state == SkaterSim.S.BAIL:
		inp.pop = fmod(t, 0.3) < 0.12


func one(name_: String, pos: Vector3, deg: float, speed: float, secs: float, script: Array, mash_ := false) -> void:
	script_now = script.duplicate()
	script_now.sort_custom(func(x, y): return x[0] < y[0])
	script_k = 0
	mash = mash_
	session.inp.clear()
	session.begin({"id": name_, "pos": [pos.x, pos.y, pos.z], "dir": [sin(deg_to_rad(deg)), 0.0, -cos(deg_to_rad(deg))], "speed": speed}, 1.0e7)
	session.listening = false
	session.ext = _hand
	session.sim.own_push = true
	play += 1
	last_shown = -1
	(meta.plays as Array).append([play, name_, secs])
	rolling = true
	for i in int(secs * 60.0):
		await process_frame
		if name_.begins_with("bail") and session.sim.state == SkaterSim.S.RIDE and not events.is_empty() and events[-1].e == "respawn":
			for k in 40:
				await process_frame
			break
	rolling = false


func _lot() -> void:
	meta = {"lot": opt.lot, "plays": [], "fps": 60}
	var stage := LotStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	_listen()
	await process_frame
	match String(opt.lot):
		"a":
			await _lot_a()
		"b":
			await _lot_b()
		"c":
			await _lot_c()
		"d":
			await _lot_d()


## Rolling, ollies, flips, drops, vert, pushes, carves, a start from a standstill.
func _lot_a() -> void:
	await one("roll", Vector3(0, 0, 10), 0.0, 6.0, 4.0, [])
	for hold: float in [0.05, 0.12, 0.20, 0.30, 0.45]:
		await one("ollie %.2f" % hold, Vector3(0, 0, 30), 0.0, 6.0, 4.0, [[1.5, "pop", true], [1.5 + hold, "pop", false]])
	for d: Array in [[0, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, -1], [-1, 1], [1, 1]]:
		for hold: float in [0.15, 0.40]:
			await one("flip", Vector3(0, 0, 30), 0.0, 6.0, 4.0, [[1.5, "pop", true], [1.5 + hold, "pop", false], [1.54 + hold, "x", float(d[0])], [1.54 + hold, "y", float(d[1])], [1.55 + hold, "flip", true], [1.63 + hold, "flip", false], [1.8 + hold, "x", 0.0], [1.8 + hold, "y", 0.0]])
	for d: Array in [["drop 1.6", Vector3(-34, 1.6, 6)], ["drop 3.0", Vector3(-54, 3.0, 6)]]:
		await one(d[0], d[1], 0.0, 6.0, 4.0, [])
	for sp: float in [8.0, 9.0, 10.0, 11.0]:
		await one("vert %.0f" % sp, Vector3(-20, 0, -20), 0.0, sp, 6.0, [[0.5, "pop", true], [1.1, "pop", false]])
	for sp: float in [2.0, 4.0, 6.0]:
		await one("push %.0f" % sp, Vector3(0, 0, 30), 0.0, sp, 4.0, [[0.2, "y", 1.0]])
	await one("start", Vector3(0, 0, 30), 0.0, 0.0, 6.0, [[0.1, "y", 1.0]])
	for sp: float in [5.0, 6.5, 8.0]:
		for x: float in [1.0, -1.0]:
			await one("carve %.1f" % sp, Vector3(0, 0, 30), 0.0, sp, 4.0, [[1.2, "x", x], [3.2, "x", 0.0]])


## Grinds and manuals.
func _lot_b() -> void:
	for m: Array in [["ledge", Vector3(19.35, 0, 9.0)], ["rail", Vector3(29.35, 0, 9.0)]]:
		for d: Array in [[0, 0], [0, -1], [0, 1], [-1, 1], [1, -1], [1, 0], [-1, 0], [1, 1], [-1, -1]]:
			for when: float in [0.95, 1.0, 1.05]:
				await one("grind %s" % m[0], m[1], 4.0, 6.5, 3.4, [[0.45, "pop", true], [0.85, "pop", false], [when, "lock", true], [when, "x", float(d[0])], [when, "y", float(d[1])], [2.6, "lock", false]])
	for hold: float in [0.12, 0.2, 0.28, 0.35, 0.45]:
		await one("manual", Vector3(0, 0, 30), 0.0, 6.0, 4.5, [[1.5, "pop", true], [1.5 + hold, "pop", false], [1.9 + hold, "lock", true], [3.4 + hold, "pop", true], [3.5 + hold, "pop", false], [3.6 + hold, "lock", false]])


## Falls: into a wall at three speeds, down sideways out of a half turn, and off a drop the same way; nothing pressed, and with POP tapped.
func _lot_c() -> void:
	for k in 2:
		for sp: float in [6.5, 8.0, 10.0]:
			await one("bail%d wall %.1f" % [k, sp], Vector3(44.0, 0, 0), 90.0, sp, 12.0, [[0.0, "y", 1.0]], k == 1)
		for tr: Array in [["right", 0.20], ["left", 0.20], ["right", 0.26]]:
			await one("bail%d half turn" % k, Vector3(0, 0, 30), 0.0, 6.5, 12.0, [[1.0, "pop", true], [1.35, "pop", false], [1.36, tr[0], true], [1.36 + float(tr[1]), tr[0], false]], k == 1)
		await one("bail%d drop" % k, Vector3(-54, 3.0, 6), 0.0, 6.0, 12.0, [[0.5, "pop", true], [0.85, "pop", false], [0.86, "right", true], [1.12, "right", false]], k == 1)


## Random play (the scripts and the seeds of measure_ours.gd): landings of every kind.
func _lot_d() -> void:
	var A: Object = (load("res://tests/motion_audit.gd") as GDScript).new()
	var rng := RandomNumberGenerator.new()
	for s in 14:
		rng.seed = 5000 + int(opt.seed) * 100 + s
		var scr: Array = A.random_script(rng, 20.0)
		await one("random %d" % s, [Vector3(0, 0, 10), Vector3(20, 0, 9), Vector3(29.4, 0, 9), Vector3(-20, 0, -18), Vector3(-34, 1.6, 8)][s % 5], 0.0, 5.0, 20.0, scr, true)
	A.free()
