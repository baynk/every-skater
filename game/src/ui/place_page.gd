class_name PlacePage
extends Control
## What there is in the place and what there is to do in it: a plan of all of it, and district by district the goals, the gaps
## with where from and where to, the obstacles by name and the places to start from. Up and down go through the districts, right
## goes into one; what the cursor is on is shown on the plan, and a gap nobody has found yet gives its hint.

signal start_here(spawn: Dictionary, what: String)
signal closed()

const M := 96.0
const KINDS := {"ledge": "Ledge", "rail": "Rail", "hubba": "Hubba", "stairs": "Stairs", "bank": "Bank", "quarter": "Quarter pipe", "hip": "Hip", "pad": "Pad",
	"wall": "Wall", "bowl": "Bowl", "pipe": "Pipe", "bump": "Bump", "kicker": "Kicker", "gap": "Break in the wall"}
const TOP := 176.0
const LIST_W := 352.0
const DETAIL_W := 486.0
const BEYOND := 9.0              # m: so far out of a district what belongs to it is in its plan

var atlas: Atlas
const GoalHow := preload("res://src/ui/goal_how.gd")

var goals: Goals
var scores := {}                 # gaps, spots, zones, best, best_line
var starts := false              # a run or practice can begin from here ...
var runs := false                # ... a run, too
var him := {}                    # where he is, if he is anywhere: {at, dir}
var pad := false

var zone := 0                    # 0: all of it, then the districts
var inside := false              # the cursor is in the district
var at := 0                      # ... on this row
var rows: Array = []             # {k, text, done, ref, at: Vector2, w, col}
var heads: Array = []            # [text, at, right text]
var plan: PlanView
var _pieces := {}
var _n := 0                      # something has changed
var _marks_key: Variant = null
var _back := Rect2()             # where it says how to get back


func _ready() -> void:
	Ink.load_fonts()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	plan = PlanView.new()
	add_child(plan)
	for p: Array in [["head", _draw_head], ["list", _draw_list], ["detail", _draw_detail], ["foot", _draw_foot], ["keys", _draw_keys]]:
		var c := Piece.new(p[1])
		c.name = p[0]
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_pieces[p[0]] = c
	resized.connect(_fit)


func setup(a: Atlas, g: Goals) -> void:
	atlas = a
	goals = g
	_fit()


## Opens on a district (by its name in the level), or on all of it.
func open(district := "") -> void:
	inside = false
	zone = 0
	for i in atlas.zones.size():
		if atlas.zones[i].id == district:
			zone = i + 1
	_fit()
	look(zone, true)


func look(i: int, at_once := false) -> void:
	zone = posmod(i, _entries())
	inside = false
	at = 0
	_lay()
	_frame(at_once)
	_changed()


## What is in the list at the left: all of it, the districts, and the lines, if there are any.
func _entries() -> int:
	return atlas.zones.size() + 1 + int(not goals.lines.is_empty())


func _of_lines() -> bool:
	return zone > atlas.zones.size()


## What of the place is in the plan: the district, and all of what the cursor is on.
func _frame(at_once := false) -> void:
	plan.district = zone > 0
	if zone == 0 or _of_lines() and not inside:
		plan.district = false
		plan.show_all(at_once)
		return
	var r := _around(atlas.zones[zone - 1]) if not _of_lines() else Rect2()
	if _of_lines():
		for p in _of_row():
			r = r.merge(Rect2(p, Vector2.ZERO)) if r.size.x > 0.0 or r.position != Vector2.ZERO else Rect2(p, Vector2(0.1, 0.1))
		r = r.grow(5.0)
	for p in _of_row():
		if not r.grow(-1.5).has_point(p):
			r = r.merge(Rect2(p, Vector2.ZERO).grow(2.5))
	if r != plan.asked or at_once:
		plan.look_at_rect(r, at_once)


