class_name Screens
extends Control
## Every page that is not skating: loading, title, controls, pause, results, settings, keys, the place, sources. A page is drawn
## when something on it has changed, and not otherwise.

signal chosen(id: String)

const Recipes := preload("res://src/ui/recipes.gd")

## what, the action, what holding it does, what letting go does
## (what the four verbs do, for whoever writes about the game: tools/deliver/facts.gd; the page itself is TRICKS)
const ROWS := [
	["Pop", ["pop"], "crouch: the longer, the higher. Rolls up kerbs, gains speed on ramps", "jump"],
	["Flip", ["flip"], "in the air: the board turns under you", "catch it"],
	["Grab", ["grab"], "in the air: take hold of the board", "let go of it before you land"],
	["Lock", ["lock"], "as you jump beside an edge: you grind. On the flat: a manual. At a wall: you ride it", "a manual ends"],
	["Turn", ["turn_l", "turn_r"], "in the air: spin. With Pop: wind up for a 360. Rolling: slide; a tap turns you round", "straight again"],
]
const TRICKS := [
	# what, then words and keys in turn (a list of actions is a key or keys that are drawn; "or", "and" before them says how they go). In the order they are wanted in: grinding is
	# what Ryan looked for on Nov 28, and then what one does all the time
	["Grind", [["Beside an edge:", ["pop"], ", hold", ["lock"], "."], ["Which grind: hold a direction too, before you jump (Lipslide: coming down)."], ["On it, let go of the direction:", ["and", "left", "right"], "balance,", ["pop"], "jumps off."]]],
	["Push", [["Hold", ["or", "fwd", "push"], "."]]],
	["Stop", [["Hold", ["back"], "until he stands. He stays there."]]],
	["Jump", [["Hold", ["pop"], ", let go. Longer is higher."], ["Up a ramp, let go of it at the top: bigger air. Up a kerb, keep it held."]]],
	["Flip", [["In the air, hold", ["flip"], ". A direction picks which. Let go to catch it."]]],
	["Grab", [["In the air, hold", ["grab"], ". A direction picks which. Let go before you land."]]],
	["Manual", [["Hold", ["lock"], "as you land. Balance with", ["and", "fwd", "back"], "."]]],
	["Wallride", [["Ride at a wall on a slant, hold", ["lock"], ".", ["pop"], "jumps off."]]],
	["Lip trick", [["Push to a ramp; as you go up, hold", ["lock"], ".", ["pop"], "drops back in."]]],
	["Spin", [["In the air, hold", ["or", "turn_l", "turn_r"], "."], ["For a 360: hold", ["pop"], "and", ["or", "turn_l", "turn_r"], "together, let go of", ["pop"], ", keep the other."]]],
	["Turn round", [["Tap", ["or", "turn_l", "turn_r"], "as you roll: you go on backwards (fakie)."]]],
]
## The second leaf of it: what there is to do, by what is held when. A grind is drawn for both sides an edge can be on.
const RECIPE_PAGE := [
	["Flips", "In the air, hold the keys. Let go: he catches it."],
	["Grabs", "In the air, hold the keys. Let go before you land."],
	["Grinds", "Beside an edge: hold {pop} + {lock} + these, let go of {pop}"],
	["More", ""],
]
const MORE_TRICKS := [
	["Manual", ["As you land, hold", ["lock"]]],
	["Nose manual", ["As you land, hold", ["lock"], "and", ["fwd"]]],
	["Spin 180", ["In the air, hold", ["turn_l"], "(left) or", ["turn_r"], "(right)"]],
	["Spin 360", ["Hold", ["pop"], "and", ["or", "turn_l", "turn_r"], "together, let go of", ["pop"]]],
	["Turn round", ["As you roll, tap", ["or", "turn_l", "turn_r"]]],
	["Wallride", ["Ride at a wall on a slant, hold", ["lock"]]],
	["Lip trick", ["Push to a ramp; as you go up, hold", ["lock"]]],
	["Drop in", ["At the rim of a bowl: slow down, roll over it"]],
]
## ... and before the first run only this: [what, its keys, what the gamepad has instead, when]
const BRIEF := [
	["Push", ["fwd", "push"], "stick up", "hold it: faster"],
	["Steer", ["left", "right"], "stick", ""],
	["Pop", ["pop"], "", "hold, let go: a jump"],
	["Flip", ["flip"], "", "in the air: the board turns"],
	["Grab", ["grab"], "", "in the air: a hand on the board"],
	["Lock", ["lock"], "", "jump beside an edge, hold it: a grind"],
	["Turn", ["turn_l", "turn_r"], "", "in the air: a spin"],
]
const MORE := [
	["Steer", ["left", "right"], ""], ["Push harder", ["push"], ""], ["Brake", ["back"], "stick back"],
	["Balance a grind", ["left", "right"], ""], ["Balance a manual", ["fwd", "back"], ""], ["Ride over a lip", ["fwd"], "stick forward"],
	["Camera close or high", ["camera"], ""], ["Pause", ["pause"], ""], ["Start again", ["restart"], "", "hold "],
	["Practice: set a marker", ["mark"], ""], ["Practice: back to it", ["restart"], "", "tap "], ["Skip a lesson", ["hints"], ""],
	["Next song", ["song_next"], ""], ["Song before", ["song_prev"], ""],
]
const LATE := "Let go of Pop at the edge. Held on, he jumps by himself: half the points, and no obstacle."
const AIR_TOLD := 1.0            # metres over a lip from which the highest air of a run is told
const CLICK := 0.30              # s: a page that has just come takes no click before (the second half of a double click)
const GETTING := 520.0           # the line that fills while the place is being made
const ARROW := 2.5               # s that the arrow of the mouse stays when it is left alone
const FROST := {"pause": 0.66, "howto": 0.84, "result": 0.72, "place": 0.86, "settings": 0.80, "keys": 0.84, "kept": 0.80}

var page := "boot"
var items: Array = []:            # [{id, text, value, note, head, help}]
	set(v):
		items = v
		_ver += 1
var sel := 0
var t := 0.0
var progress := 0.0
var first := false               # nothing has been made ready on this Mac yet: the title comes before the place
var result := {}:
	set(v):
		result = v
		_ver += 1
var scores := {}
var credits: Array = []
var credits_scroll := 0.0
var settings := {}
var about := {}:                 # the pause: the district he is in: {name, best, goals, more, count}
	set(v):
		about = v
		_ver += 1
var before_run := false:         # the controls card stands before a run: the short one ...
	set(v):
		before_run = v
		_stand()
var how_far := -1.0              # ... and the place is still being made: how far it is, 0..1 (-1: it is there)
var whole := false:              # ... or, asked for, all of it
	set(v):
		whole = v
		_ver += 1
		_stand()
var leaf := 0:                   # the controls: 0 how to do it, 1 the tricks there are
	set(v):
		leaf = v
		_ver += 1
var can_keep := false:           # the line that goes round behind the result can be kept ...
	set(v):
		can_keep = v
		_ver += 1
var kept := false:               # ... and is
	set(v):
		kept = v
		_ver += 1
var waiting := false             # for a new key or button
var col := 0                     # keys page: 0 keyboard, 1 gamepad: whichever is in his hands
var said := ""                   # keys page: why a key cannot be had
var replay: Replay               # the best line, going round behind the page
var clear := false               # it stands on the picture itself: its words carry their own edge
var sheet := false               # ... or on a sheet at the left of it, as wide as SHEET: the rest of the picture is free
var keep := false                 # the next page opens with the cursor where it was left
var last := {}                    # page -> where the cursor was
var pad := false
var place: PlacePage
var watch: WatchView              # the line that is seen again, which takes the mouse itself
var hits: Array = []              # what can be pointed at: [where, which line (-1: none), what a click does: accept, cancel, -, +]
var frost: ColorRect
var _mat: ShaderMaterial
var _go: Piece
var _paper: Piece                 # everything else
var _quiet := 0.0                # a key that has just been taken is not a key for the page
var _ver := 0                    # goes up when something to show has changed
var _arrow := 0.0                # s that it is still seen
var _wrapped: Array = []
var _wrapped_for: Variant = null


func _ready() -> void:
	Ink.load_fonts()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	frost = ColorRect.new()
	frost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float lod = 3.4;
