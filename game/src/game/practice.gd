class_name Practice
extends Node3D
## What practice has that a run has not: a marker to come back to, where to begin, what the keys do just now, how fast he is, and how
## the last pop and the last flip were.

const Plain := preload("res://src/ui/plain.gd")
const CALM := 0.10               # seconds something has to go on before the list of keys follows it
const SPEAK := 0.35              # metres up or down from which coming down is a landing to speak of
const SPUN := 60.0               # degrees from which a turn in the air is one he meant
const STEEP := 0.75              # up of him from which on it is a wall he rides
const READ := 10.0               # seconds that what is told stands there: the list of keys, how something was
const GO := 0.4                  # ... and takes to go
const NEW := {"climb": "ramp", "push": "ramp", "grind": "grind", "stall": "stall", "manual": "manual", "wall": "wall"}     # what brings its keys with it ...
const TWICE := 2                 # ... so often
const AGAIN := 2.0               # seconds: before that it is the same time still

var session: Session
var marker := {}                 # where R brings him back to
var from := {}                   # where it begins, if a place was chosen on the plan
var show := true                 # the list of keys comes by itself ...
var always := false              # ... and stays
var lesson := false              # a lesson stands there, and the key of the list is for that first
var pop := "":                  # how the last one was, in words
	set(v):
		pop = v
		_said["Pop"] = 0.0
var flip := "":
	set(v):
		flip = v
		_said["Flip"] = 0.0
var landed := "":
	set(v):
		landed = v
		_said["Landing"] = 0.0
var air := "":
	set(v):
		air = v
		_said["Air"] = 0.0
var spin := "":
	set(v):
		spin = v
		_said["Spin"] = 0.0
var ring: MeshInstance3D         # a chalk mark where the marker is
var seen := true:                # ... for who practises: not in what is seen again, nor in a picture without the display
	set(v):
		seen = v
		if ring != null:
			ring.visible = seen and not marker.is_empty()
var _held := -1.0                # seconds of crouch the pop that is coming has had
var _late := false               # ... and it comes by itself, at the last moment
var _load := false
var _up := false                 # he is in the air
var _turns := ""                 # the flip that has not been caught yet
var _list := 0.0                 # seconds the list still stands there
var _kind := ""                  # what has brought it
var _new := false                # ... for the first time, or the second
var _met := {}                   # what has brought it, and how often
var _last := {}                  # ... and when last
var _said := {}                  # what was told of how it was: what -> seconds ago
var _begun := 0.0                # seconds since practice began
var _what := "ride"
var _next := ""
var _for := 0.0


func _ready() -> void:
	ring = MeshInstance3D.new()
	ring.mesh = _chalk()
	ring.visible = false
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


## A ring and which way he rolled, thin, as with a piece of chalk.
func _chalk() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		for q: Array in [[a, 0.40], [b, 0.40], [b, 0.425], [a, 0.40], [b, 0.425], [a, 0.425]]:
			st.add_vertex(Vector3(sin(q[0]) * q[1], 0, -cos(q[0]) * q[1]))
	for tri: Array in [[Vector3(-0.075, 0, -0.47), Vector3(0, 0, -0.60), Vector3(0.0, 0, -0.565)], [Vector3(-0.075, 0, -0.47), Vector3(0.0, 0, -0.565), Vector3(-0.055, 0, -0.465)],
			[Vector3(0.075, 0, -0.47), Vector3(0.0, 0, -0.565), Vector3(0, 0, -0.60)], [Vector3(0.075, 0, -0.47), Vector3(0.055, 0, -0.465), Vector3(0.0, 0, -0.565)]]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.80, 0.78, 0.73, 0.62)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	st.set_material(m)
	return st.commit()


func begin(at: Dictionary) -> void:
	marker = at
	pop = ""
	flip = ""
	landed = ""
	air = ""
	spin = ""
	_load = false
	_turns = ""
	_up = false
	_what = "ride"
	_list = READ + GO if show else 0.0
	_kind = ""
	_new = false
	_said = {}
	_begun = 0.0
	_mark()


func end() -> void:
	marker = {}
	_mark()


## H: the list is put away, or brought back. Returns whether it comes by itself from now on.
func turn() -> bool:
	show = list_a() <= 0.05
	_list = READ + GO if show else 0.0
	_new = false
	return show