## Everything the row is about that the cursor is on.
func _of_row() -> PackedVector2Array:
	var o := PackedVector2Array()
	if not inside or at >= rows.size():
		return o
	var r: Dictionary = rows[at]
	match r.k:
		"spot":
			_all_of(o, r.ref)
		"line":
			for g: Variant in goals.lines[r.ref].places:
				_all_of(o, int(g))
		"gap":
			_ways_of(o, atlas.gaps[r.ref])
		"goal":
			for nm: String in _need(r.ref).get("on", []):
				for g: int in atlas.spots_named(nm):
					_all_of(o, g)
			if _need(r.ref).has("name"):
				_ways_of(o, atlas.gap(_need(r.ref).name))
	return o


func _all_of(o: PackedVector2Array, g: int) -> void:
	if not atlas.groups.has(g):
		return
	var d: Dictionary = atlas.groups[g]
	for e: PackedVector2Array in d.edges:
		o.append_array(e)
	if d.edges.is_empty() and d.at != Vector3.ZERO:
		o.append(_flat(d.at))


func _ways_of(o: PackedVector2Array, g: Dictionary) -> void:
	for w: Array in g.get("ways", []):
		o.append(_flat(w[0]))
		o.append(_flat(w[1]))


func redraw_all() -> void:
	for k: String in _pieces:
		(_pieces[k] as Piece).queue_redraw()
	plan.queue_redraw()


func _changed() -> void:
	_n += 1
	if atlas != null and plan != null:
		_frame()
	_marks()


func _fit() -> void:
	if plan == null or atlas == null:
		return
	var x := _plan_x()
	plan.position = Vector2(x, TOP)
	plan.size = Vector2(size.x - x - M, size.y - TOP - 222.0).max(Vector2.ZERO)
	_lay()
	_changed()


func _plan_x() -> float:
	return M + LIST_W + 44.0 + DETAIL_W + 44.0


## What of the place a district's page shows: the district, all that belongs to it, and a little more.
func _around(z: Dictionary) -> Rect2:
	var r := Rect2(z.min, (z.max as Vector2) - (z.min as Vector2))
	var most := r.grow(BEYOND)
	for g: int in z.groups:
		for e: PackedVector2Array in atlas.groups[g].edges:
			for p in e:
				if most.has_point(p):
					r = r.expand(p)
	for s: Dictionary in z.spawns:
		if most.has_point(Vector2(s.pos[0], s.pos[2])):
			r = r.expand(Vector2(s.pos[0], s.pos[2]))
	return r.grow(2.5)


# ---- what is on it -----------------------------------------------------------------------------------

func _found(name: String) -> bool:
	return (scores.get("gaps", {}) as Dictionary).has(name)


func _skated(g: int) -> bool:
	return (scores.get("spots", {}) as Dictionary).has(str(g))


## The rows of the district, and where they stand: closer together where there are many of them.
func _lay() -> void:
	if atlas == null:
		return
	var room := size.y - TOP - 96.0 - 62.0
	var need := _lay_out(1.0)
	if need > room:
		_lay_out(maxf(0.80, room / need))