uniform vec4 tint : source_color = vec4(0.06, 0.053, 0.046, 0.74);
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, lod).rgb;
	COLOR = vec4(mix(c, tint.rgb, tint.a), 1.0);
}"
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	frost.material = _mat
	add_child(frost)
	_paper = Piece.new(_draw_page)
	add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	place = PlacePage.new()
	place.visible = false
	add_child(place)
	place.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	place.closed.connect(func(): chosen.emit("cancel"))
	_go = Piece.new(_draw_go)
	add_child(_go)
	_go.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open(p: String, list: Array = []) -> void:
	last[page] = sel
	page = p
	items = list
	sel = clampi(int(last.get(p, 0)), 0, maxi(0, list.size() - 1)) if keep else 0
	keep = false
	waiting = false
	whole = false
	leaf = 0
	said = ""
	t = 0.0
	visible = p != ""
	_stand()
	place.visible = p == "place"
	redraw_all()


## On the picture itself, or on a page over it.
func _stand() -> void:
	if frost == null:
		return
	clear = page == "title" or page == "howto" and before_run and not whole
	sheet = page == "result" and replay != null and replay.on
	frost.visible = page != "" and page != "boot" and page != "watch" and not clear and not sheet
	_mat.set_shader_parameter("tint", Color(0.06, 0.053, 0.046, FROST.get(page, 0.80)))


func redraw_all() -> void:
	if _paper != null:
		_paper.queue_redraw()
		_go.queue_redraw()
		place.redraw_all()


func tick(dt: float) -> void:
	if not visible:
		return
	t += dt
	pad = Controls.last_device_pad
	_quiet = maxf(0.0, _quiet - dt)
	_arrow = maxf(0.0, _arrow - dt)
	if page != "boot" and t > 0.12 and not waiting and _quiet <= 0.0:
		_keys(dt)
	if page == "place":
		place.pad = pad
		place.tick(dt)
	if page == "keys" and not waiting:
		col = int(pad)
	_paper.put(_now())
	var g := page == "howto" and before_run
	if g and how_far >= 0.0:
		_go.put(["far", int(how_far * GETTING), size, whole, first], 1.0)
	else:
		_go.put([pad, size, whole] if g else null, 0.84 + 0.16 * sin(t * 3.0) if clear else 0.65 + 0.35 * sin(t * 3.0))


## Everything a page shows: when it is the same it is not drawn again.
func _now() -> Array:
	var o: Array = [page, sel, size, pad, _ver]
	match page:
		"boot":
			o.append(int(progress * 260.0))
		"result":
			o.append_array([int(clampf((t - 0.1) / 0.7, 0.0, 1.0) * 45.0), sheet])
		"credits":
			o.append_array([int(credits_scroll), credits.size()])
		"kept":
			o.append(said)
		"keys":
			o.append_array([col, waiting, said, Bindings.changed])
		"howto":
			o.append_array([Bindings.changed, before_run, whole, leaf])
	return o


func _keys(dt: float) -> void:
	if page == "place":
		for k: Array in [["ui_u", "up"], ["ui_d", "down"], ["ui_l", "left"], ["ui_r", "right"], ["accept", "accept"], ["cancel", "cancel"], ["flip", "other"]]:
			if Input.is_action_just_pressed(k[0]):
				place.key(k[1])
				return
		return
	if page == "keys":
		_keys_keys()
		return
	var was := sel
	if Input.is_action_just_pressed("ui_u") and items.size() > 0:
		sel = posmod(sel - 1, items.size())
	if Input.is_action_just_pressed("ui_d") and items.size() > 0:
		sel = posmod(sel + 1, items.size())
	if sel != was:
		said = ""
	if items.size() > 0 and (Input.is_action_just_pressed("ui_l") or Input.is_action_just_pressed("ui_r")):
		chosen.emit("%s:%s" % [items[sel].id, "-" if Input.is_action_just_pressed("ui_l") else "+"])
	if page == "howto" and (whole or not before_run):
		if Input.is_action_just_pressed("ui_l") or Input.is_action_just_pressed("ui_r"):
			leaf = 1 if Input.is_action_just_pressed("ui_r") else 0
	if page == "credits":
		_scroll(Input.get_axis("ui_u", "ui_d") * 620.0 * dt)
	if Input.is_action_just_pressed("accept"):
		chosen.emit(items[sel].id if items.size() > 0 else "accept")
	elif Input.is_action_just_pressed("cancel"):
		chosen.emit("cancel")


func _scroll(by: float) -> void:
	credits_scroll = clampf(credits_scroll + by, 0.0, maxf(0.0, _credit_lines().size() * 36.0 - (size.y - 300.0)))


# ---- the mouse ---------------------------------------------------------------------------------------

## The arrow is seen: it has just been moved, on a page.
func arrow_seen() -> bool:
	return visible and not page in ["", "boot"] and _arrow > 0.0


func _hit(where: Rect2, i := -1, does := "accept") -> void:
	hits.append([where, i, does])


## A line of type of this size on this line of writing, as high as the lines are apart.
static func _line(x: float, y: float, w: float, sz: float, step: float) -> Rect2:
	return Rect2(x, y - 0.33 * sz - step * 0.5, w, step)


func _hit_at(p: Vector2) -> Array:
	for h: Array in hits:
		if (h[0] as Rect2).has_point(p):
			return h
	return []


## What it is over is what the cursor is on, a click is Enter, the other button is back, the wheel is up and down.
func _mouse(e: InputEventMouse) -> void:
	if not visible or page in ["", "boot"] or _quiet > 0.5:
		return
	var moved := e as InputEventMouseMotion
	var b := e as InputEventMouseButton
	if b != null or moved.relative.length_squared() > 0.0:
		_arrow = ARROW
	var now := t > CLICK and _quiet <= 0.0
	if b != null and b.pressed and now and b.button_index == MOUSE_BUTTON_RIGHT:
		if waiting:
			waiting = false
			_quiet = 0.05
		else:
			chosen.emit("cancel")
		return
	if waiting:
		return
	if page == "place":
		if t > 0.12 and (now or b == null):
			place.mouse(e)
		return
	if page == "watch":
		if now and watch != null and not watch.mouse(e) and b != null and b.pressed and b.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit("accept")
		return
	var h := _hit_at(e.position)
	if moved != null:
		if t > 0.12 and _quiet <= 0.0 and not h.is_empty() and int(h[1]) >= 0 and int(h[1]) != sel:
			sel = h[1]
			said = ""
		return
	if not b.pressed or not now:
		return
	match b.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			_wheel(-1)
		MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(1)
		MOUSE_BUTTON_LEFT:
			if not h.is_empty():
				_click(h)


func _click(h: Array) -> void:
	if int(h[1]) >= 0:
		sel = h[1]
		said = ""
	if page == "keys":
		_keys_accept()
	elif h[2] in ["-", "+"]:
		chosen.emit("%s:%s" % [items[sel].id, h[2]])
	elif h[2] == "leaf":
		leaf = 1 - leaf
	elif h[2] in ["cancel", "keep", "whole"]:
		chosen.emit(h[2])
	else:
		chosen.emit(items[sel].id if int(h[1]) >= 0 else "accept")


func _wheel(d: int) -> void:
	if page == "credits":
		_scroll(d * 72.0)
	elif page == "keys":
		sel = posmod(sel + d, _key_rows())
		said = ""
	elif not items.is_empty():
		sel = posmod(sel + d, items.size())


func _draw_page(ci: Control) -> void:
	var W := size.x
	var H := size.y
	hits.clear()
	match page:
		"boot":
			boot(ci, size, progress)
		"title":
			_title(ci, H)
		"howto":
			if before_run and not whole:
				_brief(ci, W, H)
			elif leaf == 1:
				_tricks(ci, W, H)
			else:
				_howto(ci, W, H)
		"pause":
			_pause(ci, W)
		"result":
			_result(ci, W, H)
		"settings":
			_settings(ci, W)
		"keys":
			_keys_page(ci, W, H)
		"credits":
			_credits(ci, H)
		"kept":
			_kept(ci, H)


## The picture while it loads.
static func boot(ci: Control, sz: Vector2, how_far: float) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, sz), Ink.DARK)
	Ink.lockup(ci, Vector2(122, sz.y - 160), 76.0)
	ci.draw_rect(Rect2(124, sz.y - 116, 520, 3), Color(Ink.CREAM, 0.18))
	ci.draw_rect(Rect2(124, sz.y - 116, 520 * clampf(how_far, 0.0, 1.0), 3), Ink.CREAM)


## Words of a page, or of one that stands on the picture itself. `less`: what is said more quietly.
func _say(ci: Control, words: String, at: Vector2, sz: int, font: Font, less := false, align := 0, shadow := 0.0) -> float:
	if clear:
		return Ink.on(ci, words, at, sz, Color(Ink.CREAM, 0.95 if less else 1.0), font if font != Ink.reg else Ink.cond, align)
	return Ink.put(ci, words, at, sz, Ink.SOFT if less else Ink.CREAM, font, align, shadow)


