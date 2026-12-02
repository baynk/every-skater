class_name Buses
extends RefCounted
## Master <- Music (gives way to the skating), Place, Skate <- Hits, Wheels (give way to the hits), Room (what the place gives back). They come with
## res://audio/bus_layout.tres, which the engine loads before any sound: adding a bus while the mixing thread runs can take the game down
## (tests/cases/t21_buses.gd). build() only makes good what a missing layout leaves out. A bus that another one listens to comes after it (the mixer goes from the
## last to the first).

static var place := "open"        # the kind of place he is in
static var place_lift := 0.0      # dB the place is told to be louder: what SkateSound sees (in the air most, rolling a little, standing not)
static var fell := false             # he is falling (SkateSound): who looks on says so
static var gust := 0.0             # how much of the wind of a fast air there is (0..1; SkateSound)
static var no_music := OS.get_cmdline_user_args().has("--nomusic=1")      # (tools/audio/render_sound.py --bare: the pairs are without music)
static var leaving := false       # the way out has begun: nothing may be played any more

## Without a screen (tests, bots) pictures go by much faster than the mixer comes to mix, and then the engine frees now and then what the mixer
## is copying (AudioServer::_mix_step and its bus_details: signal 11 in the sound thread). So nothing is really played there; what is told (what
## was played when, how loud, which take) is told as ever. Films are mixed.
## (--mix=1: mixed all the same. For listening where no window opens: the game must then go at its own pace, tools/audio/render_sound.py --live.)
static var real_mix := DisplayServer.get_name() != "headless" or OS.has_feature("movie") or OS.get_cmdline_user_args().has("--mix=1")


## Is the music heard: somebody has not turned it off in the settings? (PlaceSound is told less when it is: SkateSound.)
static func music_heard() -> bool:
	if no_music:
		return false
	var i := AudioServer.get_bus_index("Music")
	return i >= 0 and not AudioServer.is_bus_mute(i) and AudioServer.get_bus_volume_db(i) > -50.0


static func play(p: Node, from := 0.0) -> void:
	if real_mix:
		p.play(from)


