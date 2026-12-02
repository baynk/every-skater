extends SceneTree
## Flies every named gap of meta.json with the real simulation and asks the real score what it was worth.
##   godot --headless --path game -s res://level/gaps.gd -- [--only=NAME] [--level=DIR] [--out=FILE] [--trace]
##
## Where people would come from: for a take-off that is a box, anywhere in it, towards the landing, popping where the
## ground or the box ends; for one that is an obstacle, up to its lip at all sorts of angles and speeds, and then
## nothing, a pop, or a push over the top; where it has no way up (a ledge), out of a grind along it and off its top.
## A gap passes when it is made from several places and no clean flight over it goes unpaid: every clean landing that
## began in the take-off and was not credited is listed with where it was.

const DT := 1.0 / 120.0
const NEED := 6                                  # different flights that must be credited

## The speeds that can be had at the take-off (m/s; where nothing is said, what pushing gives).
const SPEEDS := {
	"Flip Gap": [7.5, 8.5, 9.5, 10.5], "Haul Road Drop": [5.0, 6.0, 7.0], "default": [5.0, 6.2, 7.3],
}
## How far before the edge, or before the wall that is jumped over, the pop comes (m).
const EARLY := {
	"Parapet Drop": [0.9, 1.3, 1.7], "default": [0.15, 0.5, 0.9],        # (half a metre of wall, a metre thick: up before it)
}
const LIP_SPEEDS := [5.0, 6.0, 7.0, 8.0, 9.0, 10.0]

var lv: Level
var sim := SkaterSim.new()
var inp := SimInput.new()
var score := LineScore.new()
var fresh: Array
var rng := RandomNumberGenerator.new()
var wq: WorldQuery
var trace := false
var flights := 0


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var opt := {}
	for a in OS.get_cmdline_user_args():
		var k := a.trim_prefix("--").split("=", true, 1)
		opt[k[0]] = k[1] if k.size() > 1 else "1"
	trace = opt.has("trace")
	lv = Level.new()
	lv.auto_load = false
	lv.visuals = false
	if opt.has("level"):
		lv.dir = String(opt.level).trim_suffix("/") + "/"
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	wq = WorldQuery.new(lv.get_world_3d())
	sim.setup(wq, lv.edges)
	sim.stay_down = true
	sim.water = lv.meta.get("water", [])
	fresh = sim.save()
	score.setup(sim, lv.meta)
	var text := PackedStringArray()
	var bad := 0
	var t0 := Time.get_ticks_msec()
	var gaps: Array = lv.meta.gaps
	for i in gaps.size():
		var g: Dictionary = gaps[i]
		if opt.has("only") and not String(g.name).begins_with(opt.only):
			continue
		rng.seed = 100 + i
		var r := _gap(i, g)
		bad += 0 if r.ok else 1
		for s in r.text:
			print(s)
			text.append(s)
	text.append("GAPS: %d of %d pass; %d flights in %.0f s" % [gaps.size() - bad, gaps.size(), flights, (Time.get_ticks_msec() - t0) / 1000.0])
	print(text[-1])
	if opt.has("out"):
		FileAccess.open(opt.out, FileAccess.WRITE).store_string("\n".join(text) + "\n")
	quit(0 if bad == 0 else 1)


