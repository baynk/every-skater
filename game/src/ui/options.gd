class_name Options
extends RefCounted
## What can be set: what each line of the page is called, what it says it is, what it can be, and what is done with it.

const DEFAULTS := {"music": 7, "sound": 9, "place": 9, "window": "Full screen", "camera": "Close", "far": "Usual", "rise": "Usual", "lens": 62, "sway": "Hand-held",
	"words": "On", "shake": "On", "lessons": "On", "list": "On", "edges": "Off", "keyline": "On", "pushes": "By himself", "prompts": "On", "grindhelp": "On", "song": SHUFFLE, "order": SHUFFLE, "turn": "Calm", "speed": "Fast", "keys": {}}
const SHUFFLE := "Shuffle"
const CHOICES := {"turn": ["Calm", "Quick"], "speed": ["Usual", "Fast"], "order": [SHUFFLE, "Calm first", "Loud first"], "window": ["Full screen", "Window"], "camera": ["Close", "High"], "far": ["Near", "Usual", "Far", "Farther"], "rise": ["Low", "Usual", "Tall"],
	"sway": ["Hand-held", "Steady"], "words": ["On", "Off"], "shake": ["On", "Off"], "lessons": ["On", "Off"], "list": ["On", "Always", "Off"], "edges": ["Off", "On"], "keyline": ["On", "Off"], "pushes": ["By himself", "When I push"], "prompts": ["On", "Off"], "grindhelp": ["On", "Off"]}
const LENSES := [54, 58, 62, 66, 70, 74, 78]
const FAR := {"Near": 0.86, "Usual": 1.0, "Far": 1.22, "Farther": 1.5}
const RISE := {"Low": -0.22, "Usual": 0.0, "Tall": 0.35}
## what only a camera that has it can be told (names nobody calls anything else by)
const OF_CAMERA := {"far": "opt_far", "rise": "opt_high", "lens": "opt_lens", "sway": "opt_sway"}


static var _songs: Array = []


## The songs there are, in the order of the list: {id, title, artist, file}.
static func songs() -> Array:
	if _songs.is_empty() and FileAccess.file_exists("res://audio/music_manifest.json"):
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music_manifest.json"))
		if m is Dictionary:
			for t: Dictionary in m.get("tracks", []):
				_songs.append({"id": String(t.file).get_file().get_basename(), "title": String(t.get("title", "")), "artist": String(t.get("artist", "")), "file": String(t.file)})
	return _songs


static func _song_at(id: Variant) -> int:
	for i in songs().size():
		if id is String and _songs[i].id == id:
			return i
	return -1


## The file of the song that is chosen, or "": they are shuffled.
static func song_file(s: Dictionary) -> String:
	var i := _song_at(s.get("song"))
	return String(_songs[i].file) if i >= 0 else ""


## What an older game kept, or a hand has spoilt: whatever cannot be is as it comes.
static func mend(s: Dictionary) -> void:
	for k: String in DEFAULTS:
		var v: Variant = s.get(k)
		# (it was "First run", "Always" or "Off" until Nov 29: "First run" did nothing while the prompts were on, which they are)
		if k == "edges" and v is String and v == "Always":
			v = "On"
		match k:
			"music", "sound", "place", "lens":
				var n := int(v) if v is int or v is float else -1
				s[k] = n if (LENSES.has(n) if k == "lens" else n >= 0 and n <= 10) else DEFAULTS[k]
			"keys":
				s[k] = v if v is Dictionary else {}
			"song":
				s[k] = v if _song_at(v) >= 0 else SHUFFLE
			_:
				s[k] = v if CHOICES[k].has(v) else DEFAULTS[k]


## What was kept, into what there is: what is something else than it was is left.
static func take(into: Dictionary, d: Variant) -> void:
	if not d is Dictionary:
		return
	for k: Variant in d:
		var number: bool = into.get(k) is int and d[k] is float
		if not into.has(k) or number or typeof(into[k]) == typeof(d[k]):
			into[k] = d[k]


