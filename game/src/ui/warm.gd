extends CanvasLayer
## Everything of the interface is drawn once behind the loading screen, so that no picture of a run has to wait for something that is seen
## for the first time: every page is opened, every piece of the display and of the replay's is filled,
## and then every sign is written in every size of type that has been asked for on the way (each size has pictures of its own of every
## sign, and the machine makes them when they are first used). It goes on by itself picture by picture, beside the world's (ArtDirector.warm).
## In a window of another size all signs are other pictures: they are made again, a little in every picture.
## tests/firsts_ui.gd counts what is left to be made from the title on: nothing.

const SIGNS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,:;!?'`\"“”’()[]{}/\\&%+-–=×…°‹›©*#@_<>|~^$äöüÄÖÜçéèëêíóôñįėųšåøß"
const JOINED := "fi fl ff ffi ffl fj tt ft"          # some are one sign
const FIGURES := "0123456789,.:×- Time"
const LARGE := 56                # type larger than this is figures, or the few words at the head of a page, which are written there
const STAY := 2                  # pictures for which a page stands
const BUDGET := 7.0              # ms of a picture for signs, behind the loading screen
const LITTLE := 2.5              # ... and while somebody plays
const SETTLED := 0.5             # s after a window has become another size

var over := false
var done := 0.0                  # 0..1
var made := {}                   # {[font, size, with a shade]: {sign: true}}: what has been written
var ms := 0.0
var pictures := 0
var own := 0.0                   # ms of them that went into this: pages drawn, signs written
var written := 0                 # kinds of type, each time they were

var _main: Node
var _cover: Piece
var _sheet := Control.new()
var _steps: Array[Callable] = []
var _k := 0
var _left := 0
var _todo: Array = []            # [font, size, with a shade, signs]
var _known := {}                 # {[font, size, with a shade]: the signs that are written in it}
var _n := 0
var _t0 := 0
var _drawn := 0
var _wait := -1.0


## What the pictures are made by: where one of these is another, the graphics card has everything to make anew.
static func stamp() -> String:
	return "%s %s, %s, %s" % [OS.get_name(), OS.get_version(), Engine.get_version_info().hash.left(9), RenderingServer.get_video_adapter_name()]


## Nothing has been made ready by what is here: it takes longer, and only this once.
static func is_first(settings: Dictionary) -> bool:
	return str(settings.get("ready", "")) != stamp()


func begin(m: Node) -> void:
	_main = m
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 20        # after the game has put everything where it should be
	_cover = Piece.new(func(ci: Control) -> void: Screens.boot(ci, ci.size, _main.screens.progress))
	_put(_cover)
	_sheet.modulate.a = 0.0      # (what is written is made all the same)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_write)
	_put(_sheet)
	_t0 = Time.get_ticks_msec()
	Ink.asked = {}
	_steps = _pages()
	_cover.put([0, _cover.size])
	get_tree().root.size_changed.connect(window_changed)
	RenderingServer.frame_pre_draw.connect(_before_drawing)


func _put(c: Control) -> void:
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Everything is behind it.
func covers() -> bool:
	return _cover != null and _cover.visible


## The title is there.
func lift() -> void:
	if _cover != null:
		_cover.queue_free()
		_cover = null


## Sizes of type that are still to be written.
func left() -> int:
	return _todo.size()


func told() -> String:
	var signs := 0
	for k: Array in made:
		signs += made[k].size()
	return "%d kinds of type, %d signs, %d pictures, %.0f ms with the world's, %.0f ms of them its own" % [made.size(), signs, pictures, ms, own]


