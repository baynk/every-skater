extends SceneTree
## What the light thrown back on him (ArtDirector.bounce) costs the card: the same pictures of a run drawn over and over while no time goes by, with it and without it by turns
## (gputime.gd says how it is measured).  tools/gpu.py run --what "..." -- timeout 120 godot --embedded -d --ignore-error-breaks --audio-driver Dummy --fixed-fps 60 --disable-vsync
##     --resolution 3024x1964 --path game -s ABS/tools/art/gd/light_time.gd -- --nosave=1 --warm=0 --tape=ABS.json --at=5.9,8.7 --of=bounce --times=ABS_OUT.json      (--of: bounce, beam (the rectifier's light in the air), lamps (those that go on ahead of him), event (both), far (the cards of the far trees))
## The load goes into the report by itself: other programs make every number larger, never smaller, so the fastest quarter is what counts.

var run := ""
var at: Array = []
var out := ""
var of := "bounce"
var rows: Array = []
var n := 0
var waited := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tape="):
			run = a.substr(7)
		elif a.begins_with("--at="):
			at = Array(a.substr(5).split(",")).map(func(x: String) -> float: return float(x))
		elif a.begins_with("--of="):
			of = a.substr(5)
		elif a.begins_with("--times="):
			out = a.substr(8)
	root.add_child((load("res://src/art/painter.gd") as GDScript).new())
	change_scene_to_file.call_deferred("res://src/main.tscn")
	RenderingServer.frame_post_draw.connect(_drawn)


func _process(_dt: float) -> bool:
	waited += 1
	if waited > 60 * 100:
		print("gave up waiting")
		quit()
	return false


func _drawn() -> void:
	var m := current_scene
	if m == null or m.get("mode") == null or m.mode != "run" or m.session == null or m.session.playing.is_empty():
		return
	n += 1
	if not at.is_empty() and n >= int(float(at[0]) * 60.0):
		_later.call_deferred()


func _later() -> void:
	if at.is_empty() or n < int(float(at[0]) * 60.0):
		return
	var t: float = at.pop_front()
	RenderingServer.frame_post_draw.disconnect(_drawn)
	_measure(t)
	RenderingServer.frame_post_draw.connect(_drawn)
	if at.is_empty():
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify({"run": run.get_file(), "window": [root.size.x, root.size.y], "scale": root.scaling_3d_scale, "mode": root.scaling_3d_mode, "rows": rows}, " "))
		f.close()
		quit()


func _measure(t: float) -> void:
	var art: Node3D = (load("res://src/art/art_director.gd") as GDScript).current
	var it: Array[VisualInstance3D] = []
	if of == "bounce":
		it.append(art.bounce)
	if of == "far":
		for n in (art.get_node(^"Far") as Node).get_children():
			it.append(n)
	if of in ["beam", "event"]:
		it.append(art.rectifier.get_node("Beam"))
	if of in ["lamps", "event"]:
		for l: SpotLight3D in art.ahead.find_children("*", "SpotLight3D", true, false):
			if l.visible:
				it.append(l)
	var ms: Array[Array] = [[], []]
	for block in 16:
		var on := block % 2
		for i in it:
			RenderingServer.instance_set_visible(i.get_instance(), on == 1)
		var last := 0
		for k in 40:
			RenderingServer.force_draw(false, 1.0 / 60.0)
			var now := Time.get_ticks_usec()
			if k >= 8:
				ms[on].append((now - last) / 1000.0)
			last = now
	for i in it:
		RenderingServer.instance_set_visible(i.get_instance(), i.visible)
	for q in ms:
		q.sort()
	rows.append({"at": t, "of": of, "how_many": it.size(), "without_q1": snappedf(ms[0][ms[0].size() / 4], 0.01), "with_q1": snappedf(ms[1][ms[1].size() / 4], 0.01),
		"without_median": snappedf(ms[0][ms[0].size() / 2], 0.01), "with_median": snappedf(ms[1][ms[1].size() / 2], 0.01)})
	print(rows[-1])