static func _has(cam: Object, what: String) -> bool:
	return cam != null and what in cam


## The lines of the page. `sure`: it has been asked once whether the best scores are to go.
static func items(s: Dictionary, cam: Object, sure: bool) -> Array:
	var v := Bindings.name_of("camera", Controls.last_device_pad)
	var out: Array = [
		{"id": "music", "head": "Sound", "text": "Music", "value": str(int(s.music)), "help": "How loud the music is, in the menus and while skating."},
		{"id": "song", "text": "Song", "value": _song_said(s), "help": _song_help(s)},
		{"id": "order", "text": "Music order", "value": s.order, "help": "Which songs come first when they are shuffled. Shuffle: as it comes, each once before one comes again. Calm first: the quiet ones. Loud first: the ones that drive."},
		{"id": "sound", "text": "Skating", "value": str(int(s.sound)), "help": "Wheels, wood, stone and steel."},
		{"id": "place", "text": "The place", "value": str(int(s.place)), "help": "The river, the hall, the trains."},
		{"id": "window", "head": "Picture", "text": "Screen", "value": s.window, "help": "The whole screen, or a window."},
		{"id": "camera", "text": "Camera", "value": s.camera, "help": "Close: behind him, a little above his head, so you see where he goes. High: from well above him, where you see more of the ground. %s changes it while skating." % v},
		{"id": "far", "text": "Distance", "value": s.far, "help": "How far behind him the camera rides."},
		{"id": "rise", "text": "Height", "value": s.rise, "help": "How high above the ground it rides."},
		{"id": "lens", "text": "Lens", "value": "%d°" % int(s.lens), "help": "The field of view, top to bottom. A wider one shows more of the place and makes him smaller."},
		{"id": "sway", "text": "Camera hand", "value": s.sway, "help": "Hand-held: it moves a little, as a hand does. Steady: it does not."},
		{"id": "words", "text": "Words while skating", "value": s.words, "help": "Score, clock and the names of tricks. Off leaves the picture alone."},
		{"id": "keyline", "text": "Key line", "value": s.keyline, "help": "The small line at the lower right while you skate that says which key opens the controls."},
		{"id": "shake", "head": "Hands", "text": "Gamepad shakes", "value": s.shake, "help": "Pops, landings, grinds and slams are felt in a gamepad that can shake."},
		{"id": "lessons", "text": "Lessons", "value": s.lessons, "help": "What the keys do, one thing at a time, in practice and on your first run. Turn them off and on again to start from the beginning."},
		{"id": "list", "text": "Keys in practice", "value": s.list, "help": "What each key does right now, at the edge of the picture. On: for ten seconds at the start, and when something is new. Always: all the time. %s brings it back and puts it away." % Bindings.name_of("hints", Controls.last_device_pad)},
		{"id": "pushes", "text": "He pushes", "value": s.pushes, "help": "By himself: he keeps his speed, and S holds him where he stands. When I push: he only pushes while you hold W or the push key."},
		{"id": "speed", "text": "Speed", "value": s.speed, "help": "How fast he rolls by himself, and with the push held. Fast: quicker over the whole place. Usual: nearer to how people skate, with more time to line things up."},
		{"id": "turn", "text": "Turning", "value": s.turn, "help": "How fast he turns while a key is held, or a stick is pushed all the way. Calm: a little at a time, so that you can see where he goes. Quick: faster."},
		{"id": "grindhelp", "text": "Grind help", "value": s.grindhelp, "help": "Jump beside an edge and hold %s: he comes onto it by himself. Off: you have to steer onto it." % Bindings.name_of("lock", Controls.last_device_pad)},
		{"id": "prompts", "text": "Prompts", "value": s.prompts, "help": "At an edge: which keys grind it, then the next grind you have not done. They go when you have done them all."},
		{"id": "edges", "text": "Edge within reach", "value": s.edges, "help": "As you crouch, the edge you would come down on is named instead of what to press: with a key if you have to steer to it."},
		{"id": "keys", "text": "Keys and buttons", "help": "Every key and every button of the skating can be moved."},
		{"id": "clear", "text": "Clear best scores" if not sure else "Press again to clear", "help": "Clears best scores, best lines, goals, gaps and obstacles for good. Settings stay as they are." if not sure else
			"Best scores, best lines, goals, gaps and obstacles will be gone for good. Choose anything else to keep them."},
		{"id": "done", "text": "Done"},
	]
	return out.filter(func(i): return not OF_CAMERA.has(i.id) or _has(cam, OF_CAMERA[i.id]))