func _list(ci: Control, at: Vector2, size_ := 46, step := 64.0) -> void:
	for i in items.size():
		var on := i == sel
		var y := at.y + i * step
		if on:
			var bar := Rect2(at.x - 30, y - size_ * 0.62, 6, size_ * 0.66)
			if clear:
				ci.draw_rect(bar.grow(2.0), Ink.EDGE)
			ci.draw_rect(bar, Ink.CREAM)
		var w := Ink.on(ci, items[i].text, Vector2(at.x, y), size_, Color(Ink.CREAM, 1.0 if on else 0.90), Ink.cond) if clear else \
			Ink.put(ci, items[i].text, Vector2(at.x, y), size_, Ink.CREAM if on else Ink.DIM.lerp(Ink.SOFT, 0.5), Ink.cond, 0, 0.35)
		_hit(_line(at.x - 34.0, y, maxf(w + 50.0, 320.0) if items[i].has("value") else maxf(w + 68.0, 420.0), size_, step), i)
		if items[i].has("value"):
			# (what can be another one: with the marks that say so, where the cursor is)
			var v: String = items[i].value
			var x := at.x + w + 34.0
			var vw := Ink.width("‹  %s  ›" % v, 34, Ink.cond)
			_say(ci, "‹  %s  ›" % v if on else v, Vector2(x + (0.0 if on else Ink.width("‹  ", 34, Ink.cond)), y), 34, Ink.cond, not on, 0, 0.4)
			_hit(_line(x - 14.0, y, vw * 0.5 + 14.0, size_, step), i, "-")
			_hit(_line(x + vw * 0.5, y, vw * 0.5 + 14.0, size_, step), i, "+")
			w += 34.0 + vw
		if String(items[i].get("note", "")) != "":
			_say(ci, items[i].note, Vector2(at.x + w + 34, y), 30, Ink.reg, true, 0, 0.4)
		if items[i].has("keeps") and (can_keep or kept):
			# (one key keeps it, wherever the cursor is)
			var x := at.x + w + 40.0
			var kw := 0.0
			if not kept:
				kw = Ink.cap(ci, Bindings.name_of("flip" if pad else "mark", pad), Vector2(x, y - 1.0), 26, pad, clear) + 12.0
			kw += _say(ci, "kept" if kept else "keep it", Vector2(x + kw, y), 32, Ink.cond, true, 0, 0.4)
			if not kept:
				hits.push_front([_line(x - 10.0, y, kw + 24.0, size_, step), i, "keep"])


const TITLE_CAP := 100.0           # how high the capitals of the name are, at the most: on the title (it ends before the middle: he skates right of it) ...
const SMALL_CAP := 30.0            # ... and on the other pages, at the top right


## The left of the picture behind the name is a little darker, less and less to the middle: the logo has no edge of its own, and is to be seen on a cream wall and on sky.
const SHADE := 0.68
const SHADE_FILM := 0.44          # (the film of the splash is dark where the name stands)
static var shade := SHADE
const SHADE_FROM := 0.30          # of the picture's width: so far it is all there ...
const SHADE_TO := 0.76            # ... and here it has gone


static func shade_left(ci: CanvasItem, sz: Vector2) -> void:
	var a := Color(0.030, 0.025, 0.020, shade)
	var o := Color(a, 0.0)
	var x1 := sz.x * SHADE_FROM
	var x2 := sz.x * SHADE_TO
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(x1, 0), Vector2(x1, sz.y), Vector2(0, sz.y)]), PackedColorArray([a, a, a, a]))
	ci.draw_polygon(PackedVector2Array([Vector2(x1, 0), Vector2(x2, 0), Vector2(x2, sz.y), Vector2(x1, sz.y)]), PackedColorArray([a, o, o, a]))


func title_cap() -> float:
	return minf(TITLE_CAP, (size.x * 0.50 - 96.0) / (Ink.lockup(null, Vector2.ZERO, 100.0) / 100.0))


## Where the name begins on the title, with so many lines under it.
func lockup_at(n: int) -> Vector2:
	return Vector2(96.0, size.y - 92.0 - 57.0 * (n - 1) - 154.0)


## ... small, once on a page: its line ends at `x`.
func _named(ci: Control, x: float, y: float) -> void:
	Ink.lockup(ci, Vector2(x, y), SMALL_CAP, Ink.WARM, false, 2)


## The name, as a film has it: low at the left, on the picture itself; above the foot of it what there is to choose. He skates at the right.
func _title(ci: Control, H: float) -> void:
	var step := 57.0
	var top := H - 92.0 - step * (items.size() - 1)
	shade_left(ci, size)
	Ink.lockup(ci, lockup_at(items.size()), title_cap(), Ink.WARM, true)
	Ink.on(ci, "Morrow Weir Light & Water, 1926–1974", Vector2(98, top - 80.0), 32, Ink.CREAM, Ink.cond)
	_list(ci, Vector2(130, top), 44, step)
	var hints: Array = [[Bindings.name_of("lock", true) if pad else Bindings.name_of("help"), "controls"]]
	if items.size() > sel and items[sel].has("value"):
		hints.push_front(["left, right" if pad else "A D", "another start"])
	_hints(ci, hints, true)


# ---- controls ----------------------------------------------------------------------------------------

## Caps side by side; returns the width they take.
func _caps(ci: Control, at: Vector2, actions: Array, on_pad: bool, sz: int, before := "", instead := "", gap := 10.0) -> float:
	if on_pad and instead != "":
		return Ink.cap(ci, instead, at, sz, true, clear)
	var x := at.x
	var done: Array = []
	for a: String in actions:
		var n := before + Bindings.name_of(a, on_pad)
		if done.has(n):
			continue
		done.append(n)
		x += Ink.cap(ci, n, Vector2(x, at.y), sz, on_pad, clear) + gap
	return x - at.x - gap


## What somebody needs who has ten seconds, on the picture of the title itself: he who skates goes on at the right.
## What the words of the card stand on (white over red leaves and brick could not be read): dark enough, and soft at its edges.
const FIELD := 0.50
const FIELD_SOFT := 90.0


func field_rect() -> Rect2:
	return Rect2(56.0, size.y - 860.0, maxf(0.0, size.x * 0.53 - 56.0), 790.0)


## A dark field with soft edges round `r`.
func _field(ci: Control, r: Rect2, a: float, soft: float) -> void:
	var c := Color(Ink.DARK, a)
	var n := Color(Ink.DARK, 0.0)
	var o := r.grow(soft)
	ci.draw_rect(r, c)
	var i0 := r.position
	var i1 := r.end
	for q: Array in [[Vector2(i0.x, o.position.y), Vector2(i1.x, o.position.y), Vector2(i1.x, i0.y), Vector2(i0.x, i0.y)], [Vector2(i1.x, o.end.y), Vector2(i0.x, o.end.y), Vector2(i0.x, i1.y), Vector2(i1.x, i1.y)],
			[Vector2(o.position.x, i1.y), Vector2(o.position.x, i0.y), Vector2(i0.x, i0.y), Vector2(i0.x, i1.y)], [Vector2(o.end.x, i0.y), Vector2(o.end.x, i1.y), Vector2(i1.x, i1.y), Vector2(i1.x, i0.y)]]:
		ci.draw_polygon(PackedVector2Array(q), PackedColorArray([n, n, c, c]))
	for k in 4:
		var inner := Vector2(i0.x if k % 2 == 0 else i1.x, i0.y if k < 2 else i1.y)
		var out_ := Vector2(o.position.x if k % 2 == 0 else o.end.x, o.position.y if k < 2 else o.end.y)
		# (a quarter of a round, so that the corner is as soft as the sides)
		var last := Vector2(out_.x, inner.y)
		for s in 6:
			var u := PI * 0.5 * (s + 1) / 6.0
			var next := inner + Vector2((out_.x - inner.x) * cos(u), (out_.y - inner.y) * sin(u))
			ci.draw_polygon(PackedVector2Array([inner, last, next]), PackedColorArray([c, n, n]))
			last = next


