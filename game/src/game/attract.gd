extends RefCounted
## What goes on behind the title: somebody skates the place, from tapes that are kept with the game (LIST), in turn, seen by the game's own
## camera but with him right of the middle, where no words are; and between two of them the place by itself. It is nobody's run: nothing is
## counted, learned, kept or felt, and it lies behind the music. Without tapes there is the place by itself.
##
## {"tapes": [{"file": "one.json", "from": 12.0, "to": 31.5}, ...]}: each a tape as main.save_tape() writes them, beside the list or with its
## whole path; from and to in seconds of it (to: where the line is done). What is before `from` is skated too, only not shown.

const LIST := "res://title/tapes.json"
const STILL := 7.0               # s of the place by itself between two
const LEAST := 1.0               # s: shorter than that is nothing to look at
const TURN := 0.34               # how far right of the middle he is, in halves of the picture
const BACK := -14.0              # dB: so far behind the music
const AHEAD := 12                # ticks in one picture of what is not shown
const TICK := 1.0 / 120.0
const LAST := 0.12               # s before its end, so that the picture has something to go over from

var list: Array = []             # [{at, tape, downs, from, to, file}]
var on := false                  # it goes on behind the title and its pages
var playing := -1                # which is seen; -1: the place by itself
var t := 0.0                     # s that what is seen has been seen

var _main: Node
var _next := 0
var _ready := false              # what is before the part that is shown has been skated
var _coming := false             # he stands there and is seen from the next picture on
var _left := {}                  # those that did not hold
var _fell := false


func setup(m: Node) -> void:
	_main = m
	m.session.happened.connect(_on_event)


## The tapes of a list that are there and can be read.
static func read(path: String) -> Array:
	var out: Array = []
	var had := {}
	if not FileAccess.file_exists(path):
		return out
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or not d.get("tapes") is Array:
		return out
	for e: Variant in d.tapes:
		if not e is Dictionary:
			continue
		var f := String(e.get("file", ""))
		if not f.is_absolute_path():
			f = path.get_base_dir().path_join(f)
		if not had.has(f):
			had[f] = _parsed(f)
		var one: Variant = had[f]
		if not one is Dictionary or not one.get("at") is Dictionary:
			continue
		var bytes := Marshalls.base64_to_raw(String(one.get("tape", "")))
		var whole := bytes.size() / 3 * TICK
		var from := maxf(0.0, float(e.get("from", 0.0)))
		var to := minf(whole, float(e.get("to", whole)))
		if to - from >= LEAST - 0.001:
			out.append({"at": one.at, "tape": bytes, "downs": one.get("downs"), "from": from, "to": to, "file": f})
	return out


static func _parsed(f: String) -> Variant:
	if not FileAccess.file_exists(f):
		return null
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(f)) == OK else null


## The title is there. (False: there is nobody to be shown.)
func begin() -> bool:
	_main.session.running = false
	_main.session.anim.visible = false
	on = not _usable().is_empty()
	_main.session.goals.off = on
	_main.session.cam.keeps_mid = false
	Options.to_sound(_main.settings, back())
	if not on:
		return false
	_next = _usable()[0]
	playing = -1
	# (the first is there at once; one that has something before it has to wait for that)
	t = STILL
	_ahead_of(_next)
	return true


## Whoever is there is not at the title any more.
func end() -> void:
	if not on:
		return
	on = false
	playing = -1
	Options.to_sound(_main.settings)
	var s: Session = _main.session
	s.cam.keeps_mid = false
	s.goals.off = false
	s.running = false
	s.begin(s.start_info.at, 1.0e9)
	s.running = false
	s.listening = false
	s.anim.visible = false


func _usable() -> Array:
	return range(list.size()).filter(func(i: int) -> bool: return not _left.has(i))


## dB: how far the skating is behind what it is otherwise.
func back() -> float:
	return BACK if on else 0.0


## It is made ready: he stands where it begins.
func _ahead_of(i: int) -> void:
	var s: Session = _main.session
	# (no end of two minutes, no horn: as in practice)
	s.begin(list[i].at, 1.0e9)
	s.play(list[i].tape, list[i].get("downs"))
	s.running = false
	s.listening = false
	s.anim.visible = false
	_ready = float(list[i].from) <= 0.0
	_coming = false
	_fell = false


## He is put where it begins: body and camera are there with the next picture, and then he is seen.
func _come() -> void:
	var s: Session = _main.session
	_coming = true
	s.film.cut()
	s.anim.teleport()
	# (he keeps his place beside the words: no looking past him)
	s.cam.keeps_mid = true
	s.cam.snap()
	s.since_cut = 0.0
	s.running = true


func _show() -> void:
	_coming = false
	playing = _next
	t = 0.0
	_main.session.anim.visible = true
	_look()


func _put_away() -> void:
	playing = -1
	t = 0.0
	var all := _usable()
	if all.is_empty():
		end()
		return
	var later: Array = all.filter(func(i: int) -> bool: return i > _next)
	_next = later[0] if not later.is_empty() else all[0]
	_ahead_of(_next)


## Once in every picture, after everybody has been put where he is.
func tick(dt: float) -> void:
	if not on:
		return
	t += dt
	var s: Session = _main.session
	if playing >= 0:
		var l: Dictionary = list[playing]
		if _fell:
			_left[playing] = true
			_put_away()
		elif s.ticks * TICK >= float(l.to) - LAST:
			_put_away()
		else:
			_look()
		return
	if not _ready:
		var until := int(float(list[_next].from) / TICK)
		for i in AHEAD:
			if s.ticks >= until:
				break
			s.step(TICK, false)
			_fell = _fell or s.sim.state == SkaterSim.S.BAIL
		_ready = s.ticks >= until
		if _fell:
			_left[_next] = true
			_put_away()
			return
	if _coming:
		_show()
	elif t >= STILL and _ready:
		_come()


## He is seen where the game's camera sees him, with the picture turned so that he is beside the words.
func _look() -> void:
	var c: Camera3D = _main.title_cam
	var of: Camera3D = _main.session.cam
	c.global_transform = of.global_transform
	c.fov = of.fov
	var r: Vector2 = c.get_viewport().get_visible_rect().size
	c.rotate_object_local(Vector3.UP, atan(TURN * tan(deg_to_rad(c.fov) * 0.5) * r.x / maxf(r.y, 1.0)))


func _on_event(e: Dictionary) -> void:
	if on and e.e == "bail":
		_fell = true