## How much of the list is there.
func list_a() -> float:
	return 1.0 if _new or always and show else clampf(_list / GO, 0.0, 1.0)


## ... and of how it was, and how fast he is.
func extra_a() -> float:
	var ago := _begun
	for k: String in _said:
		ago = minf(ago, _said[k])
	return clampf((READ + GO - ago) / GO, 0.0, 1.0)


func mark_shown() -> bool:
	return ring.visible


func _mark() -> void:
	ring.visible = seen and not marker.is_empty()
	if marker.is_empty():
		return
	var p := Vector3(marker.pos[0], marker.pos[1], marker.pos[2])
	var d := Vector3(marker.dir[0], marker.dir[1], marker.dir[2])
	var up := Vector3.UP
	if marker.has("up"):
		up = Vector3(marker.up[0], marker.up[1], marker.up[2])
	d = d.slide(up)
	if d.length() < 0.05:
		d = up.cross(Vector3.RIGHT)
	ring.global_transform = Transform3D(Basis.looking_at(d.normalized(), up), p + up * 0.012)


## The marker, here. Returns what is to be said about it.
func mark() -> String:
	var s := session.sim
	if s.state != SkaterSim.S.RIDE or not s.grounded:
		return "Set the marker while rolling"
	marker = session.here()
	marker["up"] = [s.up.x, s.up.y, s.up.z]
	_mark()
	return "Marker set. %s brings you back to it" % Bindings.name_of("restart", Controls.last_device_pad)


## Back to the marker, or to where it began. What he rolls away with is his; what he is in the middle of is nobody's.
func back(start: Dictionary) -> void:
	session.leave_line()
	session.place_at(marker if not marker.is_empty() else (from if not from.is_empty() else start))


# ---- how it was ------------------------------------------------------------------------------------

func on_event(e: Dictionary) -> void:
	match e.e:
		"load":
			_load = true
		"pop_start":
			_held = session.sim.load_t if _load else -1.0
			_late = bool(e.get("last", false))
			_load = false
		"pop":
			pop = popped(float(e.get("pow", 0.0)), _held if not e.get("grind", false) and not e.get("wall", false) else -1.0, _late)
			_held = -1.0
			_late = false
			_load = false
		"air":
			_load = false
			_up = true
		"flip":
			_turns = SkaterSim.FLIPS[e.id].name
			flip = _turns
		"catch":
			_turns = ""
			var left := float(e.get("to_land", 0.0))
			flip = "%s, %s" % [SkaterSim.FLIPS[e.id].name, caught(left)]
		"lock":
			_up = false
		"land":
			_down()
			_spun()
			if e.get("kind", "pop") != "roll" or maxf(float(e.get("height", 0.0)), absf(float(e.get("drop", 0.0)))) > SPEAK:
				landed = ["sketchy", "good", "clean"][clampi(int(e.get("quality", 2)), 0, 2)]
				if e.get("fakie", false):
					landed += ", fakie"
			if e.get("vert", false) and float(e.get("height", 0.0)) > SPEAK:
				air = "%.1f m" % float(e.height)
		"bail":
			_down()
			_spun()
			landed = Plain.fell(String(e.get("why", "")))


static func popped(power: float, held: float, late: bool) -> String:
	return "%d %%" % int(round(100.0 * power)) + (", held %.2f s" % held if held > 0.0 else "") + (", went by itself" if late else "")


static func caught(left: float) -> String:
	return "caught %.2f s before the ground" % left if left > 0.015 else "caught at the ground"


## How far he came round, and whether he was wound up for it.
func _spun() -> void:
	var s := session.sim
	if _up and absf(s.spin_total) > SPUN:
		spin = "%d%s" % [int(round(absf(s.spin_total))), ", wound up" if s.spin_wound > 0.9 else (", half wound up" if s.spin_wound > 0.2 else "")]
	_up = false


## He is down again, with the board still turning or not.
func _down() -> void:
	if _turns != "":
		flip = "%s, not caught" % _turns
	_turns = ""


func tick(dt: float) -> void:
	var w := _state()
	if w != _next:
		_next = w
		_for = 0.0
	_for += dt
	if _for >= CALM or w == "down":
		_what = w
	_list = maxf(0.0, _list - dt)
	_begun += dt
	for k: String in _said:
		_said[k] += dt
	_bring()


