class_name Radio
extends Node
## The soundtrack: recordings by real musicians, each with its credit. One kind of track for the menus, another for
## skating; a track carries on through restarts. While somebody skates it lies under the skating, as in a skate video; at the end of a
## run it goes, and the next one comes with the result.
## A run begins with the bars before the song opens up (tools/audio/music_cues.py), dull and held back; the first landing, or the trucks on an edge, opens it, on
## its first beat: a skate video cuts its first trick on the drop.

const FADE := 0.7
const UNDER := 0.5               # dB under its own level while somebody skates
const GLIDE := 9.0               # dB a second
const OUT := 1.5                 # seconds to go at the end of a run
const HELD := -2.5               # dB while it is held back, and above what nothing of it is heard then
const HELD_HZ := 2600.0
const BURST := 1.5               # dB more as it opens, gone in
const BURST_FOR := 1.6           # s
const ROUND := 18.0              # s after which it opens by itself, when it comes to its place
const CROSS := 0.03              # s from one place of a song to another
const SOON := 8.0                # s before a song is over the next one is chosen, and read beside the pictures
const SILENT := 0.5              # s that one is waited for in silence when it has not been read yet; then it is read in the picture
const SKATING := ["run", "practice", "watch"]
const STILL := ["boot", "title", "result"]

var tracks: Array = []           # {file, role, title, artist, ...}
var order: Array = []
var at := -1
var player: AudioStreamPlayer
var rng := RandomNumberGenerator.new()
var low := false                 # menus over a run: quieter, behind a door
var role := "title"
var now := {}
var changed := 99.0              # seconds since the track changed, for the line on the screen
var only := ""                   # one file for a whole session (filming): part of its name; with @SECONDS it is the music of a film of one run:
                                 # from there once to its own end, under the skating from the first note on, and nothing after it (@SECONDS@DB:
                                 # so much more or less than the game has it)
var began := 0.0                 # where in the track it began, s
var vol := 1.0
var to_role := ""                # fading out, then this
var under := 0.0                 # dB
var under_to := 0.0
var ending := false              # the run is over, the track is on its way out
var on := false                  # a track has begun
var left := 0.0                  # s of it
var held := false                # it waits for the first landing
var held_for := 0.0
var _open := 99.0                # s since it opened
var _wet := 0.0                  # 1: held back, 0: not
var _land := false               # something has landed
var _other: AudioStreamPlayer    # what is heard of the place it has left
var _over := 0.0
var _of: Object                  # the session that is listened to
var _was := ""
var _told := false               # the end of this run has been answered
var blocked := 0                 # songs that had to be read in the picture they began in (for tests)
var unread := false              # tests: as if the threads had not come to it
var _coming := {}                # what comes next: {role, order, at, file}
var _asked: Array = []           # files that are being read, or have been and wait
var _order_of := ""              # what `order` is an order of
var _quiet := 0.0                # s that it has been waited for
var song := ""                   # the one that has been chosen (its file), or "": they are shuffled
var sort := "Shuffle"            # ... or the calm ones first, or the loud ones
var told := 99.0                 # s since somebody asked for another song: its name is told for a moment, wherever he is
var asked_for := {}              # ... which that is
var _cur := -1                   # what is heard, by its number
var _past: Array = []            # what was heard before it ...
var _fwd: Array = []             # ... and what he has gone back from
var _turn := 0                   # 1: the next one, -1: the one before, as soon as what is heard has gone
const TURN := 0.18               # s in which it goes
const PAST := 60
const SORTS := ["Shuffle", "Calm first", "Loud first"]


func _ready() -> void:
	rng.randomize()
	player = AudioStreamPlayer.new()
	player.bus = "Music"
	add_child(player)
	_other = AudioStreamPlayer.new()
	_other.bus = "Music"
	add_child(_other)
	for p: AudioStreamPlayer in [player, _other]:
		p.finished.connect(func(): if p == player: next())
	if FileAccess.file_exists("res://audio/music_manifest.json"):
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music_manifest.json"))
		if m is Dictionary:
			for t in m.get("tracks", []):
				if ResourceLoader.exists(t.file):
					tracks.append(t)
	add_child(MenuSound.new())
	_shuffle()
	if not tracks.is_empty():
		_choose(role)
	var b := AudioServer.get_bus_index("Music")
	if b >= 0 and AudioServer.get_bus_effect_count(b) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(b, lp)


