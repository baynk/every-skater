extends TestCase
## What real skating does to the ear and the game has to do too: nothing is heard twice in a row of takes, wheels follow speed
## and ground, a landing is a hit however softly it comes down, a grind is as loud as its own kind, its end is heard, the joints in
## the ground come as far apart as they are drawn, the place is there between the tricks, and the music stays under all of it.
## Written before the code it checks (round 2).

const F := Vector3(0, 0, -1)
const FRAME := 1.0 / 60.0

## a board pushed and flipped all day: these come again and again, so each needs takes enough
const OFTEN := {"pop_concrete": 8, "land_light": 8, "land_heavy": 8, "push": 6, "catch": 6, "flick": 6, "lock_metal": 8, "lock_concrete": 6, "grind_metal": 8,
	"grind_concrete": 6, "grind_coping": 5, "slide_ledge": 6, "slide_metal": 5, "kerb_bump": 6, "crack_one": 12, "coping_clack": 8, "board_tap": 8, "set_down": 8, "powerslide": 6,
	"bail": 5, "board_tumble": 8, "scrape": 5, "land_wood": 5, "land_sketchy": 5}


func _lib(n := 8) -> Dictionary:
	var lib := {}
	for c in SkateSound.WANTED:
		lib[c] = []
		for i in n:
			var w := AudioStreamWAV.new()
			w.format = AudioStreamWAV.FORMAT_16_BITS
			w.mix_rate = 8000
			var d := PackedByteArray()
			d.resize(16000)
			w.data = d
			if String(c).begins_with("roll_") and c != "roll_up":
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_end = 8000
			lib[c].append({"stream": w, "file": "%s_%d" % [c, i], "strength": ["light", "med", "heavy"][i % 3], "dur": 1.0, "centroid": 1000.0 + i * 200.0, "lufs": -20.0, "src": "%s_rec%d" % [c, i / 2]})
	return lib


func _rig(k: TestKit, n := 8) -> Array:
	var sim := await make_sim(k)
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.lib = _lib(n)
	snd.open(sim, 7)
	return [sim, snd]


func _go(sim: SkaterSim, snd: SkateSound, secs: float, script: Array = [], watch := Callable()) -> void:
	var inp := SimInput.new()
	var k := 0
	for f in int(secs * 60.0):
		var t := f * FRAME
		while k < script.size() and script[k][0] <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			for e in sim.events:
				snd.on_event(e)
				if watch.is_valid():
					watch.call(t, e)
			sim.events.clear()
		snd.update(FRAME)
		if watch.is_valid():
			watch.call(t, {})


func _played(snd: SkateSound, prefix: String) -> Array:
	return snd.played.filter(func(p): return String(p.cat).begins_with(prefix))


# ---- takes ----------------------------------------------------------------------------------------------------------------------

## Every take waits until most of the others have been heard.
func test_takes_wait_for_their_turn() -> void:
	var r := await _rig(TestKit.new(holder), 9)
	var snd: SkateSound = r[1]
	for i in 200:
		snd.on_event({"e": "pop", "pow": 0.5, "surf": "concrete", "v": 3.0, "pos": Vector3.ZERO})
	var seen: Array = _played(snd, "pop_").map(func(p): return p.file)
	var last := {}
	var least := 99
	for i in seen.size():
		if last.has(seen[i]):
			least = mini(least, i - int(last[seen[i]]))
		last[seen[i]] = i
	check(last.size() == 9, "only %d of 9 takes were heard in 200" % last.size())
	check(least >= 5, "a take came again after %d others of 9" % (least - 1))


## Nothing that happens as often as it does in a run is heard twice within ten seconds, if there are takes enough for it.
func test_nothing_twice_in_ten_seconds() -> void:
	var sim := await make_sim(TestKit.new(holder))
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.open(sim)
	if snd.lib.is_empty():
		info.skipped = "no library"
		return
	# two minutes: a trick every 2.4 s (pop, flick, catch, landing), every other one onto something
	var t := 0.0
	for i in 50:
		for q: Array in [[0.0, {"e": "pop", "pow": 0.8, "surf": "concrete", "v": 4.0}], [0.1, {"e": "flip", "id": "kickflip"}], [0.35, {"e": "catch", "clean": true}],
				[0.5, {"e": "land", "quality": 2, "impact": 3.8, "surf": "concrete"}]]:
			sim.time = t + float(q[0])
			var e: Dictionary = q[1]
			e.pos = Vector3.ZERO
			snd.on_event(e)
		t += 2.4
	var when := {}
	var twice := {}
	var n := 0
	for p in snd.played:
		n += 1
		if when.has(p.file) and p.t - float(when[p.file]) < 10.0:
			twice[p.cat] = int(twice.get(p.cat, 0)) + 1
		when[p.file] = p.t
	info["played"] = n
	info["twice"] = twice
	check(twice.is_empty(), "heard twice within ten seconds: %s" % [twice])


func test_there_are_takes_enough() -> void:
	var lib := SkateSound.read_library()
	if lib.is_empty():
		info.skipped = "no library"
		return
	for c: String in OFTEN:
		# (trucks on a coping are trucks on concrete: their takes stand in for each other)
		var n: int = lib.get(c, []).size()
		for d: String in SkateSound.ALSO.get(c, []):
			n += lib.get(d, []).size()
		check(n >= int(OFTEN[c]), "%d takes of %s, wanted %d" % [n, c, OFTEN[c]])


## The same event is never quite the same sound: a little louder or softer, a little higher or lower.
func test_takes_are_spread() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	for i in 60:
		snd.on_event({"e": "land", "quality": 2, "impact": 3.8, "surf": "concrete", "pos": Vector3.ZERO})
	var db: Array = _played(snd, "land_").map(func(p): return float(p.db))
	check(db.max() - db.min() > 0.8 and db.max() - db.min() < 4.0, "levels of one landing spread over %.2f dB" % (db.max() - db.min()))
	var pitch: Array = _played(snd, "land_").map(func(p): return float(p.get("pitch", 1.0)))
	check(pitch.max() / pitch.min() > 1.02 and pitch.max() / pitch.min() < 1.14, "pitches of one landing spread over %.3f" % (pitch.max() / pitch.min()))


# ---- hits -----------------------------------------------------------------------------------------------------------------------

## A landing in a transition comes down at 1 to 2 m/s: it is still a hit, and harder ones are louder all the way up.
func test_soft_landings_are_heard_and_hard_ones_are_louder() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	var db: Array = []
	for imp in [0.8, 1.5, 2.5, 3.8, 5.0, 7.0, 9.0]:
		snd.played.clear()
		var sum := 0.0
		for i in 12:
			snd.played.clear()
			snd.on_event({"e": "land", "quality": 2, "impact": imp, "surf": "concrete", "pos": Vector3.ZERO})
			# (a heavy one may be more than one recording)
			var pw := 0.0
			for p in _played(snd, "land_"):
				pw += db_to_linear(float(p.db)) ** 2
			sum += 10.0 * log(pw) / log(10.0)
		db.append(sum / 12.0)
	info["levels"] = db
	for i in db.size() - 1:
		check(db[i + 1] > db[i] - 0.3, "landings do not get louder with impact: %s" % [db])
	check(db[0] > db[3] - 8.0, "a landing in a transition is %.1f dB under one on the flat" % (db[3] - db[0]))
	check(db[-1] > db[3] + 1.0, "a slam down of 9 m/s is no louder than an ollie: %s" % [db])


## In a jump legs bring the board up under him, and it falls back alone: what is heard is the board, not only what his body brings.
## (Real ollies: 0.88 m and 0.60 s; a stone from there comes down with 4.2 m/s, his body with 2.9.)
func test_a_jump_slaps_down_as_high_as_it_was() -> void:
	for q: Array in [["a tap", 0.06, 2.4, 3.4], ["a full ollie", 1.1, 3.6, 4.5]]:
		var k := TestKit.new(holder)
		k.plane("smooth", -60, -60, 60, 60)
		var r := await _rig(k)
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.reset(Vector3(0, 0, 40), F, 5.0)
		sim.push_rest = 9.0
		var ev: Array = []
		_go(sim, snd, 2.6, [[0.3, "pop", true], [0.3 + q[1], "pop", false]], func(_t, e):
			if e.get("e", "") == "land": ev.append(e))
		check(ev.size() == 1, "%s: %d landings" % [q[0], ev.size()])
		if ev.size() == 1:
			info[q[0]] = [snappedf(ev[0].height, 0.01), snappedf(ev[0].air, 0.01), snappedf(ev[0].impact, 0.01), snappedf(SkateSound.slap(ev[0]), 0.01)]
			between(SkateSound.slap(ev[0]), q[2], q[3], "%s (%.2f m) comes down with, m/s" % [q[0], ev[0].height])
			check(SkateSound.slap(ev[0]) > float(ev[0].impact) + 0.4, "%s: no more than his body brings (%.2f)" % [q[0], ev[0].impact])
		snd.queue_free()
	between(SkateSound.slap({"e": "land", "kind": "pop", "impact": 6.9, "height": 0.88, "drop": 2.0}), 7.0, 8.0, "a jump down two metres, m/s")
	near(SkateSound.slap({"e": "land", "kind": "roll", "impact": 5.0, "height": 0.0, "drop": 1.3}), 5.0, 0.01, "rolled off an edge, m/s")
	near(SkateSound.slap({"e": "land", "kind": "end", "impact": 3.0, "height": 0.1, "drop": 0.4}), 3.0, 0.01, "off the end of a rail, m/s")


## Nothing is turned down so far that it is not there: how far each kind of hit is meant to stand over wheels at 5.5 m/s on smooth ground.
func test_hits_stand_over_the_wheels() -> void:
	if not FileAccess.file_exists("res://audio/sfx_manifest.json"):
		info.skipped = "no library"
		return
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sfx_manifest.json"))
	var sums := {}
	for f in m.files:
		if f.kind == "oneshot" and bool(f.get("skating", false)) and f.has("env_dbfs"):
			if not sums.has(f.category):
				sums[f.category] = []
			sums[f.category].append(float(f.env_dbfs))
	check(sums.has("pop_concrete"), "the manifest does not say how loud the hits of its files are (env_dbfs)")
	var wheels := float(SkateSound.ROLL_AT["smooth"])
	# dB over the wheels: what films of real skating have (tools/audio/real_events.py): pop 19 (5..24), landing 24 (15..28), lock 19 (15..20)
	for q: Array in [["pop_concrete", 15.0], ["land_light", 14.0], ["land_heavy", 14.0], ["lock_metal", 13.0], ["lock_concrete", 12.0], ["coping_clack", 11.0], ["catch", 4.0], ["flick", 2.0], ["push", 3.0]]:
		if not sums.has(q[0]):
			continue
		var l: Array = sums[q[0]]
		l.sort()
		var over: float = float(l[l.size() / 2]) + minf(float(SkateSound.TRIM[q[0]]) + SkateSound.NEAR, SkateSound.MOST) - SkateSound.NEAR - wheels
		info[q[0]] = snappedf(over, 0.1)
		check(over >= q[1], "%s stands %.1f dB over the wheels, wanted %.0f" % [q[0], over, q[1]])


func test_hits_begin_at_once_and_no_voice_is_far_to_one_side() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	# (the engine's players in space fade the first 11 ms of everything in; a plain player is not panned at all)
	check(snd.find_children("*", "AudioStreamPlayer3D", true, false).is_empty(), "players in space")
	var n := {}
	for c in snd.find_children("*", "AudioStreamPlayer", true, false):
		n[c.bus] = int(n.get(c.bus, 0)) + 1
		check(AudioServer.get_bus_index(c.bus) >= 0 and (c.bus == "Skate" or AudioServer.get_bus_send(AudioServer.get_bus_index(c.bus)) == "Skate"), "a voice on bus %s" % c.bus)
	check(int(n.get("Hits", 0)) == SkateSound.VOICES and int(n.get("Wheels", 0)) >= 8 and int(n.get("Room", 0)) >= 8, "voices: %s" % [n])


## He is heard where he is in the picture: in its middle in the middle, at its side a little to that side, and it does not jump.
func test_he_is_heard_where_he_is_in_the_picture() -> void:
	var cam := Camera3D.new()
	holder.add_child(cam)
	cam.global_position = Vector3(0, 1.2, 5)
	cam.look_at(Vector3(0, 1, 0))
	near(SkateSound.in_picture(cam, Vector3(0, 0, 0)), 0.0, 0.01, "in the middle")
	check(SkateSound.in_picture(cam, Vector3(3, 0, 0)) > 0.3 and SkateSound.in_picture(cam, Vector3(-3, 0, 0)) < -0.3, "to the side: %.2f" % SkateSound.in_picture(cam, Vector3(3, 0, 0)))
	var f: AudioEffectPanner = AudioServer.get_bus_effect(AudioServer.get_bus_index("Skate"), 0)
	f.pan = 0.0
	var most := 0.0
	var last := 0.0
	for i in 60:
		Buses.pan(1.0, FRAME)
		most = maxf(most, absf(f.pan - last))
		last = f.pan
	between(f.pan, 0.2, 0.5, "at the right edge of the picture, pan")
	check(most < 0.08, "it jumps by %.2f" % most)
	for i in 120:
		Buses.pan(0.0, FRAME)
	near(f.pan, 0.0, 0.01, "back in the middle")
	cam.queue_free()