func _brief(ci: Control, _W: float, H: float) -> void:
	_field(ci, field_rect(), FIELD, FIELD_SOFT)
	var x0 := 96.0
	_say(ci, "Hold it, then let go", Vector2(x0 - 4.0, H - 742.0), 92, Ink.bold)
	# (as wide as what is in them, whatever the keys are called)
	var sz := 34
	var wide := [0.0, 0.0]
	while true:
		wide = [0.0, 0.0]
		for r: Array in BRIEF:
			wide[0] = maxf(wide[0], _caps_width(r[1], false, sz, ""))
			wide[1] = maxf(wide[1], _caps_width(r[1], true, sz, r[2]))
		if sz <= 26 or wide[0] + wide[1] < 360.0:
			break
		sz -= 2
	var buttons: float = x0 + 136.0 + wide[0] + 28.0
	var what: float = buttons + wide[1] + 30.0
	var y := H - 640.0
	for r: Array in BRIEF:
		_say(ci, r[0], Vector2(x0, y), 46, Ink.bold)
		_caps(ci, Vector2(x0 + 136.0, y - 3.0), r[1], false, sz)
		_caps(ci, Vector2(buttons, y - 3.0), r[1], true, sz, "", r[2])
		_say(ci, r[3], Vector2(what, y - 1.0), 36, Ink.cond, true)
		y += 74.0
	_hit(Rect2(Vector2.ZERO, size), -1, "accept")
	_hints(ci, [[Bindings.name_of("lock" if pad else "help", pad), "all the controls"]], true)
	hits.push_front([Rect2(size.x - 420.0, H - 130.0, 420.0, 130.0), -1, "whole"])


func _caps_width(actions: Array, on_pad: bool, sz: int, instead: String) -> float:
	if on_pad and instead != "":
		return Ink.cap_width(instead, sz)
	var w := -10.0
	var done: Array = []
	for a: String in actions:
		var n := Bindings.name_of(a, on_pad)
		if not done.has(n):
			done.append(n)
			w += Ink.cap_width(n, sz) + 10.0
	return w


## A line of words with keys drawn in it (an array of actions is one or more keys): each piece after the other. Returns its width; `draw` false: only how wide it is.
func _flow(ci: Control, at: Vector2, words: Array, sz: int, draw := true) -> float:
	var x := at.x
	for w: Variant in words:
		if w is Array and pad and w in [["fwd"], ["back"]]:
			# (one way of the stick, and not the stick)
			x += 8.0
			x += Ink.stick_cap(ci if draw else null, _way(w), Vector2(x, at.y), int(sz * 0.84), clear) + 10.0
		elif w is Array:
			# (two keys of which one is enough, or which go together: "or", "and" before them)
			x += 8.0
			var done: Array = []
			var between := ""
			for action: String in w:
				if action in ["or", "and"]:
					between = action
					continue
				var n := Bindings.name_of(action, pad)
				if done.has(n):
					continue
				if not done.is_empty() and between != "":
					if draw:
						_say(ci, between, Vector2(x - 2.0, at.y), int(sz * 0.84), Ink.cond, true)
					x += Ink.width(between, int(sz * 0.84), Ink.cond) + 8.0
				done.append(n)
				var cw := Ink.cap_width(n, int(sz * 0.84)) + 8.0
				if draw:
					Ink.cap(ci, n, Vector2(x, at.y), int(sz * 0.84), pad, clear)
				x += cw
			x += 2.0
		else:
			var t := String(w)
			# (a comma, a colon or a full stop stands on the key it follows)
			if t.substr(0, 1) in [".", ",", ":"]:
				x -= 8.0
			if draw:
				_say(ci, t, Vector2(x, at.y), sz, Ink.cond, true)
			x += Ink.width(t, sz, Ink.cond) + 6.0
	return x - at.x


## The controls and the tricks: what each is for and which keys, one line each, the grind first and biggest; at the right what the stick picks.
func _howto(ci: Control, W: float, H: float) -> void:
	var M := 110.0
	var more := clampf(H - 1080.0, 0.0, 480.0)
	var top := more / 4.0
	var wide := W - M * 2.0 - 470.0              # for the lines; the rest is for what the stick picks
	_say(ci, "How to do it", Vector2(M, 132 + top), 66, Ink.bold)
	var y := 232.0 + top
	# (as large as the widest of them has room for)
	var sz := 36
	while sz > 24:
		var widest := 0.0
		for t: Array in TRICKS:
			for l: Array in t[1]:
				widest = maxf(widest, _flow(ci, Vector2.ZERO, l, sz, false))
		if widest <= wide - 214.0:
			break
		sz -= 2
	var gap := clampf((H - 66.0 - 150.0 - y - 2.0 * 60.0) / (TRICKS.size() + 2.2), 46.0, 70.0)
	for i in TRICKS.size():
		var t: Array = TRICKS[i]
		var big := i == 0
		var ns := 56 if big else 40
		_say(ci, t[0], Vector2(M, y + (10.0 if big else 0.0)), ns, Ink.bold)
		var ly := y + (6.0 if big else 0.0)
		for k in (t[1] as Array).size():
			# (the last line of the grind is what goes wrong first: a little smaller, so that it does not read as a step of it)
			var late := big and k == (t[1] as Array).size() - 1
			_flow(ci, Vector2(M + 214.0, ly + (k * 52.0 if not late else k * 52.0 - 6.0) if big else ly + k * 42.0), t[1][k], 30 if late else (maxi(sz, 30) if big else sz))
		y += (52.0 * ((t[1] as Array).size() - 1) - 6.0 if big else 42.0 * ((t[1] as Array).size() - 1)) + (gap + 22.0 if big else (gap + 6.0 if (t[1] as Array).size() > 1 else gap))
	# the rest of the keys, small
	y = maxf(y + 8.0, H - 112.0 - top * 0.4)
	for m: Array in [[["Steer", ["or", "left", "right"]], ["Pause", ["pause"]], ["Start again (hold)", ["restart"]], ["Camera", ["camera"]], ["Set a marker (practice)", ["mark"]], ["Skip a lesson", ["hints"]], ["Song", ["or", "song_prev", "song_next"]]]]:
		var x := M
		for r: Array in m:
			_say(ci, r[0], Vector2(x, y), 28, Ink.reg, true)
			x += Ink.width(r[0], 28, Ink.reg) + 2.0
			x += _flow(ci, Vector2(x, y), [r[1]], 30) + (14.0 if pad else 30.0)
	# which grind, for an edge on either side (top view: the board in the middle, the edge where it is)
	var cw := 466.0
	_edge_wheel(ci, Vector2(W - M - cw, 210.0 + top * 0.3), cw, -1)
	_edge_wheel(ci, Vector2(W - M - cw, 588.0 + top * 0.3 + minf(H - 1080.0, 200.0) * 0.2), cw, 1)
	_leaf_hint(ci, W, H)


## What turns the page, and what goes back.
func _leaf_hint(ci: Control, W: float, H: float) -> void:
	var M := 110.0
	var y := H - 22.0
	var t_ := "tricks you can do now" if leaf == 0 else "how to do it"
	var w := Ink.width(t_, 30, Ink.cond) + 60.0
	var x := W - M - w - 40.0
	Ink.cap(ci, Bindings.name_of("help") if not pad else ("→" if leaf == 0 else "←"), Vector2(x, y), 26, pad, clear)
	var cx := Ink.cap_width(Bindings.name_of("help") if not pad else "→", 26)
	_say(ci, t_, Vector2(x + cx + 12.0, y), 30, Ink.cond, false)
	hits.push_front([Rect2(x - 14.0, y - 44.0, w + 70.0, 60.0), -1, "leaf"])
	if not before_run:
		_back_hint(ci, Vector2(M, y), false)
	_hit(Rect2(Vector2.ZERO, size), -1, "accept" if before_run else "cancel")


## Which grind a direction gives with the edge on that side: three by three, as the stick is, the edge drawn at the side it is on.
func _edge_wheel(ci: Control, at: Vector2, w: float, side: int) -> void:
	var head := "Edge on your %s" % ("RIGHT" if side > 0 else "LEFT")
	_say(ci, head + ": with the jump", at + Vector2(w * 0.5, 0.0), 30, Ink.bold, false, 1)
	var cell := Vector2(w / 3.0, 92.0)
	var o := at + Vector2(0.0, 24.0)
	# (the edge, from above, where it is)
	var bar := o + Vector2(w + 8.0 if side > 0 else -48.0, 0.0)
	ci.draw_rect(Rect2(bar, Vector2(40.0, cell.y * 3.0)), Ink.CREAM)
	for i in 4:
		Ink.put(ci, "EDGE".substr(i, 1), bar + Vector2(20.0, 92.0 + i * 36.0), 30, Ink.PLATE, Ink.bold, 1, 0.0)
	for dy in 3:
		for dx in 3:
			# (its place in the square is the place of the stick: away from the edge to the left of an edge on the right)
			var col_ := dx - 1
			var row := dy - 1
			var type := ""
			for k: String in Recipes.GRINDS:
				if k == "feeble":
					continue
				var st := Recipes.stick(k, side)
				var sx := int(st.has("right")) - int(st.has("left"))
				var sy := int(st.has("back")) - int(st.has("fwd"))
				if sx == col_ and sy == row:
					type = k
			var c := o + Vector2(cell.x * dx, cell.y * dy)
			ci.draw_rect(Rect2(c + Vector2(3, 3), cell - Vector2(6, 6)), Color(Ink.CREAM, 0.07))
			if type == "":
				continue
			var name_: String = Recipes.NAMES[type]
			name_ = name_.substr(0, 1).to_upper() + name_.substr(1)
			_say(ci, name_, c + Vector2(cell.x * (0.5 if type != "5050" else 0.62), 70.0 if type != "5050" else 42.0), 26, Ink.reg, true, 1)
			if type == "5050":
				# the board itself, from above
				ci.draw_style_box(_board_box(), Rect2(c + Vector2(cell.x * 0.17 - 7.0, 12.0), Vector2(14.0, 40.0)))
				_say(ci, "you", c + Vector2(cell.x * 0.17, 78.0), 24, Ink.reg, true, 1)
				_say(ci, "no key" if not pad else "no stick", c + Vector2(cell.x * 0.62, 74.0), 24, Ink.reg, true, 1)
			else:
				var st := Recipes.stick(type, side)
				_combo(ci, Vector2(c.x + cell.x * 0.5 - _combo(null, Vector2.ZERO, st, 24) * 0.5, c.y + 38.0), st, 24)
	_say(ci, "On a rail a Smith is a Feeble", o + Vector2(w * 0.5, cell.y * 3.0 + 24.0), 24, Ink.reg, true, 1)


