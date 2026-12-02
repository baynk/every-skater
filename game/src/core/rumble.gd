class_name Rumble
extends RefCounted
## What the hands feel of it, on a gamepad that can: the pop, the landing, the edge under the trucks, the slam. Short and dry.

static var on := true
static var last := []            # for tests: [weak, strong, seconds] of the last one

static var _grind := 0.0


static func _go(weak: float, strong: float, secs: float) -> void:
	last = [clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), secs]
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, last[0], last[1], secs)


static func stop() -> void:
	for d in Input.get_connected_joypads():
		Input.stop_joy_vibration(d)


static func on_event(e: Dictionary) -> void:
	if not on or not Controls.last_device_pad:
		return
	match e.e:
		"pop":
			_go(0.25, 0.15 + 0.25 * float(e.get("pow", 0.5)), 0.06)
		"catch":
			_go(0.22, 0.0, 0.04)
		"land":
			var i := clampf((float(e.get("impact", 2.0)) - 1.0) / 7.0, 0.0, 1.0)
			_go(0.2 + 0.4 * i, 0.15 + 0.7 * i, 0.07 + 0.10 * i)
		"lock":
			_go(0.45, 0.35, 0.09)
			_grind = 0.0
		"grind_end":
			_go(0.15, 0.1, 0.04)
		"stumble", "clip":
			_go(0.5, 0.35, 0.14)
		"bump", "hop":
			_go(0.2, 0.1, 0.05)
		"bail":
			_go(0.8, 1.0, 0.30)


## Something is about to go wrong that he can still help.
static func warn() -> void:
	if on and Controls.last_device_pad:
		_go(0.55, 0.0, 0.10)


## Every picture: steel and stone go on in the hands as long as he is on them, the rougher the stronger.
static func tick(sim: SkaterSim, dt: float) -> void:
	if not on or not Controls.last_device_pad or sim.state != SkaterSim.S.GRIND:
		return
	_grind -= dt
	if _grind <= 0.0:
		_grind = 0.10
		_go(0.10 + 0.16 * clampf(absf(sim.grind_v) / 9.0, 0.0, 1.0), 0.0, 0.12)
