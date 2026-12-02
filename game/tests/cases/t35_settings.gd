extends TestCase
## Settings: every line of them does something and is kept; keys and buttons can be moved, two never do the same, and whatever
## names a key names the one it is on; best scores are cleared only when asked twice. Written before them.

var main: Node
var drive: Node


func begin() -> void:
	super.begin()
	Bindings.reset()


func finish() -> void:
	Bindings.reset()
	Controls.last_device_pad = false
	Rumble.on = true
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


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
	await _f(10)


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(3)


func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.pressed = true
	return e


func _does(code: int) -> Array:
	var o: Array = []
	for l: Array in Bindings.ALL:
		if InputMap.event_is_action(_key(code), l[0]):
			o.append(l[0])
	return o


# ---- keys --------------------------------------------------------------------------------------------

func test_as_it_comes() -> void:
	check(Bindings.name_of("pop") == "Space" and Bindings.name_of("pop", true) == "A", "Pop: %s, %s" % [Bindings.name_of("pop"), Bindings.name_of("pop", true)])
	check(Bindings.name_of("push", true) == "RT" and Bindings.name_of("left", true) == "left stick", "what is no button has its name too")
	check(Bindings.save().is_empty() and not Bindings.is_moved(), "nothing moved is nothing to keep")
	for l: Array in Bindings.ALL:
		for k: int in Bindings.first_keys(l[0]):
			check(_does(k).has(l[0]), "%s does %s" % [OS.get_keycode_string(k), l[0]])
		check(Bindings.name_of(l[0]) != "", "%s has a name" % l[0])


func test_a_key_can_be_moved() -> void:
	check(Bindings.set_key("pop", KEY_B), "Pop on B")
	check(_does(KEY_B) == ["pop"] and not _does(KEY_SPACE).has("pop"), "B pops, Space does not: %s %s" % [_does(KEY_B), _does(KEY_SPACE)])
	check(InputMap.event_is_action(_key(KEY_SPACE), "accept"), "in the pages Space is what it was")
	check(Bindings.name_of("pop") == "B", "and it is called B")
	check(Bindings.set_key("flip", KEY_B), "Flip on B: they change places")
	check(_does(KEY_B) == ["flip"] and _does(KEY_J) == ["pop"], "B flips, J pops: %s %s" % [_does(KEY_B), _does(KEY_J)])
	check(Bindings.set_key("grab", KEY_C), "Grab on C, which was the second key of Lock")
	check(_does(KEY_C) == ["grab"] and _does(KEY_L) == ["lock"], "Lock still has L")
	check(Bindings.set_key("left", KEY_LEFT) and _does(KEY_LEFT) == ["left"] and _does(KEY_A) == ["left"], "its own second key first")
	check(not Bindings.set_key("pop", KEY_ESCAPE) and _does(KEY_ESCAPE) == ["pause"], "Esc is the way out and stays it")
	# no key ever does two things
	for l: Array in Bindings.ALL:
		for k: int in Bindings.keys[l[0]]:
			check(_does(k) == [l[0]], "%s does one thing: %s" % [OS.get_keycode_string(k), _does(k)])
	var kept: Dictionary = JSON.parse_string(JSON.stringify(Bindings.save()))
	Bindings.reset()
	check(_does(KEY_SPACE).has("pop"), "as it was")
	Bindings.load_from(kept)
	check(_does(KEY_B) == ["flip"] and _does(KEY_J) == ["pop"] and Bindings.name_of("grab") == "C", "kept in a file and back")
	Bindings.reset()
	check(Bindings.set_key("turn_l", KEY_P) and _does(KEY_P) == ["turn_l"], "Turn left on P, which was the second key of the pause: %s" % str(_does(KEY_P)))
	Bindings.load_from(JSON.parse_string(JSON.stringify(Bindings.save())))
	check(_does(KEY_P) == ["turn_l"] and _does(KEY_ESCAPE) == ["pause"], "and at the next start it does that and nothing else: %s" % str(_does(KEY_P)))
	Bindings.reset()
	check(_does(KEY_P) == ["pause"], "as it was")


func test_a_button_can_be_moved() -> void:
	check(Bindings.set_pad("pop", "b%d" % JOY_BUTTON_RIGHT_SHOULDER), "Pop on RB")
	check(Bindings.name_of("pop", true) == "RB" and Bindings.name_of("turn_r", true) == "A", "they change places")
	check(Bindings.set_pad("grab", "a%d" % JOY_AXIS_TRIGGER_RIGHT) and Bindings.name_of("grab", true) == "RT" and Bindings.name_of("push", true) == "B", "triggers too: %s" % Bindings.name_of("push", true))
	check(not Bindings.set_pad("pop", "b%d" % JOY_BUTTON_START), "Start stays the pause")
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_RIGHT_SHOULDER
	e.pressed = true
	check(InputMap.event_is_action(e, "pop") and not InputMap.event_is_action(e, "turn_r"), "and it is what the game hears")
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_LEFT_X
	m.axis_value = -1.0
	check(InputMap.event_is_action(m, "left"), "the stick steers as before")
	Bindings.load_from(JSON.parse_string(JSON.stringify(Bindings.save())))
	check(Bindings.name_of("pop", true) == "RB", "kept")