## The camera is higher and farther (Ryan: 1.9 m up, 4.2 m back, as Tony Hawk's: n353): over the ten windows of the sound pairs the lens is 4.7 m off where it was 2.7 m in round 7 when he rides, 3.8 for 2.4 in a grind, and as far as before in big airs (5.5 to 7 m) and
## where he lies (1.8 m; tests/cam_move.gd on final7 and on n353). The skating would go 4.5 dB down under the place and the music. How far it is heard from (`hears`) follows the lens only weakly from 2.2 m on, so that it is as loud as it was in round 7; round 7's levels
## are the rule. Nothing jumps as the lens moves, and right at the board and far off nothing is changed.
## Limits that are others than for n352 (3.5 m; Dec 1, 17:40), and why: the lens and what it was in round 7 are n353's; far airs (6.2, 6.6 m) may be 3.2 dB louder than in round 7 (0.9 and 0.8 before: between 4.8 m, which is heard from 2.8, and 8 m the way back is
## longer now, and steeper it would pump: it goes no quicker with the lens than round 7's did); 1.76 m, where he lies, 0.9 (0.2 before: the lens is nearer there itself, nothing is changed at that distance); at 4.4 m against round 7 at 4.4 m up to 4.6 dB (2.2 before: it is heard from 2.7 m).
func test_the_skating_is_as_loud_as_it_was_from_the_farther_camera() -> void:
	var w := func(d: float) -> float: return SkateSound.at_ear(-9.0, d, SkateSound.MOST)
	var now := func(d: float) -> float: return SkateSound.at_ear(-9.0, SkateSound.hears(d), SkateSound.MOST)
	for d: float in [0.4, 1.2, 1.9, 2.2]:
		near(SkateSound.hears(d), d, 0.001, "heard from, m, with the lens %.1f m off" % d)
	for d: float in [8.0, 12.0, 30.0, 80.0]:
		near(SkateSound.hears(d), d, 0.001, "heard from, m, with the lens %.1f m off" % d)
	# (lens now, lens in round 7 in the same pictures, dB they may differ by): rides, rides at a walking pace's camera, walls, grinds (windows, whole runs), airs (middle), where he lies, big airs
	for q: Array in [[4.68, 2.72, 0.4], [4.43, 2.58, 0.4], [4.53, 2.73, 0.4], [3.77, 2.38, 0.9], [4.0, 2.51, 0.9], [4.62, 2.9, 1.2], [4.69, 3.04, 1.2], [1.76, 1.93, 0.9], [6.16, 5.99, 3.2], [6.64, 6.58, 3.2]]:
		near(now.call(q[0]), w.call(q[1]), q[2], "with the lens at %.2f m as it was at %.2f m, dB" % [q[0], q[1]])
	info["against round 7 at the same distance, dB: 1.2 2.6 3.6 4.4 4.7 5.5 6.2 7.0 m"] = [1.2, 2.6, 3.6, 4.4, 4.7, 5.5, 6.2, 7.0].map(func(d: float): return snappedf(now.call(d) - w.call(d), 0.01))
	between(now.call(2.6) - w.call(2.6), -0.1, 1.2, "with the lens at 2.6 m against round 7 at 2.6 m, dB")
	for d: float in [4.2, 4.5, 4.9]:
		between(now.call(d) - w.call(2.72), -0.6, 0.9, "with the lens at %.1f m against round 7's usual 2.72 m, dB" % d)
	between(now.call(4.4) - w.call(4.4), 0.0, 4.6, "with the lens at 4.4 m against round 7 at 4.4 m, dB")
	# (Settings, Distance: 0.86, 1.22 and 1.5 times as far. What is farther off is softer, but the skating is not gone)
	between(now.call(0.86 * 4.68) - now.call(4.68), 0.3, 1.5, "Near against Usual, dB")
	between(now.call(1.22 * 4.68) - now.call(4.68), -3.0, -1.0, "Far against Usual, dB")
	between(now.call(1.5 * 4.68) - now.call(4.68), -6.5, -3.0, "Farther against Usual, dB")
	# no step and no turning back
	var last := 0.0
	var most := 0.0
	for i in range(30, 1500):
		var d := 0.01 * i
		var h := SkateSound.hears(d)
		check(h > last, "from %.2f m on it is heard nearer as the lens goes away" % d)
		if i > 30:
			most = maxf(most, absf(now.call(d) - now.call(d - 0.01)))
		last = h
		if d > 1.0:
			check(absf(now.call(d) - now.call(d - 0.01)) < 0.09, "at %.2f m it jumps by %.3f dB a centimetre" % [d, now.call(d) - now.call(d - 0.01)])
	# (a big air over the lip: the lens goes from 4.6 to 7 m, a tunnel pulls it in to 1.6 m; the quickest it moved over the ten runs, 0.16 m in a picture, in round 7 as in n353)
	for q: Array in [[4.6, 7.0, 0.27], [7.0, 4.6, 0.27], [3.5, 6.5, 0.32], [6.5, 3.5, 0.32], [4.6, 1.6, 0.32], [3.5, 1.6, 0.2]]:
		var n := int(60.0 * q[2])
		for i in n:
			var a: float = lerpf(q[0], q[1], float(i) / n)
			var b: float = lerpf(q[0], q[1], float(i + 1) / n)
			check(absf(now.call(b) - now.call(a)) < 0.9, "the lens goes from %.1f to %.1f m: the level by %.2f dB in a picture" % [a, b, now.call(b) - now.call(a)])
	# nothing is louder than it could be in round 7: the ceilings are the same
	near(SkateSound.at_ear(9.0, SkateSound.hears(0.3)), SkateSound.HIT_MOST - 3.0, 0.1, "the loudest hit, right at the ear, dB")


## ... and it is what the players are set by: wheels, grinds, ticks and the hits, where they were.
func test_the_players_are_set_by_how_far_it_is_heard_from() -> void:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	var cam := Camera3D.new()
	holder.add_child(cam)
	cam.make_current()
	sim.reset(Vector3(0, 0, 40), F, 5.0)
	for d: float in [1.2, 2.6, 3.5, 4.4, 4.7, 6.2, 9.0]:
		cam.global_position = sim.pos + Vector3.UP * 0.05 + Vector3(0, 0, d)
		snd.update(FRAME)
		near(snd._far, SkateSound.hears(d), 0.02, "with the lens %.1f m off it is heard from, m" % d)
		snd.played.clear()
		var at := sim.pos + Vector3.UP * 0.05
		snd.on_event({"e": "pop", "pow": 0.8, "surf": "concrete", "v": 4.0, "pos": at})
		var p: Dictionary = _played(snd, "pop_")[0]
		var of: Array = snd._pool.filter(func(q): return q.stream != null and String(p.file) != "" and absf(q.volume_db - SkateSound.at_ear(float(p.db), SkateSound.hears(d))) < 0.1)
		check(of.size() >= 1, "with the lens %.1f m off no player has the level of a pop that is heard from %.2f m" % [d, SkateSound.hears(d)])
		snd._follow()
		of = snd._pool.filter(func(q): return q.stream != null and absf(q.volume_db - SkateSound.at_ear(float(p.db), SkateSound.hears(d))) < 0.1)
		check(Buses.real_mix == false or of.size() >= 1, "it does not stay so")
		for q in snd._pool:
			q.stream = null
	holder.remove_child(cam)
	cam.queue_free()


## A hit is over in a hundredth of a second, and the engine's players in space fade the first hundredth of everything in (a mix block: the click of a
## tail came out 6 dB softer and round). Hits are played by plain players, as loud as one in space would have them for what is in front of the camera.
func test_hits_are_not_faded_in() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	check(snd._pool.size() == SkateSound.VOICES, "%d players for hits" % snd._pool.size())
	for p in snd._pool:
		check(p is AudioStreamPlayer and p.bus == "Hits", "a hit is played by %s on bus %s" % [p.get_class(), p.bus])
	near(SkateSound.at_ear(0.0, 3.4), 0.0, 0.4, "a player three and a half metres off, dB")
	near(SkateSound.at_ear(3.0, 0.2, SkateSound.MOST), SkateSound.MOST - 3.0, 0.1, "... wheels too, dB")
	near(SkateSound.at_ear(0.0, 6.8) - SkateSound.at_ear(0.0, 3.4), -6.4, 0.4, "twice as far, dB")
	near(SkateSound.at_ear(4.0, 0.2), SkateSound.HIT_MOST - 3.0, 0.1, "right at the ear it is as loud as it goes, dB")
	check(SkateSound.at_ear(0.0, 95.0) <= -75.0, "heard 95 m away: %.0f dB" % SkateSound.at_ear(0.0, 95.0))
	# what is told is the level before the distance
	snd.played.clear()
	snd.on_event({"e": "pop", "pow": 0.8, "surf": "concrete", "v": 4.0, "pos": Vector3.ZERO})
	var p: Dictionary = _played(snd, "pop_")[0]
	var of: Array = snd._pool.filter(func(q): return q.stream != null and q.volume_db > -60.0)
	# (two: a second take plays under the first, 8 dB softer)
	check(of.size() in [1, 2], "%d players for one pop" % of.size())
	if of.size() == 1:
		near(of[0].volume_db, SkateSound.at_ear(float(p.db), 3.4), 0.1, "the player of the pop, dB")


## A recording may begin before its blow (one truck, then both): the blow is heard within a hundredth of its picture all the same.
func test_hits_are_heard_soon() -> void:
	var lib := SkateSound.read_library()
	if lib.is_empty():
		info.skipped = "no library"
		return
	var n := 0
	var late := 0
	for c: String in SkateSound.HITS:
		for t: Dictionary in lib.get(c, []):
			n += 1
			var blow := float(t.hit_at)
			var a := SkateSound.begins(c, t, false)
			var b := SkateSound.begins(c, t, true)
			check(a >= 0.0 and a <= b + 1e-6 and b <= blow + 1e-6, "%s is begun at %.3f or %.3f, its blow is at %.3f" % [t.file, a, b, blow])
			check(blow - a <= 0.014, "%s is heard %.0f ms after it happens" % [t.file, (blow - a) * 1000.0])
			check(blow - b <= 0.014, "%s is heard %.0f ms after it happens, wanted at once" % [t.file, (blow - b) * 1000.0])
			late += 1 if blow > 0.03 else 0
	info["hits"] = n
	info["with a blow later than 30 ms"] = late
	check(n > 60, "%d hits" % n)


## The loudest 10 ms of an event, dB: of all its recordings together, which begin at the same time (middle of `n`).
func _loud(snd: SkateSound, e: Dictionary, n := 24) -> float:
	var env := {}
	for c in snd.lib:
		for t in snd.lib[c]:
			env[t.file] = float(t.get("env", -12.0))
	var all: Array = []
	for i in n:
		snd.played.clear()
		var q := e.duplicate()
		q.pos = Vector3.ZERO
		snd.sim.time += 12.0
		snd.on_event(q)
		var pw := 0.0
		for p in snd.played:
			# (a grind is not yet there when its lock is heard)
			if not String(p.cat).begins_with("grind_"):
				pw += pow(10.0, (float(env.get(p.file, -12.0)) + float(p.db)) / 10.0)
		snd.hush()
		all.append(10.0 * log(maxf(pw, 1e-9)) / log(10.0))
	all.sort()
	return all[n / 2]


const FLAT := {"e": "land", "quality": 2, "impact": 2.9, "height": 0.88, "drop": 0.0, "kind": "pop", "surf": "concrete", "air": 0.6, "vert": false}


## How loud hits are against each other, as in films of real skating (tools/audio/hit_levels.py), dB of the loudest 10 ms against the pop of the same trick:
## a landing on the flat +2.4 (0.3 to 4.8, ten of them), a lock on stone +0.2 (-0.7 to 1.8); rolled or slid off something with no pop the landing is
## 4 to 9 under one on the flat (nine of them).
func test_hits_stand_to_each_other_as_in_films() -> void:
	var sim := await make_sim(TestKit.new(holder))
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.open(sim)
	if snd.lib.is_empty():
		info.skipped = "no library"
		return
	var pop := _loud(snd, {"e": "pop", "pow": 0.8, "surf": "concrete", "v": 4.0})
	var flat := _loud(snd, FLAT)
	var got := {"landing on the flat": flat - pop}
	between(flat - pop, 0.9, 4.4, "a landing on the flat against its pop, dB")
	for q: Array in [["off a ledge", {"kind": "end", "impact": 2.6, "height": 0.02, "drop": 0.4}, 3.5, 9.0], ["off something half a metre high", {"kind": "roll", "impact": 3.0, "height": 0.02, "drop": 0.5}, 3.0, 9.0]]:
		var e := FLAT.duplicate()
		e.merge(q[1], true)
		var l := _loud(snd, e)
		got[q[0]] = l - pop
		between(flat - l, q[2], q[3], "%s, under a landing on the flat, dB" % q[0])
	var down := FLAT.duplicate()
	down.merge({"impact": 4.4, "drop": 0.6}, true)
	var big := FLAT.duplicate()
	big.merge({"impact": 6.9, "drop": 2.0}, true)
	var tap := FLAT.duplicate()
	tap.merge({"impact": 1.3, "height": 0.15, "air": 0.3}, true)
	var up := FLAT.duplicate()
	up.merge({"impact": 2.2, "drop": -0.45}, true)
	got["jumped down half a metre"] = _loud(snd, down) - pop
	got["jumped down two metres"] = _loud(snd, big) - pop
	got["a hop of 15 cm"] = _loud(snd, tap) - pop
	got["up on to something"] = _loud(snd, up) - pop
	check(got["jumped down half a metre"] > got["landing on the flat"] - 0.3, "half a metre down is softer than the flat: %s" % [got])
	check(got["jumped down two metres"] > got["landing on the flat"] + 1.2, "two metres down are not felt: %s" % [got])
	check(got["a hop of 15 cm"] < got["landing on the flat"] - 3.0, "a hop bangs: %s" % [got])
	# (five of them in films: -0.1, from -0.8 to 1.6)
	between(got["up on to something"], -1.6, 2.2, "a landing up on to something against its pop, dB")
	var lock := _loud(snd, {"e": "lock", "surf": "granite", "kind": "ledge", "type": "5050", "speed": 5.0})
	var steel := _loud(snd, {"e": "lock", "surf": "steel", "kind": "rail", "type": "5050", "speed": 5.0})
	got["lock on stone"] = lock - pop
	got["lock on steel"] = steel - pop
	between(lock - pop, -1.6, 2.2, "a lock on stone against the pop, dB")
	between(steel - pop, 0.0, 6.0, "a lock on steel against the pop, dB")
	info["against the pop, dB"] = got


## The samples of one of the game's recordings, 48 kHz, -1..1.
var _wavs := {}


func _samples(file: String) -> PackedFloat32Array:
	if not _wavs.has(file):
		var b := FileAccess.get_file_as_bytes(file)
		var k := 12
		while k + 8 <= b.size() and b.slice(k, k + 4).get_string_from_ascii() != "data":
			k += 8 + b.decode_u32(k + 4)
		var out := PackedFloat32Array()
		var n := mini(b.decode_u32(k + 4) / 2, 12000)
		out.resize(n)
		for i in n:
			out[i] = b.decode_s16(k + 8 + 2 * i) / 32768.0
		_wavs[file] = out
	return _wavs[file]


## dB the last limiter takes off what was just played all at once, as it is heard 3.4 m away with the volume of the settings (Skate -1.8; Buses: +1, ceiling -1).
func _limited(snd: SkateSound) -> float:
	var sum := PackedFloat32Array()
	sum.resize(3600)                       # 75 ms
	# (the second takes under the hits are played as well)
	for p in snd.played + snd.layers:
		if not String(p.file).ends_with(".wav") or String(p.cat).begins_with("grind_") or String(p.cat).begins_with("slide_"):
			continue
		var x := _samples(p.file)
		var g := db_to_linear(SkateSound.at_ear(float(p.db), 3.4) - 1.8 + 1.0 + 1.0)
		var step := float(p.get("pitch", 1.0))
		var at := float(p.get("from", 0.0)) * 48000.0
		for i in sum.size():
			var j := int(at)
			if j >= x.size():
				break
			sum[i] += x[j] * g
			at += step
	var most := 0.0
	for v in sum:
		most = maxf(most, absf(v))
	return maxf(linear_to_db(maxf(most, 1e-6)), 0.0)


