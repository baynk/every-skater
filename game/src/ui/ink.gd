class_name Ink
extends RefCounted
## Type and colour in one place. DIN engineering lettering, off-white and iron red, nothing else.

const CREAM := Color(0.945, 0.925, 0.875)
const SOFT := Color(0.80, 0.775, 0.72)
const DIM := Color(0.60, 0.575, 0.53)
const RUST := Color(0.80, 0.33, 0.20)
const DARK := Color(0.070, 0.062, 0.054)

## What is written on the picture has nothing behind it but an edge of its own, tight and dark, and a small shadow under that. Nothing on it
## is smaller than SMALL or thinner than `cond`: round small thin letters an edge closes what is open in them (1280x720, a bright sky).
const EDGE := Color(0.045, 0.039, 0.033, 0.98)
const SHADOW := 0.28             # how dark the shadow is ...
const UNDER := 1.5               # ... and how far under it
const SMALL := 30
const THIN := 1.4                # pixels of the window that an edge is wide at the least: a thinner one is nowhere whole
## A key on the picture, and a line that says how much is left of something: what they lie on, as small as they are.
const PLATE := Color(0.045, 0.039, 0.033, 0.85)

## What type is set in when it is too long for its room.
const SMALLER := [46, 42, 38, 36, 34, 32, 30, 28, 26, 24]
## Figures that grow are set in this size and drawn smaller.
const LARGE := 160

## The logo of Every: its picture (tools/ui/logo.gd from design/every/every-logo.svg), white with its own shape; in the points of the original: how wide and high it is, where its line of writing is, how high its capitals are.
## It is never stretched, has no edge and no shadow, and is white, black or this warm white.
const LOGO := "res://src/ui/every.res"
const LOGO_WIDE := 1000.0
const LOGO_HIGH := 278.28
const LOGO_LINE := 221.06
const LOGO_CAP := 192.75
const WARM := Color(1.0, 0.99608, 0.98431)
const CAPS := 0.6904             # how high a capital of `bold` is, of its size
const APART := 0.42              # ... and so much of it is between the two words

static var lock_as := 1          # how the other word is set (tools/ui/name_look.py looks at others): 0 bold with an edge, 1 the medium weight, bare, 2 both words in the game's own type, 3 the medium weight with an edge
static var logo: Texture2D
static var cond: FontFile
static var bold: FontFile
static var reg: FontFile
static var text: FontFile
static var tab: FontVariation         # bold condensed with figures of equal width
static var px := 1.0                  # pixels of the window to one of 1080
static var spy: Variant = null         # tests: an array that gets [words, where in the picture, how much of them is there, size, colour, what lies round them, font] of everything written
static var asked: Variant = null       # what type is written in: a dictionary that gets [font, size, with a shade]: {sign: true} of everything written


static func load_fonts() -> void:
	if cond != null:
		return
	logo = load(LOGO) if ResourceLoader.exists(LOGO) else null
	cond = load("res://fonts/DINishCondensed-Medium.ttf")
	bold = load("res://fonts/DINishCondensed-Bold.ttf")
	reg = load("res://fonts/DINishCondensed-Regular.ttf")
	text = load("res://fonts/DINish-Regular.ttf")
	tab = FontVariation.new()
	tab.base_font = bold
	tab.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}


## What the game is called, word by word (the program's own name: project.godot).
static func game_name() -> Array:
	return Array(String(ProjectSettings.get_setting("application/config/name", "")).to_upper().split(" ", false))