func _plan(p: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [p.x, -p.z, p.y]


func _in(p: Vector3, b: Array) -> bool:
	return LineScore._in_box(p, b)


func _from(g: Dictionary, p: Vector3, group: int) -> bool:
	return (int(g.get("from_group", 0)) != 0 and group == int(g.from_group)) or (g.has("from_box") and _in(p, g.from_box))


func _gap(i: int, g: Dictionary) -> Dictionary:
	var runs: Array = []
	if g.has("from_box"):
		_box_ways(g, runs)
	if int(g.get("from_group", 0)) != 0:
		_lip_ways(g, runs)
		_ledge_ways(g, runs)
	var n := {"flown": 0, "fell": 0, "paid": 0, "other": 0, "unpaid": 0}
	var v_paid := [99.0, 0.0]
	var where := {}
	var other := {}
	var falls := {}
	var pops := {}                               # popped so far before the edge, at that speed -> [flown, made]
	for r: Dictionary in runs:
		var f := _fly(r)
		flights += 1
		var said := false
		for a: Dictionary in f:
			if not _from(g, a.a, a.ga):
				continue
			n.flown += 1
			if String(r.act).begins_with("pop "):
				_count(pops, r, 0)
			var hit := score._gap(a.a, a.b, a.ga, a.gb, a.get("over", []))
			if not a.clean:
				n.fell += 1
				falls[a.get("why", "")] = falls.get(a.get("why", ""), 0) + 1
			elif hit.get("name", "") == g.name:
				n.paid += 1
				if String(r.act).begins_with("pop "):
					_count(pops, r, 1)
				v_paid[0] = minf(v_paid[0], a.v)
				v_paid[1] = maxf(v_paid[1], a.v)
			elif not hit.is_empty():
				n.other += 1
				other[hit.name] = other.get(hit.name, 0) + 1
			else:
				n.unpaid += 1
				var w := lv.group_name(a.gb)
				if w == "":
					w = "ground"
				if not where.has(w):
					where[w] = {"n": 0, "box": AABB(a.b, Vector3.ZERO), "eg": "", "far": -1.0}
				where[w].n += 1
				where[w].box = where[w].box.expand(a.b)
				var d := Vector2(a.b.x - a.a.x, a.b.z - a.a.z).length()
				if d > where[w].far:
					where[w].far = d
					where[w].eg = "%s to %s at %.1f m/s, %s" % [_plan(a.a), _plan(a.b), a.v, r.act]
			said = true
		if trace:
			print("   %s %s" % [r, f])
		if said:
			pass
	var ok: bool = n.paid >= NEED
	var text := PackedStringArray()
	text.append("%s %-24s %4d flown: %d paid%s, %d fell, %d other, %d unpaid" % ["ok  " if ok else "FEW ", g.name, n.flown, n.paid, " (%.1f-%.1f m/s)" % v_paid if n.paid > 0 else "", n.fell, n.other, n.unpaid])
	if not pops.is_empty():
		var row := PackedStringArray()
		var ks := pops.keys()
		ks.sort()
		for k in ks:
			row.append("%s %d/%d" % [k, pops[k][1], pops[k][0]])
		text.append("         made when popped so far before it: " + ", ".join(row))
	if not falls.is_empty():
		text.append("         fell: %s" % str(falls).replace("\"", ""))
	for k in other:
		text.append("         %3d  counted as %s" % [other[k], k])
	var keys := where.keys()
	keys.sort_custom(func(a, b): return where[a].n > where[b].n)
	for k in keys:
		var b: AABB = where[k].box
		text.append("         %3d  came down on %s, x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f; farthest %s" % [where[k].n, k, b.position.x, b.end.x, -b.end.z, -b.position.z, b.position.y, b.end.y, where[k].eg])
	return {"ok": ok, "text": text}


func _count(pops: Dictionary, r: Dictionary, made: int) -> void:
	var k := "%.1f m at %.1f m/s" % [r.early, r.v]
	if not pops.has(k):
		pops[k] = [0, 0]
	pops[k][1 if made == 1 else 0] += 1


# ---- ways to it ---------------------------------------------------------------------------

func _ground(p: Vector3, a := 0.5, b := 0.7) -> Dictionary:
	if wq.ray(p + Vector3.UP * a, p + Vector3.DOWN * b):
		return {"p": wq.hit_pos, "n": wq.hit_n}
	return {}


func _targets(g: Dictionary) -> Array:
	var out: Array = []
	if g.has("to_box"):
		var b: Array = g.to_box
		for k in 12:
			out.append(Vector3(rng.randf_range(b[0][0], b[1][0]), b[0][1], rng.randf_range(b[0][2], b[1][2])))
	if int(g.get("to_group", 0)) != 0:
		for s in lv.meta.spots:
			if int(s.group) == int(g.to_group):
				out.append(Level.v3(s.pos))
	return out


## Clear ground behind q against d, at most `most`.
func _run_up(q: Vector3, d: Vector3, most := 4.0) -> Dictionary:
	var p := q
	var run := 0.0
	while run < most:
		var h := _ground(p - d * 0.5, 0.5, 0.6)
		if h.is_empty() or h.n.y < 0.86 or absf(h.p.y - p.y) > 0.28:
			break
		if wq.ray(p + Vector3.UP * 0.3, h.p + Vector3.UP * 0.3) or wq.ray(p + Vector3.UP, h.p + Vector3.UP):
			break
		p = h.p
		run += 0.5
	return {"run": run, "p": p}


func _speeds(g: Dictionary) -> Array:
	return SPEEDS.get(g.name, SPEEDS.default)


func _box_ways(g: Dictionary, out: Array) -> void:
	var fb: Array = g.from_box
	var to := _targets(g)
	if to.is_empty():
		return
	var made := 0
	for k in 300:
		if made >= 24:
			break
		var p := Vector3(rng.randf_range(fb[0][0], fb[1][0]), fb[1][1], rng.randf_range(fb[0][2], fb[1][2]))
		if not wq.ray(p, Vector3(p.x, fb[0][1] - 0.4, p.z)) or wq.hit_n.y < 0.85:
			continue
		var q := wq.hit_pos
		var tg: Vector3 = to[rng.randi() % to.size()]
		var d := Vector3(tg.x - q.x, 0, tg.z - q.z).normalized()
		if rng.randf() < 0.6:
			d = Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z))
		else:
			d = d.rotated(Vector3.UP, deg_to_rad(rng.randf_range(-20.0, 20.0)))
		var lip := Vector3.ZERO
		var x := 0.0
		var m0 := q
		while x < 12.0:
			x += 0.1
			var m := Vector3(q.x + d.x * x, m0.y, q.z + d.z * x)
			var h := _ground(m, 0.4, 0.12)
			if h.is_empty() or h.n.y < 0.6 or h.p.x < fb[0][0] or h.p.x > fb[1][0] or h.p.z < fb[0][2] or h.p.z > fb[1][2]:
				lip = m0
				break
			m0 = h.p
		if lip == Vector3.ZERO:
			continue
		var ru := _run_up(lip, d)
		if ru.run < 2.5:
			continue
		made += 1
		for v: float in _speeds(g):
			for early: float in EARLY.get(g.name, EARLY.default):
				out.append({"p": ru.p, "d": d, "v": v, "act": "pop %.2f m before %s" % [early, _plan(lip)], "lip": lip, "early": early, "load": 0.3})


