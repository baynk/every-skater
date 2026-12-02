extends TestCase
## The mixing thread looks buses up by name while it mixes; a bus added or renamed under it can take the whole game down (six crash
## reports of 25 and 26 November, all in that look-up). So every bus and effect is in the layout the engine loads before any sound,
## and nothing adds one later.


func _layout() -> Array:
	var out: Array = []
	for i in AudioServer.bus_count:
		var fx: Array = []
		for j in AudioServer.get_bus_effect_count(i):
			fx.append(AudioServer.get_bus_effect(i, j).get_class())
		out.append([AudioServer.get_bus_name(i), String(AudioServer.get_bus_send(i)), fx])
	return out


func test_the_layout_the_engine_loads_has_everything() -> void:
	var path := String(ProjectSettings.get_setting("audio/buses/default_bus_layout", ""))
	check(path != "" and ResourceLoader.exists(path), "no bus layout: '%s'" % path)
	var res: Resource = load(path)
	check(res is AudioBusLayout, "not a bus layout: %s" % path)
	var names := {}
	for p: Dictionary in res.get_property_list():
		if String(p.name).ends_with("/name"):
			names[String(res.get(p.name))] = true
	for b: String in ["Music", "Place", "Skate", "Room", "Wheels", "Hits"]:
		check(names.has(b), "no bus %s in %s (%s)" % [b, path, names.keys()])


func test_the_engine_starts_with_them() -> void:
	var l := _layout()
	info["layout"] = l
	var by := {}
	for b in l:
		by[b[0]] = b
	for b: String in ["Music", "Place", "Skate"]:
		check(by.has(b) and by[b][1] == "Master", "bus %s: %s" % [b, by.get(b, "missing")])
	for b: String in ["Room", "Wheels", "Hits"]:
		check(by.has(b) and by[b][1] == "Skate", "bus %s: %s" % [b, by.get(b, "missing")])
	if by.size() >= 7:
		check(by["Master"][2] == ["AudioEffectHardLimiter"], "Master: %s" % [by["Master"]])
		check(by["Music"][2] == ["AudioEffectLowPassFilter", "AudioEffectCompressor", "AudioEffectLowShelfFilter"], "Music: %s" % [by["Music"]])
		check(by["Wheels"][2] == ["AudioEffectHighShelfFilter", "AudioEffectCompressor"], "Wheels: %s" % [by["Wheels"]])
		# (no effect makes a room: the rooms are recordings, tests/cases/t85_rooms.gd)
		for b: String in ["Room", "Hits"]:
			check(by[b][2] == [], "%s: %s" % [b, by[b]])
		# (the place's hiss over 6.5 kHz is taken down by a shelf, which is no room: two critics saw a smooth hiss over 8 kHz under all that is ours, and films of real skating have it 6 to 9 dB less)
		check(by["Place"][2] == ["AudioEffectHighShelfFilter", "AudioEffectHighPassFilter"], "Place: %s" % [by["Place"]])
		check(by["Skate"][2] == ["AudioEffectPanner"], "Skate: %s" % [by["Skate"]])


## A bus that another one gives way to is mixed before it: the mixer goes from the last bus to the first, and what is not mixed yet is the block before.
func test_who_gives_way_listens_to_what_is_mixed_before_it() -> void:
	var n := 0
	for i in AudioServer.bus_count:
		for j in AudioServer.get_bus_effect_count(i):
			var c := AudioServer.get_bus_effect(i, j) as AudioEffectCompressor
			if c == null:
				continue
			n += 1
			var to := AudioServer.get_bus_index(c.sidechain)
			check(to > i, "%s listens to %s, which is mixed after it" % [AudioServer.get_bus_name(i), c.sidechain])
			between(c.release_ms, 40.0, 300.0, "%s comes back within, ms" % AudioServer.get_bus_name(i))
			# a hit of -2 dBFS (the loudest): it goes down by a few dB, not to nothing
			var down := 2.08 * maxf(-2.0 - c.threshold, 0.0) * (c.ratio - 1.0) / c.ratio
			info[AudioServer.get_bus_name(i)] = "%.1f dB under %s" % [down, c.sidechain]
			between(down, 1.5, 5.5, "%s under a loud hit, dB" % AudioServer.get_bus_name(i))
	check(n == 2, "%d buses give way" % n)


func test_building_and_the_radio_add_nothing() -> void:
	var before := _layout()
	Buses.build()
	check(_layout() == before, "Buses.build() changes the mixer: %s, was %s" % [_layout(), before])
	var r := Radio.new()
	holder.add_child(r)
	await tree.process_frame
	await tree.process_frame
	check(_layout() == before, "the radio changes the mixer: %s, was %s" % [_layout(), before])
	r.queue_free()
	await tree.process_frame


func test_the_limiter_is_the_same() -> void:
	var l: AudioEffectHardLimiter = AudioServer.get_bus_effect(0, 0) if AudioServer.get_bus_effect_count(0) > 0 else null
	check(l != null and absf(l.ceiling_db + 1.0) < 0.001 and absf(l.release - 0.12) < 0.001, "the limiter on Master")
	# ... and everything 1 dB up, which makes it as loud as tapes of real skating (-25.7 LUFS in the ten seconds of research/listening_round2.md,
	# ours -27.9 without it); 2 dB until the music came up by as much as that and the landings got their weight: the dB is theirs now
	check(l != null and absf(l.pre_gain_db - 1.0) < 0.001, "the gain before the limiter: %s" % (l.pre_gain_db if l != null else "none"))


## The music's bass gives way to a landing and comes back (three judges: a held 40 to 80 Hz bass takes the weight from the landings): a shelf under 90 Hz, gently, and nothing else of the song.
func test_the_bass_gives_way_to_a_landing() -> void:
	var i := AudioServer.get_bus_index("Music")
	var f := AudioServer.get_bus_effect(i, 2) as AudioEffectLowShelfFilter
	check(f != null and f.cutoff_hz <= 100.0, "the shelf: %s" % [f])
	for k in 60:
		Buses.bass(1.0 / 60.0)
	check(absf(linear_to_db(f.gain)) < 0.2, "at rest it is %.1f dB" % linear_to_db(f.gain))
	Buses.bass_gives_way(8.0)
	var got: Array = []
	for k in 60:
		Buses.bass(1.0 / 60.0)
		got.append(linear_to_db(f.gain))
	info["pictures 1, 4, 12, 30, 60"] = [got[0], got[3], got[11], got[29], got[59]]
	check(got[0] > -5.0, "it jumps: %.1f dB in a picture" % got[0])
	check(got[3] < -4.0 and got.min() > -9.0, "after four pictures it is %.1f dB, %.1f at the most" % [got[3], got.min()])
	check(got[59] > -1.0, "after a second it is still %.1f dB" % got[59])


## The place has no strip under 80 Hz, and its hiss moves (Buses.hiss).
func test_the_place_has_no_rumble_strip() -> void:
	var i := AudioServer.get_bus_index("Place")
	var hp := AudioServer.get_bus_effect(i, 1) as AudioEffectHighPassFilter
	check(hp != null and hp.cutoff_hz >= 80.0 and hp.cutoff_hz <= 110.0, "the high-pass: %s" % [hp])
	var sh := AudioServer.get_bus_effect(i, 0) as AudioEffectHighShelfFilter
	var was := sh.gain
	Buses.hiss(3.0)
	check(absf(linear_to_db(sh.gain / was) - 3.0) < 0.3, "the hiss does not move: %.2f dB" % linear_to_db(sh.gain / was))
	Buses.hiss(0.0)
	check(absf(sh.gain - was) < 0.005, "nor back")
