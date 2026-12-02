extends SceneTree
## What the player hears that he did not do on purpose, each made to happen by the simulation itself on plain shapes and heard as the game plays it: knocks, stumbles, a pop without ground, stalls, dropping in, rolling over
## brick and smooth concrete, and an ollie on the flat to be beside.   tools/audio/odd_only.sh GAME OUT   (in a film nobody looks at: exact, nothing drawn)
## OUT/NAME.wav (the Skate bus, 12 dB down), OUT/NAME.json {events: [{e, frame, ..}], played: [{t, cat, file, db}]}.
const DT := 1.0 / 120.0
const F := Vector3(0, 0, -1)

var sims := {}                  # kit's name -> [sim, holder]


func _initialize() -> void:
	_run.call_deferred()


## Kinds: [name, kit, start, way, speed grid, script grid (callable: speed -> [[time, action, value]]), seconds, event wanted, test of that event]
func _cases() -> Array:
	var wall := Vector3(0, 0, 4.0)
	var out := []
	# an ollie on the flat, to be beside
	for surf in ["concrete", "brick"]:
		out.append({"name": "ollie_" + surf, "kit": "flat", "at": Vector3(0.0 if surf == "concrete" else 120.0, 0, 6), "way": F, "v": [4.5], "scripts": [[[0.5, "pop", true], [0.75, "pop", false]]], "secs": 2.2, "want": "land", "more": {}})
	for q: Array in [["brick", 120.0], ["smooth", 200.0], ["concrete", 0.0]]:
		out.append({"name": "roll_" + q[0], "kit": "flat", "at": Vector3(q[1], 0, 10), "way": F, "v": [5.0], "scripts": [[]], "secs": 2.4, "want": "", "more": {}})
	# a wall met in the air, with a hop: a knock of the board or of him
	var sc := []
	for rel: float in [0.45, 0.50, 0.55, 0.60, 0.65, 0.70, 0.75, 0.80, 0.90, 1.0]:
		sc.append([[0.2, "pop", true], [rel, "pop", false]])
	out.append({"name": "knock", "kit": "wall", "at": wall, "way": F, "v": [3.0, 3.4, 3.8, 4.2, 4.6], "scripts": sc, "secs": 2.2, "want": "knock", "more": {}})
	out.append({"name": "knock_hard", "kit": "wall", "at": wall, "way": F, "v": [4.0, 4.4, 4.8], "scripts": sc, "secs": 2.2, "want": "knock", "more": {"dv": 3.5}})
	# a wall met on the ground
	out.append({"name": "stumble", "kit": "wall", "at": Vector3(0, 0, 1.0), "way": F, "v": [3.2, 3.6, 4.0], "scripts": [[]], "secs": 1.6, "want": "stumble", "more": {}})
	out.append({"name": "brush", "kit": "wall", "at": Vector3(-1.5, 0, 1.0), "way": F.rotated(Vector3.UP, -1.25), "v": [3.0, 4.0, 5.0], "scripts": [[]], "secs": 1.6, "want": "brush", "more": {}})
	# no ground under a pop: let go late past an edge, or while he has no balance
	var sc2 := []
	for load: float in [0.10, 0.16, 0.22, 0.30]:
		for after: float in [0.02, 0.06, 0.10, 0.16, 0.24, 0.30]:
			for sp: float in [5.0]:
				var te := (4.0 + 0.19) / sp
				sc2.append([[te - load, "pop", true], [te + after, "pop", false]])
	out.append({"name": "no_pop_edge", "kit": "step", "at": Vector3(0, 0.15, 4.0), "way": F, "v": [5.0], "scripts": sc2, "secs": 1.6, "want": "no_pop", "more": {}})
	out.append({"name": "no_pop_stumble", "kit": "wall", "at": Vector3(0, 0, 1.0), "way": F, "v": [3.6], "scripts": [[[0.2, "pop", true]]], "secs": 2.4, "want": "no_pop", "more": {}, "release_after": 0.15})
	# the coping: a stall, and dropping in
	out.append({"name": "stall", "kit": "quarter", "at": Vector3(0, 0, -5), "way": F, "v": [5.8, 6.2, 6.6], "scripts": [[[0.4, "lock", true]]], "secs": 2.4, "want": "lock", "more": {"stall": true}})
	out.append({"name": "stall_long", "kit": "quarter", "at": Vector3(0, 0, -5), "way": F, "v": [6.2], "scripts": [[[0.4, "lock", true], [2.4, "lock", false], [2.6, "pop", true], [2.8, "pop", false]]], "secs": 4.2, "want": "drop_in", "more": {}})
	out.append({"name": "drop_in", "kit": "quarter", "at": Vector3(0, -1.0, -11.0), "way": -F, "v": [1.4, 2.2], "scripts": [[]], "secs": 3.0, "want": "drop_in", "more": {}})
	return out


func _kit(name: String, holder: Node3D) -> TestKit:
	var k := TestKit.new(holder)
	match name:
		"flat":
			k.plane("concrete", -20, -80, 40, 80)
			k.plane("brick", 100, -80, 150, 80)
			k.plane("smooth", 180, -80, 230, 80)
		"wall":
			k.plane("concrete", -60, -60, 60, 60)
			k.box("granite", Vector3(-3, 0, -2), Vector3(3, 1.4, -1.5), false)
		"step":
			k.box("concrete", Vector3(-20, 0, -0.0), Vector3(20, 0.15, 40), false)
			k.plane("concrete", -60, -60, 60, 60)
		"quarter":
			k.plane("concrete", -60, -60, 60, 60)
			k.quarter("smooth", Vector3(0, 0, -8), F, 14.0, 1.8, 84.0, 4.0)
	return k