## The last limiter is a wall for what is seldom: it takes 3 dB off a hit at the most, but for one in ten of those from two metres up (it lets go over 0.12 s, so
## more is heard as a hole in the wheels and the music).
func test_no_hit_leans_on_the_limiter() -> void:
	var sim := await make_sim(TestKit.new(holder))
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.open(sim)
	if snd.lib.is_empty():
		info.skipped = "no library"
		return
	var big := {"impact": 6.9, "drop": 2.0, "air": 1.0}
	for q: Array in [["pop", {"e": "pop", "pow": 1.0, "surf": "concrete", "v": 5.0}, 3.0], ["flat", FLAT, 3.0], ["half a metre down", {"impact": 4.4, "drop": 0.6}, 3.0], ["two metres down", big, 3.0],
			["two metres down on wood", {"impact": 6.9, "drop": 2.0, "surf": "wood"}, 3.0], ["an air of 1.7 s", {"impact": 1.6, "vert": true, "air": 1.7, "height": 0.0, "kind": "lip"}, 3.0], ["a landing that goes wrong", {"impact": 5.0, "quality": 0}, 3.0],
			["a lock on stone", {"e": "lock", "surf": "granite", "kind": "ledge", "type": "5050", "speed": 7.0}, 3.0], ["a lock on steel", {"e": "lock", "surf": "steel", "kind": "rail", "type": "5050", "speed": 7.0}, 3.0]]:
		var e: Dictionary = q[1].duplicate() if q[1].has("e") else FLAT.merged(q[1], true)
		var all: Array = []
		for i in 30:
			snd.played.clear()
			snd.layers.clear()
			snd.sim.time += 12.0
			var o := e.duplicate()
			o.pos = Vector3.ZERO
			snd.on_event(o)
			all.append(_limited(snd))
			snd.hush()
		all.sort()
		info[q[0]] = [snappedf(all[15], 0.1), snappedf(all[27], 0.1), snappedf(all[-1], 0.1)]
		check(all[27] <= q[2], "%s: the limiter takes off %.1f dB (nine in ten no more than %.1f)" % [q[0], all[27], q[2]])
		check(all[-1] <= 4.0, "%s: the limiter takes off %.1f dB once in 30" % [q[0], all[-1]])


## Two recordings of one landing are two trucks: the second blow comes a moment after the first and is softer, for two blows on one sample are only the limiter's.
func test_a_big_landing_is_two_blows() -> void:
	var sim := await make_sim(TestKit.new(holder))
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.open(sim)
	if snd.lib.is_empty():
		info.skipped = "no library"
		return
	var by := {}
	for c: String in ["land_light", "land_heavy"]:
		for t: Dictionary in snd.lib[c]:
			by[t.file] = t
	for q: Dictionary in [FLAT.merged({"impact": 6.9, "drop": 2.0, "air": 1.0}, true), FLAT.merged({"impact": 1.6, "vert": true, "air": 1.7, "height": 0.0, "kind": "lip"}, true)]:
		for i in 12:
			snd.played.clear()
			snd.layers.clear()
			snd.sim.time += 12.0
			var e := q.duplicate()
			e.pos = Vector3.ZERO
			snd.on_event(e)
			var both := _played(snd, "land_")
			check(both.size() == 2, "%d recordings" % both.size())
			if both.size() != 2:
				continue
			var blow: Array = both.map(func(p): return (float(by[p.file].hit_at) - float(p.from)) / float(p.pitch))
			between(blow[1] - blow[0], 0.006, 0.020, "the second blow after the first, s")
			check(blow[0] <= 0.014, "the first blow comes after %.3f s" % blow[0])


## A landing has weight (films of real skating have it 8 dB under the whole of the hit below 300 Hz on the flat, ours had 12): the harder he comes down the more, as the landing itself and not after it; a soft one, and one off a low ledge with no pop, has none.
func test_landings_have_weight() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	var got := {}
	for q: Array in [["a hop", {"impact": 1.3, "height": 0.15, "air": 0.3}], ["off a ledge", {"kind": "end", "impact": 2.6, "height": 0.02, "drop": 0.4}], ["flat", {}], ["half a metre down", {"impact": 4.4, "drop": 0.6}], ["two metres down", {"impact": 6.9, "drop": 2.0}],
			["an air of 1.7 s", {"impact": 1.6, "vert": true, "air": 1.7, "height": 0.0, "kind": "lip"}]]:
		var sum := 0.0
		var n := 0
		for i in 12:
			snd.played.clear()
			var e := FLAT.merged(q[1], true)
			e.pos = Vector3.ZERO
			snd.on_event(e)
			for p in _played(snd, "thump"):
				n += 1
				sum += float(p.db)
				check(absf(float(p.t) - float(_played(snd, "land_")[0].t)) < 1e-6, "%s: the weight comes after it" % q[0])
		got[q[0]] = snappedf(sum / n, 0.1) if n > 0 else null
		check(n == 0 or n == 12, "%s: %d of 12 have weight" % [q[0], n])
	info["weight, dB"] = got
	check(got["a hop"] == null and got["off a ledge"] == null, "a soft one has weight: %s" % [got])
	for c: String in ["flat", "half a metre down", "two metres down", "an air of 1.7 s"]:
		check(got[c] != null, "%s has no weight: %s" % [c, got])
	if got["flat"] != null and got["two metres down"] != null and got["half a metre down"] != null:
		check(got["half a metre down"] > got["flat"] + 0.2 and got["two metres down"] > got["flat"] + 1.0, "not by how hard it is: %s" % [got])


## Two metres down is more than one recording, a heavy one among them, and no landing is the one before it.
func test_landings_are_not_all_the_same() -> void:
	var sim := await make_sim(TestKit.new(holder))
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.open(sim)
	if snd.lib.is_empty():
		info.skipped = "no library"
		return
	for q: Array in [["flat", FLAT, 6, "land_"], ["two metres", {"e": "land", "quality": 2, "impact": 6.9, "height": 0.88, "drop": 2.0, "kind": "pop", "surf": "concrete", "air": 1.0, "vert": false}, 6, "land_heavy"]]:
		var last := {}
		var kinds := {}
		for i in 24:
			snd.played.clear()
			snd.sim.time += 2.0
			var e: Dictionary = q[1].duplicate()
			e.pos = Vector3.ZERO
			snd.on_event(e)
			var now := {}
			for p in snd.played:
				now[p.file] = true
				check(not last.has(p.file), "%s: %s is heard twice running" % [q[0], p.file])
				if String(p.cat).begins_with(q[3]):
					kinds[p.file] = true
			last = now
			if q[0] == "two metres":
				check(_played(snd, "land_heavy").size() >= 1 and snd.played.size() >= 2, "two metres down is %s" % [snd.played.map(func(p): return p.cat)])
		check(kinds.size() >= int(q[2]), "%s: only %d different recordings in 24" % [q[0], kinds.size()])


## One size: in ten moments a hop on the flat landed at 1.3 to 2 dB and a gap of two metres and a half at 1.5 (three judges: "a big gap lands no harder than a kerb"). What comes down harder is louder by more, has more weight, rings longer and
## rattles after it; a soft one is short and dry.
func test_a_gap_lands_harder_than_a_kerb() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	var got := {}
	for q: Array in [["hop", {"impact": 1.3, "height": 0.15, "air": 0.3}], ["flat", {}], ["gap", {"impact": 7.1, "height": 0.9, "drop": 2.5, "air": 1.1}]]:
		var sum := 0.0
		var tail := 0.0
		var after := 0
		for i in 24:
			snd.played.clear()
			snd._fades.clear()
			snd.sim.time += 12.0
			var e := FLAT.merged(q[1], true)
			e.pos = Vector3.ZERO
			snd.on_event(e)
			var pw := 0.0
			for p in snd.played:
				pw += pow(10.0, float(p.db) / 10.0)
			sum += 10.0 * log(pw) / log(10.0)
			var cut: Array = snd._fades.map(func(f): return float(f.left))
			tail += cut.min() if not cut.is_empty() else 1.0
			snd.sim.grounded = true
			snd.sim.state = SkaterSim.S.RIDE
			var n := snd.played.size()
			for k in 14:
				snd.update(FRAME)
			after += 1 if _played(snd, "set_down").size() > 0 else 0
			snd.hush()
		got[q[0]] = [snappedf(sum / 24.0, 0.1), snappedf(tail / 24.0, 0.01), after]
	info["level, tail s, how often something rattles after it (of 24)"] = got
	check(got.gap[0] > got.flat[0] + 3.0, "a gap is only %.1f dB over the flat" % (got.gap[0] - got.flat[0]))
	check(got.flat[0] > got.hop[0] + 3.0, "the flat is only %.1f dB over a hop" % (got.flat[0] - got.hop[0]))
	check(got.hop[1] < 0.10 and got.flat[1] < 0.30 and got.flat[1] > got.hop[1] + 0.03 and got.gap[1] > 0.4, "tails: %s" % [got])
	check(got.gap[2] >= 12 and got.hop[2] == 0 and got.flat[2] == 0, "what rattles after it: %s" % [got])


## Every session (and every clip) began with the same takes in the same order: seed 7. With somebody listening it is another order every time; without a screen (tests) it stays the same.
func test_no_session_begins_like_the_last() -> void:
	var of: Array = []
	for seed_ in [1, 2, 0, 0]:
		var k := TestKit.new(holder)
		var sim := await make_sim(k)
		var snd := SkateSound.new()
		holder.add_child(snd)
		snd.lib = _lib(8)
		snd.open(sim, seed_)
		for i in 10:
			snd.sim.time += 3.0
			snd.on_event({"e": "pop", "pow": 0.8, "surf": "concrete", "v": 4.0, "pos": Vector3.ZERO})
		of.append(_played(snd, "pop_").map(func(p): return p.file))
		snd.queue_free()
	check(of[0] != of[1], "two seeds play the same: %s" % [of[0]])
	check(Buses.real_mix or of[2] == of[3], "without a screen it is not the same every time")


## Down from two metres and a half in a transition: what is taken along is not felt, but what he comes down on is heard.
func test_a_big_air_comes_down_hard() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	var got := {}
	for air: float in [0.4, 1.0, 1.7]:
		var sum := 0.0
		for i in 12:
			snd.played.clear()
			snd.on_event({"e": "land", "quality": 2, "impact": 1.4, "surf": "smooth", "vert": true, "air": air, "pos": Vector3.ZERO})
			var pw := 0.0
			for p in _played(snd, "land_"):
				pw += db_to_linear(float(p.db)) ** 2
			sum += 10.0 * log(pw) / log(10.0)
		got[air] = sum / 12.0
	info["levels"] = got
	check(got[1.0] > got[0.4] + 1.0 and got[1.7] > got[1.0] + 2.0, "an air of 1.7 s comes down like one of 0.4 s: %s" % [got])
	check(got[1.7] > got[0.4] + 4.0, "an air of 1.7 s comes down like one of 0.4 s: %s" % [got])


## Off the lip the coping is heard, then the wheels spinning on by themselves, quieter than on the ground; a hand that takes the board is
## heard; with the landing the spinning is over.
func test_a_long_air_is_not_dead() -> void:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.state = SkaterSim.S.AIR
	sim.vel = Vector3(0, 5, 0)
	snd.on_event({"e": "air", "kind": "lip", "vert": true, "pos": Vector3.ZERO})
	for i in 30:
		snd.update(FRAME)
	check(_played(snd, "coping_clack").size() >= 1, "the lip is silent")
	check(snd.spin_heard() > -52.0 and snd.spin_heard() < float(SkateSound.ROLL_AT["smooth"]) - 4.0, "wheels in the air at %.1f LUFS" % snd.spin_heard())
	var n := snd.played.size()
	snd.on_event({"e": "grab", "id": "indy", "pos": Vector3.ZERO})
	check(snd.played.size() > n, "the hand on the board is silent")
	for i in 70:
		snd.update(FRAME)
	check(snd.spin_heard() > -56.0, "wheels stop in the air after 1.7 s: %.1f LUFS" % snd.spin_heard())
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	for i in 6:
		snd.update(FRAME)
	check(snd.spin_heard() < -58.0, "the wheels spin on after the landing: %.1f LUFS" % snd.spin_heard())
	# in a big air (8 m/s, 1.8 s) they keep turning: measured, the air of our moments lay 14 dB (with the place) and 22 dB (without) under the rolling, films and games 9 to 13
	sim.vel = Vector3(0, 6, -8)
	sim.grounded = false
	sim.state = SkaterSim.S.AIR
	snd.on_event({"e": "air", "kind": "lip", "vert": true, "pos": Vector3.ZERO})
	var lev := []
	for i in 108:
		snd.update(FRAME)
		if i == 30 or i == 107:
			lev.append(snd.spin_heard())
	check(float(lev[0]) > -39.0, "wheels in a big air at %.1f LUFS after half a second" % lev[0])
	check(float(lev[0]) - float(lev[1]) < 4.0, "they die away by %.1f dB in 1.3 s" % (float(lev[0]) - float(lev[1])))
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	for i in 6:
		snd.update(FRAME)
	check(snd.spin_heard() < -58.0, "the wheels spin on after the landing: %.1f LUFS" % snd.spin_heard())
	# a little hop has no time for it
	sim.state = SkaterSim.S.AIR
	snd.on_event({"e": "air", "kind": "pop", "vert": false, "pos": Vector3.ZERO})
	for i in 4:
		snd.update(FRAME)
	check(snd.spin_heard() < -50.0, "spinning is heard at once after a pop: %.1f LUFS" % snd.spin_heard())


## A fall is more than its slam: shoes that come to the ground and hands that catch him are heard, softer, and not a dozen of them at once.
func test_a_fall_is_more_than_its_slam() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	snd.on_event({"e": "bail", "why": "test", "pos": Vector3.ZERO})
	snd.on_thud(4.0, Vector3.ZERO, Fall.PELVIS)
	check(_played(snd, "bail").size() == 1, "no slam")
	snd.played.clear()
	for i in 4:
		snd.on_thud(1.6, Vector3.ZERO, Fall.LFT)
	var shoes := _played(snd, "")
	check(shoes.size() == 1, "one shoe is heard %d times at once" % shoes.size())
	check(_played(snd, "bail").is_empty(), "a shoe is a slam")
	for i in 20:
		snd.update(FRAME)
	snd.played.clear()
	snd.on_thud(1.6, Vector3.ZERO, Fall.LFT)
	snd.on_thud(2.5, Vector3.ZERO, Fall.RLA)
	var two := _played(snd, "")
	check(two.size() >= 1 and two.size() <= 2, "a shoe and a hand are %d sounds" % two.size())
	for p in two:
		check(float(p.db) < -8.0, "%s at %.1f dB is as loud as a slam" % [p.cat, p.db])
	for i in 20:
		snd.update(FRAME)
	snd.played.clear()
	snd.on_thud(0.4, Vector3.ZERO, Fall.RFT)
	check(snd.played.is_empty(), "a shoe that is only set down is heard")


