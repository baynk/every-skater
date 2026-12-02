extends SceneTree
## How long does "now" stand there before the last moment at which a jump with LOCK would still take the edge? The simulation, the prompt and the grind help (aim_help.gd) in the real
## level: he rolls beside an edge, or at it on a slant, and nothing is pressed.
##   godot --headless --fixed-fps 60 --path game -s res://tests/now_try.gd [-- --n 1] [--every 3] [--seed 1]
## For every approach: when the prompt said "now" first, when the help said "it would be taken" for the last time (asked at every tick), how often "now" went and came again; and
## what it costs to ask (--cost).

const DT := 1.0 / 120.0
const Prompts := preload("res://src/ui/prompts.gd")
const Aim := preload("res://src/game/aim_help.gd")
const KINDS := ["ledge", "rail", "hubba", "pipe"]

var rng := RandomNumberGenerator.new()
var sim: SkaterSim
var wq: WorldQuery
var lv: Level
var inp := SimInput.new()
var aim: RefCounted
var _bins := {}


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	lv = Level.new()
	lv.auto_load = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	wq = WorldQuery.new(root.get_world_3d())
	sim = SkaterSim.new()
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	aim = Aim.new()
	aim.setup(sim)
	rng.seed = int(_arg("--seed", "1"))
	var at := _edges()
	var every := int(_arg("--every", "3"))
	print("now: %d places beside edges, every %d of them" % [at.size(), every])
	if OS.get_cmdline_user_args().has("--named"):
		_named(at, every, int(_arg("--n", "1")))
		quit(0)
		return
	if OS.get_cmdline_user_args().has("--words"):
		_words(at, every, int(_arg("--n", "1")))
		quit(0)
		return
	if OS.get_cmdline_user_args().has("--sign"):
		_signs(at, every, int(_arg("--n", "1")))
		quit(0)
		return
	if OS.get_cmdline_user_args().has("--why"):
		_why(at, every, int(_arg("--n", "1")))
		quit(0)
		return
	for v: float in [5.0, 7.0]:
		for how: String in ["beside it", "on a slant"]:
			_try(at, v, how, every, int(_arg("--n", "1")))
	if OS.get_cmdline_user_args().has("--cost"):
		_cost(at)
	quit(0)


# ---- why it is not yet ----------------------------------------------------------------------------------

## He rolls somewhere near an edge, in some direction, so fast: the line is there, and a jump would not take it. Which one thing, put right, makes it one that would: nearer, further off,
## along it, faster, slower? A row each: metres beside it, degrees it comes at (positive: towards it), m/s, how high the edge is, and what helped.
func _why(at: Array, every: int, n: int) -> void:
	var lit := 0
	var line := 0
	var sums := {}
	for i in range(0, at.size(), every):
		for k in n:
			var r := rng.randf_range(0.05, 2.4)
			var a := rng.randf_range(-15.0, 58.0)
			var v := rng.randf_range(1.3, 7.0)
			if not _state(at[i], r, a, v):
				continue
			if Prompts.near(sim).is_empty():
				continue
			line += 1
			if not aim.would_take().is_empty():
				lit += 1
				print("row %.2f %.0f %.1f %.2f now" % [r, a, v, (at[i][2] as Vector3).y - float(at[i][5])])
				continue
			var helps: Array = []
			for how: Array in [["closer", 0.55, a, v], ["off", 0.60, a, v], ["along", r, 4.0, v], ["faster", r, a, 5.5], ["slower", r, a, 3.5], ["along+closer", 0.55, 4.0, v], ["faster+closer", 0.55, a, 5.5], ["faster+along", r, 4.0, 5.5], ["all", 0.55, 4.0, 5.5]]:
				if how[0] == "closer" and r <= 0.55 or how[0] == "off" and r >= 0.5 or how[0] == "faster" and v >= 5.5 or how[0] == "slower" and v <= 3.5:
					continue
				if _state(at[i], how[1], how[2], how[3]) and not aim.would_take().is_empty():
					helps.append(how[0])
			print("row %.2f %.0f %.1f %.2f %s" % [r, a, v, (at[i][2] as Vector3).y - float(at[i][5]), ",".join(helps) if not helps.is_empty() else "nothing"])
			for h: String in helps:
				sums[h] = int(sums.get(h, 0)) + 1
			if helps.is_empty():
				sums["nothing"] = int(sums.get("nothing", 0)) + 1
	print("why: the line was there %d times, now %d, not yet %d: %s" % [line, lit, line - lit, sums])