## Keys that a hand has spoilt are read for what they can be.
func test_spoilt_keys_are_as_they_come() -> void:
	for bad: Dictionary in [{"keys": 5, "pads": "x"}, {"keys": {"pop": ["abc"], "flip": [], "grab": {"a": 1}, "lock": [-4.0], "turn_l": [{}], "nothing": [65.0], "left": [float(KEY_ESCAPE)]},
			"pads": {"pop": 3.0, "flip": "zz", "grab": "a77", "lock": "b", "nothing": "b3", "left": "b4", "turn_l": "b%d" % JOY_BUTTON_START}}]:
		Bindings.load_from(bad)
		check(not Bindings.is_moved(), "as it comes: %s is %s %s" % [str(bad), str(Bindings.keys), str(Bindings.pads)])
	Bindings.load_from({"keys": {"pop": [float(KEY_B), "x", float(KEY_V)]}, "pads": {"pop": "b%d" % JOY_BUTTON_LEFT_STICK}})
	check(Bindings.name_of("pop") == "B" and Bindings.keys.pop == [KEY_B, KEY_V] and Bindings.name_of("pop", true) == "left stick", "what can be had of it is: %s" % str(Bindings.keys.pop))
	# two that would be on the same key or button (a hand, or a game in which one of them was not there yet)
	for two: Dictionary in [{"keys": {"pop": [float(KEY_J)], "flip": [float(KEY_J)]}}, {"keys": {"pop": [float(KEY_J)]}}, {"keys": {"grab": [float(KEY_K), float(KEY_J)]}}, {"keys": {"pop": [float(KEY_P), float(KEY_H)]}},
			{"pads": {"pop": "b%d" % JOY_BUTTON_X, "grab": "b%d" % JOY_BUTTON_X}}, {"pads": {"hints": "b%d" % JOY_BUTTON_A}}]:
		Bindings.load_from(two)
		var of := {}
		for l: Array in Bindings.ALL:
			check(not (Bindings.keys[l[0]] as Array).is_empty(), "%s: %s is on a key" % [str(two), l[0]])
			for k: int in Bindings.keys[l[0]]:
				check(_does(k) == [l[0]], "%s: %s does one thing: %s" % [str(two), OS.get_keycode_string(k), _does(k)])
			var b: String = Bindings.pads.get(l[0], l[0])
			check(not of.has(b), "%s: the button %s does one thing" % [str(two), b])
			of[b] = true


## On the page itself, with the keys.
func test_the_page_of_keys() -> void:
	await _game()
	main._open_settings("title")
	await _f(12)
	var i: int = main.screens.items.map(func(x): return x.id).find("keys")
	check(i >= 0, "settings lead to the keys")
	for k in i:
		await _tap("s")
	await _tap("enter")
	await _f(12)
	check(main.mode == "keys" and main.screens.page == "keys", "the page of keys: %s" % main.mode)
	await _tap("enter")
	check(main.screens.waiting, "Enter on Pop waits for a key")
	await _tap("esc")
	check(not main.screens.waiting and main.mode == "keys" and Bindings.name_of("pop") == "Space", "Esc leaves it as it is")
	await _tap("enter")
	# (G: until Dec 1 it was B, which nothing was on; now it is the song before, and they would change places)
	await _tap("g")
	check(not main.screens.waiting and Bindings.name_of("pop") == "G", "G it is: %s" % Bindings.name_of("pop"))
	await _f(10)
	check(main.settings.has("keys") and not (main.settings.keys as Dictionary).is_empty(), "and it is kept")
	await _tap("esc")
	await _f(12)
	check(main.mode == "settings", "Esc goes back to the settings: %s" % main.mode)
	await _tap("esc")
	await _f(12)
	check(main.mode == "title", "and back")
	# the controls card says G
	main.go("howto")
	main.screens.tick(0.5)
	Ink.spy = []
	main.screens.queue_redraw()
	await _f(2)
	var w: Array = (Ink.spy as Array).map(func(x): return x[0])
	Ink.spy = null
	check(w.has("G") and not w.has("Space"), "the card says G: %s" % str(w).left(300))
	main.mode = "title"


# ---- the other settings ------------------------------------------------------------------------------

