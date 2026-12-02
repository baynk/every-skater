extends SceneTree
## Skates every named line of design/level.md with the real simulation and reports what happened.
##   godot --headless --path game -s res://level/smoke.gd -- [--only=Water,Hall] [--level=DIR] [--out=ABS_DIR] [--roam=SECONDS] [--trace]
## --trace prints every attempt at a step that has more than one, with what happened in it.
##
## A line is a list of steps. A step has a target and something it must achieve; before each step the simulation is
## saved, and if it does not work out the step is tried again with the button pressed a little earlier or later and
## held a little shorter or longer (a player does the same). A line passes when every step works in order without a
## fall. Everything that happened is written down with place and speed.
##
## Plan coordinates (x east, y north) as in design/level.md; Godot is (x, up, -y).

const DT := 1.0 / 120.0

var lv: Level
var sim := SkaterSim.new()
var inp := SimInput.new()
var log: Array = []              # events of the attempt in progress
var t := 0.0
var why := ""
var sim_ticks := 0
var trace := false
var _fresh: Array


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var opt := {}
	for a in OS.get_cmdline_user_args():
		var k := a.trim_prefix("--").split("=", true, 1)
		opt[k[0]] = k[1] if k.size() > 1 else "1"
	lv = Level.new()
	lv.auto_load = false
	lv.visuals = false
	if opt.has("level"):
		lv.dir = String(opt.level).trim_suffix("/") + "/"
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	sim.setup(WorldQuery.new(lv.get_world_3d()), lv.edges)
	sim.stay_down = true
	sim.water = lv.meta.get("water", [])
	_fresh = sim.save()
	var only: PackedStringArray = opt.get("only", "").split(",", false)
	trace = opt.has("trace")
	var out: Array = []
	var text := PackedStringArray()
	var t0 := Time.get_ticks_msec()
	for line in _lines():
		if only.size() > 0 and not _wanted(line.name, only):
			continue
		var r := _skate(line)
		out.append(r)
		for s in _report(r):
			print(s)
			text.append(s)
	for more: Array in [["Spawns", _spawns], ["Starts lead somewhere", _starts], ["Fish pools", _pools], ["Haul road ends", _haul]]:
		if only.is_empty() or _wanted(more[0], only):
			var r: Dictionary = more[1].call()
			out.append(r)
			for s in _report(r):
				print(s)
				text.append(s)
	var passed := 0
	for r in out:
		passed += 1 if r.ok else 0
	var tail := "SMOKE: %d of %d lines skated to the end; %d simulation ticks in %.0f s" % [passed, out.size(), sim_ticks, (Time.get_ticks_msec() - t0) / 1000.0]
	print(tail)
	text.append(tail)
	if opt.has("roam"):
		var rr := _roam(float(opt.roam))
		out.append(rr)
		for s in rr.text:
			print(s)
			text.append(s)
	var dir: String = opt.get("out", ProjectSettings.globalize_path("res://").path_join("../work/level"))
	DirAccess.make_dir_recursive_absolute(dir)
	var tag := "" if only.is_empty() else "_" + "_".join(only)
	FileAccess.open(dir.path_join("smoke%s.txt" % tag), FileAccess.WRITE).store_string("\n".join(text) + "\n")
	FileAccess.open(dir.path_join("smoke%s.json" % tag), FileAccess.WRITE).store_string(JSON.stringify(out, "\t"))
	quit(0 if passed == out.size() else 1)


## Nobody trips over the place he starts from: doing nothing and only pushing, at every spawn, there is no bump in the
## first 3 s and no fall in the first 6 s (4 s and 10 s at the first one, which leads over the Weighbridge by itself).
func _spawns() -> Dictionary:
	var steps: Array = []
	var ok := true
	for s in lv.meta.spawns:
		for mode in ["nothing", "pushing"]:
			sim.reset(Level.v3(s.pos), Level.v3(s.dir), s.get("speed", 4.6))
			sim.events.clear()
			inp.clear()
			t = 0.0
			log = []
			why = ""
			var good := true
			var first: bool = s.id == "start"
			var rolled_over := -1.0
			while t < (10.0 if first else 6.0):
				inp.y = 1.0 if mode == "pushing" else 0.0
				_tick()
				if _fell():
					good = false
					break
				if rolled_over < 0.0 and sim.state == SkaterSim.S.RIDE and lv.group_name(sim.surf_group) == "The Weighbridge":
					rolled_over = t
				if t < (4.0 if first else 3.0):
					var up_it := false                # the wheels touch the pad's edge on the way up it, which is as it should be
					for e in log:
						up_it = up_it or (first and e.e == "hop")
						if e.e in ["bump", "stumble"] or (e.e == "clip" and not up_it):
							good = false
							why = e.say
			if first and (rolled_over < 0.0 or rolled_over > 5.0):
				good = false
				why = "the Weighbridge was %s" % ("not on the way" if rolled_over < 0.0 else "reached after %.1f s" % rolled_over)
			ok = ok and good
			steps.append({"step": "%s, %s" % [s.name, mode], "ok": good, "why": why, "par": {}, "v": snappedf(sim.vel.length(), 0.01), "t": snappedf(t, 0.01), "at": _plan(sim.pos), "events": log.duplicate(true)})
	return {"name": "Spawns: nobody trips over the place he starts from", "ok": ok, "steps": steps, "time": 0.0}


