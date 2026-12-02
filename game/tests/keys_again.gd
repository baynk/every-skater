extends SceneTree
## Somebody's whole play, again from the keys he pressed (rounds/NN/critic/keys.json, player/keys.json), without a picture: the game itself, its title, its pages. For looking at what he tried.
##   godot --headless --fixed-fps 60 --path game -s res://tests/keys_again.gd -- --replay=KEYS.json --nosave --state --out=FILE [--was=log.json]
## Keeps in FILE (var_to_bytes): hands: [[frame, x, y, bits, mode]] of every picture of a run or a practice, snaps: {frame: [sim.save(), aim.save()]} every tenth, events: [{frame, ...}].
## --was: the game's own log of the play: says how many of its events are here, at the same place. A body that falls does not lie to the millimetre where it lay then, and from there on the play
## would be another: after every getting up he is put to where he was put (the log has it), looking the way from which the next thing in the log happens where it happened.
var main: Node
var drive: Node
var was := []
var keys_at := {}                # what is down after the events up to a picture: {frame: [x, y, bits]}, at every picture something changes
var key_frames := []
const DT := 1.0 / 120.0


func _initialize() -> void:
	_run.call_deferred()


func opt(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.split("=", true, 1)[1]
	return d


func _run() -> void:
	await process_frame
	drive = root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	if opt("was") != "": was = JSON.parse_string(FileAccess.get_file_as_string(opt("was"))).events
	_keys()
	var hands := []
	var snaps := {}
	var events := []
	var end := int(drive.replay_end)
	var seen := 0
	var inp := SimInput.new()
	while int(drive.frame) < end - 2:
		await process_frame
		if main.session == null or main.session.sim == null: continue
		var s = main.session
		var log: Array = main.event_log
		while seen < log.size():
			events.append(log[seen])
			if log[seen].e == "respawn" and not was.is_empty(): _put(s, log[seen])
			seen += 1
		if main.mode in ["run", "practice"]:
			Controls.read(inp)
			hands.append([int(drive.frame), inp.x, inp.y, inp.bits(), main.mode])
			if int(drive.frame) % 10 == 0:
				snaps[int(drive.frame)] = s.sim.save()
	var f := FileAccess.open(opt("out"), FileAccess.WRITE)
	f.store_var({"hands": hands, "snaps": snaps, "events": events}, true)
	f.close()
	print("pictures of runs %d, snapshots %d, events %d" % [hands.size(), snaps.size(), events.size()])
	if opt("was") != "":
		var n := 0
		var first := {}
		for i in mini(was.size(), events.size()):
			var a: Dictionary = was[i]
			var b: Dictionary = events[i]
			if a.e == b.e and Vector3(a.pos[0], a.pos[1], a.pos[2]).distance_to(Vector3(b.pos[0], b.pos[1], b.pos[2])) < 0.01:
				n += 1
			elif first.is_empty():
				first = {"i": i, "was": [a.frame, a.e, a.pos], "is": [b.frame, b.e, b.pos]}
		print("of %d events then (%d now) %d are the same; the first that is not: %s" % [was.size(), events.size(), n, first])
	quit(0)


func _keys() -> void:
	var down := {}
	for e: Array in drive.replay:
		down[e[1]] = e[2]
		var x := float(int(down.get("d", false) or down.get("right", false))) - float(int(down.get("a", false) or down.get("left", false)))
		var y := float(int(down.get("w", false) or down.get("up", false))) - float(int(down.get("s", false) or down.get("down", false)))
		var b := 0
		for k: Array in [["space", 1], ["j", 2], ["k", 4], ["l", 8], ["q", 16], ["e", 32], ["shift", 64]]:
			if down.get(k[0], false): b |= int(k[1])
		keys_at[int(e[0])] = [x, y, b]
	key_frames = keys_at.keys()
	key_frames.sort()


func _hands(fr: int) -> Array:
	var i := key_frames.bsearch(fr, false) - 1
	return keys_at[key_frames[i]] if i >= 0 else [0.0, 0.0, 0]


func _put(s: Session, e: Dictionary) -> void:
	var f := int(e.frame)
	var w := {}
	var nexts := []
	for x: Dictionary in was:
		if x.e == "respawn" and absi(int(x.frame) - f) <= 30 and (w.is_empty() or absi(int(x.frame) - f) < absi(int(w.frame) - f)):
			w = x
			nexts.clear()
		elif not w.is_empty() and nexts.size() < 3 and int(x.frame) > int(w.frame) + 2: nexts.append(x)
	if w.is_empty() or nexts.is_empty():
		print("   %d: got up, and then nobody did" % f)
		return
	var sim: SkaterSim = s.sim
	var mine: Vector3 = e.pos if e.pos is Vector3 else Vector3(e.pos[0], e.pos[1], e.pos[2])
	if mine.distance_to(Vector3(w.pos[0], w.pos[1], w.pos[2])) < 0.0005 and int(w.frame) == f:
		print("   %d: where he was then, to the millimetre" % f)
		return
	var here := sim.save()
	var d0 := sim.fwd
	var sp := sim.vel.length()
	# (he has rolled a tick or two since then)
	var at: Vector3 = sim.pos + Vector3(w.pos[0], w.pos[1], w.pos[2]) - (e.pos if e.pos is Vector3 else Vector3(e.pos[0], e.pos[1], e.pos[2]))
	var best := [9.0, 0.0]
	var span := PI
	var steps := 90
	for round_ in 4:
		var mid: float = best[1]
		for i in range(-steps, steps + 1):
			var a := mid + span * i / steps
			sim.restore(here)
			_face_him(sim, at, d0.rotated(sim.up, a), sp)
			var err := _err(sim, f, int(w.frame), nexts[0])
			if err < best[0]: best = [err, a]
		span = span / steps * 2.0
		steps = 20
	sim.restore(here)
	_face_him(sim, at, d0.rotated(sim.up, best[1]), sp)
	print("   %d: put to where he was (%d then), turned by %.2f degrees: the next thing (%s, %d on) is %.1f mm off" % [f, int(w.frame), rad_to_deg(best[1]), nexts[0].e, int(nexts[0].frame) - int(w.frame), best[0] * 1000.0])


func _face_him(sim: SkaterSim, at: Vector3, d: Vector3, sp: float) -> void:
	sim.pos = at
	sim.fwd = d
	sim.vel = d * sp


## How far off is he when the next thing happened?
func _err(sim: SkaterSim, f: int, f_then: int, x: Dictionary) -> float:
	var aim := AimHelp.new()
	aim.setup(sim)
	var inp := SimInput.new()
	var to := Vector3(x.pos[0], x.pos[1], x.pos[2])
	var got := 9.0
	for fr in range(f_then + 1, int(x.frame) + 1):
		var h := _hands(fr)
		for k in 2:
			inp.x = h[0]
			inp.y = h[1]
			inp.set_bits(h[2])
			aim.hands(inp, true)
			sim.tick(inp, DT)
			for e in sim.events:
				if e.e == x.e: got = minf(got, (e.pos as Vector3).distance_to(to))
			sim.events.clear()
	return got if got < 8.0 else 1.0 + sim.pos.distance_to(to)
