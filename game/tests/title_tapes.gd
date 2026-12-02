extends SceneTree
## Do the tapes that are shown behind the title (res://title/tapes.json, src/game/attract.gd) hold? Each is skated in the real place as fast as it
## goes, all of it, with the clock it was skated with: no fall, and the points it was kept with. Code 1 if one does not.
##   godot --headless --path game -s res://tests/title_tapes.gd -- [--list ABS/tapes.json] [--json ABS.json]

const TICK := 1.0 / 120.0
const BAIL := 4                  # SkaterSim.S.BAIL


func _initialize() -> void:
	_run.call_deferred()


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var attract: GDScript = load("res://src/game/attract.gd")
	var t0 := Time.get_ticks_usec()
	var path := opt("list", "res://title/tapes.json")
	var list: Array = attract.call("read", path)
	var read_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var named: Array = d.tapes if d is Dictionary else []
	# (named when there is a game to name them: before that they are no more than words)
	var st: Node = (load("res://src/game/level_stage.gd") as GDScript).new()
	root.add_child(st)
	await st.call("build")
	var s: Node = (load("res://src/game/session.gd") as GDScript).new()
	root.add_child(s)
	s.call("setup", st, (load("res://src/anim/hero.gd") as GDScript).call("build"))
	s.set("listening", false)
	var out: Array = []
	var bad := int(list.size() != named.size())
	if bad > 0:
		print("%d of %d of the list can be shown" % [list.size(), named.size()])
	for i in list.size():
		var l: Dictionary = list[i]
		var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(String(l.file)))
		s.begin(l.at, float(kept.get("seconds", 120.0)))
		s.play(l.tape, l.get("downs"))
		s.running = false
		var falls: Array = []
		var t1 := Time.get_ticks_usec()
		var most := int(float(l.to) / TICK)
		var all: int = l.tape.size() / 3
		for k in all:
			s.step(TICK, false)
			if int(s.sim.state) == BAIL and (falls.is_empty() or s.ticks - int(falls[-1]) > 400):
				falls.append(s.ticks)
		var ms := (Time.get_ticks_usec() - t1) / 1000.0
		var in_part: Array = falls.filter(func(x: int) -> bool: return x <= most)
		var total: int = s.score.total + s.score.value()
		var ok: bool = in_part.is_empty() and (not kept.has("total") or int(kept.total) == total or not falls.is_empty())
		bad += int(not ok)
		out.append({"file": String(l.file).get_file(), "from": l.from, "to": l.to, "falls_s": falls.map(func(x: int) -> float: return snappedf(x * TICK, 0.1)), "total": total, "kept": kept.get("total"), "ms_per_tick": snappedf(ms / all, 0.001), "holds": ok})
		print("%s %.1f-%.1f s: %s (%d points, kept with %s; %.3f ms a tick%s)" % [String(l.file).get_file(), l.from, l.to, "holds" if ok else "DOES NOT HOLD", total, str(kept.get("total")), ms / all,
			"; falls at %s s" % str(out[-1].falls_s) if not falls.is_empty() else ""])
	print("%d tapes, %d faults; the list takes %.1f ms to read" % [list.size(), bad, read_ms])
	if opt("json", "") != "":
		var f := FileAccess.open(opt("json", ""), FileAccess.WRITE)
		f.store_string(JSON.stringify({"read_ms": read_ms, "tapes": out}, " "))
		f.close()
	quit(mini(bad, 1))
