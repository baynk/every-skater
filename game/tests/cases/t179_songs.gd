extends TestCase
## The music can be changed (Ryan, Dec 1, playing: "I also want to be able to change the music ... and I'd like to be able to switch the track as well", "I just have no way to access it"): a key for the next song and one for the song
## before, everywhere; a list in Settings; plain shuffle, or calm or loud songs first. Written before it.

const FRAME := 1.0 / 60.0
const PADS := [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER]


class Sess extends Node:
	signal happened(e: Dictionary)
	var score := {"over": false}


class Stand extends Node:
	var mode := "title"
	var session := Sess.new()


var main: Node
var drive: Node


func begin() -> void:
	super.begin()
	Bindings.reset()


func finish() -> void:
	Bindings.reset()
	Controls.last_device_pad = false
	Ink.spy = null
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _radio() -> Array:
	var m := Stand.new()
	holder.add_child(m)
	m.add_child(m.session)
	var r := Radio.new()
	m.add_child(r)
	await tree.process_frame
	return [m, r]


func _real(secs: float) -> void:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		await tree.process_frame


func _has(r: Node) -> bool:
	if r.tracks.is_empty():
		info.skipped = "no music"
		return false
	for w: String in ["prev", "choose", "turn", "set_sort"]:
		if not r.has_method(w):
			check(false, "Radio.%s" % w)
			return false
	return true


## Pictures pass until another song is there (the key is answered within half a second; a song is read on a thread).
func _until(r: Node, was: String, most := 90) -> int:
	for i in most:
		if r.now.get("file", "") != was and r._turn == 0:
			return i
		await tree.process_frame
		await tree.create_timer(0.004).timeout
	return most


func _song_file(s: Dictionary) -> String:
	var o: RefCounted = (load("res://src/ui/options.gd") as GDScript).new()
	return String(o.call("song_file", s)) if o.has_method("song_file") else "?"


func _runs(r: Node) -> Array:
	return r.tracks.filter(func(t): return t.get("role", "run") == "run").map(func(t): return t.file)


# ---- next, and the one before -------------------------------------------------------------------------------

func test_next_and_the_one_before() -> void:
	var a := await _radio()
	var r: Node = a[1]
	if not _has(r):
		return
	a[0].mode = "practice"
	r.play("run")
	var heard: Array = [r.now.file]
	for k in 3:
		# (a thread reads it meanwhile; few pictures, for each of them is a sixtieth of a second of the song)
		OS.delay_msec(120)
		await _f(2)
		r.next()
		heard.append(r.now.file)
	check(heard.size() == 4 and range(1, 4).all(func(i): return heard[i] != heard[i - 1]), "four songs: %s" % str(heard))
	for k in range(2, -1, -1):
		r.prev()
		check(r.now.file == heard[k], "back to the %d.: %s" % [k, r.now.file.get_file()])
	# on again, over the same ones
	for k in range(1, 4):
		r.next()
		check(r.now.file == heard[k], "and on to the %d. again: %s" % [k, r.now.file.get_file()])
	# before the first there is one too, and it is another
	r.prev()
	r.prev()
	r.prev()
	r.prev()
	check(r.now.file != heard[0] and _runs(r).has(r.now.file), "before the first: %s" % r.now.file.get_file())
	# it begins where the song begins (its own cue)
	near(r.began, float(r.now.get("from", 0.0)), 0.01, "where it begins, s")
	a[0].queue_free()


## The key: what is heard goes within a fifth of a second and the other comes, also where it has to be read first; nobody waits for a file; who presses twice goes two on.
func test_the_key() -> void:
	var a := await _radio()
	var r: Node = a[1]
	if not _has(r):
		return
	a[0].mode = "practice"
	r.play("run")
	await _real(0.3)
	var was: String = r.now.file
	r.call("turn", 1)
	check(not r.asked_for.is_empty() and r.told < 0.1 and String(r.asked_for.file) != was, "what comes is told at once: %s" % str(r.asked_for.get("title")))
	var n: int = await _until(r, was)
	check(n < 60 and r.now.file == r.asked_for.file, "another: after %d pictures" % n)
	var one: String = r.now.file
	r.call("turn", -1)
	n = await _until(r, one)
	check(r.now.file == was and n < 60, "and the one before")
	# twice
	r.call("turn", 1)
	r.call("turn", 1)
	n = await _until(r, was)
	check(r.now.file != was and r.now.file != one, "two on: %s" % r.now.file.get_file())
	# a film of a run has its one song
	var b := await _radio()
	var q: Node = b[1]
	q.only = String(q.tracks[3].file).get_file().get_basename() + "@10"
	q.play("run")
	var f: String = q.now.file
	q.call("turn", 1)
	q.call("turn", -1)
	q.call("choose", String(q.tracks[4].file))
	for i in 60:
		q._process(FRAME)
	check(q.now.file == f, "a film's song stays")
	a[0].queue_free()
	b[0].queue_free()