static func build() -> void:
	for b: String in ["Music", "Place", "Skate", "Room", "Wheels", "Hits"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master" if b in ["Music", "Place", "Skate"] else "Skate")
	var w := AudioServer.get_bus_index("Wheels")
	if AudioServer.get_bus_effect_count(w) == 0:
		AudioServer.add_bus_effect(w, shelf())
		AudioServer.add_bus_effect(w, gives_way("Hits", -13.0, 1.12, 60.0))
	var pl := AudioServer.get_bus_index("Place")
	if AudioServer.get_bus_effect_count(pl) == 0:
		AudioServer.add_bus_effect(pl, quieter_top())
	if AudioServer.get_bus_effect_count(pl) == 1:
		AudioServer.add_bus_effect(pl, no_rumble())
	var mu := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(mu) == 2:
		AudioServer.add_bus_effect(mu, bass_shelf())
	var s := AudioServer.get_bus_index("Skate")
	if AudioServer.get_bus_effect_count(s) == 0:
		AudioServer.add_bus_effect(s, AudioEffectPanner.new())
	var m := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(m) == 0:
		var l := AudioEffectHardLimiter.new()
		l.pre_gain_db = 1.0
		l.ceiling_db = -1.0
		l.release = 0.12
		AudioServer.add_bus_effect(m, l)


## The place's hiss: what is over 6.5 kHz is 7 dB less (a shelf: t21).
static func quieter_top() -> AudioEffectHighShelfFilter:
	var f := AudioEffectHighShelfFilter.new()
	f.cutoff_hz = 6500.0
	f.gain = PLACE_TOP
	f.resonance = 1.0
	return f


const PLACE_TOP := 0.40            # gain of the shelf over 6.5 kHz


## ... and it moves: `db` more or less of it for now (PlaceSound: gusts and lulls; three judges saw it flat within 1 to 2 dB).
static func hiss(db: float) -> void:
	var i := AudioServer.get_bus_index("Place")
	if i >= 0 and AudioServer.get_bus_effect_count(i) > 0:
		var f := AudioServer.get_bus_effect(i, 0) as AudioEffectHighShelfFilter
		if f != null:
			f.gain = clampf(PLACE_TOP * db_to_linear(db), 0.05, 2.0)


## The place has no strip under 80 Hz (dams, town and hall together never moved there).
static func no_rumble() -> AudioEffectHighPassFilter:
	var f := AudioEffectHighPassFilter.new()
	f.cutoff_hz = 95.0
	f.db = AudioEffectFilter.FILTER_12DB
	return f


static func bass_shelf() -> AudioEffectLowShelfFilter:
	var f := AudioEffectLowShelfFilter.new()
	f.cutoff_hz = 90.0
	f.resonance = 1.0
	f.gain = 1.0
	return f


static var _bass_want := 0.0
static var _bass_now := 0.0


## A landing has the bottom to itself for a moment: what the music has under 90 Hz goes down by `db` within four hundredths of a second and comes back in half a second.
static func bass_gives_way(db: float) -> void:
	_bass_want = maxf(_bass_want, db)


static func bass(dt: float) -> void:
	_bass_now += (_bass_want - _bass_now) * (1.0 - exp(-dt / (0.030 if _bass_want > _bass_now else 0.06)))
	_bass_want *= exp(-dt / 0.28)
	var i := AudioServer.get_bus_index("Music")
	if i >= 0 and AudioServer.get_bus_effect_count(i) > 2:
		var f := AudioServer.get_bus_effect(i, 2) as AudioEffectLowShelfFilter
		if f != null:
			f.gain = db_to_linear(-_bass_now)


## Slow wheels are duller: above SkateSound.SHADE_HZ (how much: shade()).
static func shelf() -> AudioEffectHighShelfFilter:
	var f := AudioEffectHighShelfFilter.new()
	f.cutoff_hz = 2600.0
	f.resonance = 1.0
	f.gain = 1.0
	return f


static func shade(db: float) -> void:
	var w := AudioServer.get_bus_index("Wheels")
	if w >= 0 and AudioServer.get_bus_effect_count(w) > 0:
		var f := AudioServer.get_bus_effect(w, 0) as AudioEffectHighShelfFilter
		if f != null and absf(f.gain - db_to_linear(db)) > 0.002:
			f.gain = db_to_linear(db)


## Where he is in the picture, -1 (its left edge) to 1: he is heard a little to that side.
static func pan(to: float, dt: float) -> void:
	var s := AudioServer.get_bus_index("Skate")
	if s >= 0 and AudioServer.get_bus_effect_count(s) > 0:
		var f := AudioServer.get_bus_effect(s, 0) as AudioEffectPanner
		if f != null:
			f.pan = lerpf(f.pan, clampf(to, -1.0, 1.0) * ASIDE, 1.0 - exp(-dt / 0.12))


const ASIDE := 0.4


## What is heard on this bus gives way to what is heard on `to`, above `from` dB. (The engine's compressor counts 2.08 dB for every dB over its threshold.)
static func gives_way(to: String, from: float, ratio: float, release: float) -> AudioEffectCompressor:
	var c := AudioEffectCompressor.new()
	c.sidechain = to
	c.threshold = from
	c.ratio = ratio
	c.attack_us = 400.0
	c.release_ms = release
	return c


## The kind of place he is in: what it gives back is RoomSound's.
static func room(kind: String, _dt: float) -> void:
	place = kind


## The way out: every player stops and the mixer gets a moment to let go of what it was playing, so nothing is left over.
static func leave(tree: SceneTree, code := 0) -> void:
	leaving = true
	# what was drawn last stays on the screen, and nothing of the place is drawn any more: while the game is still loading one picture of it can
	# take half a minute, when the graphics card makes what it has never made before (the very first start, on a busy Mac)
	if not OS.has_feature("movie"):
		RenderingServer.render_loop_enabled = false
		tree.root.disable_3d = true
	# a paused player keeps hold of its recording: let everything run for a frame before it is stopped
	tree.paused = false
	await tree.process_frame
	for n in tree.root.find_children("*", "AudioStreamPlayer", true, false):
		n.stop()
		n.stream = null
	for n in tree.root.find_children("*", "AudioStreamPlayer3D", true, false):
		n.stop()
		n.stream = null
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 160:
		await tree.process_frame
	tree.quit(code)


## For the mix check: each bus kept as a recording of its own, from here to write_stems().
static func record() -> void:
	if SkateSound.current != null:
		SkateSound.current.keep_log = 100000
	for b: String in ["Music", "Place", "Skate"]:
		var i := AudioServer.get_bus_index(b)
		var r := AudioEffectRecord.new()
		AudioServer.add_bus_effect(i, r)
		r.set_recording_active(true)


static func write_stems(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for b: String in ["Music", "Place", "Skate"]:
		var i := AudioServer.get_bus_index(b)
		for k in AudioServer.get_bus_effect_count(i):
			var r := AudioServer.get_bus_effect(i, k) as AudioEffectRecord
			if r == null:
				continue
			r.set_recording_active(false)
			var w := r.get_recording()
			if w != null:
				w.save_to_wav(dir.path_join(b.to_lower() + ".wav"))
	if SkateSound.current != null:
		# which recording was played when, for counting what is heard twice
		var f := FileAccess.open(dir.path_join("played.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(SkateSound.current.played.map(func(p): return {"t": snappedf(p.t, 0.001), "cat": p.cat, "file": String(p.file).get_file(), "db": snappedf(p.db, 0.1), "pitch": snappedf(p.pitch, 0.001)})))