func test_every_line_does_something() -> void:
	await _game()
	main._open_settings("title")
	await _f(3)
	var ids: Array = main.screens.items.map(func(x): return x.id)
	for k in ["music", "sound", "place", "window", "words", "camera", "shake", "keys", "lessons", "list", "clear", "done"]:
		check(ids.has(k), "there is '%s': %s" % [k, str(ids)])
	var tried := 0
	for it: Dictionary in main.screens.items.duplicate(true):
		if not it.has("value"):
			continue
		tried += 1
		var was: String = str(it.value)
		main._settings_key(it.id + ":-")
		var now := ""
		for q: Dictionary in main.screens.items:
			if q.id == it.id:
				now = str(q.value)
		check(now != was, "%s changes: %s" % [it.id, now])
		for q: Dictionary in main.screens.items:
			check(String(q.get("help", "")).length() > 12 or q.id == "done", "%s says what it is" % q.id)
		main._settings_key(it.id + ":+")
	check(tried >= 8, "lines with something to change: %d" % tried)
	main.settings.music = 3
	main.settings.sound = 10
	main.settings.place = 0
	main._apply_settings()
	var db := func(n: String) -> float: return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(n))
	check(db.call("Music") < -15.0 and absf(db.call("Skate")) < 0.1, "the levels are the buses': %.1f %.1f" % [db.call("Music"), db.call("Skate")])
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Place")), "none at all is none")
	main.settings.words = "Off"
	main._apply_settings()
	main.go("run")
	await _f(10)
	check(not main.hud.visible or not main.hud.on, "no words while skating")
	main.settings.words = "On"
	main._apply_settings()
	check(main.hud.on, "and back")
	main.settings.shake = "Off"
	main._apply_settings()
	check(not Rumble.on, "no shaking")
	main.go("title")


func test_the_hands_feel_it() -> void:
	Controls.last_device_pad = true
	Rumble.last = []
	for e: Dictionary in [{"e": "pop", "pow": 1.0}, {"e": "land", "impact": 9.0}, {"e": "lock"}, {"e": "bail"}]:
		Rumble.last = []
		Rumble.on_event(e)
		check(Rumble.last.size() == 3 and Rumble.last[2] > 0.02 and Rumble.last[2] < 0.5, "%s: %s" % [e.e, Rumble.last])
	Rumble.last = []
	Rumble.on = false
	Rumble.on_event({"e": "bail"})
	check(Rumble.last.is_empty(), "not when it is off")
	Rumble.on = true
	Controls.last_device_pad = false
	Rumble.on_event({"e": "bail"})
	check(Rumble.last.is_empty(), "not on a keyboard")


func test_clearing_is_asked_twice() -> void:
	await _game()
	main.scores.best = 5000
	main.scores.goals["places_5"] = true
	main.scores.gaps["Upper Eight"] = true
	main.scores.zones["plaza"] = 900
	main._open_settings("title")
	await _f(3)
	main._settings_key("clear")
	check(int(main.scores.best) == 5000, "once is not enough")
	var t := func() -> String:
		for q: Dictionary in main.screens.items:
			if q.id == "clear":
				return q.text
		return ""
	check(t.call().contains("again"), "it asks: '%s'" % t.call())
	main._settings_key("music:+")
	check(not t.call().contains("again"), "something else first: no")
	main._settings_key("clear")
	main._settings_key("clear")
	check(int(main.scores.best) == 0 and main.scores.goals.is_empty() and main.scores.gaps.is_empty() and main.scores.zones.is_empty(), "twice: gone")
	check(main.session.goals.got.is_empty() and is_same(main.session.goals.got, main.scores.goals), "and the goals are to be done again")
	check(main.scores.known is Dictionary, "what he has been taught he still knows")


## The camera rides where it is told to: as far, as high, as wide, as steady.
func test_the_camera_does_as_it_is_told() -> void:
	await _game()
	var cam: FilmerCam = main.session.cam
	if not "opt_far" in cam:
		info["camera"] = "has none of these options"
		check(not main.settings_items().any(func(i): return i.id in ["far", "rise", "lens", "sway"]), "what it cannot do is not offered")
		return
	main.go("run")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	var at := func() -> Array:
		main.test_place(0.6, 0.0, 12.0, 0.0, 4.0)
		await _f(100)
		var p: Vector3 = main.session.sim.pos
		var c := cam.global_position
		return [Vector2(c.x - p.x, c.z - p.z).length(), c.y - p.y, cam.fov]
	var usual: Array = await at.call()
	for k: Array in [["far", "Near", 0, -0.12], ["far", "Farther", 0, 0.6], ["rise", "Low", 1, -0.12], ["rise", "Tall", 1, 0.2], ["lens", 54, 2, -5.0], ["lens", 78, 2, 12.0]]:
		var was: Variant = main.settings[k[0]]
		main.settings[k[0]] = k[1]
		main._apply_settings()
		var now: Array = await at.call()
		var d := float(now[k[2]]) - float(usual[k[2]])
		check(d < float(k[3]) if float(k[3]) < 0.0 else d > float(k[3]), "%s %s: %.2f, usually %.2f" % [k[0], k[1], now[k[2]], usual[k[2]]])
		main.settings[k[0]] = was
		main._apply_settings()
	var again: Array = await at.call()
	for i in 3:
		near(again[i], usual[i], 0.12 if i < 2 else 0.6, "and as it was")
	main.settings.sway = "Steady"
	main._apply_settings()
	check(cam.opt_sway == 0.0 and cam._hand() == Vector3.ZERO, "steady is steady")