## A run waits for its first landing with another song as well.
func test_another_song_waits_for_the_first_landing() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Node = a[1]
	if not _has(r):
		return
	for t: Dictionary in r.tracks:
		if t.get("role", "run") == "run":
			t.intro = 12.0
			t.drop = 20.0
	r.play("title")
	m.mode = "run"
	r.play("run")
	await _until_role(r, "run")
	check(r.held, "held back")
	var was: String = r.now.file
	r.call("turn", 1)
	await _until(r, was)
	check(r.held and r.where() < 20.0 and r.where() >= 11.9, "another, held back too, before it opens up: %.1f s" % r.where())
	m.session.happened.emit({"e": "land", "quality": 2, "kind": "pop"})
	await _f(3)
	check(not r.held, "the landing opens it")
	m.queue_free()


func _until_role(r: Node, role: String) -> void:
	for i in 200:
		if r.role == role and r.to_role == "":
			return
		await tree.process_frame
		await tree.create_timer(0.004).timeout


# ---- what comes --------------------------------------------------------------------------------------------------

## Plain shuffle: every song of a run once before one comes again, none twice running, and any of them may be the first ("a lot of like angry rock music": until Dec 1 the loud ones always came first).
func test_shuffle_is_plain() -> void:
	var a := await _radio()
	var r: Node = a[1]
	if not _has(r):
		return
	a[0].mode = "practice"
	var runs := _runs(r)
	var firsts := {}
	for k in 60:
		r.role = "run"
		r._shuffle()
		firsts[r.tracks[r.order[0]].file] = true
	check(firsts.size() == runs.size(), "any of %d may come first: %d" % [runs.size(), firsts.size()])
	r.role = "run"
	r._shuffle()
	r.next()
	var heard: Array = []
	for k in runs.size() * 4:
		heard.append(r.now.file)
		r.next()
	for c in 4:
		var once := {}
		for k in runs.size():
			once[heard[c * runs.size() + k]] = true
		check(once.size() == runs.size(), "each once: %d of %d in round %d" % [once.size(), runs.size(), c])
	for k in range(1, heard.size()):
		check(heard[k] != heard[k - 1], "never twice running: %d" % k)
	a[0].queue_free()


func test_calm_or_loud_first() -> void:
	var a := await _radio()
	var r: Node = a[1]
	if not _has(r):
		return
	a[0].mode = "practice"
	r.play("run")
	for how: String in ["Calm first", "Loud first", "Shuffle", "nonsense"]:
		r.call("set_sort", how)
		r.role = "run"
		r._shuffle()
		# (the one that is heard is not the next, wherever it belongs)
		var full: Array = r.order.filter(func(i): return i != r._cur).map(func(i): return float(r.tracks[i].get("full", 0.8)))
		var up := range(1, full.size()).all(func(i): return full[i] >= full[i - 1] - 0.001)
		var down := range(1, full.size()).all(func(i): return full[i] <= full[i - 1] + 0.001)
		check(r.order.size() == _runs(r).size() and r.order[0] != r._cur, "all of them, and not the one that is heard first")
		match how:
			"Calm first":
				check(up, "the calm ones first: %s" % str(full))
			"Loud first":
				check(down, "the loud ones first: %s" % str(full))
			_:
				check(not up and not down or full.size() < 3, "%s: in no order: %s" % [how, str(full)])
	# a song that is heard goes on when the order is changed, and is not the next one
	var was: String = r.now.file
	r.call("set_sort", "Calm first")
	for i in 30:
		r._process(FRAME)
	check(r.now.file == was, "it goes on")
	r.next()
	check(r.now.file != was, "and another is next")
	a[0].queue_free()