## Returns how much room they take.
func _lay_out(f: float) -> float:
	rows = []
	heads = []
	var x := M + LIST_W + 44.0
	var y0 := TOP + 96.0
	var y := y0
	if _of_lines():
		heads.append(["From where to where, and over how many", Vector2(x, y), "%d of %d" % goals.lines_count()])
		y += 38.0 * f
		for i in goals.lines.size():
			var l: Dictionary = goals.lines[i]
			rows.append({"k": "line", "text": "%s to %s" % [atlas.groups[int(l.places[0])].name, atlas.groups[int(l.places[-1])].name], "n": l.places.size(), "done": goals.got.has(l.id), "ref": i, "at": Vector2(x, y), "w": DETAIL_W, "size": 27})
			y += 31.0 * f
		return y - y0
	var gl := goals.of_zone("" if zone == 0 else atlas.zones[zone - 1].id)
	var got := gl.filter(func(g): return g.done).size()
	heads.append(["Goals", Vector2(x, y), "%d of %d" % [got, gl.size()] if zone > 0 else ""])
	y += 38.0 * f
	for g: Dictionary in gl:
		rows.append({"k": "goal", "text": g.text, "done": g.done, "ref": g.id, "at": Vector2(x, y), "w": DETAIL_W, "size": 29})
		y += 36.0 * f
	y += 14.0 * f
	if zone == 0:
		var c := goals.count()
		var gf := atlas.gaps.filter(func(g): return _found(g.name)).size()
		var of := atlas.groups.keys().filter(func(g): return _skated(g)).size()
		y += 14.0
		for k: Array in [["Goals", "%d of %d" % c], ["Gaps", "%d of %d" % [gf, atlas.gaps.size()]], ["Obstacles", "%d of %d" % [of, atlas.groups.size()]],
				["Best run", Ink.commas(int(scores.get("best", 0))) if int(scores.get("best", 0)) > 0 else "none yet"], ["Best line", Ink.commas(int(scores.get("best_line", 0))) if int(scores.get("best_line", 0)) > 0 else "none yet"]]:
			heads.append([k[0], Vector2(x, y), k[1]])
			y += 37.0 * f
		return y - y0
	var z: Dictionary = atlas.zones[zone - 1]
	if not z.gaps.is_empty():
		heads.append(["Gaps", Vector2(x, y), "%d of %d" % [z.gaps.filter(func(k): return _found(atlas.gaps[k].name)).size(), z.gaps.size()]])
		y += 38.0 * f
		for k: int in z.gaps:
			rows.append({"k": "gap", "text": atlas.gaps[k].name, "done": _found(atlas.gaps[k].name), "ref": k, "at": Vector2(x, y), "w": DETAIL_W, "size": 29})
			y += 35.0 * f
		y += 14.0 * f
	heads.append(["Obstacles", Vector2(x, y), "%d of %d" % [z.groups.filter(func(g): return _skated(g)).size(), z.groups.size()]])
	y += 36.0 * f
	var per := int(ceil(z.groups.size() / 2.0))
	for i in z.groups.size():
		var g: int = z.groups[i]
		var c: int = i / per
		rows.append({"k": "spot", "text": atlas.groups[g].name, "done": _skated(g), "ref": g, "at": Vector2(x + c * DETAIL_W * 0.52, y + (i % per) * 30.0 * f), "w": DETAIL_W * (0.5 if c == 0 else 0.48), "size": 25, "col": c, "line": i % per})
	y += per * 30.0 * f + 16.0 * f
	if starts and not z.spawns.is_empty():
		heads.append(["Start here", Vector2(x, y), ""])
		y += 38.0 * f
		for i in z.spawns.size():
			rows.append({"k": "start", "text": z.spawns[i].id, "done": false, "ref": i, "at": Vector2(x, y), "w": DETAIL_W, "size": 29})
			y += 36.0 * f
	return y - y0


static func number(n: int) -> String:
	var w := ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven", "Twelve", "Thirteen", "Fourteen", "Fifteen", "Sixteen", "Seventeen", "Eighteen", "Nineteen", "Twenty"]
	return w[n] if n >= 0 and n < w.size() else str(n)


