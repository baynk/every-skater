extends SceneTree
## What a fall costs the processor, picture by picture, in the real game (main's measurement of Nov 28: 44 to 48 ms at the start of one and seven more
## pictures of 17 to 31 ms): the whole turn of the loop between two pictures (two ticks of the simulation and of the physics, everything that is done for
## a picture, nothing drawn), as he rides before it, in the first ten pictures of the fall, the first ten of getting up, of walking and of rolling again.
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_cost.gd -- --nosave [--falls 8] [--json ABS.json] [--most 4.0]
##   ... -- --spots 13 [--from 0] [--over 5]        every thirteenth of the 653 places of t26_where, in the game: what the dearest pictures of those falls are
##   ... -- --tape ABS.json [--over 5]       a run that was kept, in the game: its falls, and every picture that takes so many ms more than the middle one
## In the release template: tools/falls/cost.sh GAMEDIR. Of the same picture of every fall the middle one and the worst; red: the middle one of any of the first ten
## pictures is more than --most ms over riding, or the worst of any more than three times that.

const PARTS := ["fall", "up", "foot", "rolls"]
var main: Node
var drive: Node


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


func _f(n := 1) -> void:
	for i in n:
		await process_frame


func _until(mode: String, limit: int) -> bool:
	for i in limit:
		if main.drive_state().mode == mode:
			return true
		await process_frame
	return false


func _tap(k: String) -> void:
	drive.send_key(k, true)
	await _f(4)
	drive.send_key(k, false)
	await _f(2)


static func _med(v: Array) -> float:
	var s := v.duplicate()
	s.sort()
	return s[s.size() / 2] if not s.is_empty() else 0.0


func _run() -> void:
	await process_frame
	drive = root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	await _until("title", 4000)
	await _f(30)
	await _tap("enter")
	if await _until("howto", 60):
		await _f(20)
		await _tap("enter")
	await _until("run", 120)
	var s: Session = main.session
	if opt("tape", "") != "":
		await _tape(s)
		return
	if opt("spots", "") != "":
		await _spots(s)
		return
	s.listening = false
	var ride: Array = []
	var of := {}
	var late: Array = []
	for p: String in PARTS:
		of[p] = []
	var prof := OS.get_cmdline_user_args().has("--prof") and "PROF" in s.fall
	var why := ["Landed sideways", "Hit the wall", "Looped out of the manual", "Board still turning", "Came down crooked", "Went over the nose"]
	for k in int(opt("falls", "8")):
		# rolling on the plaza, at a speed
		s.begin({"pos": [-29.79, 5.0, -33.06], "dir": [0.951, 0.0, 0.309], "speed": 4.0 + 0.6 * (k % 6)}, 999.0)
		s.listening = false
		s.sim.rng.seed = 100 + k
		s.sim.push_rest = 99.0
		await _f(20)
		var last := Time.get_ticks_usec()
		for i in 40:
			await process_frame
			var now := Time.get_ticks_usec()
			ride.append((now - last) / 1000.0)
			last = now
		s.sim.bal = 1.0
		s.sim._bail(why[k % why.size()])
		var rows := {}
		for p: String in PARTS:
			rows[p] = []
		var part := "fall"
		for i in 60 * 8:
			await process_frame
			var now := Time.get_ticks_usec()
			var ms := (now - last) / 1000.0
			last = now
			var is_ := "fall" if s.fall.active and not s.fall.rising else ("foot" if s.fall.active and s.fall.walk != null else ("up" if s.fall.active else "rolls"))
			if s.sim.state != SkaterSim.S.BAIL:
				is_ = "rolls"
			part = is_
			if prof:
				var pp: Dictionary = s.fall.PROF
				if ms > _med(ride) + 3.0:
					var ks := pp.keys()
					ks.sort_custom(func(a, b): return pp[a][1] > pp[b][1])
					print("  %s fall %d t %.2f: %.1f ms  %s" % [is_, k, s.fall.t, ms, ", ".join(ks.slice(0, 22).map(func(q): return "%s %.1f (%d)" % [String(q).trim_prefix("fall."), pp[q][1] / 1000.0, pp[q][0]]))])
				pp.clear()
			if ms > _med(ride) + 8.0:
				late.append("%s %.1f ms at %.2f s" % [part, ms, i / 60.0])
			if rows[part].size() < 10:
				rows[part].append(ms)
			elif part == "rolls":
				break
		for p: String in PARTS:
			of[p].append(rows[p])
	var base := _med(ride)
	var most := float(opt("most", "4.0"))
	var red := false
	print("riding: %.2f ms (the middle one of %d pictures; nine of ten under %.2f)" % [base, ride.size(), _nine(ride)])
	var out := {"ride": base, "parts": {}}
	for p: String in PARTS:
		var mids := []
		var worst := []
		for i in 10:
			var v: Array = of[p].filter(func(r: Array) -> bool: return r.size() > i).map(func(r: Array) -> float: return r[i])
			mids.append(snappedf(_med(v), 0.1))
			worst.append(snappedf(v.max(), 0.1) if not v.is_empty() else 0.0)
		out.parts[p] = {"middle": mids, "worst": worst}
		print("%-6s middle %s worst %s" % [p, mids, worst])
		if mids.any(func(m: float) -> bool: return m > base + most) or worst.any(func(m: float) -> bool: return m > base + 3.0 * most):
			red = true
	print("more than 8 ms over riding anywhere in %d falls: %d pictures%s" % [int(opt("falls", "8")), late.size(), (": " + ", ".join(late.slice(0, 40))) if not late.is_empty() else ""])
	print("%s: at most %.1f ms over riding in the middle, three times that at worst" % ["RED" if red else "green", most])
	if opt("json", "") != "":
		var f := FileAccess.open(opt("json", ""), FileAccess.WRITE)
		f.store_string(JSON.stringify(out))
	quit(1 if red else 0)