## Every start leads somewhere: whoever only pushes meets the first thing (ground ten degrees steep, or a quarter of a second of air) within 5 s, and of three
## who set off half a degree apart at most one falls in the first 10 s. (A tour on 26 November: nine of eighteen starts led along a flat floor into a wall.)
func _starts() -> Dictionary:
	var steps: Array = []
	var ok := true
	for s in lv.meta.spawns:
		var firsts := PackedFloat32Array()
		var falls := PackedStringArray()
		for deg: float in [-0.5, 0.0, 0.5]:
			sim.reset(Level.v3(s.pos), Level.v3(s.dir).rotated(Vector3.UP, deg_to_rad(deg)), s.get("speed", 4.6))
			sim.events.clear()
			inp.clear()
			t = 0.0
			log = []
			why = ""
			var first := 99.0
			var off := 0.0
			while t < 10.0 and not _fell():
				inp.y = 1.0
				_tick()
				off = off + DT if sim.state == SkaterSim.S.AIR else 0.0
				if first > 10.0 and (off > 0.25 or (sim.state == SkaterSim.S.RIDE and sim.up.y < 0.985 and sim.surf_group > 0)):
					first = t
			firsts.append(first)
			if _fell():
				falls.append("%.1f s at %s, %s" % [t, _plan(sim.pos), why])
		var good := maxf(firsts[0], maxf(firsts[1], firsts[2])) < 5.0 and falls.size() < 2
		ok = ok and good
		steps.append({"step": s.name, "ok": good, "why": "first thing after %.1f, %.1f, %.1f s; falls: %s" % [firsts[0], firsts[1], firsts[2], "none" if falls.is_empty() else "; ".join(falls)], "par": {}, "v": snappedf(sim.vel.length(), 0.01), "t": snappedf(firsts[1], 0.01), "at": _plan(sim.pos), "events": []})
	return {"name": "Starts lead somewhere: the first thing within 5 s", "ok": ok, "steps": steps, "time": 0.0}


## Whoever stands in a fish pool, facing anywhere, rolls out of it downstream without a jump, a stumble or a fall.
func _pools() -> Dictionary:
	var steps: Array = []
	var ok := true
	for k in 7:
		var n := 0
		var bad := PackedStringArray()
		for x: float in [-46.2, -44.5, -42.8]:
			for h in 8:
				var y0 := 33.0 - 6.6 * k - 3.0
				var end := 33.0 - 6.6 * (k + 1) - 0.8
				var q := WorldQuery.new(lv.get_world_3d())
				if not q.ray(_p(x, y0, 5.4), _p(x, y0, 0.0)):
					bad.append("no floor at %.1f, %.1f" % [x, y0])
					continue
				var a := deg_to_rad(45.0 * h + 4.0)
				sim.reset(q.hit_pos, Vector3(sin(a), 0, cos(a)), 1.0)
				sim.events.clear()
				inp.clear()
				t = 0.0
				log = []
				why = ""
				n += 1
				var got := false
				while t < 9.0:
					inp.y = 1.0
					inp.x = _steer(_p(x * 0.6 - 44.5 * 0.4, end - 2.0, sim.pos.y)) if t > 0.2 and sim.state == SkaterSim.S.RIDE else 0.0
					_tick()
					if _fell():
						break
					if -sim.pos.z < end and sim.state == SkaterSim.S.RIDE:
						got = true
						break
				for e in log:
					if e.e == "stumble":
						got = false
						why = e.say
				if not got:
					bad.append("from %.1f, %.1f heading %d: %s at %s" % [x, y0, 45 * h, why if why != "" else "still there", _plan(sim.pos)])
		ok = ok and bad.is_empty()
		steps.append({"step": "pool %d, %d of %d ways" % [k + 1, n - bad.size(), n], "ok": bad.is_empty(), "why": "; ".join(bad.slice(0, 3)), "par": {}, "v": 0.0, "t": 0.0, "at": "", "events": []})
	return {"name": "Fish pools: rolled out of from anywhere", "ok": ok, "steps": steps, "time": 0.0}


## The ends of the Haul Road's parapets and kerb that face up the road: whoever rolls straight at one, doing nothing, is neither
## stopped nor thrown, and goes on over it. [obstacle, where across, where he starts, what he must get past]
func _haul() -> Dictionary:
	var steps: Array = []
	var ok := true
	for w: Array in [["Haul Parapet Middle", [60.2, 60.5, 60.8], 44.2, 38.0], ["Haul Parapet Bottom", [60.2, 60.5, 60.8], 16.6, 9.0], ["Haul Kerb", [66.66, 66.75, 66.84], 45.2, 38.0]]:
		for v: float in [3.5, 5.5, 7.5]:
			for x: float in w[1]:
				var q := WorldQuery.new(lv.get_world_3d())
				q.ray(_p(x, w[2], 8.0), _p(x, w[2], 0.0))
				sim.reset(q.hit_pos, Vector3(0, 0, 1), v)
				sim.events.clear()
				inp.clear()
				t = 0.0
				log = []
				why = ""
				var good := true
				while t < 6.0 and -sim.pos.z > w[3]:
					_tick()
					if _fell():
						good = false
						break
				if good and -sim.pos.z > w[3]:
					good = false
					why = "still at %s" % _plan(sim.pos)
				for e in log:
					if e.e in ["stumble", "bump", "clip"]:
						good = false
						why = e.say
				if good and absf(sim.pos.x - x) > 1.2:
					good = false
					why = "thrown aside to %s" % _plan(sim.pos)
				ok = ok and good
				steps.append({"step": "%s at x %.2f, %.1f m/s" % [w[0], x, v], "ok": good, "why": why, "par": {}, "v": snappedf(sim.vel.length(), 0.01), "t": snappedf(t, 0.01), "at": _plan(sim.pos), "events": log.duplicate(true)})
	# and from the end of one parapet's grind an ollie leads into the next one's, at any ordinary speed, before he is on the ground again
	for v: float in [5.0, 5.5, 6.0, 6.5, 7.0, 7.5]:
		var got := false
		for load: float in [0.25, 0.42, 0.12]:
			for before: float in [0.05, 0.25, 0.5, 0.8]:
				got = _over_the_gap(v, load, before)
				if got:
					break
			if got:
				break
		ok = ok and got
		steps.append({"step": "from the Middle's end into the Bottom, %.1f m/s" % v, "ok": got, "why": why, "par": {}, "v": snappedf(sim.vel.length(), 0.01), "t": snappedf(t, 0.01), "at": _plan(sim.pos), "events": log.duplicate(true)})
	return {"name": "Haul road ends: nobody meets the end of a block going down", "ok": ok, "steps": steps, "time": 0.0}


