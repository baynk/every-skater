class_name WatchView
extends Control
## Over a line that is seen again: what it was worth, its tricks as they come, where in it one is, and what the keys do. The keys show
## themselves for a moment and go; any key brings them back.

signal keep()

const STAY := 4.0                 # seconds the keys stay after the last one was pressed
const M := 64.0

var replay: Replay
var alone := false                # the page is gone: this is all there is
var can_keep := false             # it can be kept ...
var kept := false                 # ... and is
var idle := 0.0
var _hold := 0.0
var _pulled := false              # the mouse has hold of the line of time
var _dir := 0
var _pieces := {}
var _pad := false
var _bar: Array = []              # the line of time: how far, the head's edge, the head


func _ready() -> void:
	Ink.load_fonts()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p: Array in [["head", _draw_head], ["tricks", _draw_tricks], ["time", _draw_time], ["clock", _draw_clock], ["keys", _draw_keys]]:
		var c := Piece.new(p[1])
		c.name = p[0]
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_pieces[p[0]] = c
	for c: Color in [Ink.CREAM, Ink.EDGE, Ink.CREAM]:
		var r := ColorRect.new()
		r.color = c
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.visible = false
		add_child(r)
		_bar.append(r)
	resized.connect(redraw_all)


func redraw_all() -> void:
	for k: String in _pieces:
		(_pieces[k] as Piece).queue_redraw()


func wake() -> void:
	idle = 0.0


func hints_shown() -> float:
	return clampf((STAY + 0.5 - idle) / 0.5, 0.0, 1.0) if replay == null or not replay.paused else 1.0


## Everything it ever shows, behind the loading screen; and as it was.
func sample(on_: bool) -> void:
	var rp := replay
	visible = on_
	alone = on_
	rp.clip = {"kind": "line", "title": "The best line of the run", "line": {"value": 35267, "base": 3206, "mult": 11, "lost": false, "why": "", "items": [], "spots": []}} if on_ else {}
	rp.items = [{"name": "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind", "pts": 1834, "at": 0.0}, {"name": "Manual", "pts": 605, "at": 0.0}] if on_ else []
	rp.t1 = 12.5 * int(on_)
	for k: ColorRect in _bar:
		k.visible = on_
	for n: String in _pieces:
		_piece(n).key = null
		_piece(n).put({"head": [1, 1, 1, false, true], "tricks": [1], "time": [1], "clock": [3.25, 0, 0, false], "keys": [false, 2, true, true, false]}[n] if on_ else null)


## Its keys. Only when it is all there is.
func keys(dt: float) -> void:
	if replay == null or not replay.on:
		return
	idle += dt
	for a: String in ["accept", "ui_l", "ui_r", "ui_u", "ui_d", "camera", "restart", "turn_l", "turn_r"]:
		if Input.is_action_pressed(a):
			idle = 0.0
	if Input.is_action_just_pressed("ui_d"):
		replay.set_speed(replay.speed + 1)
	if Input.is_action_just_pressed("ui_u"):
		replay.set_speed(replay.speed - 1)
	if Input.is_action_just_pressed("camera"):
		replay.next_camera()
	if Input.is_action_just_pressed("restart"):
		replay.restart()
	if can_keep and not kept and Input.is_action_just_pressed("flip" if Controls.last_device_pad else "mark"):
		idle = 0.0
		keep.emit()
	var dir := int(Input.is_action_pressed("ui_r")) - int(Input.is_action_pressed("ui_l"))
	# (while it runs, it does not run by itself under somebody's hand)
	replay.by_hand = dir != 0 and not replay.paused
	if dir != 0:
		if dir != _dir:
			_hold = 0.0
			if replay.paused:
				replay.step(dir)
		_hold += dt
		# a tap is a picture, held is through it; while it runs, through it at once
		if _hold > 0.30 or not replay.paused and _hold > 0.0:
			replay.scrub(dir, _hold)
	_dir = dir
	var turn := Input.get_axis("turn_l", "turn_r")
	if replay.camera == 2 and absf(turn) > 0.1:
		replay.orbit += turn * 1.8 * dt


