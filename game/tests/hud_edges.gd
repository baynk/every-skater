extends SceneTree
## What the display does to the picture, in pictures, for tools/ui/edges.py, which starts this and works them out: that nothing is touched
## outside the letters' own edges, that every word stands out from its edge, and that a line of ten tricks does not darken anything.
##   godot --embedded -d ... --resolution 1280x720 --path COPY -s res://tests/hud_edges.gd -- --out DIR
## DIR gets STATE_black.png and STATE_white.png (the display alone), VIEW.png (the place alone), VIEW_STATE.png (both) and what.json.

## where the picture is taken from, what it looks at
const VIEWS := {
	"sky": [Vector3(51.49, 4.7, 34.33), Vector3(44.1, 7.4, 35.6), 62.0],
	"sun": [Vector3(-32.49, 6.5, -36.96), Vector3(-39.99, 4.8, -36.96), 62.0],
	"shade": [Vector3(-47.6, 1.9, 24.06), Vector3(-54.5, 1.7, 21.2), 62.0],
	"hall": [Vector3(6.77, 4.1, -1.17), Vector3(12.98, 3.9, -5.36), 62.0],
	"leaves": [Vector3(-21.99, 6.5, -31.5), Vector3(-24.5, 5.2, -36.0), 62.0],
}
const STATES := ["line", "lost", "practice", "replay"]
const FULL := "Switch Backside Crooked Grind"

var main: Node
var dir := ""
var cam := Camera3D.new()
var back := ColorRect.new()
var what := {"states": {}, "shapes": {}}