## Comes down on the Haul Parapet Middle's road side 3 m before its lower end with LOCK held, pops `before` metres before that end and holds LOCK again.
func _over_the_gap(v: float, load: float, before: float) -> bool:
	var P: EdgeSet.Poly = null
	for e: EdgeSet.Poly in lv.edges.polys:
		if e.name == "Haul Parapet Middle" and e.length > 5.0 and absf(e.pts[0].x - 61.0) < 0.1:
			P = e
	if P == null:
		why = "no such edge"
		return false
	var down := P.pts[-1].z > P.pts[0].z
	var at: Array = lv.edges.at(P.id, P.length - 3.0 if down else 3.0)
	var tan: Vector3 = at[1] * (1.0 if down else -1.0)
	var vup := tan.cross(Vector3.UP).normalized().cross(tan).normalized()
	sim.restore(_fresh)
	sim.reset(at[0], Vector3(tan.x, 0, tan.z).normalized(), 0.0, 7)
	var vel := tan * v - vup * 1.6
	sim.pos = at[0] - vel * 0.06
	sim.up = vup
	sim.fwd = tan
	sim.vel = vel
	sim.surf = "concrete"
	sim.surf_group = 0
	sim._in = inp
	inp.clear()
	sim._to_air("pop")
	sim.events.clear()
	inp.lock = true
	t = 0.0
	log = []
	why = "no lock on the first"
	var popped := false
	while t < 3.0:
		if sim.state == SkaterSim.S.GRIND:
			inp.lock = popped
			inp.x = clampf(-(3.0 * sim.bal + 1.4 * sim.bal_v), -1.0, 1.0)
			var left := (-12.0 - 5.0) - sim.pos.z           # plan y 17: the Middle's lower end
			if not popped:
				inp.pop = left <= before + v * (load + 0.025) and left > before + 0.025 * v
				if left <= before + 0.025 * v:
					popped = true
					inp.pop = false
					inp.x = _side_of("Haul Parapet Bottom")
		else:
			inp.x = _side_of("Haul Parapet Bottom") if popped else 0.0
			inp.lock = true
			if sim.state == SkaterSim.S.RIDE and t > 0.3:
				why = "on the ground first, at %s" % _plan(sim.pos)
				return false
		_tick()
		if _fell():
			return false
		if popped and _had("lock", "Haul Parapet Bottom"):
			why = ""
			return true
	why = "no lock"
	return false


func _wanted(n: String, only: PackedStringArray) -> bool:
	for o in only:
		if n.to_lower().begins_with(o.to_lower()):
			return true
	return false


# ---- running ------------------------------------------------------------------------------

func _skate(line: Dictionary) -> Dictionary:
	var s: Array = line.start
	var q := WorldQuery.new(lv.get_world_3d())
	var p := _p(s[0], s[1], 14.0 if s.size() < 5 else s[4])
	var g := p
	if q.ray(p, p + Vector3.DOWN * 30.0):
		g = q.hit_pos
	sim.reset(g, Vector3(s[2], 0, -s[3]).normalized(), line.get("speed", 5.0))
	sim.events.clear()
	inp.clear()
	t = 0.0
	var done: Array = []
	var ok := true
	var all: Array = []
	for st in line.steps:
		var start := sim.save()
		var t_start := t
		var best := {}
		for par in _params(st):
			sim.restore(start)
			inp.clear()
			t = t_start
			log = []
			why = ""
			var good := _do(st, par)
			if trace:
				_print_attempt(st, par, good)
			best = {"step": _name(st), "ok": good, "why": why, "par": par, "v": snappedf(sim.vel.length(), 0.01), "t": snappedf(t, 0.01), "at": _plan(sim.pos), "events": log.duplicate(true)}
			if good:
				break
		done.append(best)
		all.append_array(best.events)
		if not best.ok:
			ok = false
			break
	return {"name": line.name, "ok": ok, "steps": done, "time": snappedf(t, 0.01)}


func _print_attempt(st: Dictionary, par: Dictionary, good: bool) -> void:
	var ev := PackedStringArray()
	for e in log:
		ev.append("%.2f %s %s" % [e.t, e.at, e.say])
	print("      %s %s %s %s  %.1f m/s at %s" % ["ok" if good else "--", _name(st), par, why, sim.vel.length(), _plan(sim.pos)])
	for x in ev:
		print("            " + x)


