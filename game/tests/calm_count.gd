extends SceneTree
## How much the screen says in a timed run: the whole game, the real place, somebody who has never played, a tape of keys; ten times a second everything that is written is taken down with
## where it stands, how large, and what lies round it. (The fresh critic of round 3: "the screen talks all the time, small and in grey".)
##   godot --headless --fixed-fps 60 --path game -s res://tests/calm_count.gd -- --nosave --tape ABS.json [--out ABS.json] [--secs 120]
## What is counted is by the words alone, so that it can be asked of an older game too.

const EVERY := 6                 # pictures
const SIGN := ["now", "closer", "too close", "turn along", "turn left", "turn right", "faster", "slower", "not yet", "let go of W"]
const LARGE := 60                # what is smaller than that is a small word
const REASONS := ["less: ", "half pay: ", "little pay: ", "done before", "same obstacle", "in one place"]

var main: Node
var rows: Array = []


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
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
	main.play_tape(opt("tape", ""))
	main.tape_wait = 0.0
	var most := float(opt("secs", "120"))
	var hud: Control = main.hud
	var mark_was := Vector2.INF
	var mark := [0, 0, 0]        # samples it is there, jumps, pictures
	var last := Vector2.INF
	var n := 0
	while not main.session.score.over and n < 60 * 130:
		n += 1
		# (the arrow is looked at in every picture)
		var m: Control = hud._pieces["mark"] if hud._pieces.has("mark") else null
		mark[2] += 1
		if m != null and m.visible and m.modulate.a > 0.1:
			mark[0] += 1
			if last != Vector2.INF and m.position.distance_to(last) > 160.0:
				mark[1] += 1
			last = m.position
		if n % EVERY == 0:
			Ink.spy = []
			hud.redraw_all()
			await process_frame
			await process_frame
			n += 1
			var w: Array = (Ink.spy as Array).filter(func(x): return float(x[2]) > 0.25)
			Ink.spy = null
			_row(hud, w)
		else:
			await process_frame
		if 120.0 - main.session.score.time_left > most:
			break
	_say(mark)
	quit(0)


## What stands there and is not the score, the clock, the line's number and the name of its last trick.
func _row(hud: Control, w: Array) -> void:
	var sc: LineScore = main.session.score
	var trick: Dictionary = hud._trick() if hud.has_method("_trick") else {}
	var mine: Array = []
	if not trick.is_empty():
		var f: Dictionary = hud._row_fit(trick)
		mine = [String(f.name), String(f.pts)]
	var o: Dictionary = hud._out_trick() if not hud.out.is_empty() else {}
	if not o.is_empty():
		var f: Dictionary = hud._row_fit(o)
		mine.append_array([String(f.name), String(f.pts)])
	# (the name of any trick of the line, however it is cut)
	var names: Array = (hud.rows + hud.out.get("rows", [])).map(func(r): return String(r.name))
	var says: Array = []
	for x: Array in w:
		var t := String(x[0])
		if names.any(func(nm: String) -> bool: return nm.ends_with(t.trim_prefix("… "))) and t.length() > 3:
			continue
		if t in mine or t.replace(",", "").is_valid_int() or t.begins_with("× ") or t == "lost":
			continue
		if (x[1] as Rect2).position.y < 160.0 and (t.contains(":") and t.length() <= 5 or t.is_valid_float() or t == "Time"):
			continue
		if t in ["Tab", "controls and tricks"]:
			continue
		# (what lies round it: a plate, or only an edge of its own)
		says.append([t, int(x[3]), x[5] is Color and is_equal_approx((x[5] as Color).a, Ink.PLATE.a) or not x[5] is Color or (x[5] as Color).is_equal_approx(Hud.EDGE_COL), (x[1] as Rect2).position])
	rows.append({"t": snappedf(120.0 - sc.time_left, 0.01), "line": sc.open or not hud._live.is_empty(), "lesson": hud.coach != null and float(hud.coach.a) > 0.25 and not hud.coach.lying() and hud._pieces["coach"].visible, "says": says,
		"voices": _voices(hud)})


## The pieces that speak and are there.
func _voices(hud: Control) -> Array:
	var v := {}
	for k: String in hud._pieces:
		if k in ["score", "clock", "number", "rows", "paid", "paid_b", "keyline", "meter", "mark", "edgeline"]:
			continue
		var p: Control = hud._pieces[k]
		if not p.visible or p.modulate.a <= 0.25:
			continue
		# (what is lost is a figure, struck out: why he fell is the sentence)
		if k == "out" and (hud.out.is_empty() or hud.out.lost or String(hud.out.get("told", "")) == "" or not hud.fell.is_empty()):
			continue
		v["prompt" if k in ["now", "steer"] else ("fell" if k == "coach" and hud.coach.lying() else k)] = true
	return v.keys()


