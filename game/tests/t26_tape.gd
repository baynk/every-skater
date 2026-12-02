extends SceneTree
## A tape played again is the same run, at any number of pictures a second, whatever the body does this time: somebody who rides like a
## drunk is recorded for a minute in the real level (many falls, some cut short with POP), and played.
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_tape.gd -- --record ABS.json [--secs 60] [--seed 5]
##   godot --headless --fixed-fps 30 --path game -s res://tests/t26_tape.gd -- --play ABS.json [--shake]   (the body is shaken all the while: it is another body)

var session: Session
var w: RefCounted
var rng := RandomNumberGenerator.new()
var tape := PackedByteArray()
var h := 0
var marks: Array = []            # every 60 ticks: hash so far, place
var falls: Array = []            # [tick of the fall, tick of rolling again, why, with POP]
var held := 0
var bits := 0
var sx := 0.0
var sy := 0.0
var pop_after := 0.0
var pics := 0
var shaken := false
var plan: Array = []


class Ear:
	extends Node
	var to: Callable

	func _physics_process(_dt: float) -> void:
		to.call()


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _drunk(inp: SimInput, _dt: float) -> void:
	held -= 1
	if held <= 0:
		held = rng.randi_range(8, 70)
		bits = rng.randi() & 0x7f
		# (he mostly pushes, so that there is speed)
		if rng.randf() < 0.55:
			bits = 64
			sy = 0.0
		else:
			sy = rng.randf_range(-1.0, 1.0)
		sx = rng.randf_range(-1.0, 1.0) * (0.4 if rng.randf() < 0.6 else 1.0)
		if not plan.is_empty():
			var q: Array = plan.pop_front()
			held = q[0]
			bits = q[1]
			sx = q[2]
			sy = q[3]
		elif rng.randf() < 0.45:
			# ... and jumps with more in hand than there is air for
			var turn := 16 if rng.randf() < 0.5 else 32
			plan = [[rng.randi_range(14, 40), 1, 0.0, 0.0], [rng.randi_range(30, 120), turn | (2 if rng.randf() < 0.5 else 4), rng.randf_range(-1, 1), rng.randf_range(-1, 1)], [rng.randi_range(40, 140), 64, 0.0, -1.0]]
	inp.x = sx
	inp.y = sy
	var b := bits
	if session.sim.state == SkaterSim.S.BAIL:
		# every third fall is cut short
		b = 0
		if pop_after > 0.0 and session.sim.bail_t > pop_after:
			# (once, and half a second later again)
			b = SkaterSim.B_POP if fmod(session.sim.bail_t - pop_after, 0.5) < 0.06 else 0
	inp.set_bits(b)
	Session.pack(inp, tape)
	Session.unpack(tape, tape.size() - 3, inp)


func _after() -> void:
	var s := session.sim
	h = hash([h, s.pos, s.vel, s.fwd, s.up, s.state])
	if shaken and session.fall.active:
		for b: RigidBody3D in session.fall.bodies:
			b.linear_velocity += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.5
	if session.ticks % 60 == 0:
		marks.append([session.ticks, h, snappedf(s.pos.x, 0.001), snappedf(s.pos.y, 0.001), snappedf(s.pos.z, 0.001)])


func _note(e: Dictionary) -> void:
	if e.e == "bail":
		falls.append([session.ticks, -1, String(e.get("why", "")), false])
		pop_after = rng.randf_range(0.5, 2.0) if rng.randi() % 2 == 0 else 0.0
	elif e.e == "respawn" and not falls.is_empty() and int(falls[-1][1]) < 0:
		falls[-1][1] = session.ticks
		falls[-1][3] = pop_after > 0.0


func _run() -> void:
	await process_frame
	var rec := _arg("--record", "")
	var src: String = rec if rec != "" else _arg("--play", "")
	var d := {}
	if rec == "":
		d = JSON.parse_string(FileAccess.get_file_as_string(src))
	w = (load("res://tests/t26_where.gd") as GDScript).new()
	await w.open(root, self)
	session = w.session
	var ear := Ear.new()
	ear.to = _after
	ear.process_physics_priority = 100
	root.add_child(ear)
	session.happened.connect(_note)
	rng.seed = int(_arg("--seed", "5"))
	var at := {"pos": [-29.79, 5.0, -33.06], "dir": [0.951, 0.0, 0.309], "speed": 4.5}
	var secs := float(_arg("--secs", "60"))
	if rec != "":
		session.ext = _drunk
		session.begin(at, 1.0e7)
	else:
		session.begin(at, 1.0e7)
		var b := Marshalls.base64_to_raw(String(d.tape))
		session.play(b, d.downs)
		secs = b.size() / 3.0 / 120.0
		shaken = "--shake" in OS.get_cmdline_user_args()
	while session.ticks < int(secs * 120.0):
		await process_frame
		pics += 1
	session.running = false
	var out := {"ticks": int(secs * 120.0), "marks": marks, "falls": falls}
	if rec != "":
		out["tape"] = Marshalls.raw_to_base64(tape.slice(0, int(secs * 120.0) * 3))
		out["downs"] = session.downs
		var fa := FileAccess.open(rec, FileAccess.WRITE)
		fa.store_string(JSON.stringify(out))
		fa.close()
		var t: Array = falls.filter(func(f: Array) -> bool: return int(f[1]) > 0)
		var nat := t.filter(func(f: Array) -> bool: return not f[3]).map(func(f: Array) -> float: return (f[1] - f[0]) / 120.0)
		var pop := t.filter(func(f: Array) -> bool: return f[3]).map(func(f: Array) -> float: return (f[1] - f[0]) / 120.0)
		nat.sort()
		pop.sort()
		print("recorded %d ticks in %d pictures, %d falls (%d cut short), %d downs; seconds: by himself %s; with POP %s" % [session.ticks, pics, falls.size(), pop.size(), session.downs.size(), nat, pop])
	else:
		# compare with what was recorded
		var bad := -1
		for i in mini(marks.size(), (d.marks as Array).size()):
			var a: Array = marks[i]
			var b2: Array = d.marks[i]
			if str(a[2]) != str(b2[2]) or str(a[3]) != str(b2[3]) or str(a[4]) != str(b2[4]):
				bad = i
				break
		print("played %d ticks in %d pictures, %d of %d marks, %d falls of %d: %s" % [session.ticks, pics, marks.size(), (d.marks as Array).size(), falls.size(), (d.falls as Array).size(), "THE SAME RUN" if bad < 0 and marks.size() >= (d.marks as Array).size() - 1 else "ANOTHER RUN from tick %s on: %s, was %s" % [str(marks[bad][0] if bad >= 0 else -1), str(marks[bad] if bad >= 0 else []), str(d.marks[bad] if bad >= 0 else [])]])
		if marks.size() > 0 and bad < 0:
			print("hash of every tick's state: %s, was %s" % [str(marks[-1][1]), str(int(d.marks[mini(marks.size(), (d.marks as Array).size()) - 1][1]))])
	quit(0)