func _report(r: Dictionary) -> PackedStringArray:
	var o := PackedStringArray()
	o.append("%s  %s  (%.1f s)" % ["PASS" if r.ok else "FAIL", r.name, r.time])
	for s in r.steps:
		var ev := PackedStringArray()
		for e in s.events:
			ev.append(e.say)
		o.append("   %s %-34s %5.1f m/s at %s  %s%s" % ["ok " if s.ok else "NO ", s.step, s.v, s.at, ("" if s.par.is_empty() else str(s.par).replace("\"", "")), ("" if s.ok else "  <- " + s.why)])
		if not ev.is_empty():
			o.append("        " + "; ".join(ev))
	return o


func _tick() -> void:
	sim.tick(inp, DT)
	sim_ticks += 1
	t += DT
	for e in sim.events:
		var d: Dictionary = e.duplicate()
		d.say = _say(d)
		d.t = snappedf(t, 0.01)
		d.at = _plan(sim.pos)
		if d.say != "":
			log.append(d)
		if d.e == "bail":
			why = "fell: " + str(d.why)
	sim.events.clear()


func _say(e: Dictionary) -> String:
	var g := lv.group_name(int(e.get("group", 0)))
	match e.e:
		"lock":
			return "locks %s on %s %.1f m/s" % [e.type, g, e.speed]
		"grind_end":
			return "grind ends (%s) after %.1f m" % [e.why, e.len]
		"pop":
			return "pops %.2f" % e.v
		"air":
			return "air off %s%s" % [g if g != "" else "ground", " (vert)" if e.vert else ""]
		"land":
			return "lands on %s, %.1f m/s into it, %.2f s, %.1f m, drop %.1f%s" % [g if g != "" else "ground", e.impact, e.air, e.dist, e.drop, "" if e.quality == 2 else " (quality %d)" % e.quality]
		"manual":
			return "manual on " + (g if g != "" else "ground")
		"manual_end":
			return "manual ends (%s) %.1f s" % [e.why, e.dur]
		"wall":
			return "wallride on %s %.1f m/s" % [g if g != "" else "wall", e.speed]
		"wall_end":
			return "wallride ends (%s) %.2f s" % [e.why, e.dur]
		"stumble":
			return "STUMBLE (%s)" % e.why
		"bump":
			return "bump %.1f m/s" % e.speed
		"hop":
			return "hops a step of %.2f" % e.h
		"clip":
			return "clips %.2f" % e.h
		"bail":
			return "FALL (%s)" % e.why
		"roll_off", "aim", "catch", "load", "pop_start", "push", "fakie", "revert", "revert_end":
			return ""
	return str(e.e)


func _name(st: Dictionary) -> String:
	return st.get("name", st.do)


func _p(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, z, -y)