func _process(dt: float) -> void:
	if over:
		_again(dt)
		return
	pictures += 1
	var t := Time.get_ticks_usec()
	_main.screens._quiet = 1.0   # (a key pressed while it loads is not one for these pages)
	if _left <= 0 and _k < _steps.size():
		_steps[_k].call()
		_k += 1
		_left = STAY
	_left -= 1
	_main.watch.visible = true   # (which the game puts away in every picture in which nothing is seen again)
	_main.practice.ring.visible = true
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_main.practice.ring.global_position = cam.global_position - cam.global_basis.z * 3.0
	_gather()
	_sheet.queue_redraw()
	done = maxf(done, 0.7 * float(_k) / _steps.size() + 0.3 * float(_known.size() - _todo.size()) / maxf(_known.size(), 1.0) * float(_k) / _steps.size())
	_cover.put([int(_main.screens.progress * 260.0), _cover.size])
	if _k >= _steps.size() and _left <= 0 and _todo.is_empty():
		_end()
	_drawn = Time.get_ticks_usec()
	own += (_drawn - t) / 1000.0


## From the end of what everybody does in a picture to its drawing: what is to be drawn is put together, and the signs are made.
func _before_drawing() -> void:
	if _drawn > 0:
		own += (Time.get_ticks_usec() - _drawn) / 1000.0
		_drawn = 0


# ---- the pages -------------------------------------------------------------------------------------

const LONG := "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind"
const SOME := [{"id": "a", "text": "Down the Balcony Sixteen and into Pit One", "done": true}, {"id": "b", "text": "Three spans of the River Parapet in one line", "done": false}]


func _pages() -> Array[Callable]:
	return [_title, _card, _card_whole, _card_leaf, _card_far, _card_whole_far, _pause, _result, _result_on_it, _settings, _keys, _credits, _kept, _place, _district]


func _title() -> void:
	_main.hud.sample(1)
	_main.watch.sample(true)
	_main.screens.open("title", _main.title_items())


func _card() -> void:
	_main.hud.sample(2)
	_main.screens.before_run = true
	_main.screens.open("howto")


func _card_whole() -> void:
	_main.screens.before_run = true
	_main.screens.open("howto")
	_main.screens.whole = true


func _card_leaf() -> void:
	_card_whole()
	_main.screens.leaf = 1


## ... and the same while the place is being made.
func _card_far() -> void:
	_main.screens.how_far = 0.5
	_card()


func _card_whole_far() -> void:
	_card_whole()


func _pause() -> void:
	_main.screens.how_far = -1.0
	_main.screens.about = {"name": "Terrace and Undercroft", "best": "Best line here 12,345", "goals": SOME, "more": SOME, "count": "12 of 60 goals"}
	var its: Array = _main.pause_items()
	# (as it is when there is something to lose)
	its[-1]["note"] = _main.NOT_KEPT
	_main.screens.open("pause", its)


func _result() -> void:
	_main.screens.replay = null
	_main.screens.result = {"new_gaps": ["Headwall Drop"], "total": 987654, "best_before": 123456, "lines": 6, "longest": 14, "mult": 9, "falls": 7, "lost": 45210,
		"best_line": {"value": 135792, "base": 24680, "mult": 11, "items": [{"name": LONG, "pts": 1834}, {"name": "Manual", "pts": 605}], "spots": [1, 2]},
		"gaps_total": 21, "gaps_found": 9, "spots_total": 169, "spots_found": 88, "best_spots": ["Gauge Rail", "Planter One"], "goals": SOME, "goals_got": 12, "goals_total": 53,
		"air": 2.4, "air_on": "Gate Pier"}
	_main.screens.open("result", [{"id": "run", "text": "Again"}, {"id": "title", "text": "Title"}])


## ... and the same as it stands on the line that goes round behind it.
func _result_on_it() -> void:
	_main.screens.open("result", [{"id": "run", "text": "Again", "value": "Head of the fish ladder"}, {"id": "watch", "text": "Watch the line", "keeps": true}, {"id": "title", "text": "Title"}])
	_main.screens.sheet = true
	_main.screens.frost.visible = false
	_main.screens.can_keep = true
	_main.screens.redraw_all()


func _settings() -> void:
	_main.screens.open("settings", _main.settings_items())


func _keys() -> void:
	_main.screens.open("keys")


func _credits() -> void:
	_main.screens.credits = _main.credit_lines()
	_main.screens.open("credits")