func _of_role(r: String) -> Array:
	var out: Array = []
	for i in tracks.size():
		var t: Dictionary = tracks[i]
		if only != "":
			if String(t.file).contains(only.get_slice("@", 0)):
				out.append(i)
		elif song != "":
			if t.file == song:
				out.append(i)
		elif t.get("role", "run") == r:
			out.append(i)
	if out.is_empty():
		out = range(tracks.size())
	return out


func _film() -> bool:
	return only.contains("@")


func _shuffle() -> void:
	order = _shuffled(role)
	_order_of = role
	at = -1
	_coming = {}
	_past.clear()
	_fwd.clear()


## Plain: each once, the one that is heard not first. (Until Dec 1 the ones that drive came first: "a lot of like angry rock music", Ryan.) Or by how full they are (tools/audio/music_cues.py).
func _shuffled(r: String) -> Array:
	var last: int = _cur if _cur >= 0 else (order[-1] if order.size() > 0 else -1)
	var out := _of_role(r)
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x: int = out[i]
		out[i] = out[j]
		out[j] = x
	if sort != "Shuffle":
		var dir := 1.0 if sort == "Calm first" else -1.0
		out.sort_custom(func(x, y): return dir * float(tracks[x].get("full", 0.8)) < dir * float(tracks[y].get("full", 0.8)))
	if out.size() > 1 and out[0] == last:
		out.erase(last)
		if sort == "Shuffle":
			out.append(last)
		else:
			# (as near to where it belongs as can be)
			out.insert(1, last)
	return out


## What comes next is chosen, and read on a thread.
func _choose(r: String) -> void:
	var o: Array = order
	var k := at + 1
	if r == _order_of and not _fwd.is_empty():
		# (what he has gone back from)
		_coming = {"role": r, "order": o, "at": at, "i": _fwd[-1], "fwd": true, "file": String(tracks[_fwd[-1]].file)}
	else:
		if r != _order_of or k >= order.size():
			o = _shuffled(r)
			k = 0
		_coming = {"role": r, "order": o, "at": k, "i": o[k], "file": String(tracks[o[k]].file)}
	_quiet = 0.0
	_read(_coming.file)


func _read(file: String) -> void:
	if not _asked.has(file):
		_asked.append(file)
		ResourceLoader.load_threaded_request(file)


## As soon as it is known that another comes it is chosen: the one that is there is still heard, and there is time to read it.
func _ahead(r: String) -> void:
	if String(_coming.get("role", "")) != r:
		_choose(r)


## It can begin without a picture that waits for it. (After half a second of silence it begins all the same.)
func _came(dt: float, file := "") -> bool:
	if not unread and ResourceLoader.load_threaded_get_status(file if file != "" else String(_coming.file)) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return true
	_quiet += dt
	return _quiet > SILENT


## How much of the song there still is, s.
func _rest() -> float:
	return player.stream.get_length() - where() if on and player.stream != null else 1.0e6


func next() -> void:
	if tracks.is_empty() or (_film() and on):
		return
	_ahead(role)
	var i := _take_coming()
	_begin(i)


## What comes is taken: its number. What was heard is behind it.
func _take_coming() -> int:
	order = _coming.order
	at = _coming.at
	_order_of = role
	if _coming.get("fwd", false):
		_fwd.pop_back()
	if _cur >= 0:
		_past.append(_cur)
		if _past.size() > PAST:
			_past.pop_front()
	_cur = _coming.i
	_coming = {}
	return _cur


## The song that was heard before this one. (Before the first there is one that has not come yet.)
func prev() -> void:
	if tracks.is_empty() or (_film() and on):
		return
	var i := _before(true)
	if i < 0:
		return
	if _cur >= 0:
		_fwd.append(_cur)
	_cur = i
	_coming = {}
	_begin(i)


## Which one that is. `take`: it is gone to.
func _before(take: bool) -> int:
	if not _past.is_empty():
		return _past.pop_back() if take else _past[-1]
	for k in range(order.size() - 1, -1, -1):
		if order[k] != _cur:
			var i: int = order[k]
			if take:
				# (it has its turn now)
				order.remove_at(k)
				if k <= at:
					at -= 1
			return i
	return _cur