## A song that has been chosen is heard in the menus and in every run, and again when it is over; with Shuffle chosen again what is heard goes on.
func test_a_chosen_song_stays() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Node = a[1]
	if not _has(r):
		return
	r.play("title")
	await _real(0.2)
	var title: String = r.now.file
	check(r.tracks.filter(func(t): return t.file == title)[0].role == "title", "the title page has its own")
	var song: String = _runs(r)[4]
	r.call("choose", song)
	await _until(r, title)
	check(r.now.file == song, "chosen, and there: %s" % r.now.file.get_file())
	m.mode = "run"
	r.play("run")
	await _until_role(r, "run")
	check(r.now.file == song, "in the run: %s" % r.now.file.get_file())
	r.next()
	check(r.now.file == song, "and again when it is over")
	m.mode = "title"
	r.play("title")
	await _until_role(r, "title")
	check(r.now.file == song, "and on the title page: %s" % r.now.file.get_file())
	r.call("choose", "")
	for i in 30:
		r._process(FRAME)
	check(r.now.file == song, "Shuffle: it goes on")
	m.mode = "practice"
	r.play("run")
	await _until_role(r, "run")
	check(_runs(r).has(r.now.file) and r.now.file != song, "and then others: %s" % r.now.file.get_file())
	# what there is not is no song
	var was: String = r.now.file
	r.call("choose", "res://audio/music/nothing.ogg")
	for i in 30:
		r._process(FRAME)
	check(r.now.file == was and r.song == "", "nothing of that name: Shuffle")
	m.queue_free()


# ---- settings ----------------------------------------------------------------------------------------------

func test_the_lines_of_settings() -> void:
	if not Options.DEFAULTS.has("song") or not Options.DEFAULTS.has("order"):
		check(false, "Options.DEFAULTS song, order")
		return
	var s: Dictionary = Options.DEFAULTS.duplicate(true)
	check(s.song == "Shuffle" and s.order == "Shuffle", "as it comes: %s, %s" % [s.song, s.order])
	var items := Options.items(s, null, false)
	var ids: Array = items.map(func(x): return x.id)
	check(ids.find("song") == ids.find("music") + 1 and ids.find("order") == ids.find("song") + 1, "under the music: %s" % str(ids.slice(0, 5)))
	var of: Dictionary = {}
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music_manifest.json"))
	var seen: Array = []
	for k in m.tracks.size() + 1:
		var it: Dictionary = Options.items(s, null, false)[ids.find("song")]
		seen.append(String(it.value))
		check(String(it.help).contains("N") and String(it.help).contains("next song") and String(it.help).contains("B"), "it says which keys: '%s'" % it.help)
		check(not String(it.help).contains("res:"), "in plain words")
		Options.step(s, "song", 1)
	check(s.song == "Shuffle", "round once: %s" % s.song)
	check(seen[0] == "Shuffle" and seen.size() == m.tracks.size() + 1, "all of them: %s" % str(seen))
	for t: Dictionary in m.tracks:
		check(seen.any(func(v): return v.contains(t.title) and v.contains(t.artist)), "%s by %s" % [t.title, t.artist])
	Options.step(s, "song", -1)
	check(s.song != "Shuffle" and Options.items(s, null, false)[ids.find("song")].value == seen[-1], "and the other way: %s" % s.song)
	# kept
	var back: Dictionary = Options.DEFAULTS.duplicate(true)
	Options.take(back, JSON.parse_string(JSON.stringify(s)))
	Options.mend(back)
	check(back.song == s.song, "kept: %s" % back.song)
	check(String(_song_file(back)).begins_with("res://audio/music/"), "the file of it: %s" % _song_file(back))
	# an unknown one, or something else
	for bad: Variant in ["a song that is gone", 7, null, {}, "res://audio/music/nothing.ogg"]:
		var d: Dictionary = Options.DEFAULTS.duplicate(true)
		d.song = bad
		d.order = bad
		Options.mend(d)
		check(d.song == "Shuffle" and d.order == "Shuffle", "%s: %s, %s" % [str(bad), str(d.song), str(d.order)])
		check(_song_file(d) == "", "no file")
	for o: String in ["Shuffle", "Calm first", "Loud first"]:
		check(Options.CHOICES.order.has(o), "order: %s" % o)
	# the value has room on the page
	Ink.load_fonts()
	for v: String in seen:
		check(Ink.width("‹  %s  ›" % v, Ink.fit("‹  %s  ›" % v, 37, Ink.reg, 660.0, 26), Ink.reg) <= 664.0, "'%s' fits" % v)


