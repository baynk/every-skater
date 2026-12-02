class_name PlanView
extends Control
## The plan of the place, an engineering drawing made from the level (tools/ui/plan_draw.py), and what a page marks on it.
## Lengths are metres, x to the right (east), y down (south, the game's z).

const FRAME := Color(0.945, 0.925, 0.875, 0.16)
const LINES := {"under": [0.34, 1.0], "shape": [0.24, 1.0], "fine": [0.34, 1.0], "step": [0.52, 1.2], "wall": [0.78, 1.7], "cut": [0.95, 2.6]}

static var draws := 0
static var _read := {}           # read once: {lines, box, tone}

var lines := {}                  # kind -> pairs of points
var box := Rect2()               # all that is drawn
var tone: Texture2D
var view := Rect2()              # what is in the frame
var want := Rect2()
var asked := Rect2()             # ... and what somebody wanted to see in it
var district := false            # it is looked at for what is in it: what has been skated there is the whitest
var _used: Array = []            # where names are already
var marks: Array = []            # ["area", points, colour] ["edge", points, colour, width] ["dot", at, colour] ["arrow", from, to, colour, dashed]
                                 # ["start", at, dir, number, on] ["here", at, dir] ["name", at, text, size, colour]


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load()
	view = box
	want = box
	asked = box
	resized.connect(func(): look_at_rect(asked, true))


func _load() -> void:
	if _read.is_empty():
		var l := {}
		var b := Rect2(-54.0, -58.5, 124.0, 98.5)
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://plan/plan.json")) if FileAccess.file_exists("res://plan/plan.json") else null
		if d is Dictionary:
			b = Rect2(d.box[0], d.box[1], d.box[2] - d.box[0], d.box[3] - d.box[1])
			var raw := FileAccess.get_file_as_bytes("res://plan/plan.bin")
			var k := 0
			for c: Array in d.classes:
				var pts := PackedVector2Array()
				pts.resize(int(c[1]) * 2)
				for i in pts.size():
					pts[i] = Vector2(raw.decode_s16(k), raw.decode_s16(k + 2)) * 0.01
					k += 4
				l[c[0]] = _dashed(pts) if c[0] == "under" else pts
		_read = {"lines": l, "box": b, "tone": load("res://plan/tone.png") if ResourceLoader.exists("res://plan/tone.png") else null}
	lines = _read.lines
	box = _read.box
	tone = _read.tone