## Somebody wants another song: 1 the next, -1 the one before. What is heard goes, and as soon as the other has been read it comes; its name is told at once.
func turn(dir: int) -> void:
	if tracks.is_empty() or _film() or only != "" or not on or to_role != "" or ending or dir == 0:
		return
	if _turn != 0 and _turn != dir:
		# (back again before it has gone: what there was goes on)
		_turn = 0
		_tell(now)
		return
	if dir > 0:
		_ahead(role)
		if _turn == dir:
			_take_coming()
			_ahead(role)
		_tell(tracks[_coming.i])
	else:
		if _turn == dir:
			var i := _before(true)
			_fwd.append(_cur)
			_cur = i
		var j := _before(false)
		_read(String(tracks[j].file))
		_tell(tracks[j])
	_turn = dir
	_quiet = 0.0


func _tell(t: Dictionary) -> void:
	asked_for = t
	told = 0.0


## The name of that song is told for a moment.
func tell(file: String) -> void:
	for t: Dictionary in tracks:
		if t.file == file:
			_tell(t)


## The song for all of it, or "" : they are shuffled (what is heard goes on).
func choose(file: String) -> void:
	if only != "":
		return
	var f := file if tracks.any(func(t): return t.file == file) else ""
	if f == song:
		return
	song = f
	_fresh()
	if f != "" and on and now.get("file", "") != f and to_role == "" and not ending:
		_ahead(role)
		_turn = 1
		_quiet = 0.0


## In which order they come.
func set_sort(s: String) -> void:
	var to := s if SORTS.has(s) else "Shuffle"
	if to == sort:
		return
	sort = to
	_fresh()


## What comes is worked out again; what is heard goes on.
func _fresh() -> void:
	if tracks.is_empty():
		return
	_turn = 0
	_fwd.clear()
	var was: Array = order
	order = _shuffled(role)
	_order_of = role
	at = -1
	_coming = {}
	if was.is_empty() or not on:
		_choose(to_role if to_role != "" else role)


func _begin(i: int) -> void:
	now = tracks[i]
	var status := ResourceLoader.load_threaded_get_status(now.file)
	if unread or status != ResourceLoader.THREAD_LOAD_LOADED:
		blocked += 1
	var st: AudioStream = load(now.file) if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE or status == ResourceLoader.THREAD_LOAD_FAILED else ResourceLoader.load_threaded_get(now.file)
	_asked.erase(now.file)
	_quiet = 0.0
	_turn = 0
	player.stream = st
	var from := float(now.get("from", 0.0))
	if held and now.get("intro") != null:
		from = float(now.intro)
	if _film():
		from = float(only.get_slice("@", 1))
		under = UNDER
	began = from
	vol = 0.0 if from > 0.0 else 1.0
	ending = false
	_level()
	on = true
	left = st.get_length() - from
	Buses.play(player, from)
	changed = 0.0


## Where in the song it is, s.
func where() -> float:
	if not on or player.stream == null:
		return 0.0
	return player.get_playback_position() + AudioServer.get_time_since_last_mix() if Buses.real_mix and player.playing else player.stream.get_length() - left


## To another place in the song, with the shortest crossing.
func _jump(to: float) -> void:
	var p := _other
	_other = player
	player = p
	player.stream = _other.stream
	_over = CROSS
	left = player.stream.get_length() - to
	_level()
	Buses.play(player, to)


## The song of a run waits for its first landing.
func hold() -> void:
	if _film():
		return
	held = true
	held_for = 0.0
	_land = false
	if on and to_role == "" and now.get("intro") != null:
		_jump(float(now.intro))


## ... which has come.
func _open_up() -> void:
	held = false
	_open = 0.0
	if now.get("drop") != null and absf(where() - float(now.drop)) > 0.08:
		_jump(float(now.drop))


func _heard(e: Dictionary) -> void:
	if held and (e.get("e", "") == "lock" or e.get("e", "") == "land" and int(e.get("quality", 0)) >= 0 and not (String(e.get("kind", "pop")) in SkateSound.FELL)):
		_land = true


## What it should be playing: "title" or "run".
func play(r := "") -> void:
	if _film() and on:
		return
	if r != "" and r != role:
		if on:
			to_role = r
			return
		role = r
		_shuffle()
	elif r == role:
		to_role = ""
	if not on:
		next()


func _level() -> void:
	player.volume_db = float(now.get("gain_db", 0.0)) + under + linear_to_db(maxf(vol, 0.0001)) + HELD * _wet + BURST * maxf(0.0, 1.0 - _open / BURST_FOR)
	if _film() and only.get_slice_count("@") > 2:
		player.volume_db += float(only.get_slice("@", 2))