# ---- the keys ------------------------------------------------------------------------------------------------

func test_the_keys_are_listed() -> void:
	for a: String in ["song_next", "song_prev"]:
		if not Bindings.LIST.any(func(l): return l[0] == a):
			check(false, "%s in Bindings.LIST" % a)
			return
	check(Bindings.name_of("song_next") == "N" and Bindings.name_of("song_prev") == "B", "keys: %s, %s" % [Bindings.name_of("song_next"), Bindings.name_of("song_prev")])
	check(Bindings.name_of("song_next", true) == "D-pad right" and Bindings.name_of("song_prev", true) == "D-pad left", "gamepad: %s, %s" % [Bindings.name_of("song_next", true), Bindings.name_of("song_prev", true)])
	# nobody else has them
	var seen := {}
	for l: Array in Bindings.ALL:
		for c: int in Bindings.keys[l[0]]:
			check(not seen.has(c), "%s is on %s and on %s" % [Bindings.key_name(c), l[0], seen.get(c)])
			seen[c] = l[0]
	var pads := {}
	for a: String in Bindings.pads:
		check(not pads.has(Bindings.pads[a]), "%s is on %s and on %s" % [Bindings.pads[a], a, pads.get(Bindings.pads[a])])
		pads[Bindings.pads[a]] = a
	# they can be moved, like the others, and are kept
	check(Bindings.set_key("song_next", KEY_M) and Bindings.on_key(KEY_M) == "song_next" and Bindings.on_key(KEY_N) == "", "moved: %s" % Bindings.name_of("song_next"))
	check(Bindings.set_pad("song_next", "b%d" % JOY_BUTTON_LEFT_STICK), "a button of the gamepad")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(Bindings.save()))
	Bindings.reset()
	Bindings.load_from(kept)
	check(Bindings.name_of("song_next") == "M" and Bindings.name_of("song_next", true) == "left stick", "kept: %s" % Bindings.name_of("song_next"))
	# what an older game kept is read, and has them too
	Bindings.reset()
	Bindings.load_from({"keys": {"pop": [KEY_N]}, "pads": {}})
	check(Bindings.on_key(KEY_N) == "pop" and Bindings.name_of("song_next") != "N" and Bindings.name_of("song_next") != "", "with N on Pop: %s" % Bindings.name_of("song_next"))


# ---- in the game ---------------------------------------------------------------------------------------------

func _game() -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	await _f(50)


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(3)


func _press(b: int) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b as JoyButton
		e.pressed = down
		e.device = 0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _f(3)


func _plate() -> Array:
	var out: Array = []
	var hud: Hud = main.hud
	if hud.visible and hud._pieces.has("radio") and hud._piece("radio").visible and hud._piece("radio").modulate.a > 0.5:
		out.append("hud")
	if main.get("song_plate") != null and main.song_plate.visible and main.song_plate.modulate.a > 0.5:
		out.append("page")
	return out


