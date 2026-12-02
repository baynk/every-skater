extends SceneTree
## What the page, INSTRUCTIONS.txt and page_text.md say about the game and the game knows best: the words of its pages, what the keys and buttons are called, which
## trick a direction of the stick picks, how many places, gaps, districts and goals there are. Written to a file for tools/deliver/page.py.
##   godot --headless --path game -s ABS/tools/deliver/facts.gd -- --out ABS.json
##
## rows(), more(): the verbs and the other keys (Screens.ROWS, MORE).   tricks(): how each is done, with its keys in the line (Screens.TRICKS).
## The lessons' words and what the screen says once are in pages, too (lesson_push, lesson_lock ..., safe).
## recipes(): which keys make which flip, grab and grind, for an edge on either side (src/ui/recipes.gd; {} while the game has none).
## wheels(): asked of the simulation itself. Constants of the screens are looked up by name: what a screen no longer has is left out, and nothing else breaks.

const STICK := ["left", "right", "fwd", "back"]
const PAD_WAY := {"left": "left", "right": "right", "fwd": "forward", "back": "back"}

var has := {}                    # the constants of Screens


func _initialize() -> void:
	_run.call_deferred()


func opt(k: String) -> String:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--" + k and i + 1 < a.size():
			return a[i + 1]
	return ""


func _names(actions: Array) -> Dictionary:
	var out := {}
	for pad: bool in [false, true]:
		var l: Array = []
		for a: String in actions:
			var n := Bindings.name_of(a, pad)
			if not l.has(n):
				l.append(n)
		out["pad" if pad else "keys"] = l
	return out


func rows() -> Array:
	var out: Array = []
	for r: Array in has.get("ROWS", []):
		var n := _names(r[1])
		out.append({"what": r[0], "keys": n.keys, "pad": n.pad, "hold": r[2], "let_go": r[3]})
	return out


func more() -> Array:
	var out: Array = []
	for m: Array in has.get("MORE", []):
		var n := _names(m[1])
		out.append({"what": m[0], "keys": n.keys, "pad": [m[2]] if String(m[2]) != "" else n.pad, "before": m[3] if m.size() > 3 else ""})
	return out


## A line of the game's own page: words, and keys in between ("or", "and": how several of them go; a "+" between them: together). The stick is no button: its directions have keys only.
func _line(l: Array) -> Array:
	var out: Array = []
	for p: Variant in l:
		if p is String:
			out.append({"words": p})
			continue
		var acts: Array = (p as Array).duplicate()
		var how := ""
		if acts.size() > 0 and String(acts[0]) in ["or", "and"]:
			how = String(acts.pop_front())
		if acts.has("+"):
			how = "+"
			acts = acts.filter(func(a): return a != "+")
		var pads: Array = acts.filter(func(a): return not STICK.has(a) and not Bindings.NO_PAD.has(a))
		out.append({"how": how, "keys": _names(acts).keys, "pad": _names(pads).pad})
	return out


func tricks() -> Array:
	var out: Array = []
	for t: Array in has.get("TRICKS", []):
		out.append({"what": t[0], "lines": (t[1] as Array).map(_line)})
	return out


func _keys(acts: Array) -> Array:
	return acts.map(func(a): return Bindings.name_of(a))


func _fill(s: String) -> String:
	return s.replace("{pop}", Bindings.name_of("pop")).replace("{lock}", Bindings.name_of("lock"))


func recipes() -> Dictionary:
	const AT := "res://src/ui/recipes.gd"
	if not ResourceLoader.exists(AT):
		return {}
	var R: GDScript = load(AT)
	var c := R.get_script_constant_map()
	var out := {"flips": [], "grabs": [], "grinds": [], "more": [], "said": {}}
	for p: Array in has.get("RECIPE_PAGE", []):
		out.said[String(p[0]).to_lower()] = _fill(String(p[1]))
	for t: Array in c.get("FLIPS", []):
		out.flips.append({"what": t[0], "keys": _keys(["flip"] + (t[1] as Array))})
	for t: Array in c.get("GRABS", []):
		out.grabs.append({"what": t[0], "keys": _keys(["grab"] + (t[1] as Array))})
	for t: Array in c.get("EDGE", []):
		var late: bool = t[1] in c.get("LATE", [])
		out.grinds.append({"what": t[0], "left": _keys(R.stick(t[1], -1)), "right": _keys(R.stick(t[1], 1)), "late": late})
	for t: Array in has.get("MORE_TRICKS", []):
		out.more.append({"what": t[0], "line": _line(t[1])})
	return out