## What the line at an edge says, done: POP and LOCK (and the direction) go down when it says now, POP is let go of a quarter of a second later, the direction stays down; for the lipslide it is
## pressed so long after the jump. How often what is named comes. Through the grind help, as a keyboard's hands go in the game.
func _named(at: Array, every: int, n: int) -> void:
	const R := preload("res://src/ui/recipes.gd")
	for type: String in ["5050", "nose", "50", "board", "tailslide", "noseslide", "crook", "smith"]:
		_print_named(type, _tries(at, every, n, type, -1.0))
	for late: float in [-0.25, 0.0, 0.05, 0.10, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40]:
		_print_named("lip %.2f s after" % late, _tries(at, every, n, "lip", late))


func _print_named(what: String, r: Array) -> void:
	print("named %-18s %3d of %3d; else %s" % [what, r[0], r[1], r[2]])


func _tries(at: Array, every: int, n: int, type: String, late: float) -> Array:
	const R := preload("res://src/ui/recipes.gd")
	var came := 0
	var all := 0
	var other := {}
	for i in range(0, at.size(), every):
		for k in n:
			rng.seed = hash([i, k])
			var e: Array = at[i]
			var d: Vector3 = e[3]
			var o: Vector3 = e[4]
			var v := rng.randf_range(4.0, 6.0)
			var a := deg_to_rad(rng.randf_range(0.0, 8.0))
			var dir := (d * cos(a) - o * sin(a)).normalized()
			var start: Vector3 = (e[2] as Vector3) + o * rng.randf_range(0.5, 0.85) - d * (v * 1.0)
			if not wq.ray(start + Vector3.UP * 1.0, start - Vector3.UP * 1.4) or wq.hit_n.y < 0.99 or absf(wq.hit_pos.y - float(e[5])) > 0.1:
				continue
			start = wq.hit_pos
			if wq.sweep(start + Vector3.UP * 0.6, dir * (v * 0.6), 0.25) < 1.0:
				continue
			sim.reset(start, dir, v, i + k)
			sim.push_rest = 99.0
			aim.reset()
			var right := o.dot(d.cross(Vector3.UP)) < 0.0
			var keys: Array = R.stick(type, 1 if right else -1)
			var press := -1
			var up_at := -1
			var got := ""
			for t in int(3.0 / DT):
				inp.clear()
				if press < 0 and t % 6 == 0:
					var w: Dictionary = aim.would_take()
					if not w.is_empty() and int(w.poly) == int(e[0]):
						press = t + 12
				if press >= 0 and t >= press:
					inp.lock = true
					inp.pop = t < press + 30
					if t == press + 30:
						up_at = t
					if late < 0.0 and type != "lip" or type == "lip" and (late < 0.0 or up_at >= 0 and t >= up_at + int(late / DT)):
						for q: String in keys:
							match q:
								"fwd":
									inp.y = 1.0
								"back":
									inp.y = -1.0
								"left":
									inp.x = -1.0
								"right":
									inp.x = 1.0
				aim.call("hands", inp, true)
				sim.tick(inp, DT)
				for ev in sim.events:
					if ev.e == "lock":
						got = String(ev.type)
					elif ev.e == "bail":
						got = "fell"
					elif ev.e == "land" and up_at >= 0:
						got = "ground"
				sim.events.clear()
				if got != "" or press >= 0 and t > press + 240:
					break
			if press < 0:
				continue
			all += 1
			if got == type:
				came += 1
			else:
				other[got] = int(other.get(got, 0)) + 1
	return [came, all, other]