func _spots(s: Session) -> void:
	var w: RefCounted = (load("res://tests/t26_where.gd") as GDScript).new()
	w.tree = self
	w.session = s
	w.stage = s.stage
	w.wq = s.sim.wq
	var ms: Array = []
	var dear: Array = []
	var n := 0
	for c: Dictionary in w.cases():
		if int(c.id) < int(opt("from", "0")) or (int(c.id) - int(opt("from", "0"))) % int(opt("spots", "13")) != 0:
			continue
		n += 1
		s.begin({"pos": [c.at.x, c.at.y, c.at.z], "dir": [c.dir.x, c.dir.y, c.dir.z], "speed": c.speed}, 9999.0)
		s.listening = false
		s.sim.rng.seed = 1000 + int(c.id)
		s.sim.push_rest = 99.0
		s.sim.fell_at = Vector3(0, -999, 0)
		if c.air:
			s.sim.pos = c.at
			s.sim.up = Vector3.UP
			s.sim.fwd = c.dir
			s.sim.vel = c.dir * float(c.speed) + Vector3.UP * float(c.vy)
			s.sim._to_air("drop")
			s.sim.events.clear()
			s.anim.teleport()
			s.fall.forget()
		var last := Time.get_ticks_usec()
		var down := false
		for i in 60 * 8:
			await process_frame
			var now := Time.get_ticks_usec()
			var t := (now - last) / 1000.0
			last = now
			if i / 60.0 >= float(c.wait) and not down and s.sim.state != SkaterSim.S.BAIL:
				s.sim.bal = c.bal
				s.sim._bail(c.why)
			down = down or s.sim.state == SkaterSim.S.BAIL
			if i < 4:
				continue
			var f: Fall = s.fall
			ms.append(t)
			dear.append([t, c.id, c.name, i / 60.0, f.t if f.active else -1.0, "on foot" if f.active and f.walk != null else ("up" if f.active and f.rising else SkaterSim.S.keys()[s.sim.state]), _top(f, t)])
			if down and s.sim.state != SkaterSim.S.BAIL:
				break
	var base := _med(ms)
	dear.sort_custom(func(a, b): return a[0] > b[0])
	print("%d falls, %d pictures, the middle one %.2f ms, 99 of 100 under %.2f, 999 of 1000 under %.2f" % [n, ms.size(), base, _nine(ms, 0.99), _nine(ms, 0.999)])
	for q: Array in dear.slice(0, int(opt("show", "25"))):
		print("%6.2f ms  %3d %-22s %.2f s, fall %.2f %s  %s" % q)
	quit(0)


func _tape(s: Session) -> void:
	main.play_tape(opt("tape", ""))
	var all: Array = []
	var last := Time.get_ticks_usec()
	var was := -1
	var rising := false
	var foot := false
	for i in 60 * 130:
		await process_frame
		var now := Time.get_ticks_usec()
		var f: Fall = s.fall
		var said := ""
		if s.sim.state != was:
			if s.sim.state == SkaterSim.S.BAIL:
				said = "FALLS: " + s.sim.bail_why
			elif was == SkaterSim.S.BAIL:
				said = "rolls again"
			was = s.sim.state
		if f.active and f.rising and not rising:
			said = "begins to get up"
		if f.active and f.walk != null and not foot:
			said = "on foot"
		rising = f.active and f.rising
		foot = f.active and f.walk != null
		all.append([(now - last) / 1000.0, s.sim.time, SkaterSim.S.keys()[s.sim.state], said, s.sim.pos, _top(f, (now - last) / 1000.0)])
		last = now
		if main.drive_state().mode != "run":
			break
	var ms := all.map(func(q: Array) -> float: return q[0])
	var base := _med(ms)
	print("%d pictures, the middle one %.2f ms, nine of ten under %.2f" % [ms.size(), base, _nine(ms)])
	for q: Array in all:
		if q[3] != "" or q[0] > base + float(opt("over", "5")):
			print("%7.2f s %6.2f ms %-5s %s at %s %s" % [q[1], q[0], q[2], q[3], (q[4] as Vector3).snapped(Vector3.ONE * 0.1), q[5]])
	quit(0)


func _top(f: Fall, ms: float) -> String:
	if not OS.get_cmdline_user_args().has("--prof") or not "PROF" in f:
		return ""
	var pp: Dictionary = f.get("PROF")
	var ks := pp.keys()
	ks.sort_custom(func(a, b): return pp[a][1] > pp[b][1])
	var r := ", ".join(ks.slice(0, 22).map(func(q): return "%s %.1f (%d)" % [String(q).trim_prefix("fall."), pp[q][1] / 1000.0, pp[q][0]])) if ms > float(opt("over", "5")) else ""
	pp.clear()
	return r


static func _nine(v: Array, k := 0.9) -> float:
	var s := v.duplicate()
	s.sort()
	return s[int(s.size() * k)]