## What it says about the row the cursor is on, under the plan: [large, small, small].
func said() -> Array:
	if not inside or at >= rows.size():
		if _of_lines():
			return ["Lines", "Each has been skated in one go, its obstacles in this order. Others may come between.", ""]
		if zone == 0:
			return ["Morrow Weir Light & Water", "%s districts. Every obstacle you add to a line multiplies it." % number(atlas.zones.size()), ""]
		var z: Dictionary = atlas.zones[zone - 1]
		var b := int((scores.get("zones", {}) as Dictionary).get(z.id, 0))
		return [z.name, "Best line here %s" % Ink.commas(b) if b > 0 else "No line here yet.", "White has been skated, red not yet. An arrow is a gap."]
	var r: Dictionary = rows[at]
	match r.k:
		"goal":
			var on: Array = _need(r.ref).get("on", [])
			var where := "Anywhere." if zone == 0 else ""
			var nm: String = _need(r.ref).get("name", "")
			var how := ""
			for q: Dictionary in goals.list:
				if q.id == r.ref:
					how = GoalHow.of(q, pad)
			if nm != "" and not atlas.gap(nm).is_empty():
				var g := atlas.gap(nm)
				# (there is room for two small lines: the way over it is said under the jump itself)
				return [r.text, "From %s, to %s." % [g.from, g.to], "Done." if r.done else how]
			if not on.is_empty():
				# (as many of them as there is a line for)
				where = ", ".join(on)
				var n := on.size()
				while n > 1 and lines_of(where, 27, Ink.reg, size.x - _plan_x() - M, 2).size() > 1:
					n -= 1
					where = "%s and %d more" % [", ".join(on.slice(0, n)), on.size() - n]
			return [r.text, where, "Done." if r.done else how]
		"line":
			var l: Dictionary = goals.lines[r.ref]
			return [goals.line_text(l), ", ".join((l.places as Array).map(func(p: Variant) -> String: return atlas.groups[int(p)].name)) + ".", "Found." if r.done else "It took %d seconds." % int(round(float(l.secs)))]
		"gap":
			var g: Dictionary = atlas.gaps[r.ref]
			return [r.text, "From %s, to %s." % [g.from, g.to], "Found." if r.done else g.hint]
		"spot":
			var g: Dictionary = atlas.groups[r.ref]
			var s: String = KINDS.get(g.kind, "Obstacle")
			var n := atlas.length(r.ref)
			if n > 0.9:
				s += ", %s m to grind" % (str(snappedf(n, 0.1)) if n < 20.0 else str(int(round(n))))
			return [r.text, s + ".", "Skated." if r.done else "Not skated yet."]
		"start":
			var m: Dictionary = (scores.get("starts", {}) as Dictionary).get(String(atlas.zones[zone - 1].spawns[r.ref].get("id", "")), {})
			var done := "" if m.is_empty() else "Best run from here %s. Best line %s%s" % [Ink.commas(int(m.get("run", 0))), Ink.commas(int(m.get("line", 0))), ": " + ", ".join(m.get("spots", [])) if not (m.get("spots", []) as Array).is_empty() else "."]
			var key := Bindings.page_key("accept", pad)
			return [r.text, "%s starts two minutes here, %s practice." % [key, Bindings.name_of("flip", pad)] if runs else "%s starts practice here." % key, done]
	return ["", "", ""]


func _need(id: String) -> Dictionary:
	for g: Dictionary in goals.list:
		if g.id == id:
			return g.need
	return {}


# ---- the plan's marks --------------------------------------------------------------------------------

func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _edges(out: Array, g: int, col: Color, w: float) -> void:
	var d: Dictionary = atlas.groups[g]
	for e: PackedVector2Array in d.edges:
		out.append(["edge", e, col, w])
	if d.edges.is_empty() and d.at != Vector3.ZERO:
		out.append(["dot", _flat(d.at), col])


func _marks() -> void:
	if plan == null or atlas == null:
		return
	var key := [zone, inside, at, _n, him, starts]
	if _marks_key == key:
		return
	_marks_key = key
	var o: Array = []
	var row: Dictionary = rows[at] if inside and at < rows.size() else {}
	if zone == 0 or _of_lines():
		for g: int in atlas.groups:
			if _skated(g):
				_edges(o, g, Ink.CREAM, 2.0)
		for z: Dictionary in atlas.zones if not _of_lines() else []:
			o.append(["name", (z.min as Vector2).lerp(z.max, 0.5), z.name, 24, Ink.SOFT])
	else:
		var z: Dictionary = atlas.zones[zone - 1]
		o.append(["area", atlas._area[z.id], Ink.CREAM])
		for g: int in z.groups:
			_edges(o, g, Ink.CREAM if _skated(g) else Ink.RUST, 3.0 if _skated(g) else 2.4)
		for k: int in z.gaps:
			var g: Dictionary = atlas.gaps[k]
			var on: bool = row.get("k", "") == "gap" and int(row.ref) == k or _need(str(row.ref)).get("name", "") == g.name if not row.is_empty() else false
			if _found(g.name) or on:
				for w: Array in g.ways:
					o.append(["arrow", _flat(w[0]), _flat(w[1]), Ink.CREAM if _found(g.name) else Ink.RUST, not _found(g.name)])
		if starts:
			for i in z.spawns.size():
				var s: Dictionary = z.spawns[i]
				var d := Vector2(s.dir[0], s.dir[2])
				o.append(["start", Vector2(s.pos[0], s.pos[2]), d.normalized() if d.length() > 0.01 else Vector2.DOWN, i + 1, row.get("k", "") == "start" and int(row.ref) == i])
	# what the cursor is on
	match row.get("k", ""):
		"line":
			var was: Variant = null
			var l: Dictionary = goals.lines[row.ref]
			for i in l.places.size():
				var g := int(l.places[i])
				_edges(o, g, Ink.CREAM, 5.0)
				var here := _flat(atlas.groups[g].at)
				if was != null:
					o.append(["arrow", was, here, Ink.CREAM if row.done else Ink.RUST, not row.done])
				if i == 0 or i == l.places.size() - 1:
					o.append(["name", here + Vector2(0, -1.2), atlas.groups[g].name, 24, Ink.CREAM])
				was = here
		"spot":
			_edges(o, row.ref, Ink.CREAM, 6.0)
			o.append(["name", _flat(atlas.groups[row.ref].at) + Vector2(0, -1.2), row.text, 26, Ink.CREAM])
		"goal":
			for nm: String in _need(row.ref).get("on", []):
				for g: int in atlas.spots_named(nm):
					if atlas.groups.has(g):
						_edges(o, g, Ink.CREAM, 6.0)
	if not him.is_empty():
		o.append(["here", him.at, him.dir])
	plan.mark(o)