## A wrong number from the fall is not heard, and it is counted (`swallowed`): 1055 m/s was told of shoes, and one blow over and over to the last digit every 0.1 s (Nov 27,
## a body that does not move any more). Nothing that can be real is swallowed.
func test_a_wrong_number_of_the_fall_is_counted_and_not_heard() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	snd.on_event({"e": "bail", "why": "test", "pos": Vector3.ZERO})
	check(snd.swallowed == 0, "counted before anything: %d" % snd.swallowed)
	for part: int in [Fall.LFT, Fall.RFT, Fall.CHEST, Fall.PELVIS]:
		snd.played.clear()
		for i in 30:
			snd.update(FRAME)
		snd.on_contact({"part": part, "v": 1055.0, "along": 2.0, "surf": "concrete", "at": Vector3.ZERO})
		snd.on_thud(1055.16, Vector3.ZERO, part)
		check(snd.played.is_empty(), "a part that comes at 1055 m/s is heard: %s" % [snd.played])
	check(snd.swallowed == 4, "four wrong numbers, counted %d" % snd.swallowed)
	# told over and over, as it was: two are heard (two can be real), the rest is not, and is counted
	for i in 60:
		snd.update(FRAME)
	snd.played.clear()
	snd.on_event({"e": "bail", "why": "test", "pos": Vector3.ZERO})
	for i in 15:
		snd.on_thud(4.273, Vector3.ZERO, Fall.PELVIS)
		for k in 6 + i % 2:
			snd.update(FRAME)
	check(_played(snd, "bail").size() in [1, 2], "the same blow is heard %d times" % _played(snd, "bail").size())
	check(snd.swallowed == 4 + 13, "thirteen of fifteen, counted %d" % (snd.swallowed - 4))
	# another number, or the same one later, is another blow
	for i in 60:
		snd.update(FRAME)
	snd.played.clear()
	var was := snd.swallowed
	snd.on_thud(4.8, Vector3.ZERO, Fall.PELVIS)
	check(_played(snd, "bail").size() == 1, "another blow of the same part is not heard")
	check(snd.swallowed == was, "a blow was counted")


## From five metres (10 m/s) and more, twice on the same part, at the very same speed: both are slams.
func test_nothing_that_can_be_real_is_swallowed() -> void:
	for v: float in [9.9, 14.5, 18.0, 24.0]:
		var r := await _rig(TestKit.new(holder))
		var snd: SkateSound = r[1]
		snd.on_event({"e": "bail", "why": "test", "pos": Vector3.ZERO})
		snd.on_thud(v, Vector3.ZERO, Fall.PELVIS)
		for i in 42:
			snd.update(FRAME)
		snd.on_thud(v, Vector3.ZERO, Fall.PELVIS)
		check(_played(snd, "bail").size() == 2, "%.1f m/s twice: %d slams" % [v, _played(snd, "bail").size()])
		check(snd.swallowed == 0, "%.1f m/s: %d swallowed" % [v, snd.swallowed])
	# a step on foot is heard, as softly as a step
	var r2 := await _rig(TestKit.new(holder))
	var s2: SkateSound = r2[1]
	s2.on_event({"e": "bail", "why": "test", "pos": Vector3.ZERO})
	for i in 30:
		s2.update(FRAME)
	s2.played.clear()
	s2.on_contact({"part": Fall.LFT, "name": "foot", "v": 1.95, "along": 0.0, "surf": "concrete", "at": Vector3.ZERO})
	s2.on_thud(1.95, Vector3.ZERO, Fall.LFT)
	check(_played(s2, "shoe").size() == 1, "a step on foot is heard: %s" % [s2.played])
	for p in s2.played:
		check(float(p.db) < -8.0, "a step at %.1f dB" % p.db)


## Cloth and shoes along the ground: as long as he slides, softer as he slows down, and longer after a faster fall.
func test_a_body_slides_to_a_stop() -> void:
	var long := {}
	for v: float in [3.0, 6.0]:
		var r := await _rig(TestKit.new(holder))
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.state = SkaterSim.S.BAIL
		snd.on_event({"e": "bail", "why": "test", "pos": Vector3.ZERO})
		snd.on_thud(v, Vector3.ZERO, -1)
		var heard := 0.0
		var loud: Array = []
		for i in 180:
			snd.update(FRAME)
			loud.append(snd.body_heard())
			if snd.body_heard() > -50.0:
				heard = (i + 1) * FRAME
		long[v] = snappedf(heard, 0.01)
		info["from %.0f m/s" % v] = [long[v], snappedf(loud.max(), 0.1)]
		check(loud.max() > -36.0 and loud.max() < -20.0, "from %.0f m/s he slides at %.1f LUFS" % [v, loud.max()])
		check(loud.slice(4, 14).max() > loud.slice(int(heard / FRAME) - 8, int(heard / FRAME)).max() + 2.0, "he slides no softer as he stops")
		check(loud[-1] < -60.0, "he slides on after three seconds: %.1f" % loud[-1])
	check(long[6.0] > long[3.0] + 0.3 and long[3.0] > 0.2 and long[6.0] < 1.9, "he slides for %s" % [long])


## On grass a fall is softer than on concrete, and whoever slides on is heard sliding on.
func test_a_fall_is_heard_on_what_it_is() -> void:
	var db := {}
	for surf: String in ["concrete", "grass"]:
		var r := await _rig(TestKit.new(holder))
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.state = SkaterSim.S.BAIL
		snd.on_event({"e": "bail", "why": "test", "pos": Vector3.ZERO})
		snd.on_contact({"part": Fall.PELVIS, "v": 3.5, "along": 2.0, "surf": surf, "at": Vector3.ZERO})
		snd.on_thud(3.5, Vector3.ZERO, Fall.PELVIS)
		var p := _played(snd, "bail")
		check(p.size() == 1, "%s: %d slams" % [surf, p.size()])
		db[surf] = float(p[0].db) if p.size() == 1 else 0.0
		for i in 24:
			snd.update(FRAME)
		var heard := snd.body_heard()
		snd.on_contact({"part": Fall.CHEST, "v": 0.5, "along": 5.0, "surf": surf, "at": Vector3.ZERO})
		for i in 8:
			snd.update(FRAME)
		check(snd.body_heard() > heard + 2.0, "%s: he slides on and is not heard: %.1f, %.1f" % [surf, heard, snd.body_heard()])
		snd.queue_free()
	check(db["grass"] < db["concrete"] - 1.5, "on grass he falls as on concrete: %s" % [db])


## What the simulation tells of a wall: a hand to it, the board against it, a stumble, a pop that had no ground, dropping in over the coping.
func test_contacts_are_heard() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	for q: Array in [["brush", {"dv": 1.0, "low": false, "what": "wall"}, {"dv": 2.8, "low": false, "what": "wall"}], ["brush", {"dv": 1.0, "low": true, "what": "kerb"}, {"dv": 2.8, "low": true, "what": "kerb"}],
			["knock", {"dv": 2.0, "board": true}, {"dv": 4.0, "board": true}], ["knock", {"dv": 2.0, "board": false}, {"dv": 3.2, "board": false}]]:
		var db: Array = []
		for k in [1, 2]:
			var sum := 0.0
			for i in 10:
				snd.played.clear()
				var e: Dictionary = q[k].duplicate()
				e.merge({"e": q[0], "pos": Vector3.ZERO})
				snd.on_event(e)
				check(snd.played.size() >= 1, "%s %s is silent" % [q[0], q[k]])
				sum += float(snd.played[0].db) if not snd.played.is_empty() else 0.0
			db.append(sum / 10.0)
		check(db[1] > db[0] + 2.0, "%s: harder is no louder: %s" % [q[0], db])
	for e: Dictionary in [{"e": "stumble", "why": "wall", "dv": 2.0}, {"e": "no_pop", "why": "edge"}, {"e": "drop_in", "speed": 3.0}]:
		snd.played.clear()
		e.pos = Vector3.ZERO
		snd.on_event(e)
		for i in 14:
			snd.update(FRAME)
		check(snd.played.size() >= (2 if e.e == "drop_in" else 1), "%s is %d sounds" % [e.e, snd.played.size()])


## A palm that comes down on the ground or a wall in a landing (the body's animation, when it has one that really touches: `hand_down`): heard, softly, harder is louder, never as a slam.
func test_a_palm_that_comes_down_is_heard_softly() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	var db: Array = []
	for v: float in [0.5, 2.0, 4.0]:
		for i in 30:
			snd.update(FRAME)
		snd.played.clear()
		snd.palm(Vector3.ZERO, v)
		var p := _played(snd, "palm")
		check(p.size() == 1, "%.1f m/s: %d palms" % [v, p.size()])
		check(float(p[0].db) < -8.0, "%.1f m/s: a palm at %.1f dB" % [v, p[0].db])
		db.append(float(p[0].db))
	check(db[2] > db[0] + 2.0, "harder is no louder: %s" % [db])
	# (and through an event, if the simulation or the body tells it so)
	snd.played.clear()
	for i in 30:
		snd.update(FRAME)
	snd.on_event({"e": "hand_down", "v": 2.0, "pos": Vector3.ZERO})
	check(_played(snd, "palm").size() == 1, "hand_down is silent")


## Under a hit plays a second take of the same kind, never the same file, softer by 6 to 11 dB: of nine pops no two are the same sound any more.
func test_two_takes_are_heard_at_once() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	for q: Array in [["pop_concrete", {"e": "pop", "pow": 1.0, "surf": "concrete", "v": 5.0}], ["land_light", {"e": "land", "quality": 2, "impact": 3.8, "surf": "concrete", "pos": Vector3.ZERO}]]:
		var pairs := {}
		var apart: Array = []
		var same := 0
		for i in 30:
			snd.played.clear()
			snd.layers.clear()
			snd.sim.time += 12.0
			var o: Dictionary = q[1].duplicate()
			o.pos = Vector3.ZERO
			snd.on_event(o)
			var mine: Array = snd.played.filter(func(p): return p.cat == q[0])
			var under: Array = snd.layers.filter(func(p): return p.cat == q[0])
			check(mine.size() == 1 and under.size() == 1, "%s: %d takes and %d under it" % [q[0], mine.size(), under.size()])
			if mine.size() == 1 and under.size() == 1:
				same += 1 if mine[0].file == under[0].file else 0
				# (it was always 9 dB under: three judges still found the same recording, 0.8 to 0.95; now it is now the one and now the other that is heard most)
				check(float(under[0].db) < float(mine[0].db) - 1.0 and float(under[0].db) > float(mine[0].db) - 12.0, "the take under it is at %.1f, it is at %.1f" % [under[0].db, mine[0].db])
				apart.append(float(mine[0].db) - float(under[0].db))
				pairs["%s+%s" % [mine[0].file, under[0].file]] = true
		check(same == 0, "%s: the same take twice at once" % q[0])
		check(apart.max() - apart.min() > 3.0, "%s: the two always stand to each other the same: %s" % [q[0], apart])
		check(pairs.size() >= 20, "%s: only %d combinations in 30" % [q[0], pairs.size()])


## Going into the river is heard (the fall into it only): recordings of water, one at a time; a fall somewhere else says nothing of water.
func test_the_river_splashes() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	if not snd.lib.has("splash"):
		info.skipped = "no library with it"
		return
	for v: float in [2.0, 8.0]:
		snd.played.clear()
		snd.on_event({"e": "bail", "why": "In the river", "vel": Vector3(0, -v, -2), "into": "", "pos": Vector3(0, -1, 0)})
		check(_played(snd, "splash").size() == 1, "%d splashes at %.0f m/s" % [_played(snd, "splash").size(), v])
		if not _played(snd, "splash").is_empty():
			var q: Dictionary = _played(snd, "splash")[0]
			info["splash at %.0f m/s, dB" % v] = snappedf(float(q.db), 0.1)
			check(float(q.db) < 1.0, "a splash at %.1f dB" % q.db)
	var soft := 0.0
	var hard := 0.0
	for i in 6:
		snd.played.clear()
		snd.on_event({"e": "bail", "why": "In the river", "vel": Vector3(0, -2, 0), "pos": Vector3.ZERO})
		soft += float(_played(snd, "splash")[0].db)
		snd.played.clear()
		snd.on_event({"e": "bail", "why": "In the river", "vel": Vector3(0, -9, 0), "pos": Vector3.ZERO})
		hard += float(_played(snd, "splash")[0].db)
	check(hard > soft + 6.0, "a hard one is not louder: %.1f, %.1f" % [hard / 6.0, soft / 6.0])
	for w: String in ["", "Into a wall", "Off the board"]:
		snd.played.clear()
		snd.on_event({"e": "bail", "why": w, "vel": Vector3(0, -5, -3), "into": "", "pos": Vector3.ZERO})
		check(_played(snd, "splash").is_empty(), "a fall '%s' splashes" % w)


## The place is told how it is: more in the air, a little while he rolls, not when he stands. With music on it is told less: a place that is as loud as the music is in its way (measured, 1.7 dB under it).
func test_the_place_is_told_where_he_is() -> void:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	var i_m := AudioServer.get_bus_index("Music")
	var was := AudioServer.is_bus_mute(i_m)
	var lev := func(music: bool) -> Array:
		AudioServer.set_bus_mute(i_m, not music)
		var out := []
		for q in [[SkaterSim.S.RIDE, true, Vector3(0, 0, -5)], [SkaterSim.S.AIR, false, Vector3(0, 0, -5)], [SkaterSim.S.RIDE, true, Vector3.ZERO]]:
			sim.state = q[0]
			sim.grounded = q[1]
			sim.vel = q[2]
			for i in 20:
				snd.update(FRAME)
			out.append(Buses.place_lift)
		return out
	var off: Array = lev.call(false)
	var on: Array = lev.call(true)
	AudioServer.set_bus_mute(i_m, was)
	Buses.place_lift = 0.0
	info["place_lift rolling, in the air, still: music off, music on"] = [off, on]
	# (the numbers asked for first were 2.5 and 1 to 1.5; measured on the ten moments without music they leave the range of level at 17.6 dB, the aim is 15 to 16: 5 and 2; Nov 29: 6.2 and 2.75, the range was still 16.5 dB on the ten of the critics)
	between(off[0], 2.0, 3.0, "rolling without music, dB")
	between(off[1], 5.0, 6.5, "in the air without music, dB")
	between(on[0], 0.4, 1.2, "rolling with music, dB")
	between(on[1], 1.2, 2.5, "in the air with music, dB")
	check(off[2] == 0.0 and on[2] == 0.0, "still: %s" % [[off[2], on[2]]])