static func _way(actions: Array) -> Vector2:
	return Vector2(float(actions.has("right")) - float(actions.has("left")), float(actions.has("back")) - float(actions.has("fwd")))


## Keys that go together, "+" between them; returns the width (no canvas: only that).
func _combo(ci: CanvasItem, at: Vector2, actions: Array, sz: int) -> float:
	var x := at.x
	if pad:
		# (one stick: its directions are one arrow)
		var way := _way(actions)
		var keys_: Array = actions.filter(func(a): return not a in ["left", "right", "fwd", "back"])
		for a: String in keys_:
			var n := Bindings.name_of(a, pad)
			if x > at.x:
				x += Ink.width("+", sz, Ink.cond) + 7.0
			if ci != null:
				Ink.cap(ci, n, Vector2(x, at.y), sz, pad, clear)
			x += Ink.cap_width(n, sz) + 7.0
		if way != Vector2.ZERO:
			if x > at.x:
				if ci != null:
					_say(ci as Control, "+", Vector2(x, at.y), sz, Ink.cond, true)
				x += Ink.width("+", sz, Ink.cond) + 7.0
			x += Ink.stick_cap(ci, way, Vector2(x, at.y), sz, clear) + 7.0
		return x - at.x - 7.0
	for i in actions.size():
		if i > 0:
			if ci != null:
				_say(ci as Control, "+", Vector2(x, at.y), sz, Ink.cond, true)
			x += Ink.width("+", sz, Ink.cond) + 7.0
		var n := Bindings.name_of(actions[i], pad)
		if ci != null:
			Ink.cap(ci, n, Vector2(x, at.y), sz, pad, clear)
		x += Ink.cap_width(n, sz) + 7.0
	return x - at.x - 7.0


func _board_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Ink.CREAM
	sb.set_corner_radius_all(7)
	return sb


## The second leaf: a line for each trick, with the keys drawn.
func _tricks(ci: Control, W: float, H: float) -> void:
	var M := 110.0
	var top := clampf(H - 1080.0, 0.0, 480.0) / 4.0
	_say(ci, "Tricks you can do now", Vector2(M, 132.0 + top), 66, Ink.bold)
	_say(ci, "Flips and grabs: the direction in the air. Grinds: before the jump. Keys with + go together.", Vector2(M + Ink.width("Tricks you can do now", 66, Ink.bold) + 44.0, 130.0 + top), 26, Ink.reg, true)
	var y0 := 222.0 + top
	var row := 54.0 + clampf(H - 1080.0, 0.0, 200.0) / 14.0
	# flips and grabs
	var x := M
	var y := y0
	for g in 2:
		var page_: Array = RECIPE_PAGE[g]
		_say(ci, page_[0], Vector2(x, y), 40, Ink.bold)
		_say(ci, String(page_[1]).replace("keys", "buttons") if pad else page_[1], Vector2(x, y + 32.0), 25, Ink.reg, true)
		y += 50.0 + 26.0
		for t: Array in ([Recipes.FLIPS, Recipes.GRABS][g] as Array):
			_say(ci, t[0], Vector2(x, y), 32, Ink.cond)
			var keys: Array = (["flip"] if g == 0 else ["grab"]) + (t[1] as Array)
			_combo(ci, Vector2(x + 190.0, y), keys, 26)
			y += row
		y += 18.0
	# grinds
	x = M + 520.0
	y = y0
	_say(ci, "Grinds", Vector2(x, y), 40, Ink.bold)
	var line := String(RECIPE_PAGE[2][1]).replace("{pop}", Bindings.name_of("pop", pad)).replace("{lock}", Bindings.name_of("lock", pad))
	_say(ci, line, Vector2(x, y + 32.0), 25, Ink.reg, true)
	var lx := x + 250.0
	var rx := x + 430.0
	_say(ci, "edge on your", Vector2(lx, y + 62.0), 24, Ink.reg, true)
	_say(ci, "LEFT", Vector2(lx, y + 90.0), 28, Ink.bold)
	_say(ci, "edge on your", Vector2(rx, y + 62.0), 24, Ink.reg, true)
	_say(ci, "RIGHT", Vector2(rx, y + 90.0), 28, Ink.bold)
	y += 140.0
	for t: Array in Recipes.EDGE:
		_say(ci, t[0], Vector2(x, y), Ink.fit(t[0], 32, Ink.cond, lx - x - 24.0, 24), Ink.cond)
		for k in 2:
			var st := Recipes.stick(t[1], -1 if k == 0 else 1)
			if st.is_empty():
				_say(ci, "nothing", Vector2(lx if k == 0 else rx, y), 26, Ink.reg, true)
			else:
				_combo(ci, Vector2(lx if k == 0 else rx, y), st, 26)
		y += row
	_say(ci, "Left is backside, right is frontside (in switch the other way round)", Vector2(x, y + 8.0), 26, Ink.cond)
	# the rest
	x = M + 1130.0
	y = y0
	_say(ci, "More", Vector2(x, y), 40, Ink.bold)
	y += 60.0
	for t: Array in MORE_TRICKS:
		_say(ci, t[0], Vector2(x, y), 32, Ink.cond)
		_flow(ci, Vector2(x, y + 36.0), t[1], 29)
		y += row + 26.0
	_leaf_hint(ci, W, H)



func _draw_go(ci: Control) -> void:
	if how_far >= 0.0:
		# (what is waited for, where the key to go on stands otherwise: a line that fills)
		var words := "Getting ready, only the first time" if first else "Getting ready"
		var x := size.x * 0.5 - GETTING * 0.5 if whole else 98.0
		var y := size.y - 20.0 if whole else size.y - 78.0
		if whole:
			Ink.put(ci, words, Vector2(size.x * 0.5, y - 16.0), 30, Ink.CREAM, Ink.cond, 1, 0.0)
		else:
			Ink.on(ci, words, Vector2(96.0, y - 24.0), 40, Ink.CREAM, Ink.cond)
			ci.draw_rect(Rect2(x, y, GETTING, 4.0).grow(2.0), Ink.EDGE)
		ci.draw_rect(Rect2(x, y, GETTING, 4.0), Color(Ink.CREAM, 0.25))
		ci.draw_rect(Rect2(x, y, GETTING * clampf(how_far, 0.0, 1.0), 4.0), Ink.CREAM)
		return
	if not whole:
		Ink.on(ci, "Press %s to skate" % Bindings.page_key("accept", pad), Vector2(96.0, size.y - 92), 54, Ink.CREAM, Ink.cond)
		return
	Ink.put(ci, "Press %s to skate" % Bindings.page_key("accept", pad), Vector2(size.x * 0.5, size.y - 26), 34, Ink.CREAM, Ink.cond, 1, 0.0)


func _back_hint(ci: Control, at: Vector2, by_help := false) -> void:
	var x := 0.0
	if by_help and not pad:
		x = Ink.cap(ci, Bindings.name_of("help"), at, 24, pad) + 8.0
		Ink.put(ci, "or", at + Vector2(x, 0), 24, Ink.SOFT, Ink.reg, 0, 0.0)
		x += Ink.width("or", 24, Ink.reg) + 8.0
	x += Ink.cap(ci, Bindings.page_key("cancel", pad), at + Vector2(x, 0), 24, pad)
	Ink.put(ci, "back", at + Vector2(x + 12, 0), 28, Ink.SOFT, Ink.reg, 0, 0.0)


