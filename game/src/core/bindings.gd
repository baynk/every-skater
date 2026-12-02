class_name Bindings
extends RefCounted
## Which key and which button does what, as the player has set it, and what they are called: every page and every hint that names
## a key asks here. What moves through the pages (arrows, WASD, Enter, Esc) stays as it is.

## action, what it is called on the page
const LIST := [
	["pop", "Pop"], ["flip", "Flip"], ["grab", "Grab"], ["lock", "Lock"], ["turn_l", "Turn left"], ["turn_r", "Turn right"],
	["left", "Steer left"], ["right", "Steer right"], ["fwd", "Over a lip"], ["back", "Brake"], ["push", "Push harder"],
	["camera", "Camera"], ["mark", "Set a marker"], ["restart", "Start again"], ["hints", "Skip a lesson"], ["help", "Controls and tricks"],
	["song_next", "Next song"], ["song_prev", "Song before"],
]
## ... and the pause, which stays where it is
const ALL := LIST + [["pause", "Pause"]]
## what there is beside the scheme in Controls
const MORE_KEYS := {"hints": [KEY_H], "help": [KEY_TAB], "song_next": [KEY_N], "song_prev": [KEY_B]}
## no button of a pad is taken for it: the way there is the pause (Menu)
const NO_PAD := ["help"]
## (the D-pad to the side is free while he skates; on the pages it moves about, and LB and RB are for the songs there: main.gd)
const MORE_BUTTONS := {"hints": [JOY_BUTTON_DPAD_DOWN], "song_next": [JOY_BUTTON_DPAD_RIGHT], "song_prev": [JOY_BUTTON_DPAD_LEFT]}
## The stick steers; that is not a button.
const STICK := ["left", "right", "fwd", "back"]
const KEPT_KEYS := [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]
const SHORT := {"Escape": "Esc", "Space": "Space", "Enter": "Enter", "Kp Enter": "Enter", "Shift": "Shift", "Ctrl": "Ctrl", "Alt": "Alt", "Meta": "Cmd", "Backspace": "Del",
	"Left": "left", "Right": "right", "Up": "up", "Down": "down", "Semicolon": ";", "Comma": ",", "Period": ".", "Slash": "/", "Apostrophe": "'", "QuoteLeft": "`", "BracketLeft": "[",
	"BracketRight": "]", "BackSlash": "\\", "Minus": "-", "Equal": "=", "CapsLock": "Caps", "Tab": "Tab"}
const PAD := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Menu",
	JOY_BUTTON_LEFT_STICK: "left stick", JOY_BUTTON_RIGHT_STICK: "right stick", JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"}
const PAD_PS := {JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle", JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle", JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1", JOY_BUTTON_BACK: "Create", JOY_BUTTON_START: "Options"}

static var keys := {}            # action -> [physical key, another]
static var pads := {}            # action -> "b0" (button) or "a5" (trigger)
static var changed := 0          # goes up whenever something has been moved, for whoever has drawn a name


static func _fill() -> void:
	if not keys.is_empty():
		return
	for l: Array in ALL:
		var a: String = l[0]
		keys[a] = first_keys(a).duplicate()
		if STICK.has(a) or NO_PAD.has(a):
			continue
		pads[a] = first_pad(a)


## What an action was on before anything was moved.
static func first_keys(a: String) -> Array:
	return Controls.KEYS[a] if Controls.KEYS.has(a) else MORE_KEYS[a]


static func first_pad(a: String) -> String:
	if MORE_BUTTONS.has(a):
		return "b%d" % int(MORE_BUTTONS[a][0])
	if Controls.BUTTONS.has(a):
		return "b%d" % int(Controls.BUTTONS[a][0])
	return "a%d" % int(Controls.AXES[a][0])


## The actions that are not in Controls.
static func install() -> void:
	_fill()
	_apply()


static func reset() -> void:
	keys = {}
	pads = {}
	_fill()
	_apply()


# ---- names -------------------------------------------------------------------------------------------

static func key_name(code: int) -> String:
	var c := code
	if DisplayServer.get_name() != "headless":
		# what is printed on this keyboard where that key is
		var here := DisplayServer.keyboard_get_keycode_from_physical(code as Key)
		if here != 0:
			c = here
	var s := OS.get_keycode_string(c as Key)
	return SHORT.get(s, s)


static func pad_name(b: String) -> String:
	if b.begins_with("a"):
		var ps := _ps()
		return {JOY_AXIS_TRIGGER_LEFT: "L2" if ps else "LT", JOY_AXIS_TRIGGER_RIGHT: "R2" if ps else "RT"}.get(int(b.substr(1)), "stick")
	var n := int(b.substr(1))
	if _ps() and PAD_PS.has(n):
		return PAD_PS[n]
	return PAD.get(n, "button %d" % n)


static func _ps() -> bool:
	var list := Input.get_connected_joypads()
	if list.is_empty():
		return false
	var s := Input.get_joy_name(list[0]).to_lower()
	return s.contains("ps4") or s.contains("ps5") or s.contains("dualsense") or s.contains("dualshock") or s.contains("sony") or s.contains("playstation")


## What it is called that does something, on what is being played with.
static func name_of(action: String, pad := false) -> String:
	_fill()
	if pad and NO_PAD.has(action):
		return pad_name(pads["pause"]) if pads.has("pause") else "Menu"
	if pad:
		return pad_name(pads[action]) if pads.has(action) else "left stick"
	return key_name(keys[action][0]) if keys.has(action) else ""


## For the keys of the pages, which stay as they are.
static func page_key(what: String, pad: bool) -> String:
	if not pad:
		return {"accept": "Enter", "cancel": "Esc"}.get(what, what)
	return pad_name({"accept": "b%d" % JOY_BUTTON_A, "cancel": "b%d" % JOY_BUTTON_B}.get(what, "b0"))


# ---- moving ------------------------------------------------------------------------------------------

## The action a key does now, or "".
static func on_key(code: int) -> String:
	_fill()
	for a: String in keys:
		if (keys[a] as Array).has(code):
			return a
	return ""


## False when it cannot be had.
static func set_key(action: String, code: int) -> bool:
	_fill()
	if KEPT_KEYS.has(code) or not keys.has(action) or code == 0 or action == "pause":
		return false
	var had: int = keys[action][0]
	if had == code:
		return true
	for b: String in keys:
		var l: Array = keys[b]
		var i := l.find(code)
		if i < 0:
			continue
		if b == action:
			l[i] = had               # its own second key becomes the first
		elif i == 0:
			l[0] = had               # they change places
		else:
			l.remove_at(i)
	keys[action][0] = code
	_apply()
	return true


static func set_pad(action: String, b: String) -> bool:
	_fill()
	if not pads.has(action) or action == "pause" or b in ["b%d" % JOY_BUTTON_START, "b%d" % JOY_BUTTON_GUIDE]:
		return false
	var had: String = pads[action]
	if had == b:
		return true
	for c: String in pads:
		if pads[c] == b:
			pads[c] = had
	pads[action] = b
	_apply()
	return true


## What can be moved of it: something is pressed while a new key or button is waited for. "" when it is nothing.
static func pressed(e: InputEvent) -> Array:
	if e is InputEventKey and e.pressed and not e.echo:
		return ["key", e.physical_keycode if e.physical_keycode != 0 else e.keycode]
	if e is InputEventJoypadButton and e.pressed:
		return ["pad", "b%d" % e.button_index]
	if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and e.axis_value > 0.6:
		return ["pad", "a%d" % e.axis]
	return []


static func _apply() -> void:
	changed += 1
	for a: String in MORE_KEYS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.35)
	for a: String in keys:
		if not InputMap.has_action(a):
			continue
		InputMap.action_erase_events(a)
		for k: int in keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(a, e)
		# (the pages' own way back is Esc whatever the pause is on)
		if pads.has(a):
			var b: String = pads[a]
			if b.begins_with("b"):
				var e := InputEventJoypadButton.new()
				e.button_index = int(b.substr(1)) as JoyButton
				e.device = -1
				InputMap.action_add_event(a, e)
			else:
				var e := InputEventJoypadMotion.new()
				e.axis = int(b.substr(1)) as JoyAxis
				e.axis_value = 1.0
				e.device = -1
				InputMap.action_add_event(a, e)
		elif Controls.AXES.has(a):
			var e := InputEventJoypadMotion.new()
			e.axis = Controls.AXES[a][0]
			e.axis_value = Controls.AXES[a][1]
			e.device = -1
			InputMap.action_add_event(a, e)