func _initialize() -> void:
	_go.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name_: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_png(dir.path_join(name_ + ".png"))


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[a.find("--out") + 1]
	DirAccess.make_dir_recursive_absolute(dir)
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 30000:
		if main.mode == "title":
			break
		await process_frame
	var layer := CanvasLayer.new()
	layer.layer = 0
	main.add_child(layer)
	layer.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.visible = false
	cam.far = 900.0
	main.add_child(cam)
	# something to be seen again
	main.go("run")
	await _frames(200)
	for s: String in STATES:
		main.set_process(true)
		await call("_" + s)
		main.set_process(false)
		for n: Node in [main.session, main.session.replay]:
			n.set_process(false)
			n.set_physics_process(false)
		cam.make_current()
		await _words(s)
		back.visible = true
		for c: Array in [["black", Color.BLACK], ["white", Color.WHITE]]:
			back.color = c[1]
			await _shot("%s_%s" % [s, c[0]])
		back.visible = false
		for v: String in VIEWS:
			var at: Array = VIEWS[v]
			cam.fov = float(at[2])
			cam.global_position = at[0]
			cam.look_at(at[1])
			await _frames(4)
			if s == STATES[0]:
				main.ui.visible = false
				await _shot(v)
				main.ui.visible = true
			await _shot("%s_%s" % [v, s])
		for n: Node in [main.session, main.session.replay]:
			n.set_process(true)
			n.set_physics_process(true)
		print("HUD ", s)
	what.window = [root.size.x, root.size.y]
	what.size = [main.hud.size.x, main.hud.size.y]
	var f := FileAccess.open(dir.path_join("what.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(what))
	f.close()
	quit()


## All that is written, and where.
func _words(s: String) -> void:
	Ink.spy = []
	if s == "replay":
		main.watch.redraw_all()
	else:
		main.hud.redraw_all()
	await _frames(2)
	var list: Array = []
	for e: Array in Ink.spy:
		if float(e[2]) > 0.05 and String(e[0]).strip_edges() != "":
			var r: Rect2 = e[1]
			list.append([e[0], r.position.x, r.position.y, r.size.x, r.size.y, e[2], e[3]])
	Ink.spy = null
	what.states[s] = list
	what.shapes[s] = []
	for b: ColorRect in [main.hud._bar_back]:
		if b.is_visible_in_tree():
			what.shapes[s].append([b.global_position.x, b.global_position.y, b.size.x, b.size.y])


func _put(n: String, k: Variant) -> void:
	main.hud._piece(n).put(k, 1.0)


# ---- what stands there -------------------------------------------------------------------------------

## A line of ten tricks at ten obstacles that goes on, with all that can stand there besides.
func _line() -> void:
	var sc: LineScore = main.session.score
	main.session.hold(true)
	var gs: Array = []
	for g: String in main.stage.meta.groups:
		if main.stage.group_name(int(g)) != "":
			gs.append(int(g))
	for i in 10:
		sc.on_event({"e": "lock", "type": ["5050", "nose", "smith", "board", "crook", "lip", "tailslide", "feeble", "50", "noseslide"][i], "fs": i % 2 == 0, "group": gs[i * 7], "pos": main.session.sim.pos, "t": 0.0})
		sc.on_event({"e": "grind_end", "why": "pop", "type": ["5050", "nose", "smith", "board", "crook", "lip", "tailslide", "feeble", "50", "noseslide"][i], "len": 2.0 + i * 0.7, "dur": 0.6, "group": gs[i * 7]})
	await _frames(120)
	main.hud.notice("Headwall Drop", "new", 60.0)
	main.hud.tell = {"text": "Beside the ledge: lean to it as you jump", "t": 0.3}
	await _frames(20)
	main.hud.tell = {"text": "Beside the ledge: lean to it as you jump", "t": 0.3}
	await _frames(2)
	_put("radio", ["x"] if main.radio != null and main.radio.now.has("title") else null)
	main.hud._piece("meter").position = Vector2(960, 700)
	_put("meter", [1, 0.4, 0])


## The same line, lost, with all that can be said of it.
func _lost() -> void:
	main.hud.clear_notices()
	main.hud.tell = {}
	await _frames(1)
	main.set_process(false)
	var h: Hud = main.hud
	for n: String in ["number", "rows", "tell", "note", "meter", "radio", "mark", "paid", "paid_b"]:
		_put(n, null)
	h._bar.visible = false
	h._bar_back.visible = false
	h.out = {"value": 98765, "base": 98765, "mult": 1, "t": 0.5, "lost": true, "why": "Came down on the stairs", "rows": h.rows.duplicate(), "places": []}
	h.fell = {"why": "Came down on the stairs", "tip": "For a 360 hold Space and E, then E to the landing", "t": 0.5}
	h._live = {}
	h._lift = Hud.TIP + Hud.UP
	_put("out", ["lost", 0, 0, false, 6, false])
	_put("fell", [h.fell.why, false, 0, h.fell.tip, false, 0])
	_put("coach", ["Space: straight back on", "", 0, 0, int(h._up_y()), false])


## Practice: the list of keys, a lesson, how fast he is, a word.
func _practice() -> void:
	var h: Hud = main.hud
	h._piece("out").put(null)
	h._piece("fell").put(null)
	main.go("practice")
	await _frames(40)
	main.session.hold(true)
	h.notice("Marker set. R brings you back to it", "", 60.0)
	await _frames(150)


## What is seen again, stopped, with its keys.
func _replay() -> void:
	main.session.hold(false)
	await _frames(150)
	main.go("pause")
	var c: Dictionary = main.session.replay.last_clip(20.0)
	main._watch(c, "pause")
	var rp: Replay = main.session.replay
	rp.seek(rp.t0 + 1.0)
	await _frames(10)
	rp.clip.title = "The best line of the run"
	rp.clip.line = {"value": 35267, "base": 3206, "mult": 11, "lost": false, "why": "", "items": [], "spots": []}
	rp.items = []
	for i in 6:
		rp.items.append({"name": FULL if i % 2 == 0 else "Kickflip Melon", "pts": 605 + 13 * i, "at": rp.t0 + 0.1 + 0.15 * i})
	rp.paused = true
	main.watch.wake()
	await _frames(6)
	main.watch.redraw_all()
