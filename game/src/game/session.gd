class_name Session
extends Node3D
## One skater in one place: simulation, body, camera, score. Menus and clocks sit above it.

signal happened(e: Dictionary)
signal scored(f: Dictionary)     # everything the score says, once, in order, before `happened` of what it came from

const PRACTICE_FILM := 45.0      # seconds of practice that can be seen again

var stage: Stage
var sim := SkaterSim.new()
var fast := false                # "Speed" in Settings (main.gd): what a player rides with; a tape rides with what it says, Usual if it does not say
var embodied := false            # he is whole (anim comes first)
var anim: RiderAnimator
var cam: FilmerCam
var score := LineScore.new()
var fall: Fall
var sound: SkateSound
var place: PlaceSound
var inp := SimInput.new()
var running := false             # simulation advances
var listening := false           # reads the player
var tape := PackedByteArray()    # every tick's input, for replays
var aim_help := true             # the option "Grind help" (aim_help.gd)
var late_flick := true           # a flick pressed a tenth of a second before the wheels are down is kept for the landing
var soft_keys := true            # a key turns him half as hard at first
var aim := AimHelp.new()
var own_push := true             # the option "He pushes": by himself; false: only when he is told
var downs: Array = []            # [tick, x, y, z in mm, which way he faces in mrad, 0] of every time he is on his board again after a fall: where he lay and how long is the
                                 # body's own. With the 0 he is put there and stands until he pushes, without he rolls; NO_WAY: it is not said which way he faces
const NO_WAY := 99999
var playing: PackedByteArray = PackedByteArray()
var play_i := 0
var start_info := {}
var recent: Array = []           # last events, for tests and for the fall
var ext := Callable()            # something other than a player at the controls: f(inp, dt)
var since_cut := 9.0             # seconds since the picture last cut to somewhere else
var since_put := 9.0             # ... since he was last put on his board after a fall, with a cut or without
var replay := Replay.new()
var film := Film.new()           # what was drawn
var run_log := RunLog.new()      # the lines of this run
var atlas := Atlas.new()         # what there is in the place
var goals := Goals.new()         # what there is to do in it
var ticks := 0                   # since it began
var _down_i := 0
var _downs_told := true          # the tape that is played says when he was up again
var _told := 0


func setup(s: Stage, skeleton: Skeleton3D) -> void:
	know(s)
	embody(skeleton)


## The place and what there is to do in it: what the pages of the title tell of.
func know(s: Stage) -> void:
	stage = s
	sim.setup(WorldQuery.new(get_world_3d()), stage.edges)
	sim.water = stage.meta.get("water", [])
	aim.setup(sim)
	var named: Dictionary = stage.meta.get("groups", {})
	for k: String in named:
		sim.kinds[int(k)] = String(named[k].get("kind", ""))
	score.setup(sim, stage.meta)
	run_log.setup(score)
	scored.connect(run_log.on_score)
	atlas.setup(stage.meta, stage.edges)
	run_log.atlas = atlas
	goals.lines = Goals.read_lines("res://plan/lines.json")
	goals.setup(score, atlas)
	scored.connect(goals.on_score)
	add_child(replay)
	replay.setup(self)


## He, and whoever films him. `between`: something to wait for between its pieces, so that no picture has all of it (each takes a tenth to a third of a second when everything
## is known, and is made once).
func embody(skeleton: Skeleton3D, between := Callable()) -> void:
	anim = RiderAnimator.new()
	add_child(anim)
	anim.setup(sim, skeleton)
	if between.is_valid():
		await between.call()
	fall = Fall.new()
	add_child(fall)
	fall.setup(anim)
	for z: Dictionary in stage.meta.get("zones", []):
		if z.has("area"):
			var poly := PackedVector2Array()
			for c: Array in z.area:
				poly.append(Vector2(c[0], c[1]))
			fall.place.append(poly)
	if between.is_valid():
		await between.call()
	sound = SkateSound.new()
	add_child(sound)
	sound.open(sim)
	fall.thud.connect(sound.on_thud)
	fall.board_hit.connect(sound.on_board_hit)
	anim.touched.connect(sound.on_event)
	if fall.has_signal("contact"):
		fall.connect("contact", sound.on_contact)
	if between.is_valid():
		await between.call()
	place = PlaceSound.new()
	add_child(place)
	if between.is_valid():
		await between.call()
	cam = FilmerCam.new()
	cam.sim = sim
	cam.tube_of = stage.tube_at
	cam.room_of = stage.room_at
	add_child(cam)
	fall.filmer = cam
	film.setup(self)
	embodied = true


