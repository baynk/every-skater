extends SceneTree
## What the game's own part of a picture (main._process: the display, the lessons, the words, what is kept) takes on a tape, and what it was in the pictures in which it was long.
##   tools/director/rel.sh run work/snap/screens_baser --fixed-fps 60 -- --prog ../main_cpu --nosave --tape ABS.json [--from 0] [--to 125] [--over 3]
##   (the whole game in the release template, the real place, nothing drawn; three runs, the least counts)

var main: Node
var rows: Array = []
var t9 := 0
var t11 := 0


class Mark:
	extends Node
	var f: Callable

	func _process(_dt: float) -> void:
		f.call()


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
	for p: int in [9, 11]:
		var m := Mark.new()
		m.process_priority = p
		m.f = func() -> void:
			if p == 9:
				t9 = Time.get_ticks_usec()
			else:
				t11 = Time.get_ticks_usec()
		root.add_child(m)
	var ov := float(_arg("--over", "3"))
	var to := float(_arg("--to", "125"))
	if OS.get_cmdline_user_args().has("--bot"):
		# (a newcomer with lessons, who does something all the time; put somewhere else every eight seconds)
		main.go("run")
		main.session.ext = _bot
	else:
		main.play_tape(_arg("--tape", ""))
		main.tape_wait = 0.0
	var was := {}
	for i in int(to * 60.0):
		var b := _state()
		if OS.get_cmdline_user_args().has("--bot") and i % 480 == 479:
			var l: Array = main.starts()
			main.session.place_at(l[(i / 480) % l.size()])
		var fed: Array = main.session.score.feed.duplicate() if main.session != null else []
		await process_frame
		if t11 <= t9 or t9 == 0:
			continue
		var ms := (t11 - t9) / 1000.0
		rows.append(snappedf(ms, 0.01))
		if ms > ov:
			var now := _state()
			var other := {}
			for k: String in now:
				if now[k] != b[k]:
					other[k] = [b[k], now[k]]
			print("LONG %6.2f s  %5.1f ms  %s; fed %s" % [i / 60.0, ms, str(other).left(420), str(fed.map(func(x): return x.k)).left(160)])
	var l := rows.duplicate()
	l.sort()
	print("AT THE END mode %s, %.1f s left, total %d, %d lines, saves %d" % [main.mode, main.session.score.time_left, main.session.score.total, main.session.score.lines.size(), main.saves])
	print("MAIN %d pictures, median %.2f ms, 99 %% %.2f, most %.2f; over %.0f ms: %d" % [l.size(), l[l.size() / 2], l[int(l.size() * 0.99)], l[-1], ov, l.filter(func(x): return x > ov).size()])
	var f := FileAccess.open(_arg("--out", "user://main_cpu.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	quit(0)


var n := 0


func _bot(inp: SimInput, _dt: float) -> void:
	n += 1
	var k := fmod(n / 120.0, 2.6)
	inp.clear()
	inp.push = k < 0.5
	inp.pop = k > 0.6 and k < 0.95
	inp.flip = k > 1.0 and k < 1.15 and int(n / 312.0) % 2 == 0
	inp.lock = k > 1.1 and k < 2.0
	inp.x = 0.6 * sin(n / 120.0 * 0.7)


func _state() -> Dictionary:
	var s: LineScore = main.session.score
	var h: Hud = main.hud
	return {"mode": main.mode, "lines": s.lines.size(), "items": s.items.size(), "gaps": s.gaps_banked.size(), "saves": main.saves, "zone": main.in_zone, "been": main.been.size(), "open": s.open, "noted": main.noted,
		"hint": h.hint, "goals": main.session.goals.count()[0], "rows": h.rows.size(), "lesson": main.coach.stands(), "asking": main.coach.asking, "fall": main.session.fall.active, "reach": str(h._reach).left(40), "draws": Piece.draws}