## N and B everywhere: on the title page, in a run, in the pause, in the settings, on the page of the result; what comes is told for two seconds, and only then.
func test_everywhere() -> void:
	await _game()
	if main.radio.tracks.is_empty() or not main.radio.has_method("turn"):
		check(main.radio.tracks.is_empty(), "Radio.turn")
		return
	for where: String in ["title", "howto", "settings", "credits", "run", "pause", "practice", "result"]:
		match where:
			"howto":
				main._on_chosen("controls")
			"settings":
				main.go("title")
				await _f(30)
				main._open_settings("title")
			"credits":
				main.go("title")
				await _f(30)
				main._on_chosen("credits")
			"result":
				main.go("run")
				await _f(30)
				main.session.score.time_left = 0.02
				for i in 900:
					await tree.process_frame
					if main.mode == "result":
						break
			_:
				main.go(where)
		await _f(90)
		if where == "result":
			check(main.mode == "result", "(the page of the result: %s)" % main.mode)
		await _settle()
		var r: Node = main.radio
		check(_plate().is_empty(), "%s: nothing is told: %s" % [where, str(_plate())])
		for k: String in ["n", "b"]:
			var was: String = r.now.file
			await _tap(k, 3)
			await _f(12)
			check(_plate().size() == 1, "%s, %s: it is told once: %s" % [where, k, str(_plate())])
			await _until(r, was)
			check(r.now.file != was and main.mode == (where if where != "pause" else "pause"), "%s, %s: another song, and the same page: %s" % [where, k, main.mode])
		await _f(20)
		var left := 0
		while not _plate().is_empty() and left < 240:
			left += 1
			await tree.process_frame
		between(left / 60.0, 0.8, 2.6, "%s: how long it stands after that, s" % where)
		if main.mode in ["settings", "credits", "howto"]:
			main.mode = "title"
			main.go("title")
			await _f(20)


func _settle() -> void:
	for i in 200:
		if main.radio.to_role == "" and main.radio._turn == 0 and not main.radio.ending and main.radio.on:
			break
		await tree.process_frame
		await tree.create_timer(0.004).timeout
	main.radio.told = 99.0
	# (in practice a song is named as it begins, as before)
	main.radio.changed = 99.0
	await _f(8)


## The gamepad: the D-pad while skating and in the pause; on pages, where it moves about, the shoulder buttons; and on the title page the D-pad still chooses where a run begins.
func test_the_gamepad() -> void:
	await _game()
	if main.radio.tracks.is_empty() or not main.radio.has_method("turn"):
		check(main.radio.tracks.is_empty(), "Radio.turn")
		return
	var r: Node = main.radio
	for k: Array in [["title", JOY_BUTTON_DPAD_RIGHT, false], ["title", JOY_BUTTON_RIGHT_SHOULDER, true], ["title", JOY_BUTTON_LEFT_SHOULDER, true], ["run", JOY_BUTTON_DPAD_RIGHT, true], ["run", JOY_BUTTON_DPAD_LEFT, true],
			["run", JOY_BUTTON_RIGHT_SHOULDER, false], ["pause", JOY_BUTTON_DPAD_RIGHT, true], ["pause", JOY_BUTTON_RIGHT_SHOULDER, true], ["practice", JOY_BUTTON_DPAD_LEFT, true]]:
		if main.mode != k[0]:
			main.go(k[0])
			await _f(90)
		await _settle()
		var was: String = r.now.file
		await _press(k[1])
		await _f(40)
		await _until(r, was, 30)
		check((r.now.file != was) == k[2], "%s, %s: another song %s" % [k[0], Bindings.pad_name("b%d" % k[1]), r.now.file != was])


## The list in Settings is heard as it is gone through, and with a song chosen the key goes on through the list; it is kept.
func test_the_list_is_heard() -> void:
	await _game()
	if main.radio.tracks.is_empty() or not Options.DEFAULTS.has("song"):
		check(main.radio.tracks.is_empty(), "Options song")
		return
	var r: Node = main.radio
	main._open_settings("title")
	await _f(30)
	var saves: int = main.saves
	main._settings_key("song:+")
	await _f(20)
	await _settle()
	check(r.now.file == _song_file(main.settings) and main.settings.song != "Shuffle", "heard: %s, %s" % [r.now.file.get_file(), main.settings.song])
	main._settings_key("done")
	await _f(20)
	check(main.saves > saves, "and kept")
	main.go("run")
	await _f(60)
	await _settle()
	check(r.now.file == _song_file(main.settings), "in the run: %s" % r.now.file.get_file())
	var first: String = main.settings.song
	saves = main.saves
	await _tap("n")
	await _f(20)
	await _settle()
	check(main.settings.song != first and main.settings.song != "Shuffle" and r.now.file == _song_file(main.settings), "N: the next of the list: %s" % main.settings.song)
	check(main.saves > saves, "kept too")
	await _tap("b")
	await _f(20)
	await _settle()
	check(main.settings.song == first, "B: the one before: %s" % main.settings.song)
	main._settings_key("order:+")
	check(r.sort == "Calm first", "the order: %s" % r.sort)
	main.settings.song = "Shuffle"
	main._apply_settings()
	await _f(10)
	check(r.song == "", "Shuffle again")


