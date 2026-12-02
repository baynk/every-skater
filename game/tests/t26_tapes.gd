extends RefCounted
## A run that was skated by somebody (its tape), in the game's own session on the real level: every fall of it, picture by picture as it is drawn, in the
## form of tests/t26_lab.gd (so that what is asked of the lab's falls can be asked of these).
##   var T := preload("res://tests/t26_tapes.gd").new(); await T.open(holder, tree)
##   var recs: Array = await T.play(run, own)     run: {at, tape (base64, or bytes), downs}; own: at that fall (0, 1, ...) nothing more is pressed and he gets
##                                                up by himself; -1: all as it was on the tape

const World := preload("res://tests/prove/lib/world.gd")
const Played := preload("res://tests/prove/lib/played.gd")
const Lab := preload("res://tests/t26_lab.gd")

var p: Played
var session: Session
var tree: SceneTree
var probe: Lab.Probe
var wq: WorldQuery


func open(holder: Node, t: SceneTree) -> void:
	tree = t
	var w := World.new()
	w.load_dir(holder, "res://level/")
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	p = Played.new()
	p.open(w, holder)
	session = p.session
	session.sim.set("eye", null)
	session.ext = Callable()
	wq = session.sim.wq
	probe = Lab.Probe.new()
	probe.lab = Lab
	holder.add_child(probe)
	probe.watch(session)


static func bytes(x: Variant) -> PackedByteArray:
	return x if x is PackedByteArray else Marshalls.base64_to_raw(x)


## What is pressed is as it was; from fall `own` on nothing is.
func play(run: Dictionary, own := -1, more := 9.0, upto := 0) -> Array:
	var s := session
	s.begin(run.at, float(run.get("seconds", 120.0)))
	s.listening = false
	var downs: Array = []
	for d: Array in run.downs:
		downs.append(d.map(func(x: Variant) -> int: return int(x)))
	var tape := bytes(run.tape)
	s.play(tape, downs)
	var out: Array = []
	var left := 999999
	# (a lambda keeps what it has been given: what it changes is kept in one of these)
	var box := {"n": 0, "rec": {}, "before": []}
	var hear := func(e: Dictionary) -> void:
		if e.e == "bail":
			box.n += 1
			box.rec = {"case": {"id": box.n - 1, "name": "%s, fall %d" % [run.get("who", ""), box.n], "kind": "tape"}, "n": box.n - 1, "before": (box.before as Array).duplicate(), "frames": [], "after": [], "note": {"bail": e.duplicate()}, "contacts": [], "told": [], "hits": [], "played": [], "touch": {},
				"rattle": 0.0, "knee_ax": Lab.knee_axes(s.anim.rig), "ax": Lab.body_axes(s.anim.rig), "tick": s.ticks}
		elif e.e == "respawn" and not (box.rec as Dictionary).is_empty():
			box.rec.note.up = e.duplicate()
			box.rec.note.up_at = s.sim.pos
			box.rec.note.cut = s.since_put < 0.02
			box.rec.note.why_not = s.fall.why_not
			box.rec.up_tick = s.ticks
	s.happened.connect(hear)
	var most := tape.size() / 3 + 240
	while s.ticks < most and left > 0:
		await tree.process_frame
		var r: Dictionary = box.rec
		var f: Dictionary = Lab.look(s)
		if r.is_empty():
			box.before.append(f)
			if box.before.size() > 40:
				box.before = (box.before as Array).slice(1)
			if upto > 0 and int(box.n) >= upto:
				break
			continue
		if f.active:
			if own >= 0 and r.n == own and (r.frames as Array).is_empty():
				s.playing = PackedByteArray()
				s.downs = []
				s._downs_told = false
				s.sim.waits = true
				s.sim.taped = false
				s.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
				most = s.ticks + int(more * 120.0)
			r.frames.append(f)
		elif not (r.frames as Array).is_empty():
			r.after.append(f)
			if r.after.size() > 12:
				out.append(r)
				box.rec = {}
				box.before = []
				if own >= 0 and r.n == own:
					left = 0
	if not (box.rec as Dictionary).is_empty() and not (box.rec.frames as Array).is_empty():
		out.append(box.rec)
	s.happened.disconnect(hear)
	s.ext = Callable()
	s.running = false
	return out
