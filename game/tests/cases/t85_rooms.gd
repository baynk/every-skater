extends TestCase
## The places' own sound: what they give back of a hit, of wheels and of grinds comes out of recordings (impulse responses of real places run over the game's own
## recordings, tools/audio/rooms.py), not out of an effect. Written before game/src/audio/room_sound.gd was used by anything.

const FRAME := 1.0 / 60.0


func _stream(secs := 1.0) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 8000
	var d := PackedByteArray()
	d.resize(int(secs * 16000))
	w.data = d
	return w


func _rooms() -> RoomSound:
	var r := RoomSound.new()
	for kind: String in ["hall", "open", "tunnel"]:
		r.tails[kind] = {}
		for c: String in ["pop_concrete", "land_light", "lock_metal", "crack_one", "coping_clack"]:
			r.tails[kind][c] = [_stream(), _stream()]
	for kind: String in ["hall", "tunnel"]:
		r.loops[kind] = {"roll_smooth": {"stream": _stream(), "lufs": -23.0}, "grind_metal": {"stream": _stream(), "lufs": -23.0}}
	holder.add_child(r)
	return r


func test_a_hit_is_given_back_by_the_place_he_is_in() -> void:
	var r := _rooms()
	for q: Array in [["hall", "hall"], ["open", "open"], ["somewhere", "open"]]:
		Buses.place = q[0]
		r.played.clear()
		r.hit("pop_concrete", -4.0)
		check(r.played.size() == 1, "%s: %d tails" % [q[0], r.played.size()])
		var on: Array = r._pool.filter(func(p): return p.stream != null and r.tails[q[1]]["pop_concrete"].has(p.stream))
		check(on.size() == 1 and absf(on[0].volume_db + 4.0 - float(RoomSound.MORE.get(q[1], 0.0))) < 0.01 and on[0].bus == "Room", "%s: the tail is not as loud as its hit: %s" % [q[0], on.map(func(p): return [p.volume_db, p.bus])])
		for p in r._pool:
			p.stream = null
	# one after another, not the same again
	Buses.place = "hall"
	var last: AudioStream = null
	for i in 6:
		for p in r._pool:
			p.stream = null
		r.hit("land_light", 0.0)
		var s: AudioStream = r._pool.filter(func(p): return p.stream != null)[0].stream
		check(s != last, "the same tail twice running")
		last = s
	r.played.clear()
	r.hit("crack_wood", -9.0)
	r.hit("no such thing", 0.0)
	check(r.played.size() == 1 and r.played[0].cat == "crack_one", "what stands for what: %s" % [r.played])
	Buses.place = "open"
	r.queue_free()


func test_wheels_have_the_room_he_is_in() -> void:
	var r := _rooms()
	Buses.place = "open"
	for i in 60:
		r.lasting("roll_smooth", -30.0)
		r.update(FRAME)
	check(r.heard("hall", "roll_smooth") < -70.0, "wheels out of doors have the hall: %.1f" % r.heard("hall", "roll_smooth"))
	Buses.place = "hall"
	var last := -80.0
	var step := 0.0
	for i in 30:
		r.lasting("roll_smooth", -30.0)
		r.update(FRAME)
		var h := r.heard("hall", "roll_smooth")
		if last > -60.0:
			step = maxf(step, h - last)
		last = h
	near(r.heard("hall", "roll_smooth"), -30.0, 0.6, "wheels in the hall after half a second, LUFS of the dry ones")
	check(r.heard("tunnel", "roll_smooth") < -70.0, "... have the tunnel as well")
	# in the air they stop, and what they had in the room dies away
	for i in 3:
		r.lasting("roll_smooth", RoomSound.OFF)
		r.update(FRAME)
	check(r.heard("hall", "roll_smooth") > -45.0, "the room goes out with the wheels: %.1f" % r.heard("hall", "roll_smooth"))
	for i in 60:
		r.lasting("roll_smooth", RoomSound.OFF)
		r.update(FRAME)
	check(r.heard("hall", "roll_smooth") < -70.0, "it rings for a second and more: %.1f" % r.heard("hall", "roll_smooth"))
	# out of the hall into the undercroft
	for i in 60:
		r.lasting("roll_smooth", -30.0)
		r.update(FRAME)
	Buses.place = "tunnel"
	for i in 60:
		r.lasting("roll_smooth", -30.0)
		r.update(FRAME)
	near(r.heard("tunnel", "roll_smooth"), -30.0, 0.6, "wheels in the undercroft, LUFS")
	check(r.heard("hall", "roll_smooth") < -60.0, "the hall goes with him: %.1f" % r.heard("hall", "roll_smooth"))
	r.hush()
	check(r.heard("tunnel", "roll_smooth") <= RoomSound.OFF, "hush")
	Buses.place = "open"
	r.queue_free()