# ---- nothing of it is in the skating ---------------------------------------------------------------------------

## The same keys give the same run whatever is heard, and whatever is pressed for it.
func test_a_run_is_the_same_with_any_song() -> void:
	await _game()
	if main.radio.tracks.is_empty() or not main.radio.has_method("turn"):
		check(main.radio.tracks.is_empty(), "Radio.turn")
		return
	var ends: Array = []
	var songs: Array = []
	for k in 2:
		if k == 1:
			main.settings.song = Options.songs()[3].id
			main._apply_settings()
		main.go("run")
		main.session.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
		var n := [0]
		main.session.ext = func(inp: SimInput, _dt: float) -> void:
			inp.clear()
			n[0] += 1
			inp.pop = (n[0] % 120) > 70 and (n[0] % 120) < 100
			inp.lock = (n[0] % 240) > 110
			inp.flip = (n[0] % 360) > 325 and (n[0] % 360) < 340
			inp.x = 0.4 if (n[0] / 200) % 2 == 0 else -0.4
		var rows: Array = []
		var heard := {}
		for i in 900:
			await tree.physics_frame
			heard[main.radio.now.get("file", "")] = true
			if k == 1 and i % 90 == 40:
				drive.send_key("n", true)
				await tree.physics_frame
				drive.send_key("n", false)
			if main.session.ticks in [240, 480, 720] and (rows.is_empty() or rows[-1][0] != main.session.ticks):
				rows.append([main.session.ticks, main.session.sim.pos, main.session.sim.vel, main.session.sim.state, main.session.score.total])
			if main.session.ticks >= 722:
				break
		main.session.ext = Callable()
		ends.append(rows)
		songs.append(heard.size())
	check(songs[1] > songs[0], "(another song was heard: %s)" % str(songs))
	check(ends[0].size() >= 3 and ends[0] == ends[1], "the same run: %s and %s" % [str(ends[0]), str(ends[1])])


## The plate on a page lies on no word of it: high up, left of the name of the game.
func test_the_plate_lies_on_nothing() -> void:
	await _game()
	if main.radio.tracks.is_empty() or main.get("song_plate") == null:
		check(main.radio.tracks.is_empty(), "Main.song_plate")
		return
	var longest: Dictionary = {}
	for t: Dictionary in main.radio.tracks:
		if longest.is_empty() or String(t.title).length() + String(t.artist).length() > String(longest.title).length() + String(longest.artist).length():
			longest = t
	for where: String in ["title", "howto", "tricks", "settings", "keys", "credits", "place", "kept", "pause", "result"]:
		main.go("title")
		await _f(20)
		match where:
			"howto", "tricks":
				main._on_chosen("controls")
				main.screens.leaf = int(where == "tricks")
			"settings":
				main._open_settings("title")
			"keys":
				main._open_settings("title")
				main._settings_key("keys")
			"credits", "place", "kept":
				main._on_chosen(where)
			"pause":
				main.go("run")
				await _f(40)
				main.go("pause")
			"result":
				main.go("run")
				await _f(40)
				main.session.score.time_left = 0.02
				for i in 900:
					await tree.process_frame
					if main.mode == "result":
						break
		await _f(40)
		main.radio.asked_for = longest
		main.radio.told = 0.5
		await _f(2)
		check(main.song_plate.visible, "%s: it is there" % where)
		Ink.spy = []
		main.screens.redraw_all()
		await _f(2)
		var r: Rect2 = main.song_plate.rect()
		var on: Array = []
		for x: Array in Ink.spy:
			if float(x[2]) > 0.05 and String(x[0]).strip_edges() != "" and (x[1] as Rect2).intersects(r) and not String(x[0]) in [longest.title, longest.artist]:
				on.append(x[0])
		Ink.spy = null
		check(on.is_empty(), "%s: it lies on %s" % [where, str(on)])
		check(r.position.x > 100.0 and r.end.x < main.song_plate.size.x * 0.78, "%s: where it is: %s" % [where, str(r)])
		main.radio.told = 99.0