func _named(d: Dictionary, id: String) -> String:
	return String(d[id].name) if d.has(id) else ""


## The middle, then clockwise from forward: what the frozen simulation makes of that direction.
func wheels() -> Array:
	var at := [Vector2(0, 0), Vector2(0, 1), Vector2(0.8, 0.8), Vector2(1, 0), Vector2(0.8, -0.8), Vector2(0, -1), Vector2(-0.8, -0.8), Vector2(-1, 0), Vector2(-0.8, 0.8)]
	var flips: Array = []
	var grabs: Array = []
	var locks: Array = []
	var ledge := EdgeSet.Poly.new()
	ledge.kind = "ledge"
	var rail := EdgeSet.Poly.new()
	rail.kind = "rail"
	var sim := SkaterSim.new()
	for i in at.size():
		var v: Vector2 = at[i]
		# (the middle is a direction's, too, where a direction picks nothing of its own: only once)
		var f := _named(SkaterSim.FLIPS, SkaterSim.flick_for(v.x, v.y))
		flips.append("" if i > 0 and f == flips[0] else f)
		var g := SkaterSim.new()
		var inp := SimInput.new()
		inp.x = v.x
		inp.y = v.y
		g.land_t = 1.0
		g._pressed = SkaterSim.B_GRAB
		g._bits = SkaterSim.B_GRAB
		g._tick_grab(inp, 1.0 / 120.0)
		var gn := _named(SkaterSim.GRABS, g.grab_id)
		grabs.append("" if i > 0 and gn == grabs[0] else gn)
		sim._in = SimInput.new()
		sim._in.x = v.x
		sim._in.y = v.y
		var l := _named(SkaterSim.GRINDS, sim._pick_grind(ledge, false, Vector3.ZERO, Vector3.ZERO, 1))
		var r := _named(SkaterSim.GRINDS, sim._pick_grind(rail, false, Vector3.ZERO, Vector3.ZERO, 1))
		# (short, as they stand round a wheel)
		l = l.replace(" Grind", "")
		r = r.replace(" Grind", "")
		locks.append(l if l == r else l + ", " + r)
	return [{"head": "Flip + direction", "names": flips}, {"head": "Grab + direction", "names": grabs}, {"head": "Lock + direction", "note": "for an edge on your right", "names": locks}]


func _run() -> void:
	await process_frame
	Bindings.install()
	has = (Screens as GDScript).get_script_constant_map()
	var keys := {}
	for a: String in ["pop", "flip", "grab", "lock", "push", "fwd", "back", "turn_l", "turn_r", "help", "camera"]:
		keys[a + "_key"] = Bindings.name_of(a)
	keys.merge({"pause_key": Bindings.name_of("pause", false), "pause_pad": Bindings.name_of("pause", true), "accept_key": Bindings.page_key("accept", false), "accept_pad": Bindings.page_key("accept", true)})
	# (what it says itself, so that a page that quotes it quotes it right)
	for l: Array in (Coach as GDScript).get_script_constant_map().get("LESSONS", []):
		keys["lesson_" + String(l[0])] = Coach.words(String(l[2]), false).replace("\n", " ")
	keys["safe"] = (Hud as GDScript).get_script_constant_map().get("SAFE", "")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	# (counted as its pages count)
	var atlas := Atlas.new()
	atlas.setup(meta, EdgeSet.new())
	var d := {
		"controls": {"head": "Hold it, then let go", "rows": rows(), "more": more(), "late": has.get("LATE", ""), "tricks": tricks(), "recipes": recipes(), "wheels": wheels(), "pages": keys},
		"numbers": {"obstacles": atlas.groups.size(), "gaps": atlas.gaps.size(), "goals": Goals.LIST.size(), "lessons": Coach.LESSONS.size(), "districts": atlas.zones.size()},
		"colours": {"cream": Ink.CREAM.to_html(false), "soft": Ink.SOFT.to_html(false), "dim": Ink.DIM.to_html(false), "rust": Ink.RUST.to_html(false), "dark": Ink.DARK.to_html(false)},
	}
	var f := FileAccess.open(opt("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify(d, " "))
	f.close()
	print("FACTS ", opt("out"))
	quit()