static func _song_said(s: Dictionary) -> String:
	var i := _song_at(s.get("song"))
	return "%s, %s" % [_songs[i].title, _songs[i].artist] if i >= 0 else SHUFFLE


static func _song_help(s: Dictionary) -> String:
	var pad := Controls.last_device_pad
	var keys := "%s: next song. %s: the song before. Anywhere." % [Bindings.name_of("song_next"), Bindings.name_of("song_prev")]
	if pad:
		keys = "%s: next song. %s: the song before. On pages RB and LB. (N and B on the keyboard.)" % [Bindings.name_of("song_next", true), Bindings.name_of("song_prev", true)]
	return ("All songs, shuffled. " if _song_at(s.get("song")) < 0 else "This one, in the menus and in every run, until you choose another. ") + keys


## One step of one line. False when there is nothing to step.
static func step(s: Dictionary, id: String, dir: int) -> bool:
	match id:
		"music", "sound", "place":
			s[id] = clampi(int(s[id]) + dir, 0, 10)
		"song":
			var n := songs().size() + 1
			var to := posmod(_song_at(s.song) + 1 + dir, n)
			s.song = SHUFFLE if to == 0 else String(_songs[to - 1].id)
		"lens":
			var at := LENSES.find(int(s.lens))
			s.lens = LENSES[clampi((at if at >= 0 else 2) + dir, 0, LENSES.size() - 1)]
		_:
			if not CHOICES.has(id):
				return false
			var of: Array = CHOICES[id]
			s[id] = of[posmod(of.find(s[id]) + dir, of.size())]
	return true


## Does he roll fast? The setting, or what the game was started with (--speed=fast|usual), which goes before it and is not kept.
static func goes_fast(s: Dictionary, asked := "") -> bool:
	var a := asked.to_lower()
	return a == "fast" if a in ["fast", "usual"] else String(s.get("speed", "Fast")) == "Fast"


## Does he turn quickly? The setting, or what the game was started with (--turn=quick|calm), which goes before it and is not kept.
static func turns_quickly(s: Dictionary, asked := "") -> bool:
	var a := asked.to_lower()
	return a == "quick" if a in ["quick", "calm"] else String(s.get("turn", "Calm")) == "Quick"


## `back`: dB by which what is not music lies behind it (somebody who skates behind the title).
static func to_sound(s: Dictionary, back := 0.0) -> void:
	for p in [["Music", s.music, 0.0], ["Skate", s.sound, back], ["Place", s.place, back]]:
		var i := AudioServer.get_bus_index(p[0])
		if i >= 0:
			var v := float(p[1]) / 10.0
			AudioServer.set_bus_mute(i, v <= 0.001)
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)) + float(p[2]))


static func to_camera(s: Dictionary, cam: Object) -> void:
	if cam == null:
		return
	cam.set("high", s.camera == "High")
	for k: Array in [["far", FAR.get(s.far, 1.0)], ["rise", RISE.get(s.rise, 0.0)], ["lens", float(s.lens) - FilmerCam.LENS], ["sway", 1.0 if s.sway == "Hand-held" else 0.0]]:
		if _has(cam, OF_CAMERA[k[0]]):
			cam.set(OF_CAMERA[k[0]], k[1])


static func to_window(s: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or Drive.driving or Drive.opts.get("windowed", "") != "" or OS.has_feature("editor"):
		return
	var fs := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if s.window == "Full screen" and not fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif s.window != "Full screen" and fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