## The name: the logo's own word, and the other one in the game's type, as high as its capitals; `at`: where it begins, on its line; `cap`: how high. Returns how wide it is.
static func lockup(ci: CanvasItem, at: Vector2, cap: float, col := WARM, on_picture := false, align := 0) -> float:
	var n := game_name()
	var k := cap / LOGO_CAP
	var size := maxi(1, int(round(cap / CAPS)))
	var word: String = n[1] if n.size() > 1 else ""
	var f: Font = bold if lock_as == 0 else cond
	if lock_as == 2:
		var t := " ".join(n)
		var tw := width(t, size, bold)
		if ci != null:
			(on if on_picture else put).call(ci, t, Vector2(at.x - tw * 0.5 * align, at.y), size, CREAM, bold)
		return tw
	var w := LOGO_WIDE * k + (cap * APART + width(word, size, f) if word != "" else 0.0)
	if ci == null:
		return w
	var x := at.x - w * 0.5 * align
	var r := Rect2(x, at.y - LOGO_LINE * k, LOGO_WIDE * k, LOGO_HIGH * k)
	if logo != null:
		# (it is much larger than it is drawn: without its smaller pictures its thin lines would be broken)
		if ci.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ci.draw_texture_rect(logo, r, false, col)
	if spy != null:
		(spy as Array).append([n[0] if not n.is_empty() else "", ci.get_global_transform() * r, _there(ci, col.a), size, col, EDGE, null])
	if word != "":
		if on_picture and lock_as in [0, 3]:
			on(ci, word, Vector2(x + LOGO_WIDE * k + cap * APART, at.y), size, col, f)
		else:
			put(ci, word, Vector2(x + LOGO_WIDE * k + cap * APART, at.y), size, col, f, 0, 0.0)
	return w


static func _there(ci: CanvasItem, a: float) -> float:
	var n: Node = ci
	while n is CanvasItem:
		if not (n as CanvasItem).visible:
			a = 0.0
		a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a


static func width(s: String, size: int, font: Font) -> float:
	# (no type of no size: a picture may be so small)
	if size <= 0:
		return 0.0
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


enum { BARE, SHADED, EDGED }


## On a page. align: 0 left, 1 centre, 2 right of `at` (baseline). `by`: so many times as large, for what grows and shrinks: every size of
## type has pictures of its own of every sign, which are made when it is first used.
static func put(ci: CanvasItem, s: String, at: Vector2, size: int, col: Color, font: Font = null, align := 0, shadow := 0.55, by := 1.0) -> float:
	return _put(ci, s, at, size, col, font, align, by, SHADED if shadow > 0.0 else BARE, shadow * col.a, null)


## On the picture itself. The letters are all there, whatever the colour says: less of it is a darker letter, for what is said more quietly.
static func on(ci: CanvasItem, s: String, at: Vector2, size: int, col: Color, font: Font = null, align := 0, by := 1.0) -> float:
	return _put(ci, s, at, size, quiet(col), font, align, by, EDGED, SHADOW, EDGE)


## A colour that is all there and looks as it would on an edge that is seen through it.
static func quiet(col: Color) -> Color:
	return Color(EDGE, 1.0).lerp(Color(col, 1.0), col.a)


