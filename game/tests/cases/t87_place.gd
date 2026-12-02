extends TestCase
## Two dams stand beyond the walls, water comes down them all day (the world helper's tools/art/dam.py: "intake" by the gates, "upper" across the river): their roar is
## everywhere out of doors, louder and brighter towards them, duller from afar, and walls keep it out. Written before game/src/audio/place_sound.gd had them.

const FRAME := 1.0 / 60.0


func _place() -> PlaceSound:
	var pl := PlaceSound.new()
	pl.breathe = 0.0                  # (what is measured here is the level of a bed as it should be; that it moves by itself: test_the_bed_breathes)
	holder.add_child(pl)
	await tree.process_frame
	return pl


func _at(pl: PlaceSound, p: Vector3, kind := "open") -> Dictionary:
	pl.ear = p
	return pl.wanted(kind, 0.0)


func _sum(w: Dictionary, of: Array) -> float:
	var pw := 0.0
	for c: String in of:
		pw += pow(10.0, float(w.get(c, -99.0)) / 10.0)
	return 10.0 * log(maxf(pw, 1e-12)) / log(10.0)


const ALL := ["falls", "falls_by", "roar", "roar_far"]


## Beside the intake dam (the fish ladder's head, the east wall) it is the loudest thing of the place; at the west end it is only a murmur.
func test_the_near_dam_is_louder_the_nearer() -> void:
	var pl := await _place()
	var last := 99.0
	var got: Array = []
	for x: float in [66.0, 40.0, 10.0, -20.0, -50.0]:
		var l := _sum(_at(pl, Vector3(x, 2, -45)), ["falls", "falls_by", "roar"])
		got.append(snappedf(l, 0.1))
		check(l < last - 0.8, "the near dam is no softer further off: %s" % [got])
		last = l
	info["from 66 m east to 50 m west, LUFS"] = got
	between(got[0], -42.0, -35.0, "the near dam at the east wall, LUFS")
	between(got[-1], -56.0, -45.0, "the near dam at the west end, LUFS")
	pl.queue_free()


## What is near has its hiss, what is far only its roar.
func test_far_water_is_dull() -> void:
	var pl := await _place()
	var near_ := _at(pl, Vector3(66, 2, -60))
	var far_ := _at(pl, Vector3(-50, 2, 30))
	check(float(near_.falls) > float(near_.roar) - 1.0, "near: hiss %.1f, roar %.1f" % [near_.falls, near_.roar])
	check(float(far_.falls) < float(far_.roar) - 6.0, "far: hiss %.1f, roar %.1f" % [far_.falls, far_.roar])
	pl.queue_free()


## The long dam lies 220 to 330 m away from everything: about as loud everywhere out of doors, most along the river.
func test_the_long_dam_is_everywhere() -> void:
	var pl := await _place()
	var low := 99.0
	var high := -99.0
	for p: Vector3 in [Vector3(-40, 2, -40), Vector3(0, 2, -40), Vector3(60, 2, -20), Vector3(-30, 2, 33), Vector3(50, 3, 34), Vector3(0, 2, 15)]:
		var l := float(_at(pl, p).roar_far)
		low = minf(low, l)
		high = maxf(high, l)
	info["the long dam, LUFS"] = [snappedf(low, 0.1), snappedf(high, 0.1)]
	between(low, -50.0, -42.0, "where it is softest, LUFS")
	between(high - low, 0.8, 5.0, "between the softest and the loudest place, dB")
	check(float(_at(pl, Vector3(0, 2, 33)).roar_far) > float(_at(pl, Vector3(0, 2, -45)).roar_far) + 0.8, "it is no louder at the river")
	pl.queue_free()


## In the hall, under the terrace and in the pipes it is shut out, the hiss before the roar.
func test_walls_shut_it_out() -> void:
	var pl := await _place()
	for q: Array in [["hall", 10.0], ["pipe", 12.0], ["tunnel", 3.0]]:
		var out := _at(pl, Vector3(20, 2, -24), "yard")
		var in_ := _at(pl, Vector3(20, 2, -24), q[0])
		check(_sum(out, ALL) - _sum(in_, ALL) > q[1] * 0.7, "%s: %.1f outside, %.1f inside" % [q[0], _sum(out, ALL), _sum(in_, ALL)])
		check(float(out.falls) - float(in_.falls) > float(out.roar_far) - float(in_.roar_far) + 1.0, "%s: the hiss comes in as the roar does" % q[0])
	pl.queue_free()


