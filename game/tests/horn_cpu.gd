extends SceneTree
## How long the pictures take to be worked out from the last two seconds of a run to a second and a half after the page of its end has come: the
## whole game, the real place, a tape, no drawing (CPU of the main thread). The frame-rate measurement of Nov 28 had six or seven late pictures there.
##   in Godot's release template (as it is delivered): tools/director/rel.sh make work/snap/screens_base
##     tools/director/rel.sh run work/snap/screens_baser --fixed-fps 60 -- --prog ../horn_cpu --nosave --tape ABS.json [--cut 35] [--out ABS.json]
##   Work is the same every time, noise is not: run it three times and take the least of every picture (tools/measure/horn.py).

## Says when it is its turn: behind each of the nodes of the game, to see which of them a picture's time goes into (--parts).
class Mark:
	extends Node
	var list: Array
	var what := ""

	func _process(_dt: float) -> void:
		list.append([what, Time.get_ticks_usec()])


var marks: Array = []
var main: Node
var rows: Array = []             # [ms, mode, over, end_wait]


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 20000:
		if main.mode == "title":
			break
		await process_frame
	main.play_tape(_arg("--tape", ""))
	var cut := float(_arg("--cut", "35"))
	var n := 0
	while main.session.score.time_left > 120.0 - cut and n < 60 * 200:
		n += 1
		await process_frame
	main.session.score.time_left = 2.2
	# (tape_tail: the game leaves by itself when the page has come: not here)
	main.tape_wait = 0.0
	if OS.get_cmdline_user_args().has("--parts"):
		for top: Node in [root, main, main.session, main.stage]:
			for ch: Node in top.get_children():
				var m := Mark.new()
				m.list = marks
				m.what = String(top.name) + "/" + String(ch.name)
				m.process_priority = ch.process_priority
				top.add_child(m)
				top.move_child(m, ch.get_index() + 1)
	var was := Time.get_ticks_usec()
	var after := 0
	for i in 60 * 12:
		await process_frame
		var now := Time.get_ticks_usec()
		rows.append([(now - was) / 1000.0, main.mode, main.session.score.over, main.end_wait])
		if OS.get_cmdline_user_args().has("--parts") and rows[-1][0] > 5.0 and main.mode == "result":
			print("  picture %d after the page: film at %.2f s, shot %d, page open for %.2f s, speed of it %s; in it: %s" % [after, main.session.replay.now - main.session.replay.t0, main.session.replay.shot, main.screens.t, main.session.replay.went,
				str(main.session.film.between(main.session.replay.now - main.session.replay.went, main.session.replay.now)).left(300)])
			var l: Array = []
			for k in range(1, marks.size()):
				l.append([marks[k][1] - marks[k - 1][1], marks[k][0]])
			l.sort_custom(func(a, b): return a[0] > b[0])
			print("    from the picture before to the first: %d us, from the last to now: %d us; %s" % [marks[0][1] - was, now - marks[-1][1], l.slice(0, 6)])
			print("    nodes %d, objects %d, static memory %.1f MB" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
		was = now
		marks.clear()
		if main.mode == "result":
			after += 1
			if after > 90:
				break
	var from := -1
	for i in rows.size():
		if rows[i][2] and from < 0:
			from = i
	var page := -1
	for i in rows.size():
		if rows[i][1] == "result" and page < 0:
			page = i
	print("HORN at picture %d, the page at %d, of %d" % [from, page, rows.size()])
	for i in range(maxi(0, from - 5), rows.size()):
		if rows[i][0] > 8.0:
			print("  %+4d from the horn (%+4d from the page): %.1f ms" % [i - from, i - page, rows[i][0]])
	var f := FileAccess.open(_arg("--out", "user://horn.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"from": from, "page": page, "ms": rows.map(func(r): return snappedf(r[0], 0.01)), "end_wait": rows.map(func(r): return snappedf(float(r[3]), 0.001))}))
	f.close()
	if OS.get_cmdline_user_args().has("--parts"):
		_parts()
	quit(0)


## What the pieces cost, one by one, with nothing else going on: the least of five.
func _parts() -> void:
	var rp: Replay = main.session.replay
	rp.stop()
	var c: Dictionary = rp.best_clip()
	_time("best_clip", func(): rp.best_clip())
	_time("hash of it", func(): c.hash())
	_time("prepared", func(): rp.prepared(c))
	print("  its length %.1f s, %d items, film %d pictures" % [float(c.t1) - float(c.t0), (c.items as Array).size(), main.session.film.size()])
	_time("begin", func(): rp._begin(c))
	rp._begin(c)
	var l: Array = []
	var done := false
	while not done:
		var t := Time.get_ticks_usec()
		done = rp._go_on(Replay.PIECE)
		l.append(snappedf((Time.get_ticks_usec() - t) / 1000.0, 0.01))
	print("  pieces of %d places: %s ms" % [Replay.PIECE, l])
	var q: Array = []
	done = false
	var all := 0
	while not done and q.size() < 4000:
		var had: int = rp._wq.queries
		var t := Time.get_ticks_usec()
		done = rp.plan(Replay.AHEAD_LOOKS)
		q.append([(Time.get_ticks_usec() - t) / 1000.0, rp._wq.queries - had])
		all += rp._wq.queries - had
	var sum := 0.0
	for x in q:
		sum += x[0]
	q.sort_custom(func(a, b): return a[0] > b[0])
	print("  %d shots, %d looks in %d pictures, %.0f ms, %.2f us a look; the slowest [ms, looks]: %s" % [rp.shots.size(), all, q.size(), sum, sum * 1000.0 / maxi(all, 1), q.slice(0, 5)])
	var t0 := Time.get_ticks_usec()
	rp.start(c)
	print("  begin to show it %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for i in 120:
		var at: float = rp.now
		var t := Time.get_ticks_usec()
		rp.update(1.0 / 60.0)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		if ms > 3.0:
			print("  picture %d of it (%.2f s, shot %d): %.2f ms; what happens: %s" % [i, rp.now - rp.t0, rp.shot, ms, str(main.session.film.between(at, rp.now)).left(200)])
	rp.stop()
	_time("open the page", func(): main._open_result())


func _time(what: String, f: Callable) -> void:
	var best := 1.0e9
	for i in 5:
		var t := Time.get_ticks_usec()
		f.call()
		best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
	print("  %-16s %.2f ms" % [what, best])