class OwnNames:
	extends RefCounted
	var high := false
	var rise := 0.31
	var lens := 5.0
	var sway := 0.5
	var far := 2.0


## What a camera calls something of its own is not taken for an option of it (its "rise" was, when it got one).
func test_what_is_the_cameras_own_is_left_alone() -> void:
	var cam := OwnNames.new()
	var s := Options.DEFAULTS.duplicate(true)
	s.camera = "High"
	s.rise = "Tall"
	s.sway = "Steady"
	s.lens = 78
	Options.to_camera(s, cam)
	check(cam.high and cam.rise == 0.31 and cam.lens == 5.0 and cam.sway == 0.5 and cam.far == 2.0, "left alone: %s" % str([cam.rise, cam.lens, cam.sway, cam.far]))
	var ids: Array = Options.items(s, cam, false).map(func(i): return i.id)
	check(ids.has("camera") and not ["far", "rise", "lens", "sway"].any(func(k): return ids.has(k)), "and not offered: %s" % str(ids))


## What an older game kept, or a hand has spoilt, is read for what it can be.
func test_what_was_kept_is_read_again() -> void:
	var usual := Options.items(Options.DEFAULTS.duplicate(true), null, false)
	var back: Dictionary = JSON.parse_string(JSON.stringify(Options.DEFAULTS))
	Options.mend(back)
	check(Options.items(back, null, false) == usual, "kept and read again it is the same")
	for k: String in ["music", "lens", "camera", "lessons"]:
		check(Options.step(back, k, 1) and str(back[k]) != str(Options.DEFAULTS[k]), "and goes on from there: %s is %s" % [k, str(back[k])])
	# the game had four of them before
	var old := {"music": 3.0, "sound": 9.0, "camera": "High", "window": "Window"}
	Options.mend(old)
	check(old.size() == Options.DEFAULTS.size() and old.music == 3 and old.camera == "High" and old.window == "Window" and old.words == "On", "from four lines: %s" % str(old))
	var bad := {"music": "loud", "sound": 44, "camera": "Upside down", "lens": 500.0, "keys": 7, "far": 3}
	Options.mend(bad)
	for k: String in ["music", "sound", "camera", "lens", "keys", "far"]:
		check(bad[k] == Options.DEFAULTS[k], "%s as it comes: %s" % [k, str(bad[k])])
	check(Options.items(bad, null, false) == usual, "nothing spoilt is shown")
	# and the scores: each as what it is, what is something else is left
	var scores := {"best": 0, "gaps": {}, "goals": {}, "known": {}}
	Options.take(scores, JSON.parse_string("{\"best\": 1200, \"gaps\": [1, 2], \"goals\": {\"mix\": true}, \"known\": \"no\", \"more\": 3}"))
	check(int(scores.best) == 1200 and scores.gaps == {} and scores.goals == {"mix": true} and scores.known == {} and scores.more == 3, "scores: %s" % str(scores))
	Options.take(scores, "nothing")
	Options.take(scores, null)
	check(int(scores.best) == 1200, "a file with nothing in it takes nothing away")


## The words of the camera's line say what the camera is (Dec 2, Ryan: "fix the settings text"): Close has been 1.9 m up and 4.2 m behind since Dec 1,
## not "low and near"; and Shuffle is not "one after the other". Written before the words were changed.
func test_the_words_fit_the_camera_and_the_shuffle() -> void:
	var its := Options.items(Options.DEFAULTS.duplicate(true), null, false)
	for it: Dictionary in its:
		if it.id == "camera":
			var h := String(it.help)
			check(not h.contains("low and near"), "the camera's line does not say low and near: %s" % h)
			check(h.contains("behind him") and h.contains("High"), "it says where Close rides, and High: %s" % h)
		if it.id == "song":
			var h2 := String(it.help)
			check(not h2.contains("one after the other"), "shuffle is not called one after the other: %s" % h2)
			check(h2.contains("shuffled"), "it says that they are shuffled: %s" % h2)