func _kept() -> void:
	_main.screens.said = "Once more, and it is gone for good."
	_main.screens.open("kept", [{"id": "kept a", "text": "35,267   3,206 × 11", "note": "11 tricks, 9 obstacles, from Headworks, 14 s"}])
	_main.screens.said = "Once more, and it is gone for good."


func _place() -> void:
	_main.screens.place.scores = _main.scores
	_main.screens.place.open("")
	_main.screens.open("place")


func _district() -> void:
	_main.screens.place.open(_fullest())
	_main.screens.place.inside = true
	_main.screens.place.redraw_all()


## The district with the most to list.
func _fullest() -> String:
	var a: Atlas = _main.session.atlas
	var id := ""
	var n := -1
	for z: Dictionary in a.zones:
		if z.groups.size() + z.gaps.size() > n:
			n = z.groups.size() + z.gaps.size()
			id = z.id
	return id


func _end() -> void:
	var s: Screens = _main.screens
	s.about = {}
	s.result = {}
	s.credits = []
	s.before_run = false
	s.can_keep = false
	s.kept = false
	s.last.clear()
	s.place.visible = false
	s.place.open("")
	s.open("boot")
	s.last.clear()
	s._quiet = 0.0
	_main.hud.sample(0)
	_main.watch.sample(false)
	_main.cut.still()
	_main.practice.ring.visible = false
	made = {}
	for k: Array in _known:
		made[k] = {}
		for c in String(_known[k]):
			made[k][c] = true
	for k: Array in (Ink.asked as Dictionary):
		if k[0] is Font:
			made[k].merge(Ink.asked[k])
	Ink.asked = null
	ms = Time.get_ticks_msec() - _t0
	done = 1.0
	over = true
	RenderingServer.frame_pre_draw.disconnect(_before_drawing)


# ---- the signs -------------------------------------------------------------------------------------

## What has been asked for since the last picture, and the sizes that a name too long for its room would be set in.
func _gather() -> void:
	var a: Dictionary = Ink.asked
	if a.size() == _n:
		return
	_n = a.size()
	for k: Array in a.keys():
		if k[0] is Font:
			_want(k)
			continue
		var sizes: Array = [k[2], k[3]] + Ink.SMALLER.filter(func(f: int) -> bool: return f < int(k[2]) and f > int(k[3]))
		for shade: bool in [false, true]:
			if sizes.any(func(f: int) -> bool: return a.has([k[1], f, shade])):
				for f: int in sizes:
					_want([k[1], f, shade])


func _want(k: Array) -> void:
	if _known.has(k):
		return
	_known[k] = _signs(k)
	_todo.append([k[0], k[1], k[2], _known[k]])


static func _signs(k: Array) -> String:
	if int(k[1]) <= LARGE:
		return SIGNS + JOINED
	return FIGURES if k[0] == Ink.tab else ""


func _write() -> void:
	var until := Time.get_ticks_usec() + int((BUDGET if not over else LITTLE) * 1000.0)
	while not _todo.is_empty() and Time.get_ticks_usec() < until:
		var k: Array = _todo.pop_front()
		written += 1
		if String(k[3]) == "":
			continue
		if k[2]:
			_sheet.draw_string_outline(k[0], Vector2(0, 100), k[3], HORIZONTAL_ALIGNMENT_LEFT, -1, k[1], Ink.rim(k[1]), Color.WHITE)
		_sheet.draw_string(k[0], Vector2(0, 100), k[3], HORIZONTAL_ALIGNMENT_LEFT, -1, k[1], Color.WHITE)


# ---- another window ----------------------------------------------------------------------------------

func window_changed() -> void:
	_wait = SETTLED


func _again(dt: float) -> void:
	if _wait >= 0.0:
		_wait -= dt
		if _wait < 0.0:
			_todo = []
			for k: Array in made:
				_todo.append([k[0], k[1], k[2], "".join(made[k].keys()) if _signs(k) == "" else _signs(k)])
	if not _todo.is_empty():
		_sheet.queue_redraw()