# ---- keys --------------------------------------------------------------------------------------------

func key(k: String) -> void:
	match k:
		"up", "down":
			var d := 1 if k == "down" else -1
			if inside:
				_step(d)
			else:
				look(zone + d)
		"right":
			if not inside:
				if not rows.is_empty():
					inside = true
					at = 0
			else:
				_across(1)
		"left":
			if inside and not _across(-1):
				inside = false
		"accept":
			if not inside:
				key("right")
			elif rows[at].k == "start" and starts:
				start_here.emit(atlas.zones[zone - 1].spawns[rows[at].ref], "run" if runs else "practice")
		"other":
			if inside and at < rows.size() and rows[at].k == "start" and starts and runs:
				start_here.emit(atlas.zones[zone - 1].spawns[rows[at].ref], "practice")
		"cancel":
			if inside:
				inside = false
			else:
				closed.emit()
	_changed()


## Where the name of a district stands in the list, and a row of it on its page.
func zone_rect(i: int) -> Rect2:
	var step := _zone_step()
	return Rect2(M - 28.0, TOP + 24.0 + i * step - 12.0 - step * 0.5, LIST_W + 34.0, step)


func row_rect(i: int) -> Rect2:
	var r: Dictionary = rows[i]
	var p: Vector2 = r.at
	var h := {"spot": 30.0, "gap": 35.0}.get(r.k, 36.0) as float
	# (closer together where there are many)
	for q: Dictionary in rows:
		if q.k == r.k and q.get("col", 0) == r.get("col", 0) and q.at.y > p.y + 1.0:
			h = minf(h, q.at.y - p.y)
	return Rect2(p.x - 20.0, p.y - 9.0 - h * 0.5, float(r.w) + 8.0, h)


func _zone_step() -> float:
	return minf(56.0, (size.y - TOP - 130.0) / float(_entries()))


## A click shows a district; what the mouse is over there is what the cursor is on, and a click on a start begins there. The wheel is up and down.
func mouse(e: InputEventMouse) -> void:
	var b := e as InputEventMouseButton
	if b != null and not b.pressed:
		return
	if b != null and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		key("down" if b.button_index == MOUSE_BUTTON_WHEEL_DOWN else "up")
		return
	var left := b != null and b.button_index == MOUSE_BUTTON_LEFT
	if left:
		if _back.has_point(e.position):
			closed.emit()
			return
		for i in _entries():
			if zone_rect(i).has_point(e.position):
				look(i)
				return
	for i in rows.size():
		if row_rect(i).has_point(e.position):
			if not inside or at != i:
				inside = true
				at = i
				_changed()
			if left and rows[i].k == "start":
				key("accept")
			return


