extends SceneTree
## A first start as somebody has it who double-clicks and wants to skate: when the title is there, whether its pages answer, what the card says, when it begins, what is seen
## on the way; how long every picture takes. Real time, drawn (cold_title.py).   -- --out=DIR --nosave [--wait]   (--wait: he only looks at the title)

var main: Node
var drive: Node
var out := ""
var rows: Array = []              # [ms since the start of the program, ms of the picture, mode, placed, how far the line is, how much of the picture is there]
var marks: Array = []
var last := 0
var shots := 0


func _initialize() -> void:
	_go.call_deferred()


func _opt(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return ""


func _mark(what: String) -> void:
	marks.append([Time.get_ticks_msec(), what])
	print("MARK %.2f s  %s" % [Time.get_ticks_msec() / 1000.0, what])


func _pics(n: int) -> void:
	for i in n:
		await process_frame
		var now := Time.get_ticks_msec()
		rows.append([now, now - last, String(main.mode), main.placed, snappedf(main.screens.how_far, 0.001), snappedf(main.still.alpha(), 0.001) if main.still != null else 0.0])
		last = now


func _until(f: Callable, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > secs * 1000.0:
			return false
		await _pics(1)
	return true


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [out, shots, what], 0.9)
	shots += 1
	# (a key that is pressed between the drawing and the next picture is never "just pressed")
	await _pics(1)


## A key, and how long it takes until something is so.
func _press(k: String, what: String, f: Callable, secs := 8.0) -> void:
	var t := Time.get_ticks_msec()
	drive.send_key(k, true)
	await _pics(2)
	drive.send_key(k, false)
	var ok := await _until(f, secs)
	_mark("%s: %s after %d ms" % [what, "there" if ok else "NOT there", Time.get_ticks_msec() - t])
	t = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 400:
		await _pics(1)


var probing := false
var presses: Array = []           # ms since the start of the program of every press, as it is made, whatever the game does (a thread's clock)
var taken: Array = []             # [ms of the press, ms until the picture with the cursor somewhere else was drawn]


## Somebody who presses S every so often, as fast as he likes, in the title: what he sees of it and when. A press cannot be made in the middle of a picture from here, but the moment it would
## have been made can be: the thread notes it, and the game gets it with the next picture, as it gets one from the system's queue.
func _presser(out_: Array, lock: Mutex, stop: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	OS.delay_msec(400)
	while not stop[0]:
		lock.lock()
		out_.append(Time.get_ticks_msec())
		lock.unlock()
		OS.delay_msec(rng.randi_range(350, 1100))


func _probe(secs: float) -> void:
	var lock := Mutex.new()
	var stop := [false]
	var th := Thread.new()
	th.start(_presser.bind(presses, lock, stop))
	var done := 0
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end and not main.placed:
		lock.lock()
		var n: int = presses.size()
		var at: int = presses[done] if n > done else 0
		lock.unlock()
		if n > done and not drive.held.get("s", false):
			done = n             # (what came meanwhile is one press: the cursor moves once)
			var was: int = main.screens.sel
			drive.send_key("s", true)
			await _pics(1)
			drive.send_key("s", false)
			for i in 3:
				if main.screens.sel != was:
					break
				await _pics(1)
			await RenderingServer.frame_post_draw
			taken.append([at, Time.get_ticks_msec() - at, main.screens.sel != was])
			await _pics(1)
		else:
			await _pics(1)
	stop[0] = true
	th.wait_to_finish()


func _to(id: String, k: String) -> void:
	for i in 12:
		if main.screens.items[main.screens.sel].id == id:
			return
		drive.send_key(k, true)
		await _pics(3)
		drive.send_key(k, false)
		await _pics(3)


func _go() -> void:
	out = _opt("out")
	DirAccess.make_dir_recursive_absolute(out)
	drive = root.get_node_or_null("Drive")
	_mark("the first line of the game's own")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	last = Time.get_ticks_msec()
	await _pics(3)
	await _shot("loading")
	await _until(func() -> bool: return main.mode == "title", 240.0)
	_mark("the title (the place is %s)" % ("there" if main.placed else "not there"))
	if OS.get_cmdline_user_args().has("--probe"):
		await _probe(120.0)
		_mark("the place (%s)" % ("there" if main.placed else "not there"))
	elif OS.get_cmdline_user_args().has("--wait"):
		# (nobody presses anything: what a press would have cost is worked out from the pictures, cold_title.py)
		await _pics(20)
		await _shot("title")
		await _until(func() -> bool: return main.placed, 400.0)
		_mark("the place")
		for k in 6:
			await _pics(15)
			await _shot("place_comes")
	else:
		await _pics(20)
		await _shot("title")
		if not OS.get_cmdline_user_args().has("--at-once"):
			# a look at the settings, and back
			await _to("settings", "s")
			await _press("enter", "settings", func() -> bool: return main.mode == "settings")
			await _shot("settings")
			await _press("esc", "back on the title", func() -> bool: return main.mode == "title")
			await _to("run", "w")
		await _press("enter", "the card (or the run)", func() -> bool: return main.mode != "title")
		await _pics(12)
		await _shot("card")
		for at: float in [0.3, 0.6, 0.9]:
			if await _until(func() -> bool: return main.mode != "howto" or main.placed or main.screens.how_far > at, 200.0) and main.mode == "howto" and main.screens.how_far >= 0.0:
				await _shot("card_%d" % int(at * 100.0))
		await _until(func() -> bool: return main.placed, 200.0)
		_mark("the place")
		if main.mode == "howto" and main.screens.how_far < 0.0:
			await _pics(40)
			await _shot("card_ready")
			await _press("enter", "the run, asked for", func() -> bool: return main.mode == "run")
		await _until(func() -> bool: return main.mode == "run", 12.0)
		_mark("the run (%s)" % main.mode)
		for k in 5:
			await _pics(6)
			await _shot("run")
		await _pics(90)
		await _shot("run")
	var f := FileAccess.open(out + "/cold_title.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"marks": marks, "rows": rows, "taken": taken}))
	f.close()
	# (as the game is left: what plays is stopped before anything is freed)
	if OS.get_cmdline_user_args().has("--abrupt"):
		# (not: what is left over then is what was playing)
		quit(0)
	else:
		Buses.leave(self)