func _sim(name: String) -> SkaterSim:
	var holder := Node3D.new()
	root.add_child(holder)
	var k := _kit(name, holder)
	k.commit()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in k.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width, false, "", e.get("group", 0))
	es.build()
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), es)
	return sim


func _begin(sim: SkaterSim, c: Dictionary, v: float) -> void:
	# (a lip's own height is asked: "at" below the ground means on the deck)
	var at: Vector3 = c.at
	if at.y < 0.0:
		at.y = 1.80 + 0.0
		sim.reset(Vector3(at.x, 1.612, at.z), c.way, v)
	else:
		sim.reset(at, c.way, v)
	sim.push_rest = 99.0


## Runs it, calls each tick; the script is [time, action, value]; "release_after": POP is let go that long after the stumble.
func _go(sim: SkaterSim, c: Dictionary, v: float, script: Array, each: Callable) -> void:
	_begin(sim, c, v)
	var inp := SimInput.new()
	var k := 0
	script.sort_custom(func(a, b): return a[0] < b[0])
	var fell := [-1.0]
	var n := int(float(c.secs) / DT)
	for i in n:
		var t := i * DT
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		if c.has("release_after") and fell[0] >= 0.0 and t > fell[0] + float(c.release_after):
			inp.pop = false
		sim.tick(inp, DT)
		for e: Dictionary in sim.events:
			if e.e == "stumble" and fell[0] < 0.0:
				fell[0] = t
			each.call(e, i)
		sim.events.clear()
		if each.is_valid():
			each.call({}, i)


func _fits(e: Dictionary, c: Dictionary) -> bool:
	if e.is_empty() or e.e != c.want:
		return false
	for m: String in c.more:
		if m == "dv":
			if float(e.get("dv", 0.0)) < float(c.more.dv):
				return false
		elif not bool(e.get(m, false)) == bool(c.more[m]):
			return false
	return true


func _run() -> void:
	var out := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out":
			out = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	Buses.build()
	var bus := AudioServer.get_bus_index("Skate")
	var down := AudioEffectAmplify.new()
	down.volume_db = -12.0
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus, down)
	AudioServer.add_bus_effect(bus, rec)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	for c: Dictionary in _cases():
		if not sims.has(c.kit):
			sims[c.kit] = await _sim(c.kit)
		var sim: SkaterSim = sims[c.kit]
		# which speed and script make it happen
		var best := []
		for v: float in c.v:
			for s: Array in c.scripts:
				var hit := [false]
				_go(sim, c, v, s.duplicate(true), func(e: Dictionary, _i: int): hit[0] = hit[0] or _fits(e, c))
				if hit[0]:
					best = [v, s]
					break
			if not best.is_empty():
				break
		if best.is_empty() and c.want != "":
			print(c.name, ": did not happen")
			continue
		if best.is_empty():
			best = [c.v[0], c.scripts[0]]
		var snd := SkateSound.new()
		root.add_child(snd)
		snd.open(sim)
		snd.keep_log = 100000
		rec.set_recording_active(false)
		_begin(sim, c, best[0])
		cam.global_position = sim.pos - Vector3(c.way) * 3.2 + Vector3.UP * 1.15
		for k in 30:
			snd.update(1.0 / 60.0)
			await process_frame
		snd.played.clear()
		rec.set_recording_active(true)
		var log: Array = []
		var f := [0]
		var inp := SimInput.new()
		_begin(sim, c, best[0])
		var script: Array = best[1].duplicate(true)
		script.sort_custom(func(a, b): return a[0] < b[0])
		var k := 0
		var fell := -1.0
		for frame in int(float(c.secs) * 60.0):
			for q in 2:
				var t := (frame * 2 + q) * DT
				while k < script.size() and float(script[k][0]) <= t + 1e-6:
					inp.set(script[k][1], script[k][2])
					k += 1
				if c.has("release_after") and fell >= 0.0 and t > fell + float(c.release_after):
					inp.pop = false
				sim.tick(inp, DT)
				for e: Dictionary in sim.events:
					if e.e == "stumble" and fell < 0.0:
						fell = t
					snd.on_event(e)
					var o := {"frame": frame, "t": snappedf(t, 0.001)}
					for key in e:
						o[key] = e[key] if not (e[key] is Vector3) else [e[key].x, e[key].y, e[key].z]
					log.append(o)
				sim.events.clear()
			cam.global_position = sim.pos - Vector3(c.way) * 3.2 + Vector3.UP * 1.15
			cam.look_at(sim.pos + Vector3.UP * 0.6)
			snd.update(1.0 / 60.0)
			await process_frame
		for q in 20:
			snd.update(1.0 / 60.0)
			await process_frame
		rec.set_recording_active(false)
		var wav: AudioStreamWAV = rec.get_recording()
		wav.save_to_wav(out.path_join(c.name + ".wav"))
		var file := FileAccess.open(out.path_join(c.name + ".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"v": best[0], "script": best[1], "events": log, "played": snd.played.map(func(p): return {"t": snappedf(p.t, 0.001), "cat": p.cat, "file": String(p.file).get_file(), "db": snappedf(p.db, 0.1)})}))
		file.close()
		snd.queue_free()
		print(c.name, " v ", best[0], " ", best[1])
	quit()