## Going from the plaza into the hall nothing jumps: no bed changes by more than 0.6 dB a picture once it can be heard under wheels.
func test_nothing_jumps() -> void:
	var pl := await _place()
	for i in 240:
		pl.update(FRAME, "yard", 0.0)
	var was := {}
	var most := 0.0
	for i in 200:
		pl.update(FRAME, "hall" if i > 40 else "yard", 0.0)
		for c: String in pl.players:
			var v: float = pl.players[c].volume_db + float(pl.lufs.get(c, 0.0))
			if was.has(c) and float(was[c]) > -46.0 and v > -46.0:
				most = maxf(most, absf(v - float(was[c])))
			was[c] = v
	check(most < 0.6, "a bed goes by %.2f dB in a picture" % most)
	pl.queue_free()


## There are recordings for all of them, long enough not to be heard going round, and the place as a whole stays under the wheels.
## The place is a little louder while he is in the air (the hush is the place, not nothing) and while he rolls than when he stands; it moves there without a step, and it is the same place.
func test_the_place_rises_a_little_in_the_air() -> void:
	var pl := await _place()
	pl.ear = Vector3(0, 2, -30)
	var vols := func() -> Dictionary:
		var o := {}
		for b: String in pl.players:
			o[b] = pl.players[b].volume_db
		return o
	var run := func(lift: float, secs: float) -> void:
		Buses.place_lift = lift
		for i in int(secs * 60.0):
			pl.update(1.0 / 60.0, "open", 0.0)
	run.call(0.0, 8.0)
	var base: Dictionary = vols.call()
	run.call(2.5, 4.0)
	var up: Dictionary = vols.call()
	run.call(0.0, 6.0)
	var back: Dictionary = vols.call()
	Buses.place_lift = 0.0
	var n := 0
	for b: String in base:
		if float(base[b]) > -60.0:
			n += 1
			check(absf(float(up[b]) - float(base[b]) - 2.5) < 0.3, "%s rises by %.1f" % [b, float(up[b]) - float(base[b])])
			check(absf(float(back[b]) - float(base[b])) < 0.3, "%s is %.1f off where it was" % [b, float(back[b]) - float(base[b])])
	check(n >= 2, "only %d beds are heard" % n)
	# (a step in what is wanted is not a step in what is heard)
	var last: Dictionary = vols.call()
	Buses.place_lift = 2.5
	var most := 0.0
	for i in 30:
		pl.update(1.0 / 60.0, "open", 0.0)
		var v: Dictionary = vols.call()
		for b: String in v:
			if float(base[b]) > -50.0 and float(last[b]) > -50.0:            # (what was not heard at first comes in or goes out by itself, as it always does, at any step: it is not this)
				most = maxf(most, absf(float(v[b]) - float(last[b])))
		last = v
	Buses.place_lift = 0.0
	check(most < 0.25, "a bed moves %.2f dB in a picture" % most)
	pl.queue_free()


func test_there_are_recordings() -> void:
	var pl := await _place()
	if pl.players.is_empty():
		info.skipped = "no library"
		return
	for b: String in ALL:
		check(pl.players.has(b), "no recording for %s" % b)
		if pl.takes.has(b):
			for t: Dictionary in pl.takes[b]:
				check(float(t.dur) >= 55.0, "%s goes round every %.0f s" % [t.file, t.dur])
	for q: Array in [[Vector3(-25, 2, -40), "yard"], [Vector3(60, 3, -20), "yard"], [Vector3(0, 2, 33), "river"], [Vector3(20, 1, -10), "hall"], [Vector3(-45, 0, 8), "bowl"]]:
		var w := _at(pl, q[0], q[1])
		var all := _sum(w, w.keys())
		info["%s at %s" % [q[1], q[0]]] = snappedf(all, 0.1)
		between(float(SkateSound.ROLL_AT.smooth) - all, 2.0, 10.0, "%s at %s: wheels over the place, dB" % [q[1], q[0]])
	pl.queue_free()