## Down the rows; in the two columns of obstacles down the same one.
func _step(d: int) -> void:
	var r: Dictionary = rows[at]
	if r.k == "spot":
		for i in rows.size():
			var q: Dictionary = rows[i]
			if q.k == "spot" and q.col == r.col and q.line == r.line + d:
				at = i
				return
		# off the end of the column: on to what is above or below all of them
		var ids := range(rows.size()).filter(func(i): return rows[i].k == "spot")
		at = posmod((ids[-1] + 1) if d > 0 else (ids[0] - 1), rows.size())
		return
	at = posmod(at + d, rows.size())
	if rows[at].k == "spot" and d < 0:
		# from below: the last of the first column
		for i in rows.size():
			if rows[i].k == "spot" and rows[i].col == 0:
				at = i


func _across(d: int) -> bool:
	var r: Dictionary = rows[at]
	if r.k != "spot":
		return false
	var best := -1
	for i in rows.size():
		var q: Dictionary = rows[i]
		if q.k == "spot" and q.col == r.col + d and (best < 0 or absi(q.line - r.line) < absi(rows[best].line - r.line)):
			best = i
	if best < 0:
		return false
	at = best
	return true


# ---- drawing -----------------------------------------------------------------------------------------

func tick(dt: float) -> void:
	plan.tick(dt)
	(_pieces.head as Piece).put([size, goals.count()])
	(_pieces.list as Piece).put([zone, inside, _n, size])
	(_pieces.detail as Piece).put([zone, inside, at, _n, size])
	(_pieces.foot as Piece).put([zone, inside, at, _n, size, pad])
	(_pieces.keys as Piece).put([pad, inside, size])


func _draw_head(c: Control) -> void:
	Ink.put(c, "Goals and places", Vector2(M, 118), 64, Ink.CREAM, Ink.bold, 0, 0.0)


func _draw_list(c: Control) -> void:
	var y := TOP + 24.0
	var step := _zone_step()
	for i in _entries():
		var on := i == zone
		var lines: bool = i > atlas.zones.size()
		var col := Ink.CREAM if on else Ink.DIM.lerp(Ink.SOFT, 0.5)
		if on:
			c.draw_rect(Rect2(M - 24.0, y - 25.0, 6, 27), Ink.CREAM if not inside else Color(Ink.CREAM, 0.35))
		Ink.put(c, "All of it" if i == 0 else ("Lines" if lines else atlas.zones[i - 1].name), Vector2(M, y), 33, col, Ink.cond, 0, 0.0)
		if lines:
			Ink.put(c, "%d of %d" % goals.lines_count(), Vector2(M + LIST_W, y), 27, col, Ink.reg, 2, 0.0)
		# a box for every goal of it
		if i > 0 and not lines:
			var g := goals.of_zone(atlas.zones[i - 1].id)
			var x := M + LIST_W - g.size() * 20.0
			for q: Dictionary in g:
				var r := Rect2(x, y - 18.0, 13, 13)
				if q.done:
					c.draw_rect(r, Ink.CREAM if on else Ink.SOFT)
				else:
					c.draw_rect(r, Color(Ink.CREAM, 0.42), false, Ink.hair(c, 1.5))
				x += 20.0
		y += step