func _plan(p: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [p.x, -p.z, p.y]


func _plan3(p: Vector3) -> String:
	return "(%.3f, %.3f, %.3f)" % [p.x, -p.z, p.y]


func _params(st: Dictionary) -> Array:
	if st.has("try"):
		return st.try
	var out: Array = []
	match st.do:
		"grind", "ollie", "manual":
			for d in st.get("early", [0.5, 0.9, 1.4, 0.2, 2.0]):
				for l in st.get("load", [0.25, 0.42, 0.12]):
					out.append({"early": d, "load": l})
		"over":
			for h in [0.45, 0.6, 0.75, 0.88]:
				out.append({"press": h})
		"go", "drop", "vert", "roll", "wall", "hold":
			out.append({})
	return out


# ---- steps --------------------------------------------------------------------------------

func _do(st: Dictionary, par: Dictionary) -> bool:
	match st.do:
		"go":
			return _go(st)
		"grind":
			return _grind(st, par)
		"ollie":
			return _ollie(st, par)
		"manual":
			return _manual(st, par)
		"drop":
			return _drop(st)
		"vert":
			return _vert(st, false, par)
		"over":
			return _vert(st, true, par)
		"wall":
			return _wallride(st, par)
		"out":
			return _out(st, par)
		"roll":
			return _roll_on(st)
		"hold":
			return _hold(st)
	why = "unknown step"
	return false


func _fell() -> bool:
	return sim.state == SkaterSim.S.BAIL


func _steer(to: Vector3) -> float:
	var d := to - sim.pos
	d -= sim.up * d.dot(sim.up)
	if d.length() < 0.05:
		return 0.0
	var a := sim.fwd.signed_angle_to(d.normalized(), sim.up)
	return clampf(-a * 2.6, -1.0, 1.0)


func _speed_input(v: float) -> float:
	var s := sim.vel.length()
	if v <= 0.0:
		return 0.0
	# (a push that has begun is finished, and hard ones go to 8.4 m/s: who wants 7.4 pushes when he has fallen under it)
	if s < v - 0.4 and v > 6.1:
		return 1.0
	if s > v + 0.5:
		return -1.0
	return 0.0


## Roll along the line from where the skater is to (x, y), until past it.
func _go(st: Dictionary) -> bool:
	var a := Vector2(sim.pos.x, sim.pos.z)
	if st.has("a"):
		a = Vector2(st.a[0], -st.a[1])
	var b := Vector2(st.to[0], -st.to[1])
	var limit: float = t + st.get("within", 12.0)
	var d := (b - a).normalized()
	while t < limit:
		_lane(a, b, st.get("v", 0.0))
		_tick()
		if _fell():
			return false
		var p := Vector2(sim.pos.x, sim.pos.z)
		if (b - p).dot(d) <= 0.0:
			var miss: float = absf((p - b).dot(d.orthogonal()))
			if miss > st.get("slack", 1.5):
				why = "passed %.1f m to the side" % miss
				return false
			return _expect(st)
		if sim.state == SkaterSim.S.RIDE and sim.vel.length() < 0.35 and st.get("v", 1.0) > 0.0 and t > limit - st.get("within", 12.0) + 2.5:
			why = "stuck at %s" % _plan(sim.pos)
			return false
	why = "did not get there in time, at %s" % _plan(sim.pos)
	return false


func _lane(a: Vector2, b: Vector2, v: float) -> void:
	inp.x = 0.0
	inp.y = 0.0
	if sim.state == SkaterSim.S.GRIND:
		inp.x = clampf(-(3.0 * sim.bal + 1.4 * sim.bal_v), -1.0, 1.0)
		return
	if sim.state != SkaterSim.S.RIDE:
		return
	var p := Vector2(sim.pos.x, sim.pos.z)
	var d := (b - a).normalized()
	var s := (p - a).dot(d)
	var look := clampf(sim.vel.length() * 0.45, 1.6, 3.6)
	var q := a + d * (s + look)
	inp.x = _steer(Vector3(q.x, sim.pos.y, q.y))
	inp.y = _speed_input(v)


func _expect(st: Dictionary) -> bool:
	if st.has("z"):
		if absf(sim.pos.y - st.z) > 0.35:
			why = "height %.2f, not %.2f" % [sim.pos.y, st.z]
			return false
	if st.has("min_v") and sim.vel.length() < st.min_v:
		why = "only %.1f m/s" % sim.vel.length()
		return false
	if st.has("clean"):
		for e in log:
			if e.e in ["bump", "stumble", "clip", "hop"]:
				why = "not clean: " + str(e.say)
				return false
	if st.has("no_air"):
		for e in log:
			if e.e == "air":
				why = "left the ground"
				return false
	if st.has("fly"):
		var w := _flown(st.fly)
		if w != "":
			why = w
			return false
	return true


## Was there a flight as `f` wants it among what happened (its least seconds "air", metres "height" over the take-off, "dist" and "drop",
## its most "impact"; "vert": out of a wall; "off": the obstacle it left)? "" if there was, else the best there was.
func _flown(f: Dictionary) -> String:
	var off := ""
	var best := "no flight"
	for e in log:
		if e.e == "air":
			off = lv.group_name(int(e.get("group", 0)))
		if e.e != "land":
			continue
		var bad := PackedStringArray()
		if f.has("off") and not _in_list(off, f.off):
			bad.append("left %s" % (off if off != "" else "the ground"))
		if f.has("vert") and bool(e.get("vert", false)) != bool(f.vert):
			bad.append("vert" if e.get("vert", false) else "not vert")
		for k in ["air", "height", "dist", "drop"]:
			if f.has(k) and float(e.get(k, 0.0)) < float(f[k]):
				bad.append("%s %.2f, not %.2f" % [k, float(e.get(k, 0.0)), float(f[k])])
		if f.has("impact") and float(e.impact) > float(f.impact):
			bad.append("impact %.1f, not %.1f" % [float(e.impact), float(f.impact)])
		if bad.is_empty():
			return ""
		best = ", ".join(bad)
	return best


func _had(kind: String, name: String) -> bool:
	for e in log:
		if e.e == kind and (name == "" or lv.group_name(int(e.get("group", 0))) == name or _in_list(lv.group_name(int(e.get("group", 0))), name)):
			return true
	return false


func _in_list(n: String, names: String) -> bool:
	return names.split("|").has(n if n != "" else "ground")


## Roll along the lane, load, pop `early` before the point. Returns once in the air.
func _pop_at(a: Vector2, b: Vector2, v: float, early: float, load: float, limit: float, lean_to := "") -> bool:
	var d := (b - a).normalized()
	while t < limit:
		_lane(a, b, v)
		var p := Vector2(sim.pos.x, sim.pos.z)
		var left := (b - p).dot(d)
		var sp := maxf(Vector2(sim.vel.x, sim.vel.z).dot(d), 0.5)
		if sim.loading:
			inp.y = 0.0
		if left <= early + 0.025 * sp and sim.loading:
			inp.pop = false
			if lean_to != "":
				inp.x = _side_of(lean_to)
		elif left <= early + sp * (load + 0.025):
			inp.pop = true
		elif sim.pop_wait >= 0.0 and lean_to != "":
			inp.x = _side_of(lean_to)
		_tick()
		if _fell():
			return false
		if sim.state == SkaterSim.S.AIR:
			inp.pop = false
			return true
		if left < -2.0:
			why = "never left the ground"
			return false
	why = "did not get to the take-off"
	return false


func _grind(st: Dictionary, par: Dictionary) -> bool:
	var a := Vector2(sim.pos.x, sim.pos.z)
	if st.has("a"):
		a = Vector2(st.a[0], -st.a[1])
	var b := Vector2(st.to[0], -st.to[1])
	var limit: float = t + st.get("within", 6.0)
	inp.lock = false
	if st.get("pop", true):
		if not _pop_at(a, b, st.get("v", 0.0), par.early, par.load, limit, st.on):
			return false
	inp.lock = true
	var lean: float = st.get("lean", 0.0)
	while sim.state != SkaterSim.S.GRIND:
		inp.x = lean if sim.state == SkaterSim.S.AIR else 0.0
		inp.y = 0.0
		_tick()
		if _fell():
			return false
		if t > limit or sim.state == SkaterSim.S.RIDE:
			why = "no lock (%s)" % ("landed" if sim.state == SkaterSim.S.RIDE else "time")
			return false
	if not _had("lock", st.on):
		why = "locked on something else"
		return false
	inp.lock = false
	var until: float = st.get("len", 99.0)
	var pop_off: bool = st.has("off")
	while sim.state == SkaterSim.S.GRIND:
		inp.x = clampf(-(3.0 * sim.bal + 1.4 * sim.bal_v), -1.0, 1.0)
		if pop_off and sim.grind_len > until - sim.grind_v * 0.2:
			inp.pop = true
			if sim.grind_len > until:
				inp.x = st.off
				inp.pop = false
		_tick()
		if _fell():
			return false
	inp.pop = false
	if not _ground_enough(st):
		return false
	return _to_ground(st)


## To which side the edge is that he goes for (-1, 1: the stick to it; 0: he comes down on it as he goes). Nobody is brought to an edge who does not lean to it.
func _side_of(names: String) -> float:
	var v := Vector3(sim.vel.x, 0, sim.vel.z)
	if v.length() < 0.5:
		return 0.0
	var q := sim.pos + v * 0.40
	var r := v.normalized().cross(Vector3.UP)
	var best := 1.2
	var lat := 0.0
	for P: EdgeSet.Poly in lv.edges.polys:
		if not _in_list(lv.group_name(P.group), names) and lv.group_name(P.group) != names:
			continue
		for k in P.pts.size() - 1:
			var f := clampf(EdgeSet.closest_t(P.pts[k], P.pts[k + 1], q), 0.0, 1.0)
			var c: Vector3 = P.pts[k].lerp(P.pts[k + 1], f) - q
			c.y = 0.0
			if c.length() < best:
				best = c.length()
				lat = c.dot(r)
	return 0.0 if absf(lat) < 0.06 else signf(lat)


## Metres and seconds of the longest grind, counted over edges that carry on into one another.
func _ground_enough(st: Dictionary) -> bool:
	var got := 0.0
	var secs := 0.0
	for e in log:
		if e.e == "grind_end":
			got = maxf(got, e.len)
			secs = maxf(secs, e.get("dur", 0.0))
	if got < st.get("min", 1.0):
		why = "ground only %.1f m" % got
		return false
	if secs < st.get("min_t", 0.0):
		why = "ground only %.2f s" % secs
		return false
	return true


func _to_ground(st: Dictionary) -> bool:
	var limit := t + 3.0
	inp.x = 0.0
	inp.y = 0.0
	while sim.state == SkaterSim.S.AIR:
		_tick()
		if _fell():
			return false
		if t > limit:
			why = "never came down"
			return false
	inp.lock = false
	if st.has("land") and not _had("land", st.land):
		var on := ""
		for e in log:
			if e.e == "land":
				on = lv.group_name(int(e.group))
		why = "came down on %s" % (on if on != "" else "ground")
		return false
	if st.has("not_z") and sim.pos.y > st.not_z:
		why = "still up at %.2f" % sim.pos.y
		return false
	return _expect(st)


func _ollie(st: Dictionary, par: Dictionary) -> bool:
	var a := Vector2(sim.pos.x, sim.pos.z)
	if st.has("a"):
		a = Vector2(st.a[0], -st.a[1])
	var b := Vector2(st.to[0], -st.to[1])
	if not _pop_at(a, b, st.get("v", 0.0), par.early, par.load, t + st.get("within", 6.0)):
		return false
	return _to_ground(st)


func _manual(st: Dictionary, par: Dictionary) -> bool:
	var a := Vector2(sim.pos.x, sim.pos.z)
	if st.has("a"):
		a = Vector2(st.a[0], -st.a[1])
	var b := Vector2(st.to[0], -st.to[1])
	if not _pop_at(a, b, st.get("v", 0.0), par.early, par.load, t + st.get("within", 6.0)):
		return false
	inp.lock = true
	while sim.state == SkaterSim.S.AIR:
		_tick()
		if _fell():
			return false
	if sim.state != SkaterSim.S.RIDE or sim.manual == 0 or not _had("land", st.on):
		why = "no manual on it"
		return false
	var d := (b - a).normalized()
	var start := Vector2(sim.pos.x, sim.pos.z)
	while sim.manual != 0:
		inp.y = clampf((3.0 * sim.bal + 1.4 * sim.bal_v) * (1.0 if sim.manual == 1 else -1.0), -1.0, 1.0)
		if (Vector2(sim.pos.x, sim.pos.z) - start).dot(d) > st.get("len", 2.0):
			inp.lock = false
		_tick()
		if _fell():
			return false
		if sim.state != SkaterSim.S.RIDE:
			break
	inp.lock = false
	inp.y = 0.0
	if (Vector2(sim.pos.x, sim.pos.z) - start).dot(d) < st.get("min", 1.5):
		why = "manual too short"
		return false
	return _to_ground(st)


## Roll off an edge without popping.
func _drop(st: Dictionary) -> bool:
	var a := Vector2(sim.pos.x, sim.pos.z)
	var b := Vector2(st.to[0], -st.to[1])
	var limit: float = t + st.get("within", 6.0)
	var flew := false
	while t < limit:
		_lane(a, b, st.get("v", 0.0))
		_tick()
		if _fell():
			return false
		if sim.state == SkaterSim.S.AIR:
			flew = true
			break
		if (b - Vector2(sim.pos.x, sim.pos.z)).dot((b - a).normalized()) <= 0.0:
			break
	if not flew:
		# (slow enough he drops in: down the wall on his wheels)
		if st.get("glue", false) or log.any(func(e): return e.e == "drop_in"):
			return _expect(st)
		why = "did not leave the ground"
		return false
	return _to_ground(st)


## Up a wall or bank at (x, y): come back into it, or (over) go on past the lip.
func _vert(st: Dictionary, over: bool, par: Dictionary) -> bool:
	var a := Vector2(sim.pos.x, sim.pos.z)
	if st.has("a"):
		a = Vector2(st.a[0], -st.a[1])
	var b := Vector2(st.to[0], -st.to[1])
	var limit: float = t + st.get("within", 8.0)
	var foot := sim.pos.y
	var rise: float = st.get("rise", 2.6)
	var flew := false
	while t < limit:
		_lane(a, b, st.get("v", 7.4))
		if sim.up.y < 0.9:
			inp.y = 0.0
			inp.x = 0.0
		if over and sim.up.y < 0.95 and sim.pos.y - foot > rise * par.press:
			inp.y = 1.0
		_tick()
		if _fell():
			return false
		if sim.state == SkaterSim.S.AIR and sim.air_t > 0.05:
			flew = true
			break
		if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.97 and sim.pos.y - foot > rise - 0.35:
			break                                  # rolled out on top
		if sim.vel.y < -0.5 and sim.up.y < 0.95:
			why = "ran out of speed %.2f m up" % (sim.pos.y - foot)
			return not over and st.get("short", false)
	inp.y = 0.0
	if t >= limit:
		why = "did not get to it, at %s" % _plan(sim.pos)
		return false
	if flew and not _to_ground(st):
		return false
	if over and sim.pos.y - foot < rise - 0.5:
		why = "came back down"
		return false
	return _expect(st)


## Up a bank that a push alone does not quite climb, and an ollie out of it at a share of its height.
func _out(st: Dictionary, par: Dictionary) -> bool:
	var a := Vector2(sim.pos.x, sim.pos.z)
	var b := Vector2(st.to[0], -st.to[1])
	var limit: float = t + st.get("within", 10.0)
	var foot := sim.pos.y
	while t < limit:
		_lane(a, b, st.get("v", 7.4))
		var up_to: float = sim.pos.y - foot
		if up_to > st.rise * par.at * 0.55:
			inp.pop = up_to < st.rise * par.at
			inp.y = 0.0
		_tick()
		if _fell():
			return false
		if sim.state == SkaterSim.S.AIR:
			break
		if sim.vel.y < -0.4 and up_to > 0.5:
			why = "ran out of speed %.2f m up" % up_to
			return false
	inp.pop = false
	if not _to_ground(st):
		return false
	if absf(sim.pos.y - foot - st.rise) > 0.15:
		why = "came down at %.2f of %.2f" % [sim.pos.y - foot, st.rise]
		return false
	return true


func _wallride(st: Dictionary, par: Dictionary) -> bool:
	var a := Vector2(sim.pos.x, sim.pos.z)
	var b := Vector2(st.to[0], -st.to[1])
	if not _pop_at(a, b, st.get("v", 0.0), par.get("early", 1.0), par.get("load", 0.3), t + 6.0):
		return false
	inp.lock = true
	var limit := t + 1.2
	while sim.state == SkaterSim.S.AIR and t < limit:
		_tick()
		if _fell():
			return false
	if sim.state != SkaterSim.S.WALL:
		why = "no wallride"
		return false
	if st.has("wall") and not _had("wall", st.wall):
		why = "wallride on something else"
		return false
	var since := 0.0
	while sim.state == SkaterSim.S.WALL:
		since += DT
		if par.has("off"):
			inp.pop = since > par.off - 0.12 and since <= par.off                 # off it again with a push of the legs
		_tick()
		if _fell():
			return false
	inp.pop = false
	if not st.has("on"):
		inp.lock = false
		return _to_ground(st)
	# and on to the ledge beside it with LOCK held
	limit = t + 2.0
	while sim.state == SkaterSim.S.AIR and t < limit:
		_tick()
		if _fell():
			return false
	if sim.state != SkaterSim.S.GRIND or not _had("lock", st.on):
		why = "no lock on %s" % st.on
		return false
	inp.lock = false
	while sim.state == SkaterSim.S.GRIND:
		inp.x = clampf(-(3.0 * sim.bal + 1.4 * sim.bal_v), -1.0, 1.0)
		_tick()
		if _fell():
			return false
	return _ground_enough(st) and _to_ground(st)


## Nothing but the stick as it is given (forward), for `secs` at most: passes as soon as there was a flight as st.fly wants it.
func _hold(st: Dictionary) -> bool:
	var limit: float = t + st.secs
	while t < limit:
		inp.x = st.get("x", 0.0)
		inp.y = st.get("y", 1.0)
		_tick()
		if _fell():
			return false
		if not st.get("whole", false) and sim.state == SkaterSim.S.RIDE and _had("land", "") and _flown(st.fly) == "":
			return true
	why = _flown(st.fly)
	return why == ""


func _roll_on(st: Dictionary) -> bool:
	var limit: float = t + st.secs
	while t < limit:
		inp.x = st.get("x", 0.0)
		inp.y = st.get("y", 0.0)
		if sim.state == SkaterSim.S.GRIND:
			inp.x = clampf(-(3.0 * sim.bal + 1.4 * sim.bal_v), -1.0, 1.0)
		_tick()
		if _fell():
			return false
	return _expect(st)


# ---- the lines ----------------------------------------------------------------------------

func _lines() -> Array:
	return load("res://level/lines.gd").all()


# ---- roaming ------------------------------------------------------------------------------

## Rides about from every spawn with a careless player at the controls and notes anything that should not happen:
## leaving the world, getting stuck, being inside things. A fall that takes the simulation's sliding point through a
## slope (it is only a marker for the camera) is counted apart from a skater who really leaves the world.
func _roam(secs: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var text := PackedStringArray()
	var falls := {}
	var stuck: Array = []
	var slow := 0
	var out_of_world := 0
	var out_falling := 0
	var dist := 0.0
	var ticks := 0
	var seen := {}
	for s in lv.meta.spawns:
		rng.seed = hash(s.name)
		sim.reset(Level.v3(s.pos), Level.v3(s.dir), 5.0, rng.seed)
		sim.stay_down = false
		sim.events.clear()
		inp.clear()
		var until := int(secs * 120.0)
		var trail: Array = []
		var hold := 0
		var anchor := sim.pos
		var anchor_t := 0.0
		var far := 0.0             # how far away he has been since: two places six seconds apart can be the same by chance
		var tt := 0.0
		for i in until:
			if hold <= 0:
				hold = rng.randi_range(8, 70)
				inp.x = rng.randf_range(-1.0, 1.0) if rng.randf() < 0.55 else 0.0
				inp.y = 1.0 if rng.randf() < 0.75 else 0.0
				inp.pop = rng.randf() < 0.22
				inp.lock = rng.randf() < 0.18
				inp.grab = rng.randf() < 0.05
				inp.flip = rng.randf() < 0.05
			hold -= 1
			sim.tick(inp, DT)
			ticks += 1
			tt += DT
			dist += sim.vel.length() * DT
			for e in sim.events:
				if e.e == "bail":
					falls[e.why] = falls.get(e.why, 0) + 1
			sim.events.clear()
			trail.append([tt, sim.state, sim.pos, sim.vel, sim.bail_why])
			if trail.size() > 240:
				trail.pop_front()
			if sim.pos.y < -4.5:
				if sim.state == SkaterSim.S.BAIL:
					out_falling += 1
				else:
					out_of_world += 1
					text.append("   OUT OF THE WORLD at %s from %s" % [_plan(sim.pos), s.name])
					var last := -1
					for k in range(0, trail.size()):
						var r: Array = trail[k]
						if r[1] != last or k % 24 == 0:
							text.append("        %.2f s %s %s v %s" % [r[0], SkaterSim.S.keys()[r[1]], _plan3(r[2]), _plan3(r[3])])
						last = r[1]
				trail.clear()
				sim.reset(Level.v3(s.pos), Level.v3(s.dir), 5.0, i)
			seen[Vector2i(floori(sim.pos.x / 2.0), floori(sim.pos.z / 2.0))] = true
			far = maxf(far, sim.pos.distance_to(anchor))
			if tt - anchor_t > 6.0:
				if far < 1.2 and sim.state != SkaterSim.S.BAIL:
					slow += 1
					var lv_how := _can_leave()
					if lv_how > 0:
						stuck.append("%s %s at %.2f m/s, from %s%s" % [SkaterSim.S.keys()[sim.state], _plan3(sim.pos), sim.vel.length(), s.name, " (can fall off it)" if lv_how == 1 else ""])
				anchor = sim.pos
				anchor_t = tt
				far = 0.0
	text.append("ROAM: %d spawns x %.0f s, %.1f km, %d two-metre squares visited, left the world %d times (and %d times during a fall), never further than 1.2 m away for six seconds %d times, could not get away %d times" % [lv.meta.spawns.size(), secs, dist / 1000.0, seen.size(), out_of_world, out_falling, slow, stuck.size()])
	var keys := falls.keys()
	keys.sort_custom(func(x, y): return falls[x] > falls[y])
	var fs := PackedStringArray()
	for k in keys:
		fs.append("%s %d" % [k, falls[k]])
	text.append("   falls: " + ", ".join(fs))
	for s in stuck.slice(0, 20):
		text.append("   STUCK " + s)
	return {"name": "roam", "ok": out_of_world == 0 and stuck.is_empty(), "steps": [], "time": secs, "text": text, "falls": falls, "stuck": stuck}


## From where the skater is now: does any simple thing a player would try get him 2.5 m away within five seconds?
## 0 yes; 1 only by falling over, which puts him back on his feet somewhere else; 2 no.
func _can_leave() -> int:
	var here := sim.save()
	var from := sim.pos
	var ok := false
	var fell := false
	for how in [[0.0, false], [1.0, false], [-1.0, false], [0.0, true], [1.0, true], [-1.0, true]]:
		sim.restore(here)
		inp.clear()
		for i in 600:
			inp.x = how[0] if i < 240 else 0.0
			inp.y = 1.0
			inp.pop = how[1] and i % 120 > 20 and i % 120 < 60
			sim.tick(inp, DT)
			sim.events.clear()
			if sim.state == SkaterSim.S.BAIL:
				fell = true
				break
			if sim.pos.distance_to(from) > 2.5:
				ok = true
				break
		if ok:
			break
	sim.restore(here)
	inp.clear()
	return 0 if ok else (1 if fell else 2)