## The word the sign has (src/ui/why_not.gd) in such places: how often which, and whether doing that alone is enough; what a question costs.
func _words(at: Array, every: int, n: int) -> void:
	var why: RefCounted = load("res://src/ui/why_not.gd").new()
	var count := {}
	var enough := {}
	var us: Array = []
	var line := 0
	var lit := 0
	for i in range(0, at.size(), every):
		for k in n:
			if not _state(at[i], rng.randf_range(0.05, 2.4), rng.randf_range(-15.0, 58.0), rng.randf_range(1.3, 7.0)):
				continue
			var now := Prompts.near(sim)
			if now.is_empty():
				continue
			line += 1
			if not aim.would_take().is_empty():
				lit += 1
				continue
			var a0: int = why.asked
			var t0 := Time.get_ticks_usec()
			var w: String = why.word(sim, {"poly": now.poly, "s": now.s, "at": now.at, "dir": now.dir}, now.right)
			var q: int = why.asked - a0
			if q > 0:
				us.append(float(Time.get_ticks_usec() - t0) / q)
			count[w] = int(count.get(w, 0)) + 1
			var key: String = {"closer": "closer", "too close": "off", "turn left": "along", "turn right": "along", "faster": "faster", "slower": "slower"}.get(w, "")
			if key != "" and why._takes([key]):
				enough[w] = int(enough.get(w, 0)) + 1
	us.sort()
	print("words: the line was there %d times, now %d, not yet %d: %s; doing that alone is enough: %s" % [line, lit, line - lit, count, enough])
	if not us.is_empty():
		var sum := 0.0
		for x: float in us:
			sum += x
		print("words: one question (one in a drawn picture, while it is not yet): mean %.3f ms, middle %.3f, 99 %% %.3f, most %.3f" % [sum / us.size() / 1000.0, us[us.size() / 2] / 1000.0, us[int(us.size() * 0.99)] / 1000.0, us[-1] / 1000.0])