func _lip_ways(g: Dictionary, out: Array) -> void:
	var mine := int(g.from_group)
	var ways: Array = []
	for P: EdgeSet.Poly in lv.edges.polys:
		if P.group != mine:
			continue
		var s := 0.4
		while s < P.length - 0.2:
			var E: Vector3 = lv.edges.at(P.id, s)[0]
			var o := P.out_at(s)
			s += 0.8
			if o == Vector3.ZERO:
				continue
			o = Vector3(o.x, 0, o.z).normalized()
			var foot := _foot(E, o)
			if foot.is_empty():
				o = -o                              # a kicker: the way up to it is on the solid's side
				foot = _foot(E, o)
				if foot.is_empty():
					continue
			for yaw: float in [-60.0, -45.0, -30.0, -15.0, 0.0, 15.0, 30.0, 45.0, 60.0]:
				var d := (-o).rotated(Vector3.UP, deg_to_rad(yaw))
				var dist := Vector2(foot.p.x - E.x, foot.p.z - E.z).length() / cos(deg_to_rad(yaw))
				var q := E - d * dist
				var h := _ground(Vector3(q.x, foot.p.y, q.z), 1.2, 0.6)
				if h.is_empty() or h.n.y < 0.75:
					continue
				var back := _run_up(h.p, d, 1.5)
				ways.append([back.p, d, E])
	# the lip that stands out towards the landing: the group's own surface running out (kickers)
	for i in range(ways.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Array = ways[i]
		ways[i] = ways[j]
		ways[j] = t
	for w: Array in ways.slice(0, 90):
		for v: float in (_speeds(g) if SPEEDS.has(g.name) else LIP_SPEEDS):
			for act: String in ["nothing", "pop", "over"]:
				out.append({"p": w[0], "d": w[1], "v": v, "act": act, "lip": w[2], "early": 0.0, "load": 0.25})


## Off a ledge: popped out of a grind to either side, and rolled or popped off its top at all sorts of angles.
func _ledge_ways(g: Dictionary, out: Array) -> void:
	var mine := int(g.from_group)
	var ways: Array = []
	for P: EdgeSet.Poly in lv.edges.polys:
		if P.group != mine or P.closed:
			continue
		var s := 0.5
		while s < P.length - 0.1:
			var E: Vector3 = lv.edges.at(P.id, s)[0]
			var tan: Vector3 = lv.edges.at(P.id, s)[1]
			var o := P.out_at(s)
			s += 0.7
			if o == Vector3.ZERO:
				continue
			o = Vector3(o.x, 0, o.z).normalized()
			if not _foot(E, o).is_empty() or not _foot(E, -o).is_empty():
				continue
			for dirn: int in [1, -1]:
				var s0 := s - 0.7 - 1.5 * dirn
				if s0 > 0.05 and s0 < P.length - 0.05:
					for v: float in [4.0, 5.5, 7.0]:
						for x: float in [-1.0, 0.0, 1.0]:
							ways.append({"grind": P.id, "s0": s0, "s": s - 0.7, "dir": dirn, "v": v, "x": x, "act": "popped out of a grind, stick %d" % int(x), "lip": E, "early": 0.0, "load": 0.3, "d": tan * dirn})
			for yaw: float in [-70.0, -50.0, -25.0, 0.0, 25.0, 50.0, 70.0]:
				var d := o.rotated(Vector3.UP, deg_to_rad(yaw))
				var in_ := E - d * (0.15 / maxf(0.2, d.dot(o)))
				var h := _ground(in_, 0.3, 0.3)
				if h.is_empty() or h.n.y < 0.85:
					continue
				var ru := _run_up(h.p, d, 2.5)
				if ru.run < 0.5:
					continue
				for v: float in [2.0, 3.5, 5.0, 6.2]:
					for early: float in [0.0, 0.3]:
						ways.append({"p": ru.p, "d": d, "v": v, "act": "popped off its top" if early > 0.0 else "rolled off its top", "lip": E, "early": early, "load": 0.3})
	for i in range(ways.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Dictionary = ways[i]
		ways[i] = ways[j]
		ways[j] = t
	out.append_array(ways.slice(0, 500))


## Comes down on the edge from 10 cm above it and grinds.
func _on_edge(r: Dictionary) -> void:
	var at: Array = lv.edges.at(r.grind, r.s0)
	var tan: Vector3 = at[1] * r.dir
	var side := tan.cross(Vector3.UP).normalized()
	var vup := side.cross(tan).normalized()
	sim.reset(at[0], Vector3(tan.x, 0, tan.z).normalized(), 0.0, 1 + int(r.grind))
	var vel: Vector3 = tan * r.v - vup * 1.6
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


func _foot(E: Vector3, o: Vector3) -> Dictionary:
	var x := 0.15
	var last := {}
	while x < 5.0:
		var q := E + o * x
		if not wq.ray(q + Vector3.UP * 0.1, q + Vector3.DOWN * 4.5) or wq.hit_n.dot(o) < -0.2:
			break
		if last.is_empty() and wq.hit_n.y > 0.97:
			return {}                               # straight down to a floor: nothing to ride up
		last = {"p": wq.hit_pos, "n": wq.hit_n}
		if wq.hit_n.y > 0.97:
			break
		x += 0.1
	if last.is_empty() or E.y - last.p.y < 0.22:
		return {}
	return last


# ---- flying -------------------------------------------------------------------------------

## One try. Returns what was flown in it: [{a, ga, b, gb, v, clean}]
func _fly(r: Dictionary) -> Array:
	var out: Array = []
	sim.restore(fresh)
	if r.has("grind"):
		_on_edge(r)
	else:
		sim.reset(r.p, r.d, r.v)
		inp.clear()
		sim.events.clear()
	var air := {}
	var t := 0.0
	var pend := {}
	var pend_t := 0.0
	var pressed := false
	while t < 5.0:
		inp.x = 0.0
		inp.y = 0.0
		inp.pop = false
		if sim.state == SkaterSim.S.GRIND:
			inp.lock = false
			var to: float = (r.lip - sim.pos).dot(r.d)
			inp.x = float(r.get("x", 0.0)) if to < 0.06 else clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1.0, 1.0)
			inp.pop = to > 0.02 and to < r.v * r.load
		elif sim.state == SkaterSim.S.RIDE and out.is_empty() and pend.is_empty():
			var left: float = (r.lip - sim.pos).dot(r.d)
			var sp := maxf(0.5, sim.vel.length())
			if r.early > 0.0:
				inp.pop = left > r.early + 0.03 * sp and left < r.early + sp * (r.load + 0.03) and sim.up.y > 0.8
			elif r.act == "pop":
				var up_left: float = r.lip.y - sim.pos.y
				inp.pop = sim.up.y < 0.93 and up_left > 0.18 + 0.03 * maxf(sim.vel.y, 0.0)
			elif r.act == "over":
				if not pressed and sim.up.y < 0.9 and r.lip.y - sim.pos.y < 0.16 * maxf(sim.vel.y, 0.5):
					pressed = true
				inp.y = 1.0 if pressed else 0.0
		sim.tick(inp, DT)
		t += DT
		for e in sim.events:
			match e.e:
				"air":
					air = {"a": e.pos, "ga": int(e.get("group", 0)), "v": Vector2(sim.vel.x, sim.vel.z).length() if not e.vert else sim.vel.length()}
				"land":
					if not air.is_empty():
						pend = air.duplicate()
						pend.b = e.pos
						pend.gb = int(e.get("group", 0))
						pend.over = e.get("over", [])
						pend.clean = true
						pend_t = t
						air = {}
				"stumble":
					if not pend.is_empty():
						pend.clean = false
						pend.why = e.why
				"bail":
					if pend.is_empty() and not air.is_empty():
						pend = air.duplicate()
						pend.b = e.pos
						pend.gb = 0
						air = {}
					if not pend.is_empty():
						pend.clean = false
						pend.why = e.why
						out.append(pend)
						pend = {}
		sim.events.clear()
		if not pend.is_empty() and t - pend_t > 0.5:
			out.append(pend)
			break
		if sim.state == SkaterSim.S.BAIL:
			break
		if sim.vel.length() < 0.3 and t > 1.0 and sim.state == SkaterSim.S.RIDE:
			break
	return out