## On the line of time the button takes it to where the mouse is. False where that is nothing to it.
func mouse(e: InputEventMouse) -> bool:
	if replay == null or not replay.on or not alone:
		return false
	idle = 0.0
	var r := _time_rect().grow_individual(12.0, 26.0, 12.0, 26.0)
	var b := e as InputEventMouseButton
	if b != null and b.button_index == MOUSE_BUTTON_LEFT:
		_pulled = b.pressed and r.has_point(e.position)
	if not _pulled or e is InputEventMouseMotion and not (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_pulled = _pulled and b != null
		return false
	var line := _time_rect()
	replay.paused = true
	replay.seek(lerpf(replay.t0, replay.t1, clampf((e.position.x - line.position.x) / maxf(line.size.x, 1.0), 0.0, 1.0)))
	return true


func tick() -> void:
	var on := replay != null and replay.on
	visible = on
	if not on or not _has():
		return
	if _pad != Controls.last_device_pad:
		_pad = Controls.last_device_pad
		redraw_all()
	var c := replay.clip
	var down: bool = c.kind == "lost" and replay.now >= float(c.line.end) - 0.02
	# (where a run ends it stands on the sheet)
	_piece("head").put([c.kind, c.title, int(c.line.get("value", 0)), down, alone] if alone else null)
	var d := replay.done()
	_piece("tricks").put([d.size(), replay.items.size(), c.kind, down])
	var h := hints_shown() if alone else 0.0
	var b := h if alone else 0.0
	_piece("time").put([c.t0, c.t1, replay.items.size()] if alone else null, b)
	_piece("clock").put([snappedf(replay.now - replay.t0, 0.1 if not replay.paused else 0.01), replay.speed, replay.camera, replay.paused] if alone else null, b)
	_piece("keys").put([_pad, replay.camera, replay.paused, can_keep, kept] if alone else null, h)
	var r := _time_rect()
	var u := clampf((replay.now - replay.t0) / maxf(replay.t1 - replay.t0, 0.01), 0.0, 1.0)
	for k: ColorRect in _bar:
		k.visible = alone and b > 0.004
		k.modulate.a = b
	_bar[0].position = r.position
	_bar[0].size = Vector2(r.size.x * u, r.size.y)
	_bar[1].position = Vector2(r.position.x + r.size.x * u - 4.0, r.position.y - 10.0)
	_bar[1].size = Vector2(8, r.size.y + 20.0)
	_bar[2].position = Vector2(r.position.x + r.size.x * u - 2.0, r.position.y - 8.0)
	_bar[2].size = Vector2(4, r.size.y + 16.0)


func _piece(n: String) -> Piece:
	return _pieces[n]


func _time_rect() -> Rect2:
	return Rect2(M, size.y - 118.0, maxf(0.0, size.x - M * 2.0), 4.0)


## There is something to be drawn. (A piece can be asked for again in the very picture in which the clip is given up: with another device, in a
## window of another size, as the next run begins.)
func _has() -> bool:
	return replay != null and not replay.clip.is_empty()


## What it is and what it was worth.
func _draw_head(ci: Control) -> void:
	if not _has():
		return
	var c := replay.clip
	var l: Dictionary = c.line
	var k: Array = (ci as Piece).key
	var W := size.x
	var x := W - M
	Ink.on(ci, c.title, Vector2(x, 88), 40, Ink.CREAM, Ink.cond, 2)
	if l.is_empty():
		return
	var lost: bool = l.lost
	var col := Ink.CREAM if not lost else Ink.RUST.lerp(Ink.CREAM, 0.45)
	var tx := Ink.commas(int(l.value))
	var w := Ink.on(ci, tx, Vector2(x + 3, 176), 100, col, Ink.tab, 2)
	if lost:
		if bool(k[3]):
			ci.draw_rect(Rect2(x - w - 6, 134, w + 16, 9), Ink.EDGE)
			ci.draw_rect(Rect2(x - w - 4, 136, w + 12, 5), Ink.RUST)
		Ink.on(ci, String(l.why) if bool(k[3]) else counted(l.items.size(), l.spots.size()), Vector2(x, 226), 38, Ink.CREAM, Ink.cond, 2)
	elif int(l.mult) > 1:
		Ink.on(ci, "%s × %d" % [Ink.commas(int(l.base)), int(l.mult)], Vector2(x, 226), 38, Ink.CREAM, Ink.cond, 2)


## "1 trick, 4 obstacles"; of what there is none, nothing is said.
static func counted(tricks: int, places: int) -> String:
	var out: PackedStringArray = []
	if tricks > 0:
		out.append("1 trick" if tricks == 1 else "%d tricks" % tricks)
	if places > 0:
		out.append("1 obstacle" if places == 1 else "%d obstacles" % places)
	return ", ".join(out)


func _draw_tricks(ci: Control) -> void:
	if not _has():
		return
	var d := replay.done()
	if d.is_empty():
		return
	var W := size.x
	var H := size.y
	var x := W - M
	var y := H - 176.0
	if not alone:
		y = H - 72.0
	# (the one that is being done, large; where it is all there is, those before it too)
	for k in mini(3 if alone else 1, d.size()):
		var it: Dictionary = d[d.size() - 1 - k]
		var sz := 50 if k == 0 else 38
		var w := Ink.on(ci, Ink.commas(int(it.pts)), Vector2(x, y), 44 if k == 0 else 34, Ink.CREAM, Ink.tab, 2)
		Ink.on(ci, it.name, Vector2(x - w - 20.0, y), Ink.fit(it.name, sz, Ink.bold if k == 0 else Ink.cond, W * 0.5 - w, 34), Ink.CREAM, Ink.bold if k == 0 else Ink.cond, 2)
		y -= 62.0 if k == 0 else 50.0


func _draw_time(ci: Control) -> void:
	if not _has():
		return
	var r := _time_rect()
	ci.draw_rect(r.grow(2.0), Ink.PLATE)
	ci.draw_rect(r, Ink.quiet(Color(Ink.CREAM, 0.30)))
	# a mark for every trick
	for it: Dictionary in replay.items:
		var x := r.position.x + r.size.x * clampf((float(it.at) - replay.t0) / maxf(replay.t1 - replay.t0, 0.01), 0.0, 1.0)
		ci.draw_rect(Rect2(x - 3.0, r.position.y - 14.0, 6, 14), Ink.PLATE)
		ci.draw_rect(Rect2(x - 1.0, r.position.y - 12.0, 2, 12), Ink.CREAM)


func _draw_clock(ci: Control) -> void:
	if not _has():
		return
	var k: Array = (ci as Piece).key
	var r := _time_rect()
	var s := "%.1f s of %.1f" % [float(k[0]), replay.t1 - replay.t0] if not replay.paused else "%.2f s of %.1f" % [float(k[0]), replay.t1 - replay.t0]
	var w := Ink.on(ci, s, Vector2(r.position.x, r.position.y - 26.0), 30, Ink.CREAM, Ink.tab)
	var note := replay.speed_name()
	if replay.paused:
		note = "stopped" if note == "" else "stopped, " + note
	if note != "":
		Ink.on(ci, note, Vector2(r.position.x + w + 24.0, r.position.y - 26.0), 30, Ink.CREAM, Ink.cond)


func _draw_keys(ci: Control) -> void:
	if not _has():
		return
	var k: Array = (ci as Piece).key
	var pad: bool = k[0]
	var list: Array = [
		[[Bindings.page_key("accept", true)] if pad else ["Space"], "go on" if k[2] else "stop"],
		[["left", "right"] if pad else ["A", "D"], "step; hold: run" if k[2] else "back, forward"],
		[["down", "up"] if pad else ["S", "W"], "slower, faster"],
		[[Bindings.name_of("restart", pad)], "from the top"],
		[[Bindings.name_of("camera", pad)], "camera: " + replay.camera_name().to_lower()],
	]
	if int(k[1]) == 2:
		list.append([[Bindings.name_of("turn_l", pad), Bindings.name_of("turn_r", pad)], "round him"])
	if k.size() > 3 and k[3]:
		list.append([[Bindings.name_of("flip", true) if pad else Bindings.name_of("mark")], "kept" if k[4] else "keep it"])
	list.append([[Bindings.page_key("cancel", pad)], "back"])
	# (as far apart as there is room for)
	var wide := 0.0
	for e: Array in list:
		wide += 8.0 + Ink.width(e[1], 30, Ink.cond)
		for c: String in e[0]:
			wide += Ink.cap_width(c, 27) + 6.0
	var apart := clampf((size.x - M * 2.0 - wide) / maxf(list.size() - 1, 1.0), 14.0, 34.0)
	var x := M
	var y := size.y - 56.0
	for e: Array in list:
		for c: String in e[0]:
			x += Ink.cap(ci, c, Vector2(x, y), 27, pad, true) + 6.0
		x += 8.0
		x += Ink.on(ci, e[1], Vector2(x, y), 30, Ink.CREAM, Ink.cond) + apart