## What the sign at an edge says as he rolls by it (edge_word.gd), beside what it said until round 4 (the answer as it came, "not yet" and all), and with other bridges and other lengths of "now": how many words at one edge,
## how often another one, how many within a second; how much of the time in which it says "now" a jump would take the edge; how often "now" is there for less than a fifth of a second; and how long after it would first be
## taken it says so. The help is asked every tenth of a second, as in the game; whether a jump would take it, at every picture.
func _signs(at: Array, every: int, n: int) -> void:
	var why: RefCounted = load("res://src/ui/why_not.gd").new()
	var EW: GDScript = load("res://src/ui/edge_word.gd")
	# [s it bridges, s now is said at the least, s between two questions]
	var sets := {"as it came": [0.25, -1.0, 0.10]}
	# (--jump: from every eighth tick at which a sign says now somebody really jumps there, as play's now_true.gd: Space and L held for 0.25 s, let go, L kept: is he on an edge? Fewer settings)
	var jump := OS.get_cmdline_user_args().has("--jump")
	var few := OS.get_cmdline_user_args().has("--few")
	var jumps := {}
	var lates := {}
	var touch := {}
	for a: float in ([0.045] if few else [0.10, 0.045] if jump else [0.10, 0.05, 0.045, 0.033]):
		for b: float in ([0.0] if jump else [0.0, 0.05, 0.10]):
			for k: float in ([0.20] if few else [0.0, 0.10, 0.15, 0.20]):
				sets["every %.3f, bridge %.2f, now %.2f" % [a, b, k]] = [b, k, a]
	var rows := {}
	var late := {}
	for q: String in sets:
		rows[q] = [0, 0, 0, 0, 0, 0, 0, 0]      # rides with a word, words, changes, the most within a second, pictures of now, of these taken, times now came, for less than 0.2 s
		late[q] = []
		jumps[q] = [0, 0]
	for i in range(0, at.size(), every):
		for k in n:
			if not _state(at[i], rng.randf_range(0.2, 2.6), rng.randf_range(-12.0, 40.0), rng.randf_range(2.5, 7.0)):
				continue
			var p := Prompts.new()
			p.ask = func() -> Dictionary: return aim.would_take()
			p.marks = false
			why.forget()
			var ew := {}
			var seen := {}
			var said := {}
			for q: String in sets:
				ew[q] = EW.new()
				ew[q].now_stays = maxf(float(sets[q][1]), 0.0)
				seen[q] = []
			var first := -1.0
			var poly := -1
			var lates_done := {}
			# (each its own questions)
			var asked := {}
			var raw := {}
			var raw_t := {}
			for q: String in sets:
				asked[q] = 0.0
				raw[q] = false
				raw_t[q] = 9.0
			for t in int(2.6 / DT):
				inp.clear()
				sim.tick(inp, DT)
				sim.events.clear()
				if sim.state != SkaterSim.S.RIDE:
					break
				if t % 2 == 1:
					continue
				var dt := DT * 2.0
				p.tick(dt, sim, true)
				if p.a < 0.5 or p.say.is_empty():
					continue
				if int(p.say.poly) != poly:
					if poly >= 0:
						break
					poly = int(p.say.poly)
				var would: Dictionary = aim.would_take()
				var taken: bool = not would.is_empty() and int(would.poly) == poly
				if taken:
					why.forget()
				else:
					why.tick(dt, sim, p.edge, int(p.say.hand) > 0)
				if taken and first < 0.0:
					first = t * DT
				var reason: String = why.said if why.said != "" else ("closer" if p.beside > Hud.CLOSER else ("too close" if p.beside < Hud.TOO_CLOSE else "not yet"))
				var any_now := false
				for q: String in sets:
					asked[q] -= dt
					raw_t[q] += dt
					if asked[q] <= 0.0:
						asked[q] = sets[q][2]
						raw[q] = taken
						if taken:
							raw_t[q] = 0.0
					# (bridged from the last question that was answered with yes)
					var takes: bool = raw[q] or raw_t[q] < float(sets[q][2]) + float(sets[q][0]) and raw_t[q] < 5.0
					var w: String = "now" if takes else reason
					if float(sets[q][1]) >= 0.0:
						ew[q].ask(w)
						ew[q].tick(dt)
						w = ew[q].word
					seen[q].append(w)
					any_now = any_now or w == "now"
					if w == "now":
						rows[q][4] += 1
						rows[q][5] += int(taken)
						if not said.has(q):
							said[q] = t * DT
				# (--late: who presses so long after the sign has come, as people do: 0.2 to 0.4 s; from the first picture in which it says now)
				if jump and OS.get_cmdline_user_args().has("--late"):
					for q: String in sets:
						if seen[q][-1] == "now" and not lates_done.has(q):
							lates_done[q] = true
							var start := sim.save()
							for s: float in [0.0, 0.15, 0.25, 0.35, 0.5]:
								if not lates.has(q):
									lates[q] = {}
								if not lates[q].has(s):
									lates[q][s] = [0, 0]
								lates[q][s][0] += 1
								lates[q][s][1] += int(_jumped(start, int(roundf(s * 120.0))))
							sim.restore(start)
				if jump and any_now and t % 8 == 0:
					var here := sim.save()
					var got := _jumped(here)
					sim.restore(here)
					# (--touch: how soon he would run into the edge's own face, riding on as he does: lateral distance over how fast it closes)
					if OS.get_cmdline_user_args().has("--touch") and seen["every 0.045, bridge 0.00, now 0.20"][-1] == "now":
						var of_: Dictionary = Prompts.of(sim, poly, int(p.say.hand))
						var rel := Vector3(sim.pos.x - (of_.at as Vector3).x, 0.0, sim.pos.z - (of_.at as Vector3).z)
						var closing := -sim.vel.dot(rel.normalized()) if rel.length() > 0.02 else 0.0
						var tt := 9.0 if closing < 0.2 else rel.length() / closing
						var k2: String = "under 0.15" if tt < 0.15 else ("0.15 to 0.30" if tt < 0.30 else ("0.30 to 0.50" if tt < 0.50 else ("0.50 to 1" if tt < 1.0 else "over")))
						if not touch.has(k2):
							touch[k2] = [0, 0]
						touch[k2][0] += 1
						touch[k2][1] += int(got)
					for q: String in sets:
						if seen[q][-1] == "now":
							jumps[q][0] += 1
							jumps[q][1] += int(got)
			for q: String in sets:
				if first >= 0.0 and said.has(q):
					late[q].append(float(said[q]) - first)
				var w: Array = seen[q]
				var kinds := {}
				var turns: Array = []
				var now_n := 0
				for j in w.size():
					if w[j] != "":
						kinds[w[j]] = true
					if j > 0 and w[j] != w[j - 1] and w[j - 1] != "":
						turns.append(j)
					if w[j] == "now":
						now_n += 1
					if now_n > 0 and (w[j] != "now" or j == w.size() - 1):
						rows[q][6] += 1
						rows[q][7] += int(now_n < 12 and j < w.size() - 1)
						now_n = 0
				if kinds.is_empty():
					continue
				rows[q][0] += 1
				rows[q][1] += kinds.size()
				rows[q][2] += turns.size()
				for a: int in turns:
					rows[q][3] = maxi(rows[q][3], turns.filter(func(b: int) -> bool: return b >= a and b < a + 60).size())
	for q: String in rows:
		var r: Array = rows[q]
		late[q].sort()
		var l: Array = late[q]
		if jump:
			if lates.has(q):
				print("late, %-24s: pressed so long after the sign came, on an edge: %s" % [q, ", ".join(lates[q].keys().map(func(s: float) -> String: return "%.2f s %d of %d (%.0f %%)" % [s, lates[q][s][1], lates[q][s][0], 100.0 * lates[q][s][1] / lates[q][s][0]]))])
			if not touch.is_empty():
				print("touch: %s" % str(touch))
				touch = {}
			print("jump, %-24s: from %d moments at which it says now he is on an edge %d times (%.1f %%)" % [q, jumps[q][0], jumps[q][1], 100.0 * jumps[q][1] / maxf(1.0, jumps[q][0])])
		print("sign, %-24s: %d rides; words at one edge %.2f, another one %.2f times, at most %d within a second; now in %d pictures, true in %.1f %%; it came %d times, %d of them for less than 0.2 s; %.2f s late in the middle, %.2f in nine of ten" % [q, r[0], float(r[1]) / maxf(1.0, r[0]), float(r[2]) / maxf(1.0, r[0]), r[3], r[4],
			100.0 * r[5] / maxf(1.0, r[4]), r[6], r[7], l[l.size() / 2] if not l.is_empty() else -1.0, l[int(l.size() * 0.9)] if not l.is_empty() else -1.0])