## The delivered rooms: every kind of place has something for what happens everywhere, and wheels and grinds have one in the hall, the undercroft and the pipes.
func test_every_place_has_its_own() -> void:
	var r := RoomSound.read_rooms()
	if r.tails.is_empty():
		info["rooms"] = "not delivered yet"
		check(not FileAccess.file_exists("res://audio/room_manifest.json"), "a manifest, but nothing was read from it")
		return
	var kinds: Array = PlaceSound.MIX.keys()
	for kind: String in kinds:
		check(r.tails.has(kind), "no tails for %s" % kind)
		for c: String in ["pop_concrete", "pop_wood", "land_light", "land_heavy", "land_wood", "land_sketchy", "lock_metal", "lock_concrete", "coping_clack", "bail", "board_tumble", "catch", "kerb_bump", "push"]:
			check(r.tails.get(kind, {}).get(c, []).size() >= 1, "%s gives nothing back of %s" % [kind, c])
	for kind: String in ["hall", "tunnel", "pipe"]:
		for c: String in ["roll_smooth", "roll_rough", "roll_brick", "roll_slabs", "roll_wood", "grind_metal", "grind_concrete", "slide_metal", "slide_ledge", "powerslide"]:
			check(r.loops.get(kind, {}).has(c), "%s has nothing of %s" % [kind, c])
	for kind: String in ["open", "yard", "river"]:
		check(not r.loops.has(kind), "out of doors (%s) wheels have a room" % kind)
	info["tails"] = kinds.map(func(k): return [k, r.tails.get(k, {}).values().map(func(v): return v.size()).reduce(func(a, b): return a + b, 0)])


## Tails of real places only: no bus has an effect that makes rooms.
func test_no_room_comes_out_of_an_effect() -> void:
	for i in AudioServer.bus_count:
		for j in AudioServer.get_bus_effect_count(i):
			var c := AudioServer.get_bus_effect(i, j).get_class()
			check(not (c in ["AudioEffectReverb", "AudioEffectDelay", "AudioEffectChorus", "AudioEffectPhaser"]), "bus %s has a %s" % [AudioServer.get_bus_name(i), c])


## A pop in the turbine hall is given back by it; a joint in the ground is not (it is too soft), and what is far from the camera has as much room as ever.
func test_the_skating_asks_the_rooms() -> void:
	var sim := await make_sim(TestKit.new(holder))
	var snd := SkateSound.new()
	holder.add_child(snd)
	snd.open(sim)
	if snd.lib.is_empty() or snd.rooms.tails.is_empty():
		info["rooms"] = "not delivered yet"
		return
	Buses.place = "hall"
	snd.rooms.played.clear()
	snd.on_event({"e": "pop", "pow": 0.8, "surf": "concrete", "v": 4.0, "pos": Vector3.ZERO})
	snd.on_event({"e": "land", "quality": 2, "impact": 6.9, "height": 0.88, "drop": 2.0, "kind": "pop", "surf": "concrete", "air": 1.0, "vert": false, "pos": Vector3.ZERO})
	var got: Array = snd.rooms.played.map(func(p): return [p.room, p.cat])
	check(got.has(["hall", "pop_concrete"]) and got.has(["hall", "land_heavy"]), "the hall gives back %s" % [got])
	for p in snd.rooms.played:
		var of: Array = snd.played.filter(func(q): return q.cat == p.cat)
		check(of.size() == 1 and absf(float(of[0].db) - float(p.db)) < 0.01, "%s is played at %s and given back at %.1f" % [p.cat, of.map(func(q): return q.db), p.db])
	# wheels: what the hall has of them follows them
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.surf = "concrete"
	sim.vel = Vector3(0, 0, -6)
	for i in 60:
		snd.update(FRAME)
	check(snd.rooms.heard("hall", "roll_rough") > -45.0, "wheels in the hall have none of it: %.1f" % snd.rooms.heard("hall", "roll_rough"))
	snd.rooms.played.clear()
	snd.one("crack_one", -9.0, Vector3.ZERO)
	check(snd.rooms.played.is_empty(), "a joint rings through the hall")
	Buses.place = "open"
	snd.queue_free()