## A foot on the deck in the hop-on after a fall (contact of a foot on "wood") is heard, a little, and not as a landing.
func test_a_foot_on_the_deck_is_heard() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	for v: float in [1.0, 2.0]:
		for i in 30:
			snd.update(FRAME)
		snd.played.clear()
		snd.on_contact({"part": Fall.LFT, "name": "foot", "v": v, "along": 0.0, "surf": "wood", "at": Vector3.ZERO})
		check(snd.played.size() == 1, "%.1f m/s: %d sounds" % [v, snd.played.size()])
		check(float(snd.played[0].db) < -4.0, "a foot on the deck at %.1f dB" % snd.played[0].db)
	snd.played.clear()
	snd.on_contact({"part": Fall.LFT, "name": "foot", "v": 2.0, "along": 0.0, "surf": "concrete", "at": Vector3.ZERO})
	check(snd.played.is_empty(), "a foot on the ground is on_thud's: %s" % [snd.played])
	# (a slide on wood is no step)
	for i in 30:
		snd.update(FRAME)
	snd.played.clear()
	snd.on_contact({"part": Fall.PELVIS, "name": "hips", "v": 2.0, "along": 0.0, "surf": "wood", "at": Vector3.ZERO})
	check(snd.played.is_empty(), "hips on the deck are a step")


## When he stands he turns on the spot: the wheels scrape a little (only what his turning tells, nothing when he does not), and a foot that is put down (the body's event) is a soft sole.
func test_standing_is_quiet() -> void:
	var r := await _rig(TestKit.new(holder))
	var snd: SkateSound = r[1]
	check(SkateSound.turn_scrape(0.0) <= SkateSound.OFF + 0.01, "still is %.1f dB" % SkateSound.turn_scrape(0.0))
	check(SkateSound.turn_scrape(0.1) <= SkateSound.OFF + 0.01, "hardly turning is heard: %.1f" % SkateSound.turn_scrape(0.1))
	check(SkateSound.turn_scrape(1.0) > SkateSound.turn_scrape(0.4), "quicker is no louder")
	check(SkateSound.turn_scrape(1.0) < -10.0, "turning is as loud as braking: %.1f" % SkateSound.turn_scrape(1.0))
	snd.played.clear()
	for i in 30:
		snd.update(FRAME)
	snd.on_event({"e": "foot_down", "v": 0.8, "pos": Vector3.ZERO})
	var sole := _played(snd, "shoe")
	check(sole.size() == 1, "a foot that comes down is %d sounds" % sole.size())
	for p in sole:
		check(float(p.db) < -10.0, "a foot that comes down at %.1f dB" % p.db)
	snd.played.clear()
	snd.on_event({"e": "stand", "pos": Vector3.ZERO})
	check(snd.played.is_empty(), "to stop and stand makes a sound: %s" % [snd.played])


class Drawn:
	var board: Node3D


class Above extends Node3D:
	var anim := Drawn.new()


## The board rolls on without him: wheels with nobody on them. On its side, in the air or still it does not.
func test_a_board_that_rolls_on_is_heard() -> void:
	var sim := await make_sim(TestKit.new(holder))
	var up := Above.new()
	holder.add_child(up)
	up.anim.board = Node3D.new()
	up.add_child(up.anim.board)
	var snd := SkateSound.new()
	up.add_child(snd)
	snd.lib = _lib(8)
	snd.open(sim)
	sim.state = SkaterSim.S.BAIL
	sim.surf = "concrete"
	var last := {}
	for q: Array in [["rolls", Vector3(0, 0, -3.0), Basis.IDENTITY, 0.0], ["lies", Vector3.ZERO, Basis.IDENTITY, 0.0], ["slides on its side", Vector3(0, 0, -3.0), Basis(Vector3.FORWARD, 1.4), 0.0], ["slides sideways", Vector3(3.0, 0, 0), Basis.IDENTITY, 0.0],
			["flies", Vector3(0, 3.0, -4.0), Basis.IDENTITY, -9.8], ["rolls down a bank", Vector3(0, -1.2, -3.0), Basis(Vector3.RIGHT, -0.38), 0.0]]:
		var v: Vector3 = q[1]
		up.anim.board.global_transform = Transform3D(q[2], Vector3(0, 1.0, 0))
		var most := -99.0
		for i in 40:
			v.y += float(q[3]) * FRAME
			up.anim.board.global_position += v * FRAME
			snd.update(FRAME)
			if i > 12:
				most = maxf(most, snd.roll_db())
		last[q[0]] = snappedf(most, 0.1)
		if String(q[0]).begins_with("rolls"):
			between(most, SkateSound.speed_db(3.0) - 8.0, SkateSound.speed_db(3.0) - 2.0, "a board that %s: dB" % q[0])
		else:
			check(most < -50.0, "a board that %s is heard rolling: %.1f dB" % [q[0], most])
	info["heard"] = last


# ---- wheels ---------------------------------------------------------------------------------------------------------------------

func test_wheels_follow_speed() -> void:
	var last := [-99.0, 0.0, -99.0]
	for v in [1.0, 2.0, 3.0, 4.0, 5.5, 7.0, 9.0, 11.0]:
		var now := [SkateSound.speed_db(v), SkateSound.speed_pitch(v, "roll_smooth"), SkateSound.speed_shade(v)]
		check(now[0] > last[0], "wheels at %.1f m/s are no louder (%.1f dB)" % [v, now[0]])
		check(now[1] > last[1] or v > 10.0, "wheels at %.1f m/s are no higher (%.2f)" % [v, now[1]])
		check(now[2] >= last[2], "wheels at %.1f m/s are duller (%.1f dB)" % [v, now[2]])
		last = now
	near(SkateSound.speed_db(5.5), 0.0, 0.05, "the wheels' own level is at 5.5 m/s")
	between(SkateSound.speed_db(11.0) - SkateSound.speed_db(5.5), 5.0, 9.0, "twice the speed, dB")
	# paving is heard stone by stone: its rhythm follows the speed more than the hiss of smooth ground does
	var smooth := SkateSound.speed_pitch(8.0, "roll_smooth") / SkateSound.speed_pitch(3.0, "roll_smooth")
	var paved := SkateSound.speed_pitch(8.0, "roll_brick") / SkateSound.speed_pitch(3.0, "roll_brick")
	check(paved > smooth * 1.15, "brick %.2f, smooth %.2f" % [paved, smooth])


## At walking pace on smooth ground the grain and the bearings are still heard: about as loud as the place, and not only its rumble. (A camera turns itself up
## when there is little to hear.)
func test_slow_wheels_are_there() -> void:
	for v: float in [1.2, 1.8, 2.5]:
		var l := float(SkateSound.ROLL_AT.smooth) + SkateSound.speed_db(v)
		info["%.1f m/s" % v] = [snappedf(l, 0.1), snappedf(SkateSound.speed_shade(v), 0.1)]
		check(l >= -40.5, "wheels at %.1f m/s on smooth ground: %.1f LUFS" % [v, l])
		check(SkateSound.speed_shade(v) >= -9.0, "wheels at %.1f m/s lose %.1f dB of their top" % [v, SkateSound.speed_shade(v)])
	near(SkateSound.speed_db(2.0) - SkateSound.speed_db(4.0), -3.6, 1.2, "half of 4 m/s, dB")


## Smooth concrete is quiet, worn concrete louder, slabs and brick loud.
func test_ground_sounds_like_itself() -> void:
	var at: Dictionary = SkateSound.ROLL_AT
	check(at.smooth < at.concrete and at.concrete < at.asphalt and at.asphalt <= at.granite and at.granite <= at.brick, "levels of the grounds: %s" % [at])
	check(at.brick - at.smooth >= 3.0, "brick is only %.1f dB over smooth concrete" % (at.brick - at.smooth))
	for s: String in ["smooth", "concrete", "asphalt", "brick", "granite", "tile", "wood", "steel", "gravel", "grass", "leaves"]:
		check(SkateSound.ROLL.has(s) and at.has(s), "no wheels for %s" % s)


## They stop with the pop, come back with the hit, and stay the same to within a little while nothing changes.
func test_wheels_stop_in_the_air_and_are_back_with_the_hit() -> void:
	var k := TestKit.new(holder)
	k.plane("smooth", -60, -60, 60, 60)
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.reset(Vector3(0, 0, 40), F, 5.5)
	sim.push_rest = 9.0
	var st := {"pop": -1.0, "land": -1.0, "gone": -1.0, "back": -1.0, "before": -99.0}
	_go(sim, snd, 2.4, [[0.5, "pop", true], [0.8, "pop", false]], func(t, e):
		if e.get("e", "") == "pop": st.pop = t
		if e.get("e", "") == "land": st.land = t
		if not e.is_empty(): return
		var g := snd.roll_db()
		if t > 0.3 and t < 0.5: st.before = maxf(st.before, g)
		if st.pop >= 0.0 and st.land < 0.0 and st.gone < 0.0 and g < st.before - 25.0: st.gone = t
		if st.land >= 0.0 and st.back < 0.0 and g > st.before - 3.0: st.back = t)
	check(st.pop > 0.0 and st.land > 0.0, "no ollie in this test: %s" % [st])
	# (three judges of Nov 30: rolling that is at its full level in one picture after a landing and off in a tenth of a second at a pop is a switch, and they heard it in every clip. A landing settles into rolling:
	# the wheels bite over 60 to 150 ms, after the hit; a pop leaves them to die away over a fifth of a second.)
	check(st.gone >= 0.0 and st.gone - st.pop <= 0.30, "wheels are gone %.3f s after the pop" % (st.gone - st.pop))
	check(st.gone - st.pop >= 0.05, "wheels are cut off %.3f s after the pop" % (st.gone - st.pop))
	check(st.back >= 0.0 and st.back - st.land <= 0.24, "wheels are back %.3f s after the landing" % (st.back - st.land))
	check(st.back - st.land >= 0.03, "wheels are at their level %.3f s after the landing" % (st.back - st.land))


## A wallride's wheels come on and go off as wheels do on a wall: not as a block of noise that is there in a few thousandths of a second and cut with the knock (critic two, s05 B).
func test_wheels_on_a_wall_swell_and_go() -> void:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.grounded = false
	sim.state = SkaterSim.S.AIR
	sim.vel = Vector3(0, 0, -5.5)
	for i in 10:
		snd.update(FRAME)
	sim.state = SkaterSim.S.WALL
	var up: Array = []
	for i in 24:
		snd.update(FRAME)
		up.append(snd.roll_db())
	check(up[1] < up[23] - 3.0, "on the wall they are at their level at once: %.1f, %.1f" % [up[1], up[23]])
	check(absf(up[8] - up[23]) < 2.5, "after a seventh of a second they are %.1f dB off it" % (up[8] - up[23]))
	sim.state = SkaterSim.S.AIR
	var down: Array = []
	for i in 12:
		snd.update(FRAME)
		down.append(snd.roll_db())
	info["wall: dB after 1, 3, 12 pictures of it, and after it is left"] = [snappedf(up[0] - up[23], 0.1), snappedf(up[2] - up[23], 0.1), snappedf(down[0] - up[23], 0.1), snappedf(down[5] - up[23], 0.1)]
	check(down[0] - up[23] > -9.0, "off the wall they fall %.1f dB in the first picture" % (down[0] - up[23]))
	check(down[11] - up[23] < -15.0, "they go on after the wall: %.1f dB" % (down[11] - up[23]))


## A landing settles into rolling (the wheels bite over 60 to 150 ms, after the hit) and a pop leaves them to die away; between it they move with the ground, the curve and the crouch and are not a flat plateau.
func test_wheels_bite_and_let_go() -> void:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	snd.wander = 0.0
	sim.grounded = true
	sim.state = SkaterSim.S.RIDE
	sim.surf = "concrete"
	sim.vel = Vector3(0, 0, -5.5)
	for i in 60:
		snd.update(FRAME)
	var flat := snd.roll_db()
	sim.grounded = false
	sim.state = SkaterSim.S.AIR
	for i in 40:
		snd.update(FRAME)
	check(snd.roll_db() < flat - 18.0, "they roll on in the air: %.1f of %.1f" % [snd.roll_db(), flat])
	sim.grounded = true
	sim.state = SkaterSim.S.RIDE
	snd.on_event({"e": "land", "quality": 2, "impact": 3.8, "surf": "concrete", "kind": "pop", "pos": Vector3.ZERO})
	var got: Array = []
	for i in 24:
		snd.update(FRAME)
		got.append(snd.roll_db() - flat)
	info["after a landing, dB of its level, pictures 1, 3, 6, 12, 18"] = [snappedf(got[0], 0.1), snappedf(got[2], 0.1), snappedf(got[5], 0.1), snappedf(got[11], 0.1), snappedf(got[17], 0.1)]
	# (three judges: full level in one 10 ms frame. The blow stands alone for a moment, then the wheels come)
	check(got[0] < -12.0, "at its level in one picture after the landing: %.1f" % got[0])
	check(got[2] < -6.0, "at its level in three pictures: %.1f" % got[2])
	check(got[5] < -1.0, "at its level in a tenth of a second: %.1f" % got[5])
	check(got[17] > -2.5, "after three tenths of a second it is %.1f dB down" % got[17])


## The level is never the same for long: over half a second at one speed it wanders by more than a decibel, and it is not a wobble that goes round.
func test_rolling_is_not_a_plateau() -> void:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.grounded = true
	sim.state = SkaterSim.S.RIDE
	sim.surf = "concrete"
	sim.vel = Vector3(0, 0, -5.5)
	for i in 60:
		snd.update(FRAME)
	var v: Array = []
	for i in 180:
		snd.update(FRAME)
		v.append(snd.roll_db())
	var mean := 0.0
	for x: float in v:
		mean += x / v.size()
	var sd := 0.0
	for x: float in v:
		sd += (x - mean) * (x - mean) / v.size()
	info["rolling at one speed, dB spread (sd) over three seconds"] = snappedf(sqrt(sd), 0.2)
	check(sqrt(sd) > 0.7, "it is a plateau: spread %.2f dB" % sqrt(sd))
	check(sqrt(sd) < 3.0, "it wobbles by %.2f dB" % sqrt(sd))
	# (crouched before the pop it is quieter: his weight goes back over the tail)
	snd.wander = 0.0
	for i in 60:
		snd.update(FRAME)
	mean = snd.roll_db()
	sim.loading = true
	sim.load_t = 0.3
	var sum := 0.0
	for i in 80:
		snd.update(FRAME)
		sum += snd.roll_db() / 80.0
	var crouched := sum
	check(crouched < mean - 1.0, "the crouch does not change them: %.1f, %.1f" % [crouched, mean])