## From there: Space and L held for 0.25 s, Space let go, L kept (play's now_true.gd, _jump).
func _jumped(here: Array, late := 0) -> bool:
	sim.restore(here)
	sim.events.clear()
	var h := Aim.new()
	h.setup(sim)
	var got := false
	var off := false
	for i in 400:
		sim.push_rest = 9.0
		var j := SimInput.new()
		j.pop = i >= late and i < late + int(roundf(float(_arg("--hold", "0.25")) * 120.0))
		j.lock = i >= late
		h.hands(j, false)
		sim.tick(j, DT)
		for e in sim.events:
			got = got or e.e == "lock"
			off = off or e.e == "bail"
		sim.events.clear()
		if got or off:
			break
	return got


func _state(e: Array, r: float, deg: float, v: float) -> bool:
	var d: Vector3 = e[3]
	var o: Vector3 = e[4]
	var a := deg_to_rad(deg)
	var dir := (d * cos(a) - o * sin(a)).normalized()
	var p: Vector3 = (e[2] as Vector3) + o * r - d * 1.0
	if not wq.ray(p + Vector3.UP * 1.0, p - Vector3.UP * 1.4) or wq.hit_n.y < 0.99 or absf(wq.hit_pos.y - float(e[5])) > 0.1:
		return false
	sim.reset(wq.hit_pos, dir, v, 1)
	sim.push_rest = 99.0
	aim.reset()
	inp.clear()
	for t in 2:
		sim.tick(inp, DT)
	sim.events.clear()
	return sim.state == SkaterSim.S.RIDE