# ---- kept --------------------------------------------------------------------------------------------

static func is_moved() -> bool:
	_fill()
	for a: String in keys:
		if keys[a] != first_keys(a) or pads.has(a) and pads[a] != first_pad(a):
			return true
	return false


static func save() -> Dictionary:
	_fill()
	return {"keys": keys.duplicate(true), "pads": pads.duplicate()} if is_moved() else {}


## What was kept, and for the rest what is left as it comes: nothing is ever on two of them.
static func load_from(d: Dictionary) -> void:
	keys = {}
	pads = {}
	_fill()
	var k: Dictionary = d.keys if d.get("keys") is Dictionary else {}
	var p: Dictionary = d.pads if d.get("pads") is Dictionary else {}
	var used := {}
	var mine := {}
	for l: Array in LIST:
		var a: String = l[0]
		if k.get(a) is Array:
			for x: Variant in k[a]:
				if (x is float or x is int) and int(x) > 0 and not KEPT_KEYS.has(int(x)) and not used.has(int(x)):
					used[int(x)] = true
					mine[a] = mine.get(a, []) + [int(x)]
		if pads.has(a) and p.get(a) is String and _is_pad(p[a]) and not used.has(p[a]):
			used[p[a]] = true
			mine["pad " + a] = p[a]
	for l: Array in ALL:
		var a: String = l[0]
		keys[a] = mine.get(a, first_keys(a).filter(func(c): return not used.has(c)))
		for c: int in keys[a]:
			used[c] = true
		if pads.has(a):
			pads[a] = mine.get("pad " + a, first_pad(a) if not used.has(first_pad(a)) else "")
			used[pads[a]] = true
	# (where nothing is left: what another was on)
	for l: Array in ALL:
		for m: Array in ALL:
			if keys[l[0]].is_empty():
				keys[l[0]] = first_keys(m[0]).filter(func(c): return not used.has(c)).slice(0, 1)
				for c: int in keys[l[0]]:
					used[c] = true
			if pads.get(l[0], "x") == "" and pads.has(m[0]) and not used.has(first_pad(m[0])):
				pads[l[0]] = first_pad(m[0])
				used[first_pad(m[0])] = true
	_apply()


## Is that the name of a button or of a trigger that something can be put on?
static func _is_pad(b: String) -> bool:
	var n := b.substr(1)
	if not n.is_valid_int():
		return false
	if b.begins_with("a"):
		return int(n) in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
	return b.begins_with("b") and int(n) >= 0 and int(n) < JOY_BUTTON_SDL_MAX and not int(n) in [JOY_BUTTON_START, JOY_BUTTON_GUIDE]