func _said(r: Dictionary) -> Array:
	return (r.voices as Array).filter(func(v: String) -> bool: return v != "call")


func _share(f: Callable) -> float:
	return 100.0 * rows.filter(f).size() / maxf(1.0, rows.size())


func _say(mark: Array) -> void:
	var words := 0
	var small := 0
	var bare := 0
	for r: Dictionary in rows:
		for s: Array in r.says:
			words += String(s[0]).split(" ", false).size()
			small += int(int(s[1]) < LARGE)
			bare += int(int(s[1]) < LARGE and not s[2])
	# the sign beside the line at an edge
	var sign: Array = rows.map(func(r: Dictionary) -> String:
		for s: Array in r.says:
			if s[0] in SIGN:
				return s[0]
		return "")
	var up := 0
	var turns := 0
	var worst := 0
	for i in sign.size():
		if sign[i] != "":
			up += 1
			turns += int(i > 0 and sign[i - 1] != "" and sign[i - 1] != sign[i])
		var c := 0
		for k in range(maxi(1, i - 9), i + 1):
			c += int(sign[k] != "" and sign[k - 1] != "" and sign[k] != sign[k - 1])
		worst = maxi(worst, c)
	var why := {}
	var sentences := {}
	for r: Dictionary in rows:
		for s: Array in r.says:
			sentences[s[0]] = true
			for p: String in REASONS:
				if String(s[0]).begins_with(p):
					why[s[0]] = true
	# how long a sentence stands before another is in its place
	var short: Array = []
	var since := {}
	for i in rows.size():
		var now := {}
		for s: Array in rows[i].says:
			if not s[0] in SIGN and String(s[0]).split(" ", false).size() >= 3:
				now[s[0]] = true
		for t: String in since.keys():
			if not now.has(t):
				short.append([float(rows[i].t) - float(since[t]), t])
				since.erase(t)
		for t: String in now:
			if not since.has(t):
				since[t] = rows[i].t
	short.sort()
	var n := float(rows.size())
	var out: Array = ["CALM %s: %d samples, %.1f s of the run" % [opt("tape", "").get_file(), rows.size(), float(rows[-1].t) if not rows.is_empty() else 0.0],
		"  something is said (beside score, clock, number, bar, last trick) in %.1f %% of the samples; two things and more at one time in %.1f %%; three and more in %.1f %%" % [_share(func(r): return not r.voices.is_empty()), _share(func(r): return r.voices.size() > 1), _share(func(r): return r.voices.size() > 2)],
		"  without the one large word (call): something in %.1f %%, two sentences and more at one time in %.1f %%" % [_share(func(r): return not _said(r).is_empty()), _share(func(r): return _said(r).size() > 1)],
		"  words of it on the screen: %.2f on the average; small pieces (under %d) %.2f, without a plate behind them %.2f" % [words / n, LARGE, small / n, bare / n],
		"  a lesson stands in %.1f %%; while a line is open in %.1f %%" % [_share(func(r): return r.lesson), _share(func(r): return r.lesson and r.line)],
		"  something said while a line is open: %.1f %% of the samples with a line" % (100.0 * rows.filter(func(r): return r.line and not r.voices.is_empty()).size() / maxf(1.0, rows.filter(func(r): return r.line).size())),
		"  the arrow is there in %.1f %% of the pictures; it goes somewhere else (160 px) %d times" % [100.0 * mark[0] / maxf(1.0, mark[2]), mark[1]],
		"  the sign at an edge: there in %d samples, another word %d times, at most %d times within a second" % [up, turns, worst],
		"  reasons for less: %d: %s" % [why.size(), str(why.keys())],
		"  different pieces of writing: %d; sentences (3 words and more) that stood under 1 s: %d of %d; the five shortest: %s" % [sentences.size(), short.filter(func(x): return float(x[0]) < 1.0).size(), short.size(), str(short.slice(0, 5))]]
	var by := {}
	for r: Dictionary in rows:
		for v: String in r.voices:
			by[v] = int(by.get(v, 0)) + 1
	var l: Array = []
	for v: String in by:
		l.append("%s %.1f %%" % [v, 100.0 * by[v] / n])
	out.append("  which: " + ", ".join(l))
	for s: String in out:
		print(s)
	if opt("out", "") != "":
		var f := FileAccess.open(opt("out", ""), FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
