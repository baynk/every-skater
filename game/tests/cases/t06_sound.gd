extends TestCase
## Every sound answers what the board does, at once, and stops when it stops. Written before the sound engine.
## Uses a stand-in library (silence with the right names), so it tests when things sound, not what they sound like.

const F := Vector3(0, 0, -1)


func _lib() -> Dictionary:
	var lib := {}
	for c in SkateSound.WANTED:
		lib[c] = []
		for i in 3:
			var w := AudioStreamWAV.new()
			w.format = AudioStreamWAV.FORMAT_16_BITS
			w.mix_rate = 8000
			var d := PackedByteArray()
			d.resize(8000)
			w.data = d
			if String(c).begins_with("roll_") and c != "roll_up":
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_end = 4000
			lib[c].append({"stream": w, "file": "%s_%d" % [c, i], "strength": ["light", "med", "heavy"][i], "dur": 0.5, "centroid": 1000.0 + i * 800.0})
	return lib


func _rig(k: TestKit) -> Array:
	var sim := await make_sim(k)
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.lib = _lib()
	snd.open(sim)
	return [sim, snd]


## Runs like the game does: ticks, events, then one drawn frame.
func _go(sim: SkaterSim, snd: SkateSound, secs: float, script: Array = [], watch := Callable()) -> void:
	var inp := SimInput.new()
	var k := 0
	for f in int(secs * 60.0):
		var t := f / 60.0
		while k < script.size() and script[k][0] <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			for e in sim.events:
				snd.on_event(e)
			sim.events.clear()
		snd.update(1.0 / 60.0)
		if watch.is_valid():
			watch.call(t)


func _played(snd: SkateSound, prefix: String) -> Array:
	return snd.played.filter(func(p): return String(p.cat).begins_with(prefix))


func test_ollie_sounds() -> void:
	var k := TestKit.new(holder)
	k.plane("brick", -60, -60, 60, 60)
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.reset(Vector3(0, 0, 20), F, 5.5)
	sim.push_rest = 9.0
	var roll := {"ground": -99.0, "air": -99.0, "after": -99.0, "air_t": 0.0}
	_go(sim, snd, 2.4, [[0.5, "pop", true], [0.8, "pop", false]], func(t):
		var g := snd.roll_db()
		if t > 0.3 and t < 0.5: roll.ground = maxf(roll.ground, g)
		if sim.state == SkaterSim.S.AIR and sim.air_t > 0.32 and sim.land_t > 0.02: roll.air = maxf(roll.air, g)          # (0.10 s: wheels die away over a fifth of a second and are not cut off at a pop, three judges of Nov 30)
		if sim.state == SkaterSim.S.RIDE and sim.since_land > 0.1 and sim.since_land < 0.5: roll.after = maxf(roll.after, g))
	check(roll.ground > -30.0, "wheels on brick are silent: %.1f dB" % roll.ground)
	check(roll.air < -50.0, "wheels still roll in the air: %.1f dB" % roll.air)
	check(roll.after > -30.0, "wheels silent after landing: %.1f dB" % roll.after)
	check(_played(snd, "pop_").size() == 1, "pops: %d" % _played(snd, "pop_").size())
	check(_played(snd, "land_").size() == 1, "landings: %d" % _played(snd, "land_").size())
	check(snd.roll_cat("brick") == "roll_brick", "brick rolls as %s" % snd.roll_cat("brick"))


func test_flip_is_heard_twice() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.reset(Vector3(0, 0, 20), F, 5.5)
	_go(sim, snd, 2.2, [[0.2, "pop", true], [0.6, "pop", false], [0.65, "flip", true], [0.75, "flip", false]])
	check(_played(snd, "flick").size() == 1, "flick %d" % _played(snd, "flick").size())
	check(_played(snd, "catch").size() == 1, "catch %d" % _played(snd, "catch").size())