## The ground's grain: now and then a bit of grit under a wheel, never evenly, softer than a joint, more of it the faster he goes; none in the air, none in grass.
func test_there_is_grit_under_the_wheels() -> void:
	var got := {}
	for q: Array in [["concrete, 6 m/s", "concrete", 6.0, true], ["concrete, 2 m/s", "concrete", 2.0, true], ["grass", "grass", 6.0, true], ["in the air", "concrete", 6.0, false]]:
		var r := await _rig(TestKit.new(holder))
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.grounded = q[3]
		sim.state = SkaterSim.S.RIDE if q[3] else SkaterSim.S.AIR
		sim.surf = q[1]
		sim.vel = Vector3(0, 0, -float(q[2]))
		for i in 1200:
			sim.time += FRAME
			snd.update(FRAME)
		var g := _played(snd, "grit")
		got[q[0]] = g.size()
		if q[0] == "concrete, 6 m/s":
			var d: Array = []
			for i in g.size() - 1:
				d.append(float(g[i + 1].t) - float(g[i].t))
			var m := 0.0
			for x: float in d: m += x / d.size()
			var v := 0.0
			for x: float in d: v += (x - m) * (x - m) / d.size()
			check(sqrt(v) > 0.5 * m, "it comes evenly: every %.2f s, spread %.2f" % [m, sqrt(v)])
			for p in g:
				check(float(p.db) < -6.0, "a bit of grit at %.1f dB" % p.db)
		snd.queue_free()
	info["bits in 20 s"] = got
	between(got["concrete, 6 m/s"], 20, 70, "bits of grit in 20 s at 6 m/s")
	check(got["concrete, 2 m/s"] < got["concrete, 6 m/s"] * 0.7, "as much of it slow as fast: %s" % [got])
	check(got["grass"] == 0 and got["in the air"] == 0, "where there is none: %s" % [got])


## Real wheels tick: pebbles, joints and cracks, 9 to 15 a second between 4 and 14 kHz (three judges of Nov 30: ours 2 to 5; rounds/04/sound/ticks.py). Short takes cut out of recordings of rolling, thrown by the ground and the speed: uneven in size and time,
## never the same take soon again, on the wheels' own bus; none in the air, none in grass, fewer in a manual.
func test_wheels_tick() -> void:
	var got := {}
	for q: Array in [["concrete, 6 m/s", "concrete", 6.0, true, 0], ["smooth, 6 m/s", "smooth", 6.0, true, 0], ["brick, 6 m/s", "brick", 6.0, true, 0], ["concrete, 2 m/s", "concrete", 2.0, true, 0], ["a manual", "concrete", 6.0, true, 1], ["grass", "grass", 6.0, true, 0], ["in the air", "concrete", 6.0, false, 0]]:
		var r := await _rig(TestKit.new(holder), 40)
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.grounded = q[3]
		sim.state = SkaterSim.S.RIDE if q[3] else SkaterSim.S.AIR
		sim.surf = q[1]
		sim.manual = q[4]
		sim.vel = Vector3(0, 0, -float(q[2]))
		for i in 600:
			sim.time += FRAME
			snd.update(FRAME)
		var t: Array = snd.ticks
		got[q[0]] = snappedf(t.size() / 10.0, 0.1)
		if q[0] == "concrete, 6 m/s" and t.size() > 20:
			var d: Array = []
			var db: Array = []
			for i in t.size():
				db.append(float(t[i].db))
				if i > 0: d.append(float(t[i].t) - float(t[i - 1].t))
			check(_sd(d) > 0.5 * _mean(d), "they come evenly: every %.3f s, spread %.3f" % [_mean(d), _sd(d)])
			between(_sd(db), 2.5, 6.0, "their size spreads by, dB")
			for i in t.size() - 1:
				check(t[i].file != t[i + 1].file, "the same take twice running")
			var kinds := {}
			for x in t: kinds[x.file] = true
			check(kinds.size() >= 25, "only %d different ticks" % kinds.size())
		snd.queue_free()
	info["ticks a second"] = got
	between(got["concrete, 6 m/s"], 9.0, 16.0, "ticks a second on concrete at 6 m/s")
	between(got["smooth, 6 m/s"], 5.0, 13.0, "ticks a second on smooth ground at 6 m/s")
	check(got["brick, 6 m/s"] > got["smooth, 6 m/s"], "brick ticks no more than smooth ground: %s" % [got])
	check(got["concrete, 2 m/s"] < 0.5 * got["concrete, 6 m/s"], "slow as many as fast: %s" % [got])
	check(got["a manual"] < 0.85 * got["concrete, 6 m/s"], "on two wheels as many as on four: %s" % [got])
	check(got["grass"] == 0.0 and got["in the air"] == 0.0, "where there are none: %s" % [got])


func _mean(a: Array) -> float:
	var m := 0.0
	for x: float in a: m += x / a.size()
	return m


func _sd(a: Array) -> float:
	var m := _mean(a)
	var v := 0.0
	for x: float in a: v += (x - m) * (x - m) / a.size()
	return sqrt(v)


## The grinds of metal that are played have no rumble for a half of them (judges: a surge at 1.15 to 1.3 s as loud as a landing with no cause).
func test_no_grind_of_metal_rumbles() -> void:
	var sim := await make_sim(TestKit.new(holder))
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.open(sim, 7)
	if snd.lib.is_empty():
		info.skipped = "no library"
		return
	var left: Array = snd.lib["grind_metal"].map(func(t): return String(t.file).get_file())
	info["grinds of metal that are played"] = left
	check(left.size() >= 5, "only %d" % left.size())
	for f: String in ["grind_metal_04.wav", "grind_metal_05.wav", "grind_metal_06.wav", "grind_metal_07.wav"]:
		check(not left.has(f), "%s rumbles" % f)


## Trucks chatter along an edge, knocks of them, uneven and growing as the grind goes on; some ring on (three judges: noise without metal or stone ring).
func test_grinds_chatter() -> void:
	for q: Array in [["steel", "rail", false], ["granite", "ledge", false]]:
		var g: Array = await _grind(q[0], q[1], q[2])
		var snd: SkateSound = g[0]
		var sim: SkaterSim = g[1]
		var lock: Array = _played(snd, "lock_")
		snd.wander = 1.0
		for i in 120:
			sim.time += FRAME
			snd.update(FRAME)
		var c := _played(snd, "chatter")
		info[q[0]] = c.size()
		between(c.size(), 10, 45, "%s: knocks in two seconds" % q[0])
		var early: Array = []
		var late: Array = []
		for p in c:
			(early if float(p.t) < float(c[0].t) + 0.4 else late).append(float(p.db))
			check(float(p.db) < float(lock[0].db) - 4.0, "%s: a knock at %.1f, the lock at %.1f" % [q[0], p.db, lock[0].db])
		check(late.size() > 3 and early.size() > 0 and _mean(late) > _mean(early) + 1.5, "%s: it does not grow: %s, %s" % [q[0], early, late])
		snd.queue_free()


## Down in a transition the wheels come later still and slower (s07 0.43 and 3.55, s04 2.65, s01 6.95: full level in one step), and they come dull and get their top.
func test_wheels_bite_slower_in_a_transition() -> void:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	snd.wander = 0.0
	sim.grounded = true
	sim.state = SkaterSim.S.RIDE
	sim.surf = "concrete"
	sim.vel = Vector3(0, 0, -5.5)
	for i in 60:
		snd.update(FRAME)
	var flat := snd.roll_db()
	sim.grounded = false
	sim.state = SkaterSim.S.AIR
	for i in 40:
		snd.update(FRAME)
	sim.grounded = true
	sim.state = SkaterSim.S.RIDE
	snd.on_event({"e": "land", "quality": 2, "impact": 1.8, "surf": "concrete", "kind": "pop", "vert": true, "air": 1.2, "pos": Vector3.ZERO})
	var got: Array = []
	for i in 40:
		snd.update(FRAME)
		got.append(snd.roll_db() - flat)
	info["down in a transition, dB of its level, pictures 3, 6, 12, 18, 36"] = [snappedf(got[2], 0.1), snappedf(got[5], 0.1), snappedf(got[11], 0.1), snappedf(got[17], 0.1), snappedf(got[35], 0.1)]
	check(got[2] < -10.0 and got[5] < -4.0, "at its level in a tenth of a second: %.1f, %.1f" % [got[2], got[5]])
	check(got[11] < -0.8 and got[17] > -4.0, "after a fifth and after three tenths of a second: %.1f, %.1f" % [got[11], got[17]])
	check(got[35] > -1.5, "after six tenths it is %.1f dB down" % got[35])


## Now and then one truck comes down a moment after the other; not every time, and softer.
func test_now_and_then_one_truck_is_late() -> void:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	var late := 0
	for i in 40:
		snd.played.clear()
		sim.time += 12.0
		sim.grounded = true
		sim.state = SkaterSim.S.RIDE
		snd.on_event(FLAT.merged({"pos": Vector3.ZERO}, true))
		var first: Array = _played(snd, "land_")
		for k in 8:
			snd.update(FRAME)
		var a := _played(snd, "axle")
		check(a.size() <= 1, "%d late trucks" % a.size())
		if a.size() == 1 and first.size() > 0:
			late += 1
			check(float(a[0].db) < float(first[0].db) - 1.5, "the late truck at %.1f, the landing at %.1f" % [a[0].db, first[0].db])
		snd.hush()
	info["late trucks in 40 landings"] = late
	between(late, 8, 30, "landings with a late truck, of 40")


## No loop goes round for long: every few seconds another take follows, or the same one from another place. But it is the same board: what
## follows comes from the same recording as long as ground and speed are the same.
func test_wheels_hand_over() -> void:
	var k := TestKit.new(holder)
	k.plane("smooth", -200, -200, 200, 200)
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.reset(Vector3(0, 0, 100), F, 6.0)
	var files := {}
	var recs := {}
	var turns := [0, -1]
	var d: SkateSound.Deck = snd._decks["roll_smooth"]
	_go(sim, snd, 14.0, [], func(_t, e):
		if e.is_empty():
			for p in snd.rolling():
				files[p] = true
			for t in d.take:
				if not t.is_empty(): recs[t.src] = true
			if d.on != turns[1]:
				turns[0] += 1
				turns[1] = d.on)
	check(turns[0] >= 4 and turns[0] <= 9, "14 s of rolling are handed over %d times" % turns[0])
	check(files.size() >= 2, "14 s of rolling are %d take" % files.size())
	check(recs.size() == 1, "14 s at one speed on one ground are %d recordings: %s" % [recs.size(), recs.keys()])


## Slow wheels are one recording, fast ones another; to and fro around one speed changes nothing. With a single take it goes on from another place.
func test_wheels_stay_the_same_board() -> void:
	var k := TestKit.new(holder)
	k.plane("smooth", -200, -200, 200, 200)
	var r := await _rig(k)
	var snd: SkateSound = r[1]
	var d: SkateSound.Deck = snd._decks["roll_smooth"]
	snd._loop(d, 1.5)
	var slow := d.fam
	snd._loop(d, 9.0)
	var fast := d.fam
	check(slow != fast, "the same recording at 1.5 and 9 m/s: %s" % slow)
	snd._loop(d, 6.0)
	var now := d.fam
	for i in 30:
		snd._loop(d, 6.0 + 0.4 * sin(i * 1.7))
		check(d.fam == now, "6 m/s, a little more and a little less: %s, then %s" % [now, d.fam])
	# ground that was left for a jump is the same ground
	snd.hush()
	snd._loop(d, 6.0)
	check(d.fam == now, "after a jump: %s, then %s" % [now, d.fam])
	var at := SkateSound.other_place(0.4, 4.0, 0.5)
	check(absf(at - 0.4) > 0.5 and at >= 0.0 and at < 4.0, "the same take goes on from %.2f s when it was at 0.4" % at)
	for q in [[0.0, 1.5], [3.9, 4.0], [2.0, 2.2], [7.0, 8.0]]:
		for f in [0.0, 0.5, 1.0]:
			var x := SkateSound.other_place(q[0], q[1], f)
			var gap := minf(absf(x - q[0]), q[1] - absf(x - q[0]))
			check(x >= 0.0 and x < q[1] and gap >= 0.24 * q[1], "from %.1f of %.1f s to %.2f" % [q[0], q[1], x])


# ---- joints ---------------------------------------------------------------------------------------------------------------------

## The joints in the ground are as far apart as they are drawn (src/art/materials.gd, panel_size), front wheels first, the back ones
## a wheelbase later.
func test_joints_follow_speed_and_spacing() -> void:
	for v: float in [3.0, 6.0]:
		var k := TestKit.new(holder)
		k.plane("concrete", -100, -100, 100, 100)
		var r := await _rig(k)
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.reset(Vector3(0.7, 0, 60), F, v)
		sim.push_rest = 99.0
		var z0 := sim.pos.z
		var t0 := 0.5
		var st := {"z": 0.0}
		_go(sim, snd, 6.0, [], func(t, e):
			sim.push_rest = 99.0
			if e.is_empty() and t < t0: st.z = sim.pos.z)
		var gone: float = absf(sim.pos.z - float(st.z))
		var want := gone / 3.6
		var ts: Array = _played(snd, "crack_one").filter(func(p): return p.t > t0).map(func(p): return float(p.t))
		check(absf(ts.size() - 2.0 * want) <= 2.5, "%.0f m of slabs at %.0f m/s: %d knocks, wanted %.1f" % [gone, v, ts.size(), 2.0 * want])
		# two by two, the wheelbase apart
		var near_ := 0
		for i in ts.size() - 1:
			if absf((ts[i + 1] - ts[i]) - 0.38 / v) < 0.022:
				near_ += 1
		check(near_ >= int(want) - 1, "only %d of %.1f joints are heard front and back at %.0f m/s (%s)" % [near_, want, v, ts.slice(0, 8)])


func test_no_joints_in_the_air_and_one_axle_in_a_manual() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -100, -100, 100, 100)
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.reset(Vector3(0.7, 0, 60), F, 6.0)
	var bad := [0]
	_go(sim, snd, 3.0, [[0.3, "pop", true], [0.6, "pop", false], [1.5, "pop", true], [1.9, "pop", false]], func(_t, e):
		if e.is_empty() and sim.state == SkaterSim.S.AIR:
			for p in _played(snd, "crack_one"):
				if p.t > sim.time - 0.02 and sim.air_t > 0.05:
					bad[0] += 1)
	check(bad[0] == 0, "joints are heard in the air")


# ---- grinds and slides ----------------------------------------------------------------------------------------------------------