func begin(at: Dictionary, seconds: float) -> void:
	PhysicsServer3D.set_active(true)
	start_info = {"at": at, "seconds": seconds}
	tape = PackedByteArray()
	downs = []
	playing = PackedByteArray()
	play_i = 0
	sim.fast = fast
	sim.waits = true
	_down_i = 0
	_downs_told = false
	recent.clear()
	replay.clear()
	film.clear()
	run_log.clear()
	goals.begin()
	ticks = 0
	_place(at)
	score.free = seconds > 1.0e6
	film.keep = PRACTICE_FILM if score.free else Film.MOST
	score.start(seconds)
	feed_read()                  # (what the run before has said last is nothing to this one)
	running = true
	listening = true


func _place(at: Dictionary) -> void:
	var p: Array = at.pos
	var d: Array = at.dir
	sim.reset(Vector3(p[0], p[1], p[2]), Vector3(d[0], d[1], d[2]).normalized(), float(at.get("speed", 4.5)))
	sim.events.clear()
	aim.reset()
	if fall.active:
		fall.end()
	fall.forget()
	anim.fresh(absi(hash(Vector3i((sim.pos * 10.0).round()))) % 61)
	cam.snap()
	since_cut = 0.0
	film.cut()
	if sound != null:
		sound.hush()


## Everything stands still, a fall in the middle of it too.
func hold(on: bool) -> void:
	running = not on
	if fall.active:
		PhysicsServer3D.set_active(not on)
		fall.set_physics_process(not on)
	elif not on:
		PhysicsServer3D.set_active(true)


## He is about to be put somewhere else: the line he rolls with is banked, one he is in the middle of something in is gone.
func leave_line() -> void:
	if not score.open:
		return
	if sim.state == SkaterSim.S.RIDE and sim.manual == 0:
		score.bank()
	else:
		score.forget_parts()
		score._drop()
	_tell()


## Put back on a marker without touching the score or the clock.
func place_at(at: Dictionary) -> void:
	_place(at)
	score.forget_parts()
	goals.forget()


func _physics_process(dt: float) -> void:
	if not running or replay.on:
		return
	step(dt)


## One tick. Without being told it is skated all the same: nothing is heard of it, seen or handed on.
func step(dt: float, told := true) -> void:
	if playing.size() > 0:
		if play_i + 3 <= playing.size():
			unpack(playing, play_i, inp)
			sim.own_push = not coasts(playing, play_i)
			play_i += 3
		else:
			inp.clear()
	elif ext.is_valid():
		ext.call(inp, dt)
		var one := PackedByteArray()
		pack(inp, one)
		unpack(one, 0, inp)
	elif listening:
		Controls.read(inp)
		sim.own_push = own_push
		# (a person's hands: what keys are worth, and the grind help. Kept on the tape as the simulation gets them)
		if late_flick:
			aim.flick(inp)
		if soft_keys:
			aim.keys(inp, Controls.keyed())
		if aim_help:
			aim.step(inp)
		if tape.size() < 3 * 120 * 600:
			# what is played is what is kept: a stick is rounded before it is used, so a replay is the same run
			pack(inp, tape, not own_push)
			unpack(tape, tape.size() - 3, inp)
	else:
		inp.clear()
	since_cut += dt
	since_put += dt
	ticks += 1
	anim.held_back = aim_help and listening and playing.is_empty() and aim.waits > 0
	var lay := _lies()
	sim.tick(inp, dt)
	anim.record_tick()
	fall.tick_age(dt)
	for e in sim.events:
		anim.on_event(e)
		if e.e == "bail":
			fall.begin(e)
		elif e.e == "respawn" and fall.active:
			if playing.is_empty():
				downs.append([ticks] + lay)
			_down_i += 1
			# (one who has stepped on to his board again rolls on from there, and nothing is cut)
			# (nor for one who is put on it near where he lies: he is drawn coming up on to it)
			var rolls_on := fall.goes_on(sim.pos, sim.fwd)
			if not rolls_on:
				since_put = 0.0
				rolls_on = fall.comes_up(sim.pos)
				if rolls_on:
					# (the film is cut there all the same: from one picture to the next he is in another frame. The camera comes round calmly)
					film.cut((Fall.UP_ALL if fall.left_on.has("chain") else Fall.UP_T) + 0.05)
					cam.put_t = 2.2
			fall.end()
			anim.teleport()
			if not rolls_on:
				# (a cut that is one: from another side)
				var bz := cam.global_basis.z
				cam.edit_from = atan2(-bz.x, -bz.z) if cam.is_inside_tree() else INF
				cam.snap()
				since_cut = 0.0
				film.cut()
		goals.on_event(e)
		run_log.on_event(e)
		score.on_event(e)
		_tell()
		recent.append(e)
		if told:
			sound.on_event(e)
			film.note(e)
			happened.emit(e)
	sim.events.clear()
	if recent.size() > 200:
		recent = recent.slice(100)
	goals.tick(sim, dt)
	score.tick(dt)
	_tell()