static func _put(ci: CanvasItem, s: String, at: Vector2, size: int, col: Color, font: Font, align: int, by: float, how: int, shadow: float, under: Variant) -> float:
	var f: Font = font if font != null else cond
	var w := width(s, size, f) * by
	var p := at
	if align == 1:
		p.x -= w * 0.5
	elif align == 2:
		p.x -= w
	p = p.round()
	if spy != null and s != "":
		_note(ci, s, p, w, int(round(size * by)), col, f, under)
	if asked != null and s != "":
		_ask(s, size, f, how != BARE)
	if by != 1.0:
		ci.draw_set_transform(p, 0.0, Vector2(by, by))
		p = Vector2.ZERO
	if how == EDGED:
		ci.draw_string_outline(f, p + Vector2(0, UNDER), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, rim(size), Color(EDGE, shadow))
		ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, rim(size), EDGE)
	elif how == SHADED:
		ci.draw_string_outline(f, p + Vector2(0, 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, rim(size), Color(EDGE, shadow * 0.55))
		ci.draw_string(f, p + Vector2(0, maxf(1.5, size * 0.03)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(EDGE, shadow))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	if by != 1.0:
		ci.draw_set_transform(Vector2.ZERO)
	return w


## How wide the stroke is that the edge of type is made with (four of it are one pixel to either side): a pixel and three quarters of 1080, two
## and a quarter from 38 on, three round figures of 84 and four round the sum; in a small window more, so that it is no thinner than THIN.
## (Half of that before the fresh critic of round 2, who could not read white words on cream walls, sky and leaves at speed.)
static func rim(size: int) -> int:
	return maxi(7 if size < 38 else (9 if size < 76 else (12 if size < 120 else 16)), mini(ceili(4.0 * THIN / maxf(px, 0.1)), 12))


static func _ask(s: String, size: int, f: Font, shade_: bool) -> void:
	var k := [f, size, shade_]
	var a: Dictionary = asked
	if not a.has(k):
		a[k] = {}
	for c in s:
		a[k][c] = true


static func _note(ci: CanvasItem, s: String, p: Vector2, w: float, size: int, col: Color, f: Font, under: Variant) -> void:
	var a := col.a
	var n: Node = ci
	while n is CanvasItem:
		if not (n as CanvasItem).visible:
			a = 0.0
		a *= (n as CanvasItem).modulate.a * ((n as CanvasItem).self_modulate.a if n == ci else 1.0)
		n = n.get_parent()
	# what is ink of a line of capitals and small letters
	var up := f.get_ascent(size) * 0.74
	var r := Rect2(p.x, p.y - up, w, up + f.get_descent(size) * 0.6)
	(spy as Array).append([s, ci.get_global_transform() * r, a, size, col, under, f])


## The largest size (not above `size`, not below `least`) in which it fits: `size` itself, or one of a few smaller ones.
static func fit(s: String, size: int, font: Font, room: float, least := 24) -> int:
	if asked != null:
		(asked as Dictionary)[["fit", font, size, least]] = {}
	if width(s, size, font) <= room:
		return size
	for f: int in SMALLER:
		if f < size and f >= least and width(s, f, font) <= room:
			return f
	return least


## How wide a thin line is drawn: `w`, but in a small window never less than one of its pixels (a thinner one is there on some
## rows and gone on others).
static func hair(ci: CanvasItem, w: float) -> float:
	var vp := ci.get_viewport()
	if vp == null:
		return w
	return maxf(w, 1.02 / maxf(vp.get_final_transform().get_scale().x, 0.05))


static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func cap_width(s: String, size: int) -> float:
	return maxf(width(s, size, cond) + size * 0.8, size * 1.45)


## What a sentence on the picture lies on: as large as what is written on it and a little, with sharp edges. (The fresh critic of round 3: "over brick and leaves the grey words cannot be read in motion". An edge of its
## own round every letter is enough for figures and for one large word, and not for a sentence.)
static func plate(ci: CanvasItem, r: Rect2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PLATE
	sb.set_corner_radius_all(8)
	ci.draw_style_box(sb, r)


## ... and what is written on it.
static func on_plate(ci: CanvasItem, s: String, at: Vector2, size: int, col: Color, font: Font = null, align := 0) -> float:
	return _put(ci, s, at, size, col, font, align, 1.0, BARE, 0.0, PLATE)


## A key or button cap with its letter; returns the width used. On the picture it is a plate with sharp edges.
static func cap(ci: CanvasItem, s: String, at: Vector2, size: int, round_cap := false, plate := false) -> float:
	var w := cap_width(s, size)
	var h := size * 1.45
	var r := Rect2(at.x, at.y - h * 0.74, w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PLATE if plate else Color(CREAM, 0.10)
	sb.border_color = Color(CREAM, 0.65)
	if plate:
		sb.border_color = quiet(sb.border_color)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(h * 0.5) if round_cap else 6)
	ci.draw_style_box(sb, r)
	_put(ci, s, Vector2(r.position.x + w * 0.5, at.y), size, CREAM, cond, 1, 1.0, BARE, 0.0, PLATE if plate else null)
	return w


## A direction of the stick: a round cap with an arrow in it (right is +x, down is +y); returns the width used (no canvas: only that).
static func stick_cap(ci: CanvasItem, way: Vector2, at: Vector2, size: int, plate := false) -> float:
	var h := size * 1.45
	if ci == null:
		return h
	var sb := StyleBoxFlat.new()
	sb.bg_color = PLATE if plate else Color(CREAM, 0.10)
	sb.border_color = quiet(Color(CREAM, 0.65)) if plate else Color(CREAM, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(h * 0.5))
	ci.draw_style_box(sb, Rect2(at.x, at.y - h * 0.74, h, h))
	var c := Vector2(at.x + h * 0.5, at.y - h * 0.24)
	var d := way.normalized() if way.length() > 0.01 else Vector2(0, -1)
	var side := Vector2(-d.y, d.x)
	var r := h * 0.30
	ci.draw_line(c - d * r, c + d * r * 0.5, CREAM, 3.0, true)
	ci.draw_colored_polygon(PackedVector2Array([c + d * r, c + d * r * 0.15 + side * r * 0.62, c + d * r * 0.15 - side * r * 0.62]), CREAM)
	return h