## What he has not met yet brings its keys with it, and they go with it.
func _bring() -> void:
	var k: String = NEW.get(_what, "")
	if k != _kind:
		if _new:
			_list = maxf(_list, GO)
		_new = false
		_kind = k
		if k != "" and show:
			if _begun - float(_last.get(k, -99.0)) > AGAIN:
				_met[k] = int(_met.get(k, 0)) + 1
			_new = _met[k] <= TWICE
	if k != "":
		_last[k] = _begun


func _state() -> String:
	var s := session.sim
	match s.state:
		SkaterSim.S.AIR:
			return "flip" if s.flip_id != "" else ("grab" if s.grab_id != "" else "air")
		SkaterSim.S.GRIND:
			return "stall" if s.stall else "grind"
		SkaterSim.S.WALL:
			return "wall"
		SkaterSim.S.BAIL:
			return "down"
	if s.manual != 0 and not s.loading:
		return "manual"
	if s.slide_dir != 0 and not s.loading:
		return "slide"
	if s.up.y < STEEP and session.stage.tube_at(s.pos) == Vector3.ZERO:
		return "push" if s.loading else "climb"
	return "crouch" if s.loading else "ride"


## What the keys do just now: [[keys], what they do].
func keys() -> Array:
	var pad := Controls.last_device_pad
	var k := func(a: String) -> String: return Bindings.name_of(a, pad)
	var turn := [k.call("turn_l"), k.call("turn_r")]
	var fb := ["left stick"] if pad else [k.call("fwd"), k.call("back")]
	var lr := ["left stick"] if pad else [k.call("left"), k.call("right")]
	var o: Array = []
	match _what:
		"ride":
			o = [[[k.call("pop")], "hold: crouch"], [[k.call("flip")], "pop with a flip"], [[k.call("lock")], "hold: manual"], [turn, "hold: slide. Tap: turn round"], [[k.call("push")], "push harder"]]
		"crouch":
			o = [[[k.call("pop")], "let go: jump"], [turn, "hold it too: wind up"], [[k.call("lock")], "hold it too: beside an edge"], [[k.call("fwd")], "off the nose"]]
		"climb":
			o = [[[k.call("pop")], "hold: push off it"], [[k.call("lock")], "hold: onto the lip"], [[k.call("fwd")], "over the lip"], [turn, "hold: slide. Tap: turn round"]]
		"push":
			o = [[[k.call("pop")], "let go at the top: air"], [[k.call("lock")], "hold it too: onto the lip"], [[k.call("fwd")], "over the lip"]]
		"air":
			o = [[[k.call("flip")], "flip, with a direction"], [[k.call("grab")], "grab, with a direction"], [turn, "spin"], [[k.call("lock")], "grind, manual, wall"]]
		"flip":
			o = [[[k.call("flip")], "let go: catch it"], [turn, "spin"], [[k.call("lock")], "grind, manual"]]
		"grab":
			o = [[[k.call("grab")], "let go before you land"], [turn, "spin"]]
		"grind":
			o = [[lr, "balance"], [[k.call("pop")], "hold, let go: pop off"], [[k.call("flip")], "flip off"]]
		"stall":
			o = [[[k.call("pop")], "back in"], [lr, "balance"]]
		"manual":
			o = [[fb, "balance"], [[k.call("pop")], "hold, let go: pop out"], [[k.call("lock")], "let go: down"]]
		"slide":
			o = [[turn, "let go: straight again"]]
		"wall":
			o = [[[k.call("pop")], "hold, let go: jump off"], [[k.call("flip")], "flip off"], [[k.call("lock")], "let go: down"]]
		"down":
			o = [[[k.call("pop")], Coach.again(session.sim)]]
	if _what == "ride":
		o.append([[k.call("mark")], "marker here"])
	o.append([[k.call("restart")], "back to the marker" if not marker.is_empty() and marker != from else "back to the start"])
	o.append([[k.call("hints")], "skip the lesson" if lesson else "hide this list"])
	return o


## How fast he is and how it was: [what, how much].
func extra() -> Array:
	if extra_a() <= 0.0:
		return []
	var o: Array = [["Speed", "%.1f m/s" % session.sim.speed()]]
	for k: Array in [["Pop", pop], ["Flip", flip], ["Spin", spin], ["Air", air], ["Landing", landed]]:
		if k[1] != "" and float(_said.get(k[0], 99.0)) < READ + GO:
			o.append(k)
	return o
