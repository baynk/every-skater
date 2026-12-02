class_name Controls
extends RefCounted
## The whole control scheme in one place. Four verbs, all "hold it, let go":
## POP, FLIP, GRAB, LOCK; the stick steers and chooses; TURN spins in the air and slides on the ground.

const KEYS := {
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN],
	"pop": [KEY_SPACE], "flip": [KEY_J, KEY_Z], "grab": [KEY_K, KEY_X], "lock": [KEY_L, KEY_C],
	"turn_l": [KEY_Q], "turn_r": [KEY_E], "push": [KEY_SHIFT],
	"pause": [KEY_ESCAPE, KEY_P], "restart": [KEY_R], "accept": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE], "cancel": [KEY_ESCAPE, KEY_BACKSPACE],
	"ui_l": [KEY_A, KEY_LEFT], "ui_r": [KEY_D, KEY_RIGHT], "ui_u": [KEY_W, KEY_UP], "ui_d": [KEY_S, KEY_DOWN],
	"camera": [KEY_V], "mark": [KEY_F],
}
const BUTTONS := {
	"pop": [JOY_BUTTON_A], "flip": [JOY_BUTTON_X], "grab": [JOY_BUTTON_B], "lock": [JOY_BUTTON_Y],
	"turn_l": [JOY_BUTTON_LEFT_SHOULDER], "turn_r": [JOY_BUTTON_RIGHT_SHOULDER],
	"pause": [JOY_BUTTON_START], "restart": [JOY_BUTTON_BACK], "accept": [JOY_BUTTON_A, JOY_BUTTON_START], "cancel": [JOY_BUTTON_B],
	"mark": [JOY_BUTTON_DPAD_UP],
	"ui_l": [JOY_BUTTON_DPAD_LEFT], "ui_r": [JOY_BUTTON_DPAD_RIGHT], "ui_u": [JOY_BUTTON_DPAD_UP], "ui_d": [JOY_BUTTON_DPAD_DOWN],
	"camera": [JOY_BUTTON_RIGHT_STICK],
}
const AXES := {
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "fwd": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0],
	"push": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"ui_l": [JOY_AXIS_LEFT_X, -1.0], "ui_r": [JOY_AXIS_LEFT_X, 1.0], "ui_u": [JOY_AXIS_LEFT_Y, -1.0], "ui_d": [JOY_AXIS_LEFT_Y, 1.0],
}

const VERBS := ["pop", "flip", "grab", "lock", "turn_l", "turn_r", "push"]

static var last_device_pad := false
static var _tapped := {}         # presses since the last tick: a tap shorter than a frame still counts


static func install() -> void:
	for a in KEYS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.35)
		for k in KEYS[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	for a in BUTTONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.35)
		for b in BUTTONS[a]:
			var e := InputEventJoypadButton.new()
			e.button_index = b
			e.device = -1
			InputMap.action_add_event(a, e)
	for a in AXES:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.35)
		var e := InputEventJoypadMotion.new()
		e.axis = AXES[a][0]
		e.axis_value = AXES[a][1]
		e.device = -1
		InputMap.action_add_event(a, e)


## Call for every input event (the harness node does).
static func note(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	for a in VERBS:
		if event.is_action_pressed(a):
			_tapped[a] = true


static func forget_taps() -> void:
	_tapped.clear()


static func _down(a: String) -> bool:
	return Input.is_action_pressed(a) or _tapped.has(a)


## Is he steering with keys (not with a stick)?
static func keyed() -> bool:
	for k in KEYS.left + KEYS.right:
		if Input.is_physical_key_pressed(k):
			return true
	return false


static func read(inp: SimInput) -> void:
	inp.x = Input.get_axis("left", "right")
	inp.y = Input.get_axis("back", "fwd")
	inp.pop = _down("pop")
	inp.flip = _down("flip")
	inp.grab = _down("grab")
	inp.lock = _down("lock")
	inp.left = _down("turn_l")
	inp.right = _down("turn_r")
	inp.push = _down("push")
	_tapped.clear()