func test_grind_starts_and_stops() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.40, 4), Vector3(0, 0.40, -8)]))
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.reset(Vector3(0.1, 0, 9.0), F, 6.0)
	var st := {"on": -99.0, "late": -99.0, "t_off": -1.0, "grinding": false}
	_go(sim, snd, 4.0, [[0.05, "pop", true], [0.4, "pop", false], [0.5, "lock", true], [2.4, "lock", false]], func(t):
		var g := snd.grind_db()
		if sim.state == SkaterSim.S.GRIND:
			st.grinding = true
			if sim.grind_t > 0.1: st.on = maxf(st.on, g)
		elif st.grinding and st.t_off < 0.0:
			st.t_off = t
		if st.t_off > 0.0 and t > st.t_off + 0.10: st.late = maxf(st.late, g)
		if st.t_off > 0.0 and t > st.t_off + 0.35: st.gone = maxf(st.get("gone", -99.0), g))
	check(st.grinding, "no grind in this test")
	check(_played(snd, "lock_metal").size() == 1, "metal lock: %s" % str(snd.played.map(func(p): return [p.cat, snappedf(p.t, 0.01)])))
	check(st.on > -30.0, "grind silent: %.1f" % st.on)
	# (it was -45 dB at a tenth of a second: a switch. Two critics of Nov 29 saw grinds that switch off; trucks die away: to -18 dB in a tenth of a second and gone in a third)
	# (three judges of Nov 30: 19 dB in a tenth of a second is a gate; 12)
	check(st.late < -12.0, "still grinding 0.1 s after leaving the rail: %.1f dB" % st.late)
	check(float(st.get("gone", 0.0)) < -45.0, "still grinding 0.35 s after leaving the rail: %.1f dB" % float(st.get("gone", 0.0)))
	check(_played(snd, "grind_metal").size() >= 1, "no grind_metal")
	check(_played(snd, "land_").size() == 1, "landed %d times off one rail" % _played(snd, "land_").size())


func test_landing_says_how_hard() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	snd.on_event({"e": "land", "quality": 2, "impact": 3.0, "surf": "concrete", "pos": Vector3.ZERO, "t": 0.0})
	snd.on_event({"e": "land", "quality": 2, "impact": 8.0, "surf": "concrete", "pos": Vector3.ZERO, "t": 1.0})
	snd.on_event({"e": "land", "quality": 0, "impact": 6.0, "surf": "concrete", "pos": Vector3.ZERO, "t": 2.0})
	snd.on_event({"e": "land", "quality": 2, "impact": 5.0, "surf": "wood", "pos": Vector3.ZERO, "t": 3.0})
	var c: Array = snd.played.map(func(p): return p.cat)
	check(c.has("land_light") and c.has("land_heavy") and c.has("land_sketchy") and c.has("land_wood"), str(c))
	var l: Array = snd.played.filter(func(p): return p.cat == "land_light" or p.cat == "land_heavy")
	check(l[1].db > l[0].db, "the harder landing is not louder: %s" % str(l))


func test_no_take_twice_running() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	for i in 40:
		snd.on_event({"e": "pop", "pow": 0.5, "surf": "concrete", "v": 3.0, "pos": Vector3.ZERO, "t": float(i)})
	var last := ""
	var same := 0
	for p in _played(snd, "pop_"):
		if p.file == last:
			same += 1
		last = p.file
	check(same == 0, "the same recording twice running %d times" % same)


func test_fall_quiets_the_wheels() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.stay_down = true
	sim.reset(Vector3(0, 0, 20), F, 6.0)
	_go(sim, snd, 0.6)
	sim._bail("test")
	for e in sim.events: snd.on_event(e)
	sim.events.clear()
	_go(sim, snd, 0.3)
	check(snd.roll_db() < -50.0, "wheels roll under a fallen skater: %.1f" % snd.roll_db())
	snd.on_thud(3.0, Vector3.ZERO, 0)
	snd.on_board_hit(4.0, Vector3.ZERO)
	check(_played(snd, "bail").size() == 1 and _played(snd, "board_tumble").size() == 1, str(snd.played.map(func(p): return p.cat)))
	# one recording holds a whole slam: ten parts hitting in one tick are still one slam
	for i in 10:
		snd.on_thud(3.0, Vector3.ZERO, i)
	check(_played(snd, "bail").size() == 1, "%d slams at once" % _played(snd, "bail").size())


## Only recordings of skateboarding: nothing the game plays comes from anywhere else.
func test_every_effect_is_skateboarding() -> void:
	if not FileAccess.file_exists("res://audio/sfx_manifest.json"):
		return
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sfx_manifest.json"))
	var real := {}
	for f in m.files:
		real[f.file] = bool(f.get("skating", false))
	var bad := []
	var n := 0
	var lib := SkateSound.read_library()
	for c: String in lib:
		for t in lib[c]:
			n += 1
			# (one thing is not skateboarding and cannot be: somebody going into the river, DECISIONS.md: "a splash of water is a recording as well"; it is recordings of water, nothing made up)
			if not real.get(t.file, false) and c != "splash":
				bad.append(String(t.file).get_file())
	info["recordings"] = n
	check(bad.is_empty(), "played but not skateboarding: %s" % ", ".join(bad.slice(0, 12)))