## Where somebody can ride beside an edge on flat ground: [poly, s, the edge there, his way, out to him].
func _edges() -> Array:
	var out: Array = []
	for P in lv.edges.polys:
		if not P.kind in KINDS or P.length < 4.0:
			continue
		for s: float in [P.length * 0.35, P.length * 0.65]:
			var a: Vector3 = lv.edges.at(P.id, s)[0]
			var b: Vector3 = lv.edges.at(P.id, minf(s + 0.5, P.length))[0]
			var t := Vector3(b.x - a.x, 0, b.z - a.z)
			if t.length() < 0.2 or absf(b.y - a.y) > 0.05:
				continue
			t = t.normalized()
			for way: float in [-1.0, 1.0]:
				for side: float in [-1.0, 1.0]:
					var d := t * way
					var o := d.cross(Vector3.UP) * side
					var ok := true
					var y := 0.0
					# flat ground beside it, from well before
					for k in 8:
						var q := a + o * 0.8 - d * float(k)
						if not wq.ray(q + Vector3.UP * 0.5, q - Vector3.UP * 1.4) or wq.hit_n.y < 0.99:
							ok = false
							break
						if k == 0:
							y = wq.hit_pos.y
						elif absf(wq.hit_pos.y - y) > 0.06:
							ok = false
							break
					if ok and a.y - y > 0.15 and a.y - y < 0.72:
						out.append([P.id, s, a, d, o, y])
	return out


func _try(at: Array, v: float, how: String, every: int, n: int) -> void:
	var lead: Array = []
	var gaps := 0
	var all := 0
	var none := 0
	var before: Array = []
	var lits: Array = []
	var offs: Array = []
	for i in range(0, at.size(), every):
		for k in n:
			var r := _ride(at[i], v, how, i + k)
			if r.is_empty():
				continue
			all += 1
			if r.first < 0.0:
				none += 1
				continue
			lead.append(r.last - r.first)
			before.append(r.first - r.line)
			gaps += r.gaps
			lits.append_array(r.lits)
			offs.append_array(r.offs)
	lead.sort()
	before.sort()
	lits.sort()
	offs.sort()
	if lead.is_empty():
		print("  %.0f m/s %s: %d rides, it never said now" % [v, how, all])
		return
	var pick := func(a: Array, p: float) -> float: return a[clampi(int(a.size() * p), 0, a.size() - 1)]
	print("  %.0f m/s %-10s: %d rides, %d of them never now; from the first now to the last good moment: 10 %% %.2f  middle %.2f  90 %% %.2f s; 0.35 s and more in %d of %d; the line stood before it 10 %% %.2f  middle %.2f s; now went and came again %d times" %
		[v, how, all, none, pick.call(lead, 0.1), pick.call(lead, 0.5), pick.call(lead, 0.9), lead.filter(func(x): return x >= 0.35).size(), lead.size(), pick.call(before, 0.1), pick.call(before, 0.5), gaps])
	print("      it was lit %d times: 10 %% %.2f  middle %.2f s, shorter than 0.35 s %d; it went and came again after %d times: middle %.2f  90 %% %.2f s, shorter than 0.3 s %d" %
		[lits.size(), pick.call(lits, 0.1), pick.call(lits, 0.5), lits.filter(func(x): return x < 0.35).size(), offs.size(), pick.call(offs, 0.5) if not offs.is_empty() else 0.0, pick.call(offs, 0.9) if not offs.is_empty() else 0.0, offs.filter(func(x): return x < 0.3).size()])
	var line := "      how far beside it, and how often it was now:"
	for b in 8:
		var l: Array = _bins.get("%.0f %s %d" % [v, how, b], [0, 0])
		line += "  %.1f-%.1f m %d of %d" % [b * 0.2, b * 0.2 + 0.2, l[0], l[1]]
	print(line)