func _grind(surf: String, kind: String, sl := false) -> Array:
	var r := await _rig(TestKit.new(holder))
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	var type := ""
	for i: String in SkaterSim.GRINDS:
		if bool(SkaterSim.GRINDS[i].slide) == sl:
			type = i
			break
	snd.wander = 0.0
	sim.state = SkaterSim.S.GRIND
	sim.grind_v = 6.0
	sim.grind_type = type
	snd.on_event({"e": "lock", "surf": surf, "kind": kind, "type": type, "speed": 6.0, "pos": Vector3.ZERO})
	for i in 30:
		snd.update(FRAME)
	return [snd, sim, type]


## A grind is as loud as its own kind is meant to be, whatever take plays.
func test_a_grind_is_as_loud_as_its_kind() -> void:
	for q: Array in [["steel", "rail", false, "grind_metal"], ["concrete", "ledge", false, "grind_concrete"], ["steel", "rail", true, "slide_metal"], ["granite", "ledge", true, "slide_ledge"], ["concrete", "coping", false, "grind_coping"]]:
		var g: Array = await _grind(q[0], q[1], q[2])
		var snd: SkateSound = g[0]
		check(_played(snd, q[3]).size() >= 1, "%s %s: no %s" % [q[0], q[1], q[3]])
		var got := snd.grind_heard()
		near(got, float(SkateSound.GRIND_AT[q[3]]), 2.0, "%s at 6 m/s, LUFS" % q[3])
		check(float(SkateSound.GRIND_AT[q[3]]) >= float(SkateSound.ROLL_AT["smooth"]) + 5.0, "%s is meant to be only %.1f dB over the wheels" % [q[3], float(SkateSound.GRIND_AT[q[3]]) - float(SkateSound.ROLL_AT["smooth"])])
		snd.queue_free()


## What lasts is as loud as it is meant to be at the player too: the recordings of metal are soft ones, and what they had to be turned up with was cut off at MOST (1 to 7 dB lost, and nothing said so).
func test_no_grind_is_cut_off_at_its_player() -> void:
	var lib := SkateSound.read_library()
	if lib.is_empty():
		info.skipped = "no library"
		return
	for c: String in SkateSound.GRIND_AT:
		for t: Dictionary in lib.get(c, []):
			var db := float(SkateSound.GRIND_AT[c]) - float(t.lufs)
			check(SkateSound.at_ear(db, 3.4, SkateSound.RUN_MOST) > SkateSound.at_ear(db, 3.4, 60.0) - 0.05, "%s loses %.1f dB" % [t.file, SkateSound.at_ear(db, 3.4, 60.0) - SkateSound.at_ear(db, 3.4, SkateSound.RUN_MOST)])


## Trucks are metal: what grinds on stone and on a coping has their metal in it, under the stone; a slide (wood) has not. And a grind is not one level: it swells and dies with the edge (three judges: too short, too quiet, little metal).
func test_stone_grinds_have_metal() -> void:
	for q: Array in [["concrete", "ledge", false, true], ["concrete", "coping", false, true], ["granite", "ledge", true, false], ["steel", "rail", true, true]]:
		var g: Array = await _grind(q[0], q[1], q[2])
		var snd: SkateSound = g[0]
		var under := snd.metal_heard()
		info["%s %s %s" % [q[0], q[1], "slide" if q[2] else "grind"]] = [snappedf(snd.grind_heard(), 0.1), snappedf(under, 0.1)]
		if q[3]:
			check(under > snd.grind_heard() - 14.0 and under < snd.grind_heard() - 4.0, "the metal of the trucks at %.1f, the stone at %.1f" % [under, snd.grind_heard()])
		else:
			check(under < snd.grind_heard() - 30.0, "a slide of wood has metal at %.1f" % under)
		snd.wander = 1.0
		var v: Array = []
		for i in 180:
			snd.update(FRAME)
			v.append(snd.grind_db())
		check(v.max() - v.min() > 2.0, "it is one level: %.1f dB" % (v.max() - v.min()))
		check(v.max() - v.min() < 9.0, "it wobbles by %.1f dB" % (v.max() - v.min()))
		# ... and it goes with the rest of it
		(g[1] as SkaterSim).state = SkaterSim.S.AIR
		snd.on_event({"e": "grind_end", "why": "pop", "surf": q[0], "kind": q[1], "type": g[2], "dur": 0.6, "len": 3.0, "pos": Vector3.ZERO})
		for i in 24:
			snd.update(FRAME)
		check(snd.metal_heard() < -60.0, "the metal goes on: %.1f" % snd.metal_heard())
		snd.queue_free()


## Off the end of it the trucks are heard to leave; popped out of it they are not (the pop is).
func test_the_end_of_a_grind_is_heard() -> void:
	for why: String in ["end", "pop", "bail"]:
		var g: Array = await _grind("steel", "rail")
		var snd: SkateSound = g[0]
		var sim: SkaterSim = g[1]
		var on := _played(snd, "lock_")
		snd.on_event({"e": "grind_end", "why": why, "surf": "steel", "kind": "rail", "type": g[2], "dur": 0.6, "len": 3.0, "pos": Vector3.ZERO})
		sim.state = SkaterSim.S.AIR
		# (it was 3 pictures: two critics saw grinds that switch off; trucks die away in a tenth of a second, so that it is gone to -20 dB in a fifth)
		for i in 12:
			snd.update(FRAME)
		var off := _played(snd, "off_")
		check(off.size() == (1 if why == "end" else 0), "%s: %d knocks of the trucks leaving" % [why, off.size()])
		if off.size() == 1:
			check(off[0].db < on[0].db - 2.0, "leaving is as loud as locking on: %.1f, %.1f" % [off[0].db, on[0].db])
		check(snd.grind_db() < -20.0, "%s: the grind goes on (%.1f dB)" % [why, snd.grind_db()])
		snd.queue_free()


## Two critics saw grinds and slides that begin in a few thousandths of a second and stop like a switch. Trucks swell under the knock of the lock and die away when he leaves.
func test_a_grind_swells_and_dies() -> void:
	for q: Array in [["steel", "rail", false], ["granite", "ledge", true]]:
		var g: Array = await _grind(q[0], q[1], q[2])
		var snd: SkateSound = g[0]
		var sim: SkaterSim = g[1]
		var full := snd.grind_db()
		var dropped: Array = []
		sim.state = SkaterSim.S.AIR
		snd.on_event({"e": "grind_end", "why": "end", "surf": q[0], "kind": q[1], "type": g[2], "dur": 0.6, "len": 3.0, "pos": Vector3.ZERO})
		for i in 24:
			snd.update(FRAME)
			dropped.append(snd.grind_db() - full)
		info["%s: dB after 1, 3, 6, 12, 24 pictures" % q[0]] = [snappedf(dropped[0], 0.1), snappedf(dropped[2], 0.1), snappedf(dropped[5], 0.1), snappedf(dropped[11], 0.1), snappedf(dropped[23], 0.1)]
		check(dropped[0] > -5.0, "%s: in the first picture it falls %.1f dB" % [q[0], dropped[0]])
		check(dropped[2] > -12.0, "%s: in three pictures it falls %.1f dB" % [q[0], dropped[2]])
		check(dropped[11] < -20.0, "%s: after a fifth of a second it is only %.1f dB down" % [q[0], dropped[11]])
		# ... and swells: the second picture after the lock is not yet its full level
		var r := await _rig(TestKit.new(holder))
		var sim2: SkaterSim = r[0]
		var snd2: SkateSound = r[1]
		snd2.wander = 0.0
		sim2.state = SkaterSim.S.GRIND
		sim2.grind_v = 6.0
		sim2.grind_type = g[2]
		snd2.on_event({"e": "lock", "surf": q[0], "kind": q[1], "type": g[2], "speed": 6.0, "pos": Vector3.ZERO})
		snd2.update(FRAME)
		snd2.update(FRAME)
		var early := snd2.grind_db()
		for i in 12:
			snd2.update(FRAME)
		var later := snd2.grind_db()
		info["%s: dB below full after two pictures, and after 14" % q[0]] = [snappedf(early - full, 0.1), snappedf(later - full, 0.1)]
		check(early < later - 2.0, "%s: it is at its full level at once (%.1f, %.1f)" % [q[0], early, later])
		check(absf(later - full) < 2.5, "%s: after a quarter of a second it is %.1f dB off its level" % [q[0], later - full])


## A grind follows its speed (6 dB for twice the speed).
func test_a_grind_follows_its_speed() -> void:
	var g: Array = await _grind("steel", "rail")
	var snd: SkateSound = g[0]
	var sim: SkaterSim = g[1]
	var got: Array = []
	for v: float in [1.5, 3.0, 6.0, 9.0]:
		sim.grind_v = v
		for i in 20:
			snd.update(FRAME)
		got.append([snd.grind_heard(), snd.grind_pitch()])
	for i in got.size() - 1:
		check(got[i + 1][0] > got[i][0] + 1.0 and got[i + 1][1] > got[i][1], "grinds at 1.5, 3, 6, 9 m/s: %s" % [got])


## From a stone ledge on to a steel edge without a pop: the knock, and from there on steel; on to another stone only the knock.
func test_a_grind_goes_on_over_another_edge() -> void:
	for q: Array in [["steel", "rail", "grind_metal"], ["granite", "ledge", "grind_concrete"]]:
		var g: Array = await _grind("concrete", "ledge")
		var snd: SkateSound = g[0]
		var sim: SkaterSim = g[1]
		sim.grind_type = g[2]
		snd.played.clear()
		snd.on_event({"e": "grind_on", "poly": 3, "surf": q[0], "kind": q[1], "pos": Vector3.ZERO})
		check(_played(snd, "on_").size() == 1, "%s: %d knocks" % [q[0], _played(snd, "on_").size()])
		# (at once: a take that is joined on later is the same grind going on)
		var got: Array = snd.played.map(func(p): return p.cat)
		for i in 20:
			sim.time += FRAME
			snd.update(FRAME)
		check((q[2] in got) == (q[2] == "grind_metal"), "%s: %s" % [q[0], got])
		check(snd._grinds.cat == q[2], "on %s it sounds like %s" % [q[0], snd._grinds.cat])
		check(snd.grind_db() > -3.0, "%s: the grind is lost: %.1f dB" % [q[0], snd.grind_db()])
		snd.queue_free()


## A grind changes along its edge: the joints between its stones are heard under one truck and then the other, as far apart as they are drawn; steel has none.
func test_the_joints_of_an_edge_are_heard() -> void:
	for q: Array in [["granite", "ledge", false, 1.5, 2], ["concrete", "coping", false, 2.4, 2], ["granite", "ledge", true, 1.5, 1], ["steel", "rail", false, 0.0, 0]]:
		var g: Array = await _grind(q[0], q[1], q[2])
		var snd: SkateSound = g[0]
		var sim: SkaterSim = g[1]
		snd.played.clear()
		sim.pos = Vector3(0.1, 1.0, 0.2)
		sim.vel = Vector3(0, 0, -6.0)
		var n := 180
		for i in n:
			sim.time += FRAME
			sim.pos += sim.vel * FRAME
			snd.update(FRAME)
		var got := _played(snd, "edge_joint")
		var want: float = 0.0 if q[3] == 0.0 else 18.0 / float(q[3]) * q[4]
		check(absf(got.size() - want) <= q[4], "%s %s: %d joints in 18 m, wanted %.0f" % [q[0], q[1], got.size(), want])
		if q[4] == 2 and got.size() > 3:
			var two := 0
			for i in got.size() - 1:
				if absf(float(got[i + 1].t) - float(got[i].t) - 0.38 / 6.0) < 0.022:
					two += 1
			check(two >= got.size() / 2 - 1, "%s: front and back truck are not told apart" % q[0])
		snd.queue_free()


## A slide that lasts is heard as long as it lasts.
func test_a_long_slide_does_not_run_out() -> void:
	var k := TestKit.new(holder)
	k.plane("smooth", -60, -60, 60, 60)
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	for t in snd.lib.powerslide:
		t.dur = 0.5
	sim.reset(Vector3(0, 0, 20), F, 6.0)
	_go(sim, snd, 0.3)
	sim.slide_dir = 1
	snd.on_event({"e": "slide", "dir": 1, "pos": sim.pos})
	var low := 99.0
	for i in 100:
		sim.slide_dir = 1
		snd.update(FRAME)
		if i > 6:
			low = minf(low, snd.slide_db())
	check(low > -30.0, "a slide of 1.6 s went down to %.1f dB" % low)
	check(_played(snd, "powerslide").size() >= 3, "%d takes of half a second in 1.6 s" % _played(snd, "powerslide").size())


# ---- feet -----------------------------------------------------------------------------------------------------------------------

## The pushing foot is heard on the ground and, softly, when it is back on the board.
## The shoe leaves the nose a moment after the tail has hit, not with it (in recordings of flip tricks 0.17 to 0.29 s after it, of which
## the jump here is a little quicker); a flip begun up in the air is heard when it begins.
func test_the_flick_comes_after_the_pop() -> void:
	for late: bool in [false, true]:
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		var r := await _rig(k)
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.reset(Vector3(0, 0, 20), F, 5.5)
		sim.push_rest = 9.0
		var st := {"flip": -1.0}
		_go(sim, snd, 2.2, [[0.2, "pop", true], [0.9, "pop", false]] + ([[1.15, "flip", true], [1.25, "flip", false]] if late else [[0.92, "flip", true], [1.02, "flip", false]]), func(t, e):
			if e.get("e", "") == "flip": st.flip = sim.time)
		var p := _played(snd, "pop_")
		var f := _played(snd, "flick")
		check(p.size() == 1 and f.size() == 1 and st.flip >= 0.0, "pops %d, flicks %d, flips %.2f" % [p.size(), f.size(), st.flip])
		if p.size() == 1 and f.size() == 1:
			info["late" if late else "with the pop"] = [snappedf(f[0].t - p[0].t, 0.001), snappedf(f[0].t - st.flip, 0.001)]
			if late:
				check(f[0].t - st.flip < 0.04, "a flip in the air is heard %.3f s after it began" % (f[0].t - st.flip))
			else:
				between(f[0].t - p[0].t, 0.07, 0.13, "the flick after the pop, s")
		snd.queue_free()