## Where the game is, as far as the music minds.
func _look() -> void:
	var m := get_parent()
	var mode := String(m.get("mode")) if m != null and m.get("mode") != null else ""
	if mode in SKATING:
		under_to = UNDER
	elif mode in STILL or mode == "":
		under_to = 0.0
	# (menus over a run or over the title keep what was)
	if mode in SKATING and _was in ["result", "title", "boot", ""] and _was != mode:
		# a run begins with a track that came with the last result: its name once more
		changed = minf(changed, 0.0)
	if mode == "run" and _was in ["result", "title", "boot", ""] and _was != mode:
		hold()
	elif mode in STILL or mode in ["practice", "watch"]:
		held = false
	var s: Variant = m.get("session") if m != null else null
	if s is Object and s != _of and s.has_signal("happened"):
		_of = s
		s.happened.connect(_heard)
	var over := false
	if mode == "run":
		over = s != null and s.score != null and bool(s.score.over)
		if over and not _told and to_role == "":
			ending = true
		_told = over
	elif mode != "result":
		_told = false
	_was = mode
	if _film():
		under_to = UNDER
		ending = false


## What has been read and is not wanted any more is let go (at the end all of it).
func _drop(all: bool) -> void:
	for f: String in _asked.duplicate():
		if (f == String(_coming.get("file", "")) or _turn < 0 and f == String(asked_for.get("file", ""))) and not all:
			continue
		if all or ResourceLoader.load_threaded_get_status(f) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if ResourceLoader.load_threaded_get_status(f) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_get(f)
			_asked.erase(f)


func _exit_tree() -> void:
	_drop(true)


func _process(dt: float) -> void:
	if Buses.leaving:
		return
	if on and to_role == "" and not ending and _coming.is_empty() and not _film() and _rest() < SOON:
		_choose(role)
	_drop(false)
	changed += dt
	told += dt
	if on and not Buses.real_mix:
		# (the mixer tells otherwise when a track is over)
		left -= dt
		if left <= 0.0:
			next()
	_look()
	if held and to_role == "" and on:
		held_for += dt
		if _land:
			_open_up()
		elif now.get("drop") != null and where() >= float(now.drop) - 0.012:
			# (the bars before it go round, beat on beat)
			if held_for < ROUND:
				_jump(float(now.intro) + maxf(where() - float(now.drop), 0.0))
			else:
				_open_up()
		elif held_for > ROUND + 12.0:
			_open_up()
	_open += dt
	# (it opens over a fifth of a second, on its beat: in one picture it was seen as a switch, 20 dB over 4 kHz at once; three judges)
	_wet = move_toward(_wet, 1.0 if held else 0.0, dt / (0.6 if held else 0.16))
	if _over > 0.0:
		_over -= dt
		_other.volume_db = player.volume_db + linear_to_db(maxf(_over / CROSS, 0.0001))
		if _over <= 0.0:
			_other.stop()
	under = move_toward(under, under_to, GLIDE * dt)
	if to_role != "":
		vol = maxf(0.0, vol - dt / FADE)
		_ahead(to_role)
		if vol <= 0.0 and _came(dt):
			role = to_role
			to_role = ""
			under = under_to
			_past.clear()
			_fwd.clear()
			_turn = 0
			next()
	elif ending:
		# (amplitude goes evenly: gone for the ear a little before it is gone)
		vol = maxf(0.0, vol - dt / OUT)
		_ahead(role)
		if vol <= 0.0 and _came(dt):
			next()
	elif _turn != 0:
		vol = maxf(0.0, vol - dt / TURN)
		if _turn > 0:
			_ahead(role)
		if vol <= 0.0 and (_came(dt) if _turn > 0 else _came(dt, String(asked_for.file))):
			if _turn > 0:
				next()
			else:
				prev()
	elif vol < 1.0:
		vol = minf(1.0, vol + dt / FADE)
	_level()
	var b := AudioServer.get_bus_index("Music")
	if b >= 0 and AudioServer.get_bus_effect_count(b) > 0:
		var lp: AudioEffectLowPassFilter = AudioServer.get_bus_effect(b, 0)
		var goal := 900.0 if low else exp(lerpf(log(20000.0), log(HELD_HZ), _wet))
		lp.cutoff_hz = exp(lerpf(log(lp.cutoff_hz), log(goal), 1.0 - exp(-dt / (0.18 if low or held else 0.05))))