func _ride(e: Array, v: float, how: String, i: int) -> Dictionary:
	var d: Vector3 = e[3]
	var o: Vector3 = e[4]
	var a := deg_to_rad(rng.randf_range(0.0, 3.0) if how == "beside it" else rng.randf_range(10.0, 28.0))
	var off := rng.randf_range(0.45, 0.9)
	var dir := (d * cos(a) - o * sin(a)).normalized()
	var start: Vector3 = (e[2] as Vector3) + o * off - dir * (v * 1.2 if how != "beside it" else v * 1.0)
	if how == "beside it":
		start = (e[2] as Vector3) + o * off - d * (v * 1.0)
	if not wq.ray(start + Vector3.UP * 1.0, start - Vector3.UP * 1.4) or wq.hit_n.y < 0.99 or absf(wq.hit_pos.y - float(e[5])) > 0.1:
		return {}
	start = wq.hit_pos
	if wq.sweep(start + Vector3.UP * 0.6, dir * (v * 0.6), 0.25) < 1.0:
		return {}
	sim.reset(start, dir, v, i)
	sim.push_rest = 99.0
	aim.reset()
	var p := Prompts.new()
	p.ask = func() -> Dictionary: return aim.would_take()
	p.marks = false
	var out := {"first": -1.0, "last": -1.0, "line": -1.0, "gaps": 0, "lits": [], "offs": []}
	var on_at := -1.0
	var off_at := -1.0
	var was := false
	var poly := -1
	for t in int(3.0 / DT):
		inp.clear()
		sim.tick(inp, DT)
		sim.events.clear()
		if sim.state != SkaterSim.S.RIDE:
			break
		var s := t * DT
		if t % 2 == 0:
			p.tick(DT * 2.0, sim, true)
			if p.a > 0.5 and out.line < 0.0 and not p.say.is_empty():
				out.line = s
			var now: bool = p.takes and p.a > 0.5
			if now and out.first < 0.0:
				out.first = s
				poly = int(p.say.poly)
			if was and not now:
				out.gaps += 1
				out.lits.append(s - on_at)
				off_at = s
			if now and not was:
				on_at = s
				if off_at >= 0.0:
					out.offs.append(s - off_at)
			was = now
			if p.a > 0.5 and not p.say.is_empty() and p._seen.has("at"):
				var q: Vector3 = p._seen.at
				var b := int(Vector2(q.x - sim.pos.x, q.z - sim.pos.z).length() / 0.2)
				var key := "%.0f %s %d" % [v, how, b]
				var l: Array = _bins.get(key, [0, 0])
				_bins[key] = [l[0] + int(p.takes), l[1] + 1]
		if out.first >= 0.0:
			var w: Dictionary = aim.would_take()
			if not w.is_empty() and int(w.poly) == poly:
				out.last = s
			elif s - out.last > 1.0:
				break
	return out


## What asking costs: the middle, 99 % and most of so many questions, beside edges and nowhere near one; and so many of them ten times a second are so much in a drawn frame.
func _cost(at: Array) -> void:
	for how: String in ["beside an edge", "in the middle of the plaza"]:
		var us: Array = []
		for i in range(0, at.size(), 2):
			var e: Array = at[i]
			var start: Vector3 = (e[2] as Vector3) + (e[4] as Vector3) * (0.7 if how == "beside an edge" else 3.0) - (e[3] as Vector3) * 3.0
			start.y = float(e[5])
			sim.reset(start, e[3], 5.5, i)
			sim.push_rest = 99.0
			aim.reset()
			for t in 30:
				inp.clear()
				sim.tick(inp, DT)
				sim.events.clear()
				if sim.state != SkaterSim.S.RIDE:
					break
				if t % 6 == 5:
					var t0 := Time.get_ticks_usec()
					aim.would_take()
					us.append(Time.get_ticks_usec() - t0)
		us.sort()
		if us.is_empty():
			continue
		var sum := 0.0
		for x: int in us:
			sum += x
		print("  would_take %s: %d questions: middle %.3f ms, 99 %% %.3f ms, most %.3f ms, mean %.3f ms; ten a second in 60 pictures a second: %.3f ms in a picture" %
			[how, us.size(), us[us.size() / 2] / 1000.0, us[int(us.size() * 0.99)] / 1000.0, us[-1] / 1000.0, sum / us.size() / 1000.0, sum / us.size() / 1000.0 * 10.0 / 60.0])