## A push is as long as the simulation says: the shoe on the ground when it comes down, for as long as it is down, and the foot on the deck
## when the push is over. The faster he rolls the shorter and the sharper.
func test_the_foot_comes_back() -> void:
	var got: Array = []
	for v: float in [1.0, 5.0]:
		var k := TestKit.new(holder)
		k.plane("smooth", -90, -90, 90, 90)
		var r := await _rig(k)
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.reset(Vector3(0, 0, 60), F, v)
		var st := {"t": -1.0, "down": 0.0, "on": 0.0, "len": 0.0, "loud": -99.0, "late": -99.0}
		_go(sim, snd, 2.2, [[0.0, "push", true], [0.5, "push", false]], func(t, e):
			if e.get("e", "") == "push" and st.t < 0.0:
				st.t = t
				st.down = sim.push_down
				st.on = sim.push_on
				st.len = sim.push_len
			if e.is_empty() and st.t >= 0.0:
				for q in snd._pool:
					if q.stream != null and snd.lib["push"].any(func(x): return x.stream == q.stream):
						if t < st.t + st.down + 0.6 * st.on: st.loud = maxf(st.loud, q.volume_db)
						if t > st.t + st.down + st.on + 0.16 and t < st.t + st.len: st.late = maxf(st.late, q.volume_db))
		var p := _played(snd, "push")
		var b := _played(snd, "board_tap")
		check(st.t >= 0.0 and p.size() >= 1 and b.size() >= 1, "at %.0f m/s: pushes %d, feet back %d" % [v, p.size(), b.size()])
		if p.size() < 1 or b.size() < 1 or st.t < 0.0:
			continue
		near(p[0].t - st.t, st.down, 0.034, "at %.0f m/s the shoe is heard after, s" % v)
		between(b[0].t - st.t, st.len - 0.12, st.len + 0.05, "at %.0f m/s the foot is on the deck after, s" % v)
		check(b[0].db < p[0].db, "the foot on the board is as loud as the push")
		check(st.late < st.loud - 30.0, "at %.0f m/s the shoe is on the ground %.2f s and heard longer (%.0f, then %.0f dB)" % [v, st.on, st.loud, st.late])
		got.append([st.on, p[0].pitch])
		snd.queue_free()
	if got.size() == 2:
		check(got[1][0] < got[0][0] and got[1][1] > got[0][1] * 1.04, "a push at 1 m/s and one at 5: %s" % [got])


## He brakes with the sole of his shoe on the ground: heard while it is there.
func test_the_dragging_shoe_is_heard() -> void:
	var k := TestKit.new(holder)
	k.plane("smooth", -60, -60, 60, 60)
	var r := await _rig(k)
	var sim: SkaterSim = r[0]
	var snd: SkateSound = r[1]
	sim.reset(Vector3(0, 0, 40), F, 5.0)
	_go(sim, snd, 0.3)
	check(_played(snd, "scrape").is_empty(), "scraping without braking")
	for i in 30:
		sim.braking = 1.0
		snd.update(FRAME)
	check(_played(snd, "scrape").size() >= 1, "braking is silent")
	var heard := snd.drag_heard()
	check(heard > -38.0, "braking at %.1f LUFS" % heard)
	for i in 20:
		sim.braking = 0.0
		snd.update(FRAME)
	check(snd.drag_heard() < -60.0, "the shoe drags on: %.1f LUFS" % snd.drag_heard())


# ---- rooms and the place --------------------------------------------------------------------------------------------------------

## Between tricks the place is there: 10 to 16 dB under the wheels, in every part of the level, and no two parts are the same.
func test_the_place_is_there_and_differs() -> void:
	var sums := {}
	for kind: String in PlaceSound.MIX:
		var pw := 0.0
		for c: String in PlaceSound.MIX[kind]:
			pw += pow(10.0, float(PlaceSound.MIX[kind][c]) / 10.0)
		sums[kind] = 10.0 * log(pw) / log(10.0)
	info["place"] = sums
	# (three judges: sun, shade, hall and street hardly differ)
	check(sums.values().max() - sums.values().min() >= 4.0, "the loudest place is only %.1f dB over the quietest" % (sums.values().max() - sums.values().min()))
	var wheels := float(SkateSound.ROLL_AT["smooth"])
	for kind: String in sums:
		between(wheels - sums[kind], 3.0, 13.0, "%s: wheels over the place, dB" % kind)
	var kinds: Array = sums.keys()
	for i in kinds.size():
		for j in range(i + 1, kinds.size()):
			var d := 0.0
			var all := {}
			for c: String in PlaceSound.MIX[kinds[i]]: all[c] = true
			for c: String in PlaceSound.MIX[kinds[j]]: all[c] = true
			for c: String in all:
				d = maxf(d, absf(maxf(float(PlaceSound.MIX[kinds[i]].get(c, -70.0)), -60.0) - maxf(float(PlaceSound.MIX[kinds[j]].get(c, -70.0)), -60.0)))
			check(d >= 3.0, "%s and %s sound the same" % [kinds[i], kinds[j]])


# ---- music ----------------------------------------------------------------------------------------------------------------------

class Stand:
	extends Node
	var mode := "title"
	var session := {"score": {"over": false}}


func _radio() -> Array:
	var m := Stand.new()
	holder.add_child(m)
	var r := Radio.new()
	m.add_child(r)
	await tree.process_frame
	return [m, r]


func test_the_music_sits_under_the_skating() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	r.play("title")
	for i in 120: r._process(FRAME)
	var title := r.player.volume_db - float(r.now.get("gain_db", 0.0))
	near(title, 0.0, 0.3, "music of the title, dB under its own level")
	m.mode = "run"
	r.play("run")
	var last := r.player.volume_db
	var most := 0.0
	var file: String = r.now.file
	for i in 360:
		r._process(FRAME)
		if r.now.file == file and r.vol > 0.3:
			most = maxf(most, absf(r.player.volume_db - last))
		file = r.now.file
		last = r.player.volume_db
	var run := r.player.volume_db - float(r.now.get("gain_db", 0.0))
	# (it opens up with the first landing: t86; held back it is a little softer)
	between(run, Radio.UNDER + Radio.HELD - 0.1, Radio.UNDER + 0.1, "music of a run, dB under its own level")
	# (it was -8 to -3: three judges of Nov 30 heard a hum where music should be, "too thin to be music"; it is heard as a song beside the board now)
	between(Radio.UNDER, -2.0, 2.0, "how far it is under its own level while somebody skates, dB")
	check(most < 1.5, "the music goes down in steps of %.1f dB" % most)
	m.queue_free()


func test_the_music_goes_at_the_end_of_a_run_and_the_next_track_comes() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	m.mode = "run"
	r.play("run")
	for i in 200: r._process(FRAME)
	var file: String = r.now.file
	m.session.score.over = true
	var low := 99.0
	var t_next := -1.0
	for i in 240:
		if i == 66:
			m.mode = "result"
			r.play("run")
		r._process(FRAME)
		if r.now.file == file:
			low = minf(low, r.player.volume_db - float(r.now.get("gain_db", 0.0)))
		elif t_next < 0.0:
			t_next = i * FRAME
	check(low < -30.0, "the track of the run never went (%.1f dB)" % low)
	check(t_next > 0.8 and t_next < 3.0, "the next track after %.2f s" % t_next)
	# and it goes on into the next run, with its name on the screen again
	var next: String = r.now.file
	for i in 300: r._process(FRAME)
	m.session.score.over = false
	m.mode = "run"
	r.play("run")
	r._process(FRAME)
	check(r.changed < 1.0, "the name of the track is not shown at the start of the run")
	for i in 400: r._process(FRAME)
	check(r.now.file == next, "another track again")
	m.queue_free()


## A film of one run says which track it wants and from where (--track=NAME@SECONDS[@DB]): it is heard once, under the skating from its first
## note, to its own end over the result; nothing comes after it.
func test_a_film_says_where_the_music_begins() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	r.only = "write-it-down@65.2"
	r._shuffle()
	# (a film goes through the title into its run in one picture: the track does not begin twice)
	m.mode = "title"
	r.play("title")
	m.mode = "run"
	r.play("run")
	var gain := float(r.now.get("gain_db", 0.0))
	var low := 99.0
	var loud := -99.0
	for i in 200:
		r._process(FRAME)
		loud = maxf(loud, r.player.volume_db - gain)
		if i > 60:
			low = minf(low, r.player.volume_db - gain)
	check(String(r.now.file).contains("write-it-down"), "another track: %s" % r.now.file)
	near(r.began, 65.2, 0.001, "it begins at, s")
	near(loud, Radio.UNDER, 0.01, "the loudest of its beginning, dB")
	near(low, Radio.UNDER, 0.01, "the least once it has come, dB")
	# the end of the run: neither away nor louder nor another
	m.session.score.over = true
	for i in 300:
		if i == 66:
			m.mode = "result"
			r.play("run")
		r._process(FRAME)
		low = minf(low, r.player.volume_db - gain)
		loud = maxf(loud, r.player.volume_db - gain)
	check(String(r.now.file).contains("write-it-down"), "another track after the run: %s" % r.now.file)
	near(low, Radio.UNDER, 0.01, "the least over the result, dB")
	near(loud, Radio.UNDER, 0.01, "the loudest over the result, dB")
	# its own end: then nothing
	r.next()
	near(r.began, 65.2, 0.001, "it began again at, s")
	check(r.at == 0, "another one after it: %d" % r.at)
	m.queue_free()
	# ... and, if the film wants it, so many dB less or more than the game has it
	var b := await _radio()
	var q: Radio = b[1]
	q.only = "write-it-down@12@-2.5"
	q._shuffle()
	b[0].mode = "run"
	q.play("run")
	for i in 120: q._process(FRAME)
	near(q.began, 12.0, 0.001, "it begins at, s")
	near(q.player.volume_db - gain, Radio.UNDER - 2.5, 0.01, "2.5 dB less, dB")
	b[0].queue_free()


## ... and without a place (--track=NAME) it is the only track, as often as a track is wanted.
func test_one_track_for_a_session() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	r.only = "write-it-down"
	r._shuffle()
	for i in 3:
		r.next()
		check(String(r.now.file).contains("write-it-down"), "another track: %s" % r.now.file)
		near(r.began, float(r.now.get("from", 0.0)), 0.001, "it begins at, s")
	m.queue_free()


func test_volumes_work() -> void:
	var was := {}
	for b: String in ["Music", "Skate", "Place"]:
		var i := AudioServer.get_bus_index(b)
		was[b] = [AudioServer.get_bus_volume_db(i), AudioServer.is_bus_mute(i)]
	Options.to_sound({"music": 0, "sound": 10, "place": 5})
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music at 0 is heard")
	near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Skate")), 0.0, 0.01, "skating at 10")
	near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Place")), linear_to_db(0.25), 0.01, "the place at 5")
	for b: String in was:
		var i := AudioServer.get_bus_index(b)
		AudioServer.set_bus_volume_db(i, was[b][0])
		AudioServer.set_bus_mute(i, was[b][1])
	var pl := PlaceSound.new()
	holder.add_child(pl)
	for p in pl.find_children("*", "AudioStreamPlayer", true, false):
		check(p.bus == "Place", "a bed on bus %s" % p.bus)
	pl.queue_free()


# ---- without a screen -----------------------------------------------------------------------------------------------------------

func _playing(n: Node) -> int:
	var out := 0
	for t: String in ["AudioStreamPlayer3D", "AudioStreamPlayer"]:
		out += n.find_children("*", t, true, false).filter(func(p): return p.playing).size()
	return out


## Without a screen pictures go by much faster than the mixer comes to mix, and the engine then frees now and then what the mixer copies
## (signal 11 in the sound thread): nothing is played there, and everything that is told is told as ever.
func test_without_a_screen_nothing_is_mixed() -> void:
	var was := Buses.real_mix
	check(was == (DisplayServer.get_name() != "headless" or OS.has_feature("movie")), "the mixer is %s here" % ("used" if was else "not used"))
	var told: Array = []
	for real: bool in [true, false]:
		Buses.real_mix = real
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		k.rail("steel", PackedVector3Array([Vector3(0, 0.40, 4), Vector3(0, 0.40, -8)]))
		var r := await _rig(k)
		var sim: SkaterSim = r[0]
		var snd: SkateSound = r[1]
		sim.reset(Vector3(0.1, 0, 9.0), F, 4.5)
		var st := {"most": 0, "gains": [], "takes": [], "n": 0}
		_go(sim, snd, 6.0, [[0.0, "push", true], [0.35, "push", false], [0.4, "pop", true], [0.62, "pop", false], [3.2, "pop", true], [3.6, "pop", false], [3.62, "flip", true], [3.7, "flip", false], [4.4, "right", true]], func(_t, e):
			if e.is_empty():
				st.n += 1
				if st.n % 10 == 0:
					st.most = maxi(st.most, _playing(snd))
				st.gains.append([snappedf(snd.roll_db(), 0.01), snappedf(snd.grind_heard(), 0.01), snappedf(snd.spin_heard(), 0.01)])
				st.takes.append(snd.rolling()))
		told.append({"played": snd.played.map(func(p): return [snappedf(p.t, 0.001), p.cat, p.file, snappedf(p.db, 0.001), snappedf(p.pitch, 0.0001)]), "gains": st.gains, "takes": st.takes})
		if real:
			check(st.most > 2, "with the mixer %d players play" % st.most)
			info["players"] = st.most
			info["told"] = snd.played.size()
		else:
			check(st.most == 0, "%d players play without a screen" % st.most)
			info["kinds"] = snd.played.map(func(p): return p.cat).reduce(func(a, c): return a if a.has(c) else a + [c], [])
		holder.remove_child(snd)
		snd.free()
	Buses.real_mix = was
	check(told[0].played.size() > 8, "only %d sounds" % told[0].played.size())
	check(told[0].played == told[1].played, "what was played is told otherwise without a screen")
	check(told[0].gains == told[1].gains, "levels are told otherwise without a screen")
	check(told[0].takes == told[1].takes, "the takes of the wheels are told otherwise without a screen")


func test_without_a_screen_the_place_and_the_music_go_on() -> void:
	var was := Buses.real_mix
	Buses.real_mix = false
	var pl := PlaceSound.new()
	holder.add_child(pl)
	pl.ear = Vector3(-60, 2, 40)
	pl.next_train = 0.3
	for i in 240:
		pl.update(FRAME, "river", 0.8)
	if not pl.players.is_empty():
		check(_playing(pl) == 0, "%d beds play without a screen" % _playing(pl))
		check(pl.going.get("river", false) and float(pl.players["river"].volume_db) > -50.0, "the river is not told: %s" % [pl.going])
		check(pl.trains.is_empty() or pl.train_left > 0.0, "no train came")
		for i in 400:
			pl.update(FRAME, "hall", 0.0)
		check(pl.going.get("hall_tone", false), "the hall is not told: %s" % [pl.going])
	pl.queue_free()
	var a := await _radio()
	var r: Radio = a[1]
	if not r.tracks.is_empty():
		r.play("run")
		r.play("run")
		for i in 60: r._process(FRAME)
		var first: String = r.now.file
		check(r.on and not r.player.playing and r.player.stream != null, "a track is told to play, not played")
		check(r.at == 0, "tracks run away: %d" % r.at)
		r.left = 0.1
		for i in 30: r._process(FRAME)
		check(r.now.file != first and r.at == 1 and r.left > 5.0, "the next track does not come by itself: %s" % r.now.file)
	a[0].queue_free()
	Buses.real_mix = was