## The body on the screen tells the simulation when it is up and where it is, in whole millimetres. Kept with the tape: played again,
## it is what it was then, whatever the body does this time.
func _lies() -> Array:
	if not playing.is_empty() and not _downs_told:
		sim.waits = false
	if sim.state != SkaterSim.S.BAIL or not sim.waits or not fall.active:
		return []
	var at: Array = []
	sim.taped = not playing.is_empty()
	if not playing.is_empty():
		var e: Array = downs[_down_i] if _down_i < downs.size() else []
		sim.is_up = not e.is_empty() and ticks >= int(e[0])
		for k in range(1, e.size()):
			at.append(int(e[k]))
	else:
		var p := (fall.lies_at() * 1000.0).round()
		at = [int(p.x), int(p.y), int(p.z)]
		var d := fall.faces()
		if d != Vector3.ZERO:
			at.append(int(roundf(atan2(d.x, d.z) * 1000.0)))
		if not fall.steps_on():
			if at.size() == 3:
				at.append(NO_WAY)
			at.append(0)
		sim.is_up = fall.is_up()
	sim.lies_at = Vector3(at[0] / 1000.0, at[1] / 1000.0, at[2] / 1000.0) if at.size() >= 3 else Vector3.INF
	sim.lies_dir = Vector3(sin(at[3] / 1000.0), 0, cos(at[3] / 1000.0)) if at.size() >= 4 and at[3] != NO_WAY else Vector3.ZERO
	sim.lies_still = at.size() >= 5
	# (where he rolls on is worked out in the ticks before it, not in the one)
	if fall.soon_up() and not sim.is_up:
		sim.back_ahead(300)
	return at


## Plays a tape: what was pressed, and when and where he was up again after each fall. A tape from before says nothing about that: its
## falls last as long as they did then.
func play(t: PackedByteArray, d: Variant = null, tape_fast := false) -> void:
	playing = t
	sim.fast = tape_fast
	play_i = 0
	_downs_told = d is Array
	downs = d if d is Array else []
	sim.waits = _downs_told


## What the score has said since it was last asked.
func _tell() -> void:
	run_log.tick()
	if _told > score.feed.size():
		_told = 0
	while _told < score.feed.size():
		_told += 1
		scored.emit(score.feed[_told - 1])


## The screen has read the feed and emptied it.
func feed_read() -> void:
	score.feed.clear()
	_told = 0


func _process(dt: float) -> void:
	if not embodied:
		return
	if replay.on:
		replay.update(dt)
		if replay.speed == 0 and not replay.paused and replay.still == 0:
			sound.update(dt)
		else:
			sound.hush()
		_room(dt)
		return
	if not running:
		sound.hush()
		# (the title and the pages are in the place too: it sounds as where the picture is taken from)
		var cam3 := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam3 != null:
			_room(dt, cam3.global_position)
		return
	# (a hair more or less of it is the clock's rounding, and a fall that begins a hair to the side is another fall)
	var frac := snappedf(Engine.get_physics_interpolation_fraction(), 1.0 / 4096.0)
	if fall.active:
		fall.show_body(frac)
		if anim.rig.dress != null:
			anim.rig.dress.dress(dt)
		cam.fall_axis = fall.part_pos(Fall.HEAD) - (fall.part_pos(Fall.LFT) + fall.part_pos(Fall.RFT)) * 0.5
		cam.update_fall(dt, fall.focus(frac))
	else:
		anim.update(dt, frac)
		fall.sample(dt)
		cam.tube = stage.tube_at(sim.pos)
		var gx := anim.global_transform
		cam.update(dt, anim.frame_pos, sim.up, gx * anim.rig.bone_global(RiderRig.HEAD).origin, gx * anim.rig.bone_global(RiderRig.CHEST).origin)
	film.record(frac)
	run_log.look()
	sound.update(dt)
	_room(dt)


func _room(dt: float, at := sim.pos) -> void:
	var room := stage.room_at(at)
	Buses.room(room, dt)
	place.update(dt, room, stage.near_water(at))


## Marker for practice: where the skater rolls now.
func here() -> Dictionary:
	var d := sim.fwd
	d.y = 0.0
	if d.length() < 0.1:
		d = Vector3(0, 0, -1)
	d = d.normalized()
	return {"pos": [sim.pos.x, sim.pos.y, sim.pos.z], "dir": [d.x, d.y, d.z], "speed": clampf(sim.vel.length(), 3.0, 6.5)}


## (`coast`: that he pushes only when he is told is kept with every tick, in the bit that no key has)
static func pack(i: SimInput, into: PackedByteArray, coast := false) -> void:
	into.append(clampi(int(round(i.x * 100.0)) + 128, 0, 255))
	into.append(clampi(int(round(i.y * 100.0)) + 128, 0, 255))
	into.append(i.bits() | (128 if coast else 0))


static func coasts(from: PackedByteArray, at: int) -> bool:
	return from[at + 2] & 128 != 0


static func unpack(from: PackedByteArray, at: int, i: SimInput) -> void:
	i.x = (from[at] - 128) / 100.0
	i.y = (from[at + 1] - 128) / 100.0
	i.set_bits(from[at + 2])