## The place is never one flat line: each bed wanders by a decibel or two at its own pace, slowly; three judges heard "one steady, featureless bed in every gap".
func test_the_bed_breathes() -> void:
	var pl := await _place()
	pl.breathe = 1.0
	if pl.players.is_empty():
		info.skipped = "no library"
		return
	pl.ear = Vector3(0, 2, -30)
	for i in 600:
		pl.update(FRAME, "open", 0.0)
	var lo := {}
	var hi := {}
	var last := {}
	var most := 0.0
	for i in 1500:
		pl.update(FRAME, "open", 0.0)
		for b: String in pl.players:
			var v: float = pl.players[b].volume_db
			if v < -50.0:
				continue
			lo[b] = minf(float(lo.get(b, 99.0)), v)
			hi[b] = maxf(float(hi.get(b, -99.0)), v)
			if last.has(b):
				if absf(v - float(last[b])) > most:
					most = absf(v - float(last[b]))
					info["largest step was of"] = [b, i, snappedf(v, 0.1), snappedf(float(last[b]), 0.1)]
			last[b] = v
	var wide := 0
	for b: String in lo:
		if float(hi[b]) - float(lo[b]) > 1.5:
			wide += 1
	info["beds that wander more than 1.5 dB"] = [wide, lo.size(), "largest step in a picture %.2f" % most]
	check(wide >= 2, "the bed is flat: %s" % [info])
	check(most < 0.6, "a bed moves %.2f dB in a picture" % most)
	pl.queue_free()


## In a fast air the wind is heard (leaves and trees are the wind's own recordings): Buses.gust, 0..1, from how fast he goes.
func test_a_fast_air_has_its_wind() -> void:
	var pl := await _place()
	if not pl.players.has("wind_trees"):
		info.skipped = "no library"
		return
	pl.ear = Vector3(0, 2, -30)
	for i in 400:
		pl.update(FRAME, "open", 0.0)
	var calm := float(pl.players["wind_trees"].volume_db)
	Buses.gust = 1.0
	for i in 60:
		pl.update(FRAME, "open", 0.0)
	var fast := float(pl.players["wind_trees"].volume_db)
	Buses.gust = 0.0
	for i in 300:
		pl.update(FRAME, "open", 0.0)
	check(fast > calm + 4.0, "in a fast air the wind is %.1f dB up" % (fast - calm))
	check(absf(float(pl.players["wind_trees"].volume_db) - calm) < 0.7, "it goes back: %.1f off" % (float(pl.players["wind_trees"].volume_db) - calm))
	pl.queue_free()


## The people who look on are heard where they are: a soft murmur within thirty metres, and when a line was worth something somebody near calls out. (Judges: "nobody is there".) Written before place_sound.gd had it.
func test_the_people_are_heard() -> void:
	var pl := await _place()
	if not pl.players.has("murmur"):
		info.skipped = "no library with people"
		return
	var f := [{"at": Vector3(4, 1.6, -30), "glad": -1.0}]
	pl.folk_of = func() -> Array: return f
	pl.ear = Vector3(0, 2, -30)
	for i in 400:
		pl.update(FRAME, "yard", 0.0)
	var near := float(pl.players["murmur"].volume_db) + float(pl.lufs.get("murmur", -20.0))
	pl.ear = Vector3(0, 2, 20)
	for i in 400:
		pl.update(FRAME, "yard", 0.0)
	var far := float(pl.players["murmur"].volume_db) + float(pl.lufs.get("murmur", -20.0))
	pl.ear = Vector3(0, 2, -30)
	for i in 400:
		pl.update(FRAME, "yard", 0.0)
	info["murmur, LUFS, 4 m off and 50 m off"] = [snappedf(near, 0.1), snappedf(far, 0.1)]
	check(near > -52.0 and near < -36.0, "4 m off they are at %.1f LUFS" % near)
	check(far < near - 12.0, "50 m off they are at %.1f" % far)
	# a call, once for each time somebody is glad
	pl.calls = 0
	f[0].glad = 0.0
	for i in 60:
		pl.update(FRAME, "yard", 0.0)
	check(pl.calls == 1, "%d calls for one good line" % pl.calls)
	for i in 60:
		pl.update(FRAME, "yard", 0.0)
	check(pl.calls == 1, "he calls again and again: %d" % pl.calls)
	f[0].glad = -1.0
	for i in 20:
		pl.update(FRAME, "yard", 0.0)
	f[0].glad = 3.0
	for i in 40:
		pl.update(FRAME, "yard", 0.0)
	check(pl.calls == 2, "%d calls for two" % pl.calls)
	# ... and when he falls near somebody, once for the fall; far off nobody says anything
	Buses.fell = true
	for i in 40:
		pl.update(FRAME, "yard", 0.0)
	check(pl.calls == 3, "%d calls for a fall" % (pl.calls - 2))
	Buses.fell = false
	pl.ear = Vector3(0, 2, 20)
	for i in 10:
		pl.update(FRAME, "yard", 0.0)
	Buses.fell = true
	for i in 40:
		pl.update(FRAME, "yard", 0.0)
	check(pl.calls == 3, "somebody 50 m off calls out")
	Buses.fell = false
	pl.queue_free()