# ---- pause and results -------------------------------------------------------------------------------

func _goal(ci: Control, at: Vector2, g: Dictionary, w: float, sz := 31) -> void:
	if clear:
		ci.draw_rect(Rect2(at + Vector2(-2, -22), Vector2(24, 24)), Ink.PLATE)
	PlacePage.tick_box(ci, at + Vector2(0, -20), 20.0, g.done)
	_say(ci, g.text, at + Vector2(36, 0), Ink.fit(g.text, sz, Ink.cond, w - 36.0, 30 if clear else 24), Ink.cond, not g.done, 0, 0.35)


const GoalHow := preload("res://src/ui/goal_how.gd")
const HOW_STEP := 31.0


## A goal, and under it what to do for it; where the next one stands.
func _goal_told(ci: Control, at: Vector2, g: Dictionary, w: float, told: bool) -> float:
	_goal(ci, at, g, w)
	var how := "" if g.done or not told else how_to(String(g.id))
	if how == "":
		return at.y + 44.0
	Ink.put(ci, how, at + Vector2(36.0, HOW_STEP), Ink.fit(how, 28, Ink.cond, w - 36.0, 24), Ink.DIM.lerp(Ink.SOFT, 0.75), Ink.cond, 0, 0.35)
	return at.y + 44.0 + HOW_STEP


func how_to(id: String) -> String:
	for g: Dictionary in Goals.LIST:
		if g.id == id:
			return GoalHow.of(g, pad)
	return ""


func _pause(ci: Control, W: float) -> void:
	Ink.put(ci, "Paused", Vector2(120, 250), 92, Ink.CREAM, Ink.bold)
	_named(ci, W - 120.0, 130.0)
	_list(ci, Vector2(122, 350))
	if about.is_empty():
		return
	# what there is to do here
	var x := maxf(W * 0.54, 860.0)
	var w := W - x - 120.0
	Ink.put(ci, about.name, Vector2(x, 250), 52, Ink.CREAM, Ink.bold, 0, 0.35)
	var y := 296.0
	if String(about.get("best", "")) != "":
		Ink.put(ci, about.best, Vector2(x, y), 29, Ink.SOFT, Ink.reg, 0, 0.35)
	y = 352.0
	# (what to do for it under each that is not done, as many as there is room for: those of the district first)
	var gs: Array = about.get("goals", [])
	var more: Array = about.get("more", [])
	var all: float = y + 44.0 * (gs.size() + more.size()) + 66.0 * int(not more.is_empty()) + 34.0
	var room := int((size.y - 46.0 - all) / HOW_STEP)
	for g: Dictionary in gs:
		y = _goal_told(ci, Vector2(x, y), g, w, room > 0)
		room -= int(not g.done)
	if not more.is_empty():
		y += 22.0
		Ink.put(ci, "Anywhere", Vector2(x, y), 27, Ink.DIM.lerp(Ink.SOFT, 0.6), Ink.reg, 0, 0.35)
		y += 44.0
		for g: Dictionary in more:
			y = _goal_told(ci, Vector2(x, y), g, w, room > 0)
			room -= int(not g.done)
	Ink.put(ci, about.get("count", ""), Vector2(x, y + 22.0), 29, Ink.SOFT, Ink.reg, 0, 0.35)


## Where a run ends what it was stands on a sheet at the left, and the line goes round at the right of it: white words on a cream wall, on sky and
## on leaves could not be read (the fresh critic of round 2).
const SHEET := Color(0.050, 0.044, 0.038, 0.94)


func sheet_w() -> float:
	return minf(maxf(size.x * 0.44, 800.0), size.x * 0.5)


func _result(ci: Control, W: float, H: float) -> void:
	if sheet:
		ci.draw_rect(Rect2(0.0, 0.0, sheet_w(), H), SHEET)
	var M := 120.0 if not sheet else 96.0
	var r := result
	var total: int = r.get("total", 0)
	var lh := 54.0
	var top := H - lh * items.size() - 20.0
	# what there is room for between the number and the list
	var y := 132.0
	_say(ci, "Two minutes", Vector2(M, y), 38, Ink.cond, true)
	_named(ci, sheet_w() - 64.0 if sheet else W - 120.0, y - 4.0)
	var show := int(round(total * clampf((t - 0.1) / 0.7, 0.0, 1.0)))
	_say(ci, Ink.commas(show), Vector2(M - 6, y + 138), 160, Ink.tab)
	var b: int = r.get("best_before", 0)
	var note := ""
	if total > b and b > 0:
		note = "%s better than your best" % Ink.commas(total - b)
	elif b > 0:
		note = "best %s" % Ink.commas(b)
	_say(ci, note, Vector2(M, y + 194), 34, Ink.reg, true)
	var bl: Dictionary = r.get("best_line", {})
	var rows: Array = []
	if String(r.get("start", "")) != "":
		var sb := int(r.get("start_before", 0))
		rows.append(["From", r.start + ("" if sb == 0 else ("   the best from here" if total > sb else "   best from here %s" % Ink.commas(sb)))])
	if not bl.is_empty():
		rows.append(["Best line", "%s%s" % [Ink.commas(int(bl.value)), "   %s × %d" % [Ink.commas(int(bl.base)), int(bl.mult)] if int(bl.mult) > 1 else ""]])
	var lg := int(r.get("longest", 0))
	rows.append(["Longest line", ("none" if lg == 0 else ("1 trick" if lg == 1 else "%d tricks" % lg))])
	if float(r.get("air", 0.0)) >= AIR_TOLD:
		rows.append(["Highest air", "%.1f m%s" % [float(r.air), "   " + r.air_on if r.get("air_on", "") != "" else ""]])
	var fl := int(r.get("falls", 0))
	rows.append(["Falls", "none" if fl == 0 else "%d%s" % [fl, "   %s lost in falls and bumps" % Ink.commas(int(r.lost)) if int(r.get("lost", 0)) > 0 else ""]])
	if int(r.get("gaps_total", 0)) > 0 and int(r.get("gaps_found", 0)) > 0:
		rows.append(["Named jumps", gaps_told(r)])
		if gaps_gone(r) != "":
			rows.append(["", gaps_gone(r)])
	if int(r.get("spots_total", 0)) > 0:
		rows.append(["Obstacles", "%d of %d" % [int(r.get("spots_found", 0)), int(r.get("spots_total", 0))]])
	var gl: Array = r.get("goals", [])
	if int(r.get("goals_total", 0)) > 0:
		rows.append(["Goals", "%d of %d" % [int(r.get("goals_got", 0)), int(r.get("goals_total", 0))]])
	var y0 := y + 250.0
	if sheet:
		_result_said(ci, r, total, M, y0, top)
		rows = []
		gl = []
	var room := top - 40.0 - y0
	var step := clampf((room - gl.size() * 38.0 - 8.0) / maxf(rows.size(), 1.0), 33.0, 40.0)
	y = y0
	for k: Array in rows:
		_say(ci, k[0], Vector2(M, y), 30, Ink.reg, true)
		_say(ci, k[1], Vector2(M + 206, y), Ink.fit(k[1], 30, Ink.cond, W * 0.5 - M - 206.0), Ink.cond)
		y += step
	y += 10.0
	for g: Dictionary in gl:
		if y > top - 34.0:
			break
		_goal(ci, Vector2(M, y), g, W * 0.42, 30)
		y += 38.0
	_list(ci, Vector2(M + 30, top + lh * 0.62), 42, lh)
	# the best line of the run, trick by trick
	var x := W * 0.53
	if not sheet and not bl.is_empty():
		Ink.put(ci, "Best line", Vector2(x, 170), 40, Ink.SOFT, Ink.reg, 0, 0.0)
		var head := "%s" % Ink.commas(int(bl.value))
		var w := Ink.put(ci, head, Vector2(x - 2, 252), 84, Ink.CREAM, Ink.tab, 0, 0.0)
		if int(bl.mult) > 1:
			Ink.put(ci, "%s × %d obstacles" % [Ink.commas(int(bl.base)), int(bl.mult)], Vector2(x + w + 24, 250), 34, Ink.SOFT, Ink.reg, 0, 0.0)
		var its: Array = bl.items
		var yy := 304.0
		for l: String in PlacePage.lines_of(", ".join((r.get("best_spots", []) as Array).filter(func(n): return n != "")), 27, Ink.reg, W - x - M):
			Ink.put(ci, l, Vector2(x, yy), 27, Ink.SOFT, Ink.reg, 0, 0.0)
			yy += 34.0
		yy += 24.0
		var maxn := int((H - 72.0 - yy) / 40.0)
		for i in its.size():
			if i >= maxn and its.size() > maxn:
				Ink.put(ci, "and %d more" % (its.size() - i), Vector2(x, yy), 30, Ink.DIM, Ink.reg, 0, 0.0)
				break
			var it: Dictionary = its[i]
			var nw := Ink.put(ci, it.name, Vector2(x, yy), 32, Ink.CREAM, Ink.cond, 0, 0.0)
			Ink.put(ci, Ink.commas(int(it.pts)), Vector2(x + nw + 16, yy), 27, Ink.SOFT, Ink.reg, 0, 0.0)
			yy += 40.0