## A wooden ramp has one recording of its own; it is never heard twice running.
func test_wood_pops_vary() -> void:
	var k := TestKit.new(holder)
	k.plane("wood", -60, -60, 60, 60)
	var r := await _rig(k)
	var snd: SkateSound = r[1]
	snd.lib["pop_wood"] = [snd.lib["pop_wood"][0]]
	for i in 20:
		snd.on_event({"e": "pop", "pow": 0.5, "surf": "wood", "v": 3.0, "pos": Vector3.ZERO, "t": float(i)})
	var last := ""
	var same := 0
	var wood := 0
	for p in _played(snd, "pop_"):
		if p.file == last:
			same += 1
		last = p.file
		wood += 1 if p.cat == "pop_wood" else 0
	check(same == 0, "the same recording twice running %d times" % same)
	check(wood >= 6, "wood sounds like wood only %d times in 20" % wood)


## The place is as loud as it is meant to be whatever take is used: beds are set by loudness, not by a gain.
func test_beds_are_set_by_loudness() -> void:
	var pl := PlaceSound.new()
	pl.breathe = 0.0
	holder.add_child(pl)
	await tree.process_frame
	for i in 600:
		pl.update(1.0 / 60.0, "open", 0.0)
	for c: String in pl.players:
		var want := float((PlaceSound.MIX["open"] as Dictionary).get(c, -80.0))
		if want < -70.0:
			continue
		# (what the bus's high-pass takes of it is given back before it)
		want += PlaceSound.BACK
		var got: float = pl.players[c].volume_db + float(pl.lufs.get(c, 0.0))
		check(absf(got - want) < 1.0, "%s plays at %.1f LUFS, meant %.1f" % [c, got, want])
	pl.queue_free()


## The delivered library has a recording for everything the game asks for.
func test_library_has_everything() -> void:
	var lib := SkateSound.read_library()
	if lib.is_empty():
		info["library"] = "not delivered yet"
		check(not FileAccess.file_exists("res://audio/sfx_manifest.json"), "manifest there but nothing read from it")
		return
	for c in SkateSound.WANTED:
		check(lib.has(c) and lib[c].size() > 0, "no recording for %s" % c)


## On the way out the players let go of their recordings while the last pictures are still drawn: nothing plays then.
func test_leaving_is_quiet() -> void:
	var was := Buses.real_mix
	Buses.real_mix = true
	var ps := PlaceSound.new()
	holder.add_child(ps)
	for i in 30:
		ps.update(1.0 / 60.0, "river", 0.8)
	if ps.players.is_empty():
		info.skipped = "no library"
		return
	Buses.leaving = true
	for c: String in ps.players:
		ps.players[c].stop()
		ps.players[c].stream = null
	for k: String in ["hall", "river", "pipe", "tunnel"]:
		for i in 60:
			ps.update(1.0 / 60.0, k, 0.5)
	var n := 0
	for c: String in ps.players:
		n += int(ps.players[c].playing)
	Buses.leaving = false
	Buses.real_mix = was
	check(n == 0, "%d beds went on playing on the way out" % n)
	var a: Array = await _rig(TestKit.new(holder))
	var snd: SkateSound = a[1]
	Buses.leaving = true
	var before := snd.played.size()
	snd.on_event({"e": "pop", "pos": Vector3.ZERO, "pow": 0.5, "surf": "concrete"})
	snd.update(1.0 / 60.0)
	Buses.leaving = false
	check(snd.played.size() == before, "a pop was played on the way out")


## Down a flight of stairs the board is heard at every tread, harder where it hits harder.
func test_stairs_are_heard() -> void:
	var a: Array = await _rig(TestKit.new(holder))
	var snd: SkateSound = a[1]
	var db: Array = []
	for imp in [2.0, 4.0, 6.0]:
		var n := snd.played.size()
		snd.on_event({"e": "step", "pos": Vector3.ZERO, "n": 1, "impact": imp})
		check(snd.played.size() > n, "a step with an impact of %.0f m/s was silent" % imp)
		if snd.played.size() > n:
			db.append(float(snd.played[-1].db))
	check(db.size() == 3 and db[0] < db[1] and db[1] < db[2], "harder is louder: %s" % [db])
