extends TestCase
## The title and the page of a run that is over stand on the picture itself: nothing dark lies over it, the words carry their own edge, keep to
## the left and to the foot, and leave it to whoever skates there. (The brief: the calm of a skate film's titles, not a game's dashboard; the
## coordinator: no dark gradients where the picture can carry the words.) Written before it.

const SIZES := [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(1920, 1247), Vector2(2520, 1080), Vector2(1920, 1440)]

var main: Node


func finish() -> void:
	Controls.last_device_pad = false
	super.finish()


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
	await _f(10)


func _written(at: Vector2) -> Array:
	var s: Screens = main.screens
	s.set_anchors_preset(Control.PRESET_TOP_LEFT)
	s.size = at
	await _f(2)
	s.tick(0.4)
	Ink.spy = []
	s.redraw_all()
	await _f(2)
	var out: Array = Ink.spy
	Ink.spy = null
	return out.filter(func(w): return w[2] > 0.05 and String(w[0]).strip_edges() != "")


static func lum(c: Color) -> float:
	var v := c.srgb_to_linear()
	return 0.2126 * v.r + 0.7152 * v.g + 0.0722 * v.b


static func least(col: Color, under: Color) -> float:
	var out := 99.0
	for bg: Color in [Color.WHITE, Color.BLACK]:
		var u := bg.blend(under)
		var x := lum(u.blend(col))
		var y := lum(u)
		out = minf(out, (maxf(x, y) + 0.05) / (minf(x, y) + 0.05))
	return out


func _carried(what: String, w: Array) -> void:
	for e: Array in w:
		# (the name: the logo has no edge, by order of the one whose it is, and the word beside it has none either: both stand on the shade of the picture's left, and how far they stand out from what is there is measured in
		# pictures over every start, tools/ui/name_look.py: 3:1 everywhere, 4.5:1 at 98 to 100 % of the points)
		if e[0] in Ink.game_name():
			continue
		check(e[5] != null, "%s: '%s' has an edge of its own" % [what, e[0]])
		if e[5] != null:
			check(least(e[4], e[5]) >= 4.5, "%s: '%s' can be read on anything: %.1f" % [what, e[0], least(e[4], e[5])])
		check(int(e[3]) >= Ink.SMALL or e[5] == Ink.PLATE, "%s: '%s' is large enough: %d" % [what, e[0], int(e[3])])
		check(e[6] != Ink.reg and e[6] != Ink.text, "%s: '%s' is not thin" % [what, e[0]])
	for i in w.size():
		for j in i:
			check(not (w[i][1] as Rect2).grow(-2.0).intersects((w[j][1] as Rect2).grow(-2.0)), "%s: '%s' does not lie on '%s'" % [what, w[i][0], w[j][0]])


func test_the_title() -> void:
	await _game()
	main.stage.meta["spawns"] = [{"id": "start", "name": "Head of the fish ladder", "pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.6}, {"id": "b", "name": "Foot of the haul road", "pos": [4.0, 0.0, 6.0], "dir": [1, 0, 0], "speed": 4.6}]
	main.scores.starts = {"start": {"run": 128450, "line": 100, "spots": []}}
	main.go("title")
	check(not main.screens.frost.visible, "nothing dark, and nothing blurred")
	for at: Vector2 in SIZES:
		for pad: bool in [false, true]:
			Controls.last_device_pad = pad
			for sel: int in [0, 3]:
				main.screens.sel = sel
				var w := await _written(at)
				_carried("%s" % str(at), w)
				for e: Array in w:
					var r: Rect2 = e[1]
					check(Rect2(Vector2.ZERO, at).grow(-24.0).encloses(r), "%s: '%s' is inside: %s" % [str(at), e[0], str(r)])
					# he skates right of the middle
					check(r.end.x < at.x * 0.52 or r.position.y > at.y - 110.0, "%s: '%s' is at the left, or at the foot: %s" % [str(at), e[0], str(r)])
				var list: Array = w.map(func(x): return x[0])
				check(list.has("EVERY") and list.has("SKATER") and list.any(func(x): return String(x).contains("Head of the fish ladder")) and list.any(func(x): return String(x).contains("128,450")), "%s: %s" % [str(at), str(list)])


func _fake(n: int) -> Dictionary:
	var items: Array = []
	for i in n:
		items.append({"name": "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind", "pts": 1834, "at": float(i)})
	return {"total": 128450, "best_before": 99000, "best_line": {"value": 35267, "base": 3206, "mult": 11, "items": items, "spots": [1, 2, 3]}, "longest": n, "falls": 4, "lost": 45210, "air": 3.0, "air_on": "Basin East Wall",
		"gaps_total": 25, "gaps_found": 9, "new_gaps": ["Basin Hip Transfer", "Outfall Hip Transfer", "x"], "gaps_lost": ["Flip Gap"], "spots_total": 182, "spots_found": 88, "best_spots": ["Gauge Rail", "Planter One", "The Weighbridge"],
		"start": "Head of the fish ladder", "start_before": 88000,
		"goals": [{"text": "Down the Balcony Sixteen and into Pit One", "done": true}, {"text": "Three spans of the River Parapet in one line", "done": false}, {"text": "Link the plaza to the basin", "done": false}], "goals_got": 12, "goals_total": 60}


## With the line going round behind it what it says stands on a sheet at the left, in large type, and the rest of the picture is free; with
## nothing to show it is a page like any other. (On the picture itself until the fresh critic of round 2: "white words on cream wall, sky, leaves".)
func test_the_result() -> void:
	await _game()
	# (one that only says whether it goes round)
	var rp := Replay.new()
	holder.add_child(rp)
	rp.set_process(false)
	main.mode = "result"
	for n: int in [1, 30]:
		for on: bool in [true, false]:
			main.screens.result = _fake(n)
			rp.on = on
			main.screens.replay = rp
			main.screens.open("result", [{"id": "run", "text": "Again", "value": "Head of the fish ladder"}, {"id": "watch", "text": "Watch the line"}, {"id": "lost", "text": "Watch the one you lost"}, {"id": "practice", "text": "Practice"}, {"id": "title", "text": "Title"}])
			main.screens.t = 3.0
			check(main.screens.frost.visible != on, "%s: %s" % ["the line behind it" if on else "nothing behind it", "nothing dark" if on else "a page"])
			for at: Vector2 in SIZES:
				var w := await _written(at)
				var all: Array = w.map(func(x): return x[0])
				check(all.has("128,450") and all.any(func(x): return String(x).contains("Head of the fish ladder")), "%s: %s" % [str(at), str(all)])
				if on:
					var sheet: float = main.screens.sheet_w()
					check(sheet <= at.x * 0.5, "%s: half of the picture is free: %.0f" % [str(at), sheet])
					for e: Array in w:
						check((e[1] as Rect2).end.x < sheet - 20.0, "%s: '%s' is on the sheet: %s of %.0f" % [str(at), e[0], str(e[1]), sheet])
						check(int(e[3]) >= 30 and least(e[4], Screens.SHEET) >= 4.5, "%s: '%s' can be read: %d, %.1f" % [str(at), e[0], int(e[3]), least(e[4], Screens.SHEET)])
					for i in w.size():
						for j in i:
							check(not (w[i][1] as Rect2).grow(-2.0).intersects((w[j][1] as Rect2).grow(-2.0)), "%s: '%s' does not lie on '%s'" % [str(at), w[i][0], w[j][0]])
					check(w.size() <= 22, "%s: no more than can be taken in: %d" % [str(at), w.size()])
			rp.on = false