func _draw_detail(c: Control) -> void:
	var x := M + LIST_W + 44.0
	Ink.put(c, "All of it" if zone == 0 else ("Lines" if _of_lines() else atlas.zones[zone - 1].name), Vector2(x, TOP + 34.0), 46, Ink.CREAM, Ink.bold, 0, 0.0)
	for h: Array in heads:
		var total: bool = zone == 0 and h[2] != ""
		Ink.put(c, h[0], h[1], 29 if total else 27, Ink.SOFT if total else Ink.DIM.lerp(Ink.SOFT, 0.6), Ink.reg, 0, 0.0)
		if h[2] != "":
			Ink.put(c, h[2], (h[1] as Vector2) + Vector2(DETAIL_W, 0), 29 if total else 27, Ink.CREAM if total else Ink.DIM.lerp(Ink.SOFT, 0.6), Ink.cond if total else Ink.reg, 2, 0.0)
		if not total:
			c.draw_rect(Rect2(h[1].x, h[1].y + 9.0, DETAIL_W, 2), Color(Ink.CREAM, 0.10))
	for i in rows.size():
		var r: Dictionary = rows[i]
		var on := inside and i == at
		var p: Vector2 = r.at
		var col: Color = Ink.CREAM if on or r.done else (Ink.SOFT if r.k in ["goal", "start", "line"] else Ink.DIM.lerp(Ink.SOFT, 0.35))
		if on:
			c.draw_rect(Rect2(p.x - 18.0, p.y - 22.0, 6, 24), Ink.CREAM)
		var tx := p.x
		match r.k:
			"start":
				c.draw_circle(p + Vector2(11, -10), 12.0, Color(Ink.CREAM, 0.9 if on else 0.5), false, 1.5, true)
				Ink.put(c, str(int(r.ref) + 1), p + Vector2(11, -1), 24, col, Ink.cond, 1, 0.0)
				tx += 36.0
			_:
				var s := 19.0 if r.k != "spot" else 15.0
				tick_box(c, Vector2(p.x, p.y - s + 1.0), s, r.done)
				tx += s + 13.0
		if r.has("n"):
			Ink.put(c, str(int(r.n)), p + Vector2(r.w, 0), r.size, col, Ink.reg, 2, 0.0)
		var sz := Ink.fit(r.text, r.size, Ink.cond if r.k == "goal" else Ink.reg, r.w - (tx - p.x) - (8.0 if not r.has("n") else 34.0))
		Ink.put(c, r.text, Vector2(tx, p.y), sz, col, Ink.cond if r.k == "goal" else Ink.reg, 0, 0.0)


static func tick_box(c: CanvasItem, p: Vector2, s: float, on: bool) -> void:
	var r := Rect2(p, Vector2(s, s))
	c.draw_rect(r, Color(Ink.CREAM, 0.6 if on else 0.28), false, Ink.hair(c, 1.5))
	if on:
		c.draw_polyline(PackedVector2Array([p + Vector2(0.2, 0.55) * s, p + Vector2(0.42, 0.80) * s, p + Vector2(0.86, 0.20) * s]), Ink.CREAM, 2.5, true)


func _draw_foot(c: Control) -> void:
	var x := _plan_x()
	var w := size.x - x - M
	var t := said()
	var y := size.y - 168.0
	Ink.put(c, t[0], Vector2(x, y), Ink.fit(t[0], 36, Ink.cond, w), Ink.CREAM, Ink.cond, 0, 0.0)
	y += 38.0
	for k in [1, 2]:
		for l: String in lines_of(t[k], 27, Ink.reg, w, 2):
			Ink.put(c, l, Vector2(x, y), 27, Ink.SOFT, Ink.reg, 0, 0.0)
			y += 33.0


func _draw_keys(c: Control) -> void:
	var y := size.y - 48.0
	var list := [["D-pad" if pad else "W S", "up and down"], ["right" if pad else "D", "into it"] if not inside else ["left" if pad else "A", "out of it"], [Bindings.page_key("cancel", pad), "back"]]
	var x := size.x - M
	for i in range(list.size() - 1, -1, -1):
		var k: Array = list[i]
		x -= Ink.width(k[1], 26, Ink.reg)
		Ink.put(c, k[1], Vector2(x, y), 26, Ink.DIM.lerp(Ink.SOFT, 0.5), Ink.reg, 0, 0.0)
		x -= Ink.cap_width(k[0], 24) + 12.0
		Ink.cap(c, k[0], Vector2(x, y), 24, pad)
		if k[1] == "back":
			_back = Rect2(x - 10.0, y - 36.0, size.x - M - x + 20.0, 54.0)
		x -= 34.0


## Words in lines no longer than `w`; no more lines than `most`.
static func lines_of(s: String, sz: int, f: Font, w: float, most := 99) -> Array:
	var o: Array = []
	var l := ""
	for p in s.split(" ", false):
		var m := p if l == "" else l + " " + p
		if Ink.width(m, sz, f) > w and l != "":
			o.append(l)
			l = p
		else:
			l = m
	if l != "":
		o.append(l)
	return o.slice(0, most)