## Pieces of half a metre with a third of one between them.
static func _dashed(pts: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in pts.size() / 2:
		var a := pts[2 * i]
		var b := pts[2 * i + 1]
		var n := a.distance_to(b)
		var x := 0.0
		while x < n:
			o.append(a.lerp(b, x / n))
			o.append(a.lerp(b, minf(x + 0.5, n) / n))
			x += 0.85
	return o


func show_all(at_once := false) -> void:
	look_at_rect(box, at_once)


func look_at_rect(r: Rect2, at_once := false) -> void:
	asked = r
	want = _within(r)
	if at_once:
		view = want
		queue_redraw()


## Moved so that no more of nothing is in the frame than must be.
func _within(r: Rect2) -> Rect2:
	var k := minf(size.x / maxf(r.size.x, 0.1), size.y / maxf(r.size.y, 0.1))
	if k <= 0.0:
		return r
	var half := size * 0.5 / k
	var c := r.get_center()
	for ax in 2:
		var lo := box.position[ax] + half[ax]
		var hi := box.end[ax] - half[ax]
		c[ax] = clampf(c[ax], lo, hi) if lo <= hi else box.get_center()[ax]
	return Rect2(c - r.size * 0.5, r.size)


func mark(list: Array) -> void:
	if list != marks:
		marks = list
		queue_redraw()


func tick(dt: float) -> void:
	if view == want:
		return
	var u := 1.0 - exp(-dt / 0.085)
	view = Rect2(view.position.lerp(want.position, u), view.size.lerp(want.size, u))
	if view.position.distance_to(want.position) < 0.02 and view.size.distance_to(want.size) < 0.02:
		view = want
	queue_redraw()


## How strong the lines of a kind are.
func strength(c: String) -> float:
	var near := clampf((scale_now() - 6.0) / 12.0, 0.0, 1.0)
	var a: float = LINES[c][0]
	if c in ["shape", "fine", "under"]:
		return a * lerpf(0.55, 1.0, near)
	if c == "step":
		return a * lerpf(0.75, 1.0, near)
	return minf(a, 0.60) if district else a


## Pixels to a metre.
func scale_now() -> float:
	return minf(size.x / maxf(view.size.x, 0.1), size.y / maxf(view.size.y, 0.1))


func to_px(m: Vector2) -> Vector2:
	return size * 0.5 + (m - view.get_center()) * scale_now()


func _draw() -> void:
	draws += 1
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.018, 0.016, 0.55))
	var k := scale_now()
	var t := Transform2D(0.0, Vector2(k, k), 0.0, size * 0.5 - view.get_center() * k)
	draw_set_transform_matrix(t)
	if tone != null:
		draw_texture_rect(tone, box, false, Color(Ink.CREAM, 0.46))
	# seen from far the light lines lie close together
	var near := clampf((k - 6.0) / 12.0, 0.0, 1.0)
	for c: String in LINES:
		var p: PackedVector2Array = lines.get(c, PackedVector2Array())
		if p.size() < 2:
			continue
		draw_multiline(p, Color(Ink.CREAM, strength(c)), float(LINES[c][1]) * lerpf(0.8, 1.25, near) / k, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_used = []
	for m: Array in marks:
		_mark(m, k)
	var hair := Ink.hair(self, 1.0)
	draw_rect(Rect2(Vector2(0.5, 0.5) * hair, size - Vector2(hair, hair)), FRAME, false, hair)


func _px(p: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for q in p:
		o.append(to_px(q))
	return o


func _mark(m: Array, k: float) -> void:
	match m[0]:
		"area":
			var p := _px(m[1])
			if p.size() > 2:
				draw_colored_polygon(p, Color(m[2], 0.06))
				p.append(p[0])
				var d := PackedVector2Array()
				for i in p.size() - 1:
					var n := p[i].distance_to(p[i + 1])
					var x := 0.0
					while x < n:
						d.append(p[i].lerp(p[i + 1], x / n))
						d.append(p[i].lerp(p[i + 1], minf(x + 8.0, n) / n))
						x += 14.0
				draw_multiline(d, Color(m[2], 0.5), 1.5)
		"edge":
			var p := _px(m[1])
			if p.size() > 1:
				draw_polyline(p, m[2], float(m[3]), true)
		"dot":
			var c := to_px(m[1])
			var r := 6.0
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), m[2])
		"ring":
			draw_arc(to_px(m[1]), float(m[3]), 0.0, TAU, 40, m[2], 2.0, true)
		"arrow":
			_arrow(to_px(m[1]), to_px(m[2]), m[3], m[4])
		"start":
			var c := to_px(m[1])
			var d: Vector2 = m[2]
			var col := Ink.CREAM if m[4] else Color(Ink.CREAM, 0.75)
			var tip := c + d * 30.0
			draw_line(c + d * 15.0, tip, col, 2.0, true)
			draw_colored_polygon(PackedVector2Array([tip + d * 5.0, tip - d * 5.0 + d.orthogonal() * 5.0, tip - d * 5.0 - d.orthogonal() * 5.0]), col)
			draw_circle(c, 15.0, Color(0.05, 0.045, 0.04, 0.92), true, -1.0, true)
			draw_circle(c, 15.0, col, false, 2.0, true)
			Ink.put(self, str(m[3]), c + Vector2(0, 9), 24, col, Ink.bold, 1, 0.0)
		"here":
			var c := to_px(m[1])
			var d: Vector2 = m[2]
			var p := PackedVector2Array([c + d * 15.0, c - d * 10.0 + d.orthogonal() * 9.0, c - d * 5.0, c - d * 10.0 - d.orthogonal() * 9.0])
			draw_colored_polygon(p, Ink.CREAM)
			p.append(p[0])
			draw_polyline(p, Color(0.04, 0.035, 0.03, 0.9), 2.0, true)
		"name":
			var f: Font = Ink.cond
			var w := Ink.width(m[2], m[3], f)
			var c := to_px(m[1])
			c.x = clampf(c.x, w * 0.5 + 10.0, size.x - w * 0.5 - 10.0)
			c.y = clampf(c.y, float(m[3]) + 6.0, size.y - 10.0)
			var r := Rect2(c.x - w * 0.5 - 7.0, c.y - float(m[3]) * 0.86, w + 14.0, float(m[3]) * 1.14)
			# off one another
			for i in 8:
				var hit := false
				for u: Rect2 in _used:
					if u.intersects(r):
						hit = true
						var dn := u.end.y - r.position.y
						var up := r.end.y - u.position.y
						var dy := dn if dn <= up and r.end.y + dn < size.y - 4.0 else -up
						r.position.y += dy
						c.y += dy
				if not hit:
					break
			_used.append(r)
			draw_rect(r, Color(0.05, 0.045, 0.04, 0.72))
			Ink.put(self, m[2], c, m[3], m[4], f, 1, 0.0)


func _arrow(a: Vector2, b: Vector2, col: Color, dashed: bool) -> void:
	var d := b - a
	var n := d.length()
	if n < 4.0:
		return
	d /= n
	var tip := b
	# a light line under it: it goes over the drawing's own
	for pass_ in 2:
		var c := Color(0.04, 0.035, 0.03, 0.75) if pass_ == 0 else col
		var w := 6.0 if pass_ == 0 else 2.6
		if dashed:
			var pts := PackedVector2Array()
			var x := 0.0
			while x < n - 12.0:
				pts.append(a + d * x)
				pts.append(a + d * minf(x + 9.0, n - 12.0))
				x += 15.0
			if pts.size() > 1:
				draw_multiline(pts, c, w, true)
		else:
			draw_line(a, b - d * 12.0, c, w, true)
		var s := 9.0 if pass_ == 1 else 11.0
		draw_colored_polygon(PackedVector2Array([tip + d * (pass_ * -1.0 + 1.0) * 3.0, tip - d * (s * 1.7) + d.orthogonal() * s, tip - d * (s * 1.7) - d.orthogonal() * s]), c)
	draw_circle(a, 5.0, col, true, -1.0, true)
