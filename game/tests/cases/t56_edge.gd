extends TestCase
## What is written on the picture has nothing behind it: letters with a tight dark edge of their own, and no dark clouds (a judge with a filmer's
## eye, round 2: "the dark pads behind the HUD look like smoke or a dirty lens; with the text cropped away the stain stays"). Every word can be
## read against its own edge, whatever the picture is behind it. tests/hud_edges.gd and tools/ui/edges.py measure the same in pictures. Written
## before it.

const LEAST := 4.5               # what is written against what lies round it

var main: Node


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _game() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	await _f(6)


static func lum(c: Color) -> float:
	var v := c.srgb_to_linear()
	return 0.2126 * v.r + 0.7152 * v.g + 0.0722 * v.b


static func ratio(a: Color, b: Color) -> float:
	var x := lum(a)
	var y := lum(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


## Letters of a colour on what lies under and round them, over the brightest and the darkest picture: the less of the two.
static func least(col: Color, under: Color) -> float:
	var out := 99.0
	for bg: Color in [Color.WHITE, Color.BLACK]:
		var u := bg.blend(under)
		out = minf(out, ratio(u.blend(col), u))
	return out


## All that the display and what is seen again can have written on them: [words, where, how much is there, size, colour, what lies round it].
func _written() -> Array:
	Ink.spy = []
	for k in [1, 2]:
		main.hud.sample(k)
		await _f(2)
	main.hud._piece("coach").put(["Space: straight back on", "", 0, 0, 620, false])
	await _f(2)
	# rows that have been there longest, of a line that goes on and of one that is lost
	main.hud.out = {}
	main.hud._live = {}
	main.hud.rows = []
	for i in 12:
		main.hud.rows.append({"name": "Kickflip %d" % i, "pts": 100 + i, "why": ""})
	main.session.score.open = true
	main.hud._piece("rows").put([99])
	main.hud._piece("out").put(null)
	await _f(2)
	main.session.score.open = false
	for lost: bool in [false, true]:
		main.hud.out = {"value": 35267, "base": 3206, "mult": 11, "t": 0.0, "lost": lost, "why": "", "rows": main.hud.rows.duplicate(), "places": ["Gauge Rail", "Planter One"], "told": ""}
		main.hud.fell = {}
		main.hud._piece("out").put([lost])
		await _f(2)
	main.hud.sample(0)
	for lost: bool in [false, true]:
		main.watch.sample(true)
		var rp: Replay = main.session.replay
		rp.clip.line.lost = lost
		rp.clip.line.why = "Came down on the stairs"
		for i in 4:
			rp.items.append({"name": "Trick %d" % i, "pts": 100 + i, "at": 0.0})
		for down: bool in [false, true]:
			main.watch._piece("head").put(["line", "x", lost, down, true])
			main.watch._piece("tricks").put([lost, down])
			await _f(2)
	main.watch.sample(false)
	var out: Array = Ink.spy
	Ink.spy = null
	return out


func test_no_clouds() -> void:
	var names: Array = (load("res://src/ui/ink.gd") as GDScript).get_script_method_list().map(func(m: Dictionary) -> String: return m.name)
	check(names.has("on"), "there is a way of writing on the picture")
	for n: String in ["soft", "shade"]:
		check(not names.has(n), "nothing soft can be laid behind it: '%s'" % n)
	await _game()
	check(not main.hud._pieces.has("shade"), "no dark behind a line")


func test_every_word_has_its_edge() -> void:
	await _game()
	var w := await _written()
	check(w.size() > 60, "they are written: %d" % w.size())
	var worst := 99.0
	var what := ""
	var bare: Array = []
	for e: Array in w:
		if e.size() < 6 or e[5] == null:
			bare.append(e[0])
			continue
		var c := least(e[4], e[5])
		if c < worst:
			worst = c
			what = e[0]
	check(bare.is_empty(), "nothing round these: %s" % str(bare.slice(0, 8)))
	check(worst >= LEAST, "'%s': %.2f" % [what, worst])
	print("  %d words, the least: '%s' %.2f" % [w.size(), what, worst])


## The edge is tight: from a pixel and three quarters of 1080 round what is smallest to four round the sum, and the shadow no more than two under it.
## (One and a half to two until the fresh critic of round 2, who could not read white words on cream, sky and leaves.)
func test_tight() -> void:
	Ink.px = 1.0
	for s in [24, 26, 28, 30, 34, 36, 40, 54, 64, 76, 84, 102, 132, 160]:
		var r := Ink.rim(s) / 4.0
		check(r >= 1.7 and r <= (2.3 if s < 76 else (3.1 if s < 120 else 4.1)), "%d: an edge of %.2f" % [s, r])
		check(r <= 0.075 * s, "... and no more than it can bear: %.2f of %d" % [r, s])
	# in every window it is there: where it is thinner than a pixel and a half of the window it is nowhere quite dark
	for px: float in [0.6667, 0.8, 0.9093, 1.0, 1.3333, 2.0]:
		Ink.px = px
		for s in [30, 34, 40, 64, 76]:
			var r := Ink.rim(s) / 4.0
			check(r * px >= 1.35, "a window of %.0f lines, type of %d: an edge of %.2f pixels" % [px * 1080.0, s, r * px])
			check(r <= 3.1, "... and of no more than %.2f" % r)
	Ink.px = 1.0
	check(Ink.UNDER > 0.0 and Ink.UNDER <= 2.0, "the shadow: %.1f" % Ink.UNDER)
	check(Ink.SHADOW <= 0.3, "and thin: %.2f" % Ink.SHADOW)
	check(Ink.EDGE.a >= 0.85, "all there: %.2f" % Ink.EDGE.a)


## A key on the picture is on a plate as small as it is, with sharp edges; on a page it is as it was.
func test_keys_have_a_plate() -> void:
	check(Ink.PLATE.a >= 0.6, "it is there: %.2f" % Ink.PLATE.a)
	check(least(Ink.CREAM, Ink.PLATE) >= LEAST, "and what is on it can be read: %.2f" % least(Ink.CREAM, Ink.PLATE))
	await _game()
	Ink.spy = []
	main.hud.sample(2)
	await _f(2)
	var caps: Array = (Ink.spy as Array).filter(func(e: Array) -> bool: return e[0] in ["Space", "L", "W"])
	Ink.spy = null
	main.hud.sample(0)
	check(caps.size() >= 3, "keys: %d" % caps.size())
	for e: Array in caps:
		check(e.size() > 5 and e[5] == Ink.PLATE, "'%s' on a plate" % e[0])


## The bar that runs out, the meter and the time of what is seen again are lines with an edge: they can be seen on anything.
func test_lines_have_one_too() -> void:
	await _game()
	var hud: Hud = main.hud
	check(hud._bar_back.color.a >= 0.6, "under the bar: %.2f" % hud._bar_back.color.a)
	check(least(Color(hud._bar.color, hud._bar.color.a), hud._bar_back.color) >= LEAST, "the bar: %.2f" % least(hud._bar.color, hud._bar_back.color))
	main.go("run")
	await _f(30)
	main.session.score.on_event({"e": "lock", "type": "5050", "fs": false, "group": 1, "pos": main.session.sim.pos, "t": 0.0})
	main.session.score.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": 1})
	await _f(3)
	check(hud._bar.visible and hud._bar_back.visible, "a bar")
	var o := Rect2(hud._bar_back.position, hud._bar_back.size)
	check(o.encloses(Rect2(hud._bar.position, hud._bar.size).grow(1.0)), "in its edge: %s in %s" % [str(Rect2(hud._bar.position, hud._bar.size)), str(o)])
	# (twice as thick as it was: it is looked at at speed, from two metres)
	check(o.size.y <= 16.0, "which is thin: %.1f" % o.size.y)