## On the sheet it is said in a few lines, as at the end of a film, not in a table.
func _result_said(ci: Control, r: Dictionary, total: int, x: float, y: float, top: float) -> void:
	var say: Array = []
	if String(r.get("start", "")) != "":
		var sb := int(r.get("start_before", 0))
		say.append("From %s%s" % [r.start, "" if sb == 0 else (", the best from here" if total > sb else ", best from here %s" % Ink.commas(sb))])
	var bl: Dictionary = r.get("best_line", {})
	if not bl.is_empty():
		say.append("Best line %s%s" % [Ink.commas(int(bl.value)), "   %s × %d" % [Ink.commas(int(bl.base)), int(bl.mult)] if int(bl.mult) > 1 else ""])
	var two: Array = []
	var lg := int(r.get("longest", 0))
	if lg > 1:
		two.append("Longest line %d tricks" % lg)
	if float(r.get("air", 0.0)) >= AIR_TOLD:
		two.append("Highest air %.1f m" % float(r.air))
	if not two.is_empty():
		say.append("   ".join(two))
	var fl := int(r.get("falls", 0))
	say.append("No fall" if fl == 0 else ("%s%s" % ["1 fall" if fl == 1 else "%d falls" % fl, ", %s lost in falls and bumps" % Ink.commas(int(r.lost)) if int(r.get("lost", 0)) > 0 else ""]))
	var found: Array = []
	# (what he has found none of, and nobody has told him of, is not said)
	for k: Array in [["spots", "obstacles"], ["gaps", "named jumps"]]:
		if int(r.get(k[0] + "_total", 0)) > 0 and (k[0] == "spots" or int(r.get("gaps_found", 0)) > 0):
			found.append("%d of %d %s" % [int(r.get(k[0] + "_found", 0)), int(r[k[0] + "_total"]), k[1]])
	if int(r.get("goals_total", 0)) > 0:
		found.append("%d of %d goals" % [int(r.get("goals_got", 0)), int(r.goals_total)])
	if not found.is_empty():
		say.append("   ".join(found))
	var fresh: Array = r.get("new_gaps", [])
	if not fresh.is_empty():
		say.append("New: " + fresh[0] + (" and %d more" % (fresh.size() - 1) if fresh.size() > 1 else ""))
	if gaps_gone(r) != "":
		say.append(gaps_gone(r))
	for i in say.size():
		_say(ci, say[i], Vector2(x, y), Ink.fit(say[i], 36, Ink.cond, sheet_w() - x - 40.0, 30), Ink.cond, i > 1)
		y += 44.0
	y += 8.0
	# what has been done, and what could be next
	var gl: Array = r.get("goals", [])
	for g: Dictionary in gl.slice(0, maxi(2, gl.filter(func(q: Dictionary) -> bool: return q.done).size())):
		if y > top - 34.0:
			break
		_goal(ci, Vector2(x, y), g, sheet_w() - x - 40.0, 34)
		y += 44.0


## How many gaps there are and have been found, and which are new ...
static func gaps_told(r: Dictionary) -> String:
	var fresh: Array = r.get("new_gaps", [])
	var s := "%d of %d" % [int(r.get("gaps_found", 0)), int(r.get("gaps_total", 0))]
	if fresh.size() > 0:
		s += "   new: " + fresh[0] + (" and %d more" % (fresh.size() - 1) if fresh.size() > 1 else "")
	return s


## ... and which were landed in this run and went with a line that was lost.
static func gaps_gone(r: Dictionary) -> String:
	var gone: Array = r.get("gaps_lost", [])
	if gone.is_empty():
		return ""
	return "%s went with a line you lost" % gone[0] if gone.size() == 1 else "%d more went with lines you lost" % gone.size()


# ---- settings ----------------------------------------------------------------------------------------

func _settings(ci: Control, W: float) -> void:
	Ink.put(ci, "Settings", Vector2(120, 138), 72, Ink.CREAM, Ink.bold, 0, 0.0)
	var heads := -1
	for it: Dictionary in items:
		heads += int(it.has("head"))
	# (twenty-four rows since the songs: a little closer than before; one more with Speed, Dec 2: 'Done' lay on the keys at the foot at 1080 high (t36))
	var step := clampf((size.y - 312.0 - 40.0 * heads) / (items.size() + 0.42 * heads), 28.5, 56.0)
	var fs := 37 if step >= 37.0 else 32
	var y := (200.0 if step >= 36.0 else 190.0) - step
	for i in items.size():
		var it: Dictionary = items[i]
		y += step
		if it.has("head"):
			if i > 0:
				y += 0.42 * step - 10.0
			Ink.put(ci, it.head, Vector2(122, y), 25, Ink.DIM.lerp(Ink.SOFT, 0.35), Ink.reg, 0, 0.0)
			ci.draw_rect(Rect2(122, y + 8.0, 640, 2), Color(Ink.CREAM, 0.12))
			y += 50.0 if step >= 36.0 else 41.0
		var on := i == sel
		if on:
			ci.draw_rect(Rect2(92, y - 23.0, 6, 25), Ink.CREAM)
		var c := Ink.CREAM if on else Ink.DIM.lerp(Ink.SOFT, 0.5)
		Ink.put(ci, it.text, Vector2(122, y), fs, c, Ink.cond, 0, 0.0)
		if it.has("value"):
			var v: String = "‹  %s  ›" % it.value if on else str(it.value)
			# (a song and who plays it is long)
			Ink.put(ci, v, Vector2(640, y), Ink.fit(v, fs, Ink.reg, 660.0, 26), c, Ink.reg, 1, 0.0)
			_hit(_line(460, y, 180, 37, step), i, "-")
			_hit(_line(640, y, 180, 37, step), i, "+")
		_hit(_line(88, y, 372.0, 37, step), i)
	# what the line under the cursor is
	if sel < items.size():
		var x := maxf(W * 0.52, 900.0)
		Ink.put(ci, items[sel].text, Vector2(x, 250), 44, Ink.CREAM, Ink.bold, 0, 0.0)
		var hy := 306.0
		for l: String in PlacePage.lines_of(items[sel].get("help", ""), 31, Ink.reg, minf(W - x - 120.0, 760.0)):
			Ink.put(ci, l, Vector2(x, hy), 31, Ink.SOFT, Ink.reg, 0, 0.0)
			hy += 40.0
	_hints(ci, [["D-pad" if pad else "W S", "up and down"], ["left, right" if pad else "A D", "change it"], [Bindings.page_key("cancel", pad), "back"]])


## What the keys do on a page, at its foot; `right`: at the right of it.
func _hints(ci: Control, list: Array, right := false) -> void:
	var x := 122.0
	var y := size.y - 40.0
	var sz := 30 if clear else 27
	var f: Font = Ink.cond if clear else Ink.reg
	if right:
		x = size.x - 96.0
		for k: Array in list:
			x -= Ink.cap_width(k[0], 24) + 12.0 + Ink.width(k[1], sz, f)
		x -= 34.0 * (list.size() - 1)
		y = size.y - 64.0
	for k: Array in list:
		if k[1] == "back":
			_hit(Rect2(x - 10.0, y - 36.0, 170.0, 56.0), -1, "cancel")
		x += Ink.cap(ci, k[0], Vector2(x, y), 24, pad, clear) + 12.0
		x += (Ink.on(ci, k[1], Vector2(x, y), sz, Ink.CREAM, f) if clear else Ink.put(ci, k[1], Vector2(x, y), sz, Ink.DIM.lerp(Ink.SOFT, 0.5), f, 0, 0.0)) + 34.0


func _key_rows() -> int:
	return Bindings.LIST.size() + 2


func _keys_keys() -> void:
	var n := _key_rows()
	if Input.is_action_just_pressed("ui_u"):
		sel = posmod(sel - 1, n)
		said = ""
	if Input.is_action_just_pressed("ui_d"):
		sel = posmod(sel + 1, n)
		said = ""
	if Input.is_action_just_pressed("accept"):
		_keys_accept()
	elif Input.is_action_just_pressed("cancel"):
		chosen.emit("cancel")


func _keys_accept() -> void:
	var n := _key_rows()
	if sel == n - 1:
		chosen.emit("cancel")
	elif sel == n - 2:
		Bindings.reset()
		chosen.emit("bound")
	else:
		var a: String = Bindings.LIST[sel][0]
		col = int(pad)
		if pad and not Bindings.pads.has(a):
			said = "The stick steers."
		else:
			waiting = true
			said = ""


## A new key or button, when one is waited for; and the mouse.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse(event)
		return
	if event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton):
		_arrow = 0.0
	if not waiting or page != "keys":
		return
	var p := Bindings.pressed(event)
	if p.is_empty():
		return
	get_viewport().set_input_as_handled()
	waiting = false
	_quiet = 0.05
	if p[0] == "key" and int(p[1]) == KEY_ESCAPE or p[0] == "pad" and String(p[1]) == "b%d" % JOY_BUTTON_START:
		return
	var a: String = Bindings.LIST[sel][0]
	if p[0] == "key":
		col = 0
		if not Bindings.set_key(a, p[1]):
			said = "%s cannot be moved." % Bindings.key_name(p[1])
			return
	else:
		col = 1
		if not Bindings.set_pad(a, p[1]):
			said = "That one cannot be moved."
			return
	chosen.emit("bound")


func _keys_page(ci: Control, W: float, H: float) -> void:
	Ink.put(ci, "Keys and buttons", Vector2(120, 138), 72, Ink.CREAM, Ink.bold, 0, 0.0)
	var xs := [122.0, 440.0, 640.0]
	for k: Array in [["keyboard", xs[1]], ["gamepad", xs[2]]]:
		Ink.put(ci, k[0], Vector2(k[1], 196), 25, Ink.DIM.lerp(Ink.SOFT, 0.35), Ink.reg, 0, 0.0)
	var step := clampf((H - 236.0 - 66.0) / _key_rows(), 42.0, 54.0)
	var y := 236.0
	for i in _key_rows():
		var on := i == sel
		var c := Ink.CREAM if on else Ink.DIM.lerp(Ink.SOFT, 0.5)
		if i >= Bindings.LIST.size() and i == Bindings.LIST.size():
			y += 10.0
		if on:
			ci.draw_rect(Rect2(92, y - 23.0, 6, 25), Ink.CREAM)
		_hit(_line(88, y, 740.0, 36, step), i)
		if i >= Bindings.LIST.size():
			Ink.put(ci, "As they were" if i == _key_rows() - 2 else "Done", Vector2(xs[0], y), 36, c, Ink.cond, 0, 0.0)
		else:
			var l: Array = Bindings.LIST[i]
			Ink.put(ci, l[1], Vector2(xs[0], y), 36, c, Ink.cond, 0, 0.0)
			for k in 2:
				var n := Bindings.name_of(l[0], k == 1)
				var wait: bool = waiting and on and (col == k)
				if k == 1 and not Bindings.pads.has(l[0]):
					Ink.put(ci, n, Vector2(xs[2], y), 28, Ink.DIM, Ink.reg, 0, 0.0)
				elif wait:
					Ink.put(ci, "press one", Vector2(xs[1 + k], y), 28, Ink.RUST.lerp(Ink.CREAM, 0.4), Ink.reg, 0, 0.0)
				else:
					var w := Ink.cap(ci, n, Vector2(xs[1 + k], y), 25, k == 1)
					if on and col == k:
						ci.draw_rect(Rect2(xs[1 + k], y + 12.0, w, 2), Ink.CREAM)
		y += step
	var x := maxf(W * 0.52, 900.0)
	var ok := Bindings.page_key("accept", pad)
	var stay := "the stick, the D-pad, %s and %s" % [ok, Bindings.page_key("cancel", pad)] if pad else "the arrows, Enter and Esc"
	var lines := ["Press the key or the button you want for it.", "%s leaves it as it is." % Bindings.name_of("pause", pad)] if waiting else ["Press %s, then the key or the button you want for it." % ok, "If something else is on it, the two change places.", "The pages always go by " + stay + "."]
	if said != "":
		lines = [said]
	elif not waiting and sel < Bindings.LIST.size() and Bindings.LIST[sel][0] == "pop":
		lines.append_array(["", "Let go at the edge. Held on, he jumps by himself:", "half the points, and no obstacle."])
	var hy := 250.0
	for l: String in lines:
		Ink.put(ci, l, Vector2(x, hy), 31, Ink.SOFT, Ink.reg, 0, 0.0)
		hy += 44.0


# ---- sources -----------------------------------------------------------------------------------------

## The list as it fits the page: [words, kind, how far in]; kind 2 is a heading, 1 a licence, 0 the rest.
func _credit_lines() -> Array:
	var k := [credits.size(), size.x]
	if _wrapped_for == k:
		return _wrapped
	_wrapped_for = k
	_wrapped = []
	var room := minf(size.x - 244.0, 1500.0)
	var src: Array = credits
	if src.is_empty():
		src = ["# The list is missing", "This copy of the game came without its list of sources (CREDITS.txt).", "SOURCES.md and LICENSES.txt, beside the game, have all of it."]
	for l: String in src:
		if l.begins_with("# "):
			_wrapped.append([l.substr(2), 2, 0.0])
			continue
		var s := l.strip_edges(true, true)
		if s == "":
			_wrapped.append(["", 0, 0.0])
			continue
		var deep := float(l.length() - l.strip_edges(true, false).length()) * 9.0
		var lic := deep == 0.0 and (s.begins_with("CC") or s.begins_with("Public "))
		for p: String in PlacePage.lines_of(s, 27, Ink.reg, room - deep):
			_wrapped.append([p, 1 if lic else 0, deep])
	return _wrapped


## The lines that were kept.
func _kept(ci: Control, H: float) -> void:
	Ink.put(ci, "Kept lines", Vector2(120, 138), 72, Ink.CREAM, Ink.bold, 0, 0.0)
	if items.is_empty():
		Ink.put(ci, "None is kept.", Vector2(122, 240), 36, Ink.SOFT, Ink.reg, 0, 0.0)
	# (as many as there is room for, round the one the cursor is on)
	var step := 58.0
	var room := maxi(1, int((H - 330.0) / step))
	var from := clampi(sel - room / 2, 0, maxi(0, items.size() - room))
	for k in mini(room, items.size() - from):
		var i := from + k
		var on := i == sel
		var y := 240.0 + k * step
		if on:
			ci.draw_rect(Rect2(92, y - 28.0, 6, 31), Ink.CREAM)
		var w := Ink.put(ci, items[i].text, Vector2(122, y), 42, Ink.CREAM if on else Ink.DIM.lerp(Ink.SOFT, 0.5), Ink.cond, 0, 0.0)
		Ink.put(ci, items[i].note, Vector2(122 + maxf(w + 34.0, 420.0), y), 30, Ink.SOFT, Ink.reg, 0, 0.0)
		_hit(_line(88.0, y, 1400.0, 42, step), i)
	if said != "":
		Ink.put(ci, said, Vector2(122, H - 110.0), 32, Ink.CREAM, Ink.cond, 0, 0.0)
	_hints(ci, [["D-pad" if pad else "W S", "up and down"], [Bindings.page_key("accept", pad), "watch it"], [Bindings.name_of("flip", true) if pad else Bindings.name_of("mark"), "let it go"], [Bindings.page_key("cancel", pad), "back"]])


func _credits(ci: Control, H: float) -> void:
	var list := _credit_lines()
	Ink.put(ci, "Sources", Vector2(120, 138), 72, Ink.CREAM, Ink.bold, 0, 0.0)
	_named(ci, size.x - 120.0, 130.0)
	var most := maxf(0.0, list.size() * 36.0 - (H - 300.0))
	var y := 220.0 - int(credits_scroll)
	for l: Array in list:
		if y > 186.0 and y < H - 84.0 and l[0] != "":
			var kind := int(l[1])
			Ink.put(ci, l[0], Vector2(122 + float(l[2]), y), 36 if kind == 2 else 27, Ink.CREAM if kind > 0 else Ink.SOFT, Ink.cond if kind > 0 else Ink.reg, 0, 0.0)
		y += 36.0
	# how far down it is
	if most > 0.0:
		var tr := Rect2(60, 190, 2, H - 290.0)
		ci.draw_rect(tr, Color(Ink.CREAM, 0.14))
		var part := clampf((H - 300.0) / (list.size() * 36.0), 0.05, 1.0)
		ci.draw_rect(Rect2(59, tr.position.y + (tr.size.y * (1.0 - part)) * clampf(credits_scroll / most, 0.0, 1.0), 4, tr.size.y * part), Color(Ink.CREAM, 0.8))
	_hints(ci, [["D-pad" if pad else "W S", "up and down"], [Bindings.page_key("cancel", pad), "back"]])
