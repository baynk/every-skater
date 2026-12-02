extends SceneTree
## The grind help (game/src/game/aim_help.gd) with hands as people have them: how many jumps with L held end on the edge, without it and with it?
##   godot --headless --path game -s res://tests/aim_try.gd -- [--n 400] [--seed 1 | --base 700000] [--help 0|1|2 (both)] [--shard i/n] [--json ABS] [--list] [--keys]
## A try: an edge of the level with open ground beside it; he comes along it at 3.5 to 9 m/s, 0 to 35 degrees towards it, and would come down 0 to 1.1 m
## beside it (0.25 and more when he rolls straight along it: there is a wall); Space held for 0.25 to 0.6 s and let go 0.15 s too early to 0.15 s too
## late; L down 0.6 s before to 0.1 s after that. Nothing else (with --keys: a direction too).

const DT := 1.0 / 120.0
const HELP := "res://src/game/aim_help.gd"
const NAMES := ["Guide Wall", "Gauge Rail", "Planter One", "Long Ledge"]


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var wq := WorldQuery.new(root.get_world_3d())
	var sim := SkaterSim.new()
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	var places := edges_with_room(lv.edges, wq)
	if "--list" in OS.get_cmdline_user_args():
		for p in places:
			print("%4d %-34s %-7s %5.1f m long, %.2f m high, bar %s, sides %d" % [p.poly, lv.edges.polys[p.poly].name, lv.edges.polys[p.poly].kind, p.length, p.h, p.bar, p.sides])
		quit(0)
		return
	late = float(_arg("--late", "0"))
	tap = "--tap" in OS.get_cmdline_user_args()
	in_line = "--in_line" in OS.get_cmdline_user_args()
	if "--ask" in OS.get_cmdline_user_args():
		ask(sim, places, wq, lv.edges)
		quit(0)
		return
	if "--skilled" in OS.get_cmdline_user_args():
		skilled(sim, places, wq, lv.edges, int(_arg("--n", "300")), int(_arg("--seed", "51")))
		quit(0)
		return
	if "--first" in OS.get_cmdline_user_args():
		l_first(sim, places, wq, lv.edges, int(_arg("--n", "300")), int(_arg("--seed", "41")))
		quit(0)
		return
	if "--walls" in OS.get_cmdline_user_args():
		await walls(int(_arg("--n", "200")))
		quit(0)
		return
	if "--recipes" in OS.get_cmdline_user_args():
		recipes(sim, places, wq, lv.edges, int(_arg("--n", "60")))
		quit(0)
		return
	var sh := _arg("--shard", "0/1").split("/")
	var n := int(_arg("--n", "400"))
	var sum := {}
	var helps := [false, true] if _arg("--help", "2") == "2" else [_arg("--help", "0") == "1"]
	var rows := []
	var t0 := Time.get_ticks_msec()
	for i in n:
		if i % int(sh[1]) != int(sh[0]):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = (int(_arg("--base", "")) if _arg("--base", "") != "" else int(_arg("--seed", "1")) * 100003) + i
		var t := make(rng, places, wq, lv.edges, "--keys" in OS.get_cmdline_user_args(), float(_arg("--from", "0")), float(_arg("--to", "35")))
		if t.is_empty():
			continue
		for h: bool in helps:
			var r := go(sim, t, h)
			r.merge({"i": i, "help": h, "name": lv.edges.polys[t.poly].name, "a": t.a, "e": t.e, "v": t.v, "l": t.l, "early": t.early, "bar": t.bar, "h": t.h, "load": t.load})
			rows.append(r)
	if float(_arg("--to", "35")) > 36.0:
		steep(rows)
		quit(0)
		return
	if _arg("--json", "") != "":
		var f := FileAccess.open(_arg("--json", ""), FileAccess.WRITE)
		for r in rows:
			f.store_line(JSON.stringify(r))
		f.close()
	table(rows)
	print("%.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)


## What he holds (x towards the edge, y) and which grind it is, with L held through the jump, the stick from 0.05 to 0.2 s after POP is let go; or
## from before it on (what is pressed away from the edge then says that he does not mean it).
const RECIPES := {"5050": [0, 0], "nose": [0, 1], "50": [0, -1], "board": [1, 0], "lip": [-1, 0], "noseslide": [1, 1], "crook": [-1, 1], "smith": [1, -1], "tailslide": [-1, -1]}


static func recipes(sim: SkaterSim, places: Array, wq: WorldQuery, es: EdgeSet, n: int) -> void:
	for before: bool in [false, true]:
		for id: String in RECIPES:
			var row := {"on": 0, "it": 0, "n": 0}
			var got := {}
			for bar in 2:
				for i in n:
					var rng := RandomNumberGenerator.new()
					rng.seed = 5000000 + i + bar * 1000
					var t := make(rng, places.filter(func(p): return int(p.bar) == bar), wq, es)
					if t.is_empty():
						continue
					t.k0 = rng.randf_range(0.05, 0.20) if not before else rng.randf_range(-0.25, -0.05)
					if before:
						t.l = t.k0 + rng.randf_range(-0.05, 0.05)
						t.load = maxf(t.load, 0.3)
						t.e = t.e * 0.85
					t.kx = float(RECIPES[id][0]) * t.side
					t.ky = float(RECIPES[id][1])
					var r := go(sim, t, true)
					var want := "feeble" if id == "smith" and bar == 1 else id
					row.n += 1
					row.on += int(r.lock)
					row.it += int(r.lock and r.type == want)
					if r.lock: got[r.type] = int(got.get(r.type, 0)) + 1
			print("%s %-10s towards %2d, forward %2d: on the edge %d of %d, that grind %d   %s" % ["with L, before   " if before else "pressed in the air", id, RECIPES[id][0], RECIPES[id][1], row.on, row.n, row.it, got])


## Who takes the edge by himself: hands that lock without the help (no stick; or the lean tapped or held around the jump, as the page taught it, with forward or
## back too). With it they are the same, tick for tick?
static func skilled_hands(rng: RandomNumberGenerator, t: Dictionary) -> void:
	t.e = t.e * rng.randf_range(0.2, 1.0)
	if rng.randf() < 0.65:
		t.k0 = -rng.randf_range(0.02, 0.22)
		t.k1 = t.k0 + rng.randf_range(0.06, 0.35)
		t.kx = float(t.side)
		t.ky = [0.0, 0.0, 1.0, -1.0][rng.randi() % 4]


static func skilled(sim: SkaterSim, places: Array, wq: WorldQuery, es: EdgeSet, n: int, seed_: int) -> void:
	var got := {"tries": 0, "lock without": 0, "the same hands": 0, "still on it": 0, "held back": 0, "leaned": 0, "let go early": 0}
	var t0 := Time.get_ticks_msec()
	var worst := []
	for i in 20000:
		if got["lock without"] >= n or Time.get_ticks_msec() - t0 > 100000: break
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_ * 100003 + i
		var t := make(rng, places, wq, es)
		if t.is_empty(): continue
		skilled_hands(rng, t)
		t.in_line = in_line
		got.tries += 1
		if not go(sim, t, false).lock: continue
		got["lock without"] += 1
		var r := go(sim, t, true)
		got["the same hands"] += int(r.changed == 0)
		got["still on it"] += int(r.lock)
		got["held back"] += int(r.get("held", 0) > 0)
		got["leaned"] += int(r.x > 0)
		got["let go early"] += int(r.get("forced", 0) > 0)
		worst.append(r.get("worst", 0))
		if r.changed > 0 and got["lock without"] - got["the same hands"] <= 6:
			print("   %d: a %.0f e %.2f v %.1f l %.2f early %.2f load %.2f k0 %.2f k1 %.2f ky %.0f: changed %d, x %d, held %d, forced %d, lock %s %s" % [i, t.a, t.e, t.v, t.l, t.early, t.load, t.get("k0", 9.0), t.get("k1", 9.0), t.ky, r.changed, r.x, r.get("held", 0), r.get("forced", 0), r.lock, r.why])
	worst.sort()
	print("skilled: %s; dearest tick (us) middle %d, 90 %% %d, most %d" % [got, worst[worst.size() / 2], worst[int(worst.size() * 0.9)], worst[-1]])


## "Hold L, then jump": L down 0.6 to 0.05 s before Space is let go, and 0.6 to 0.05 s before Space is pressed. (L waited for Space up to 0.4 s until Nov 29 04:30:
## it changed nothing: rounds/02/play/aim/l_first_waits.txt. L is the manual it was, at once, and Space pops out of it, as high.)
static func l_first(sim: SkaterSim, places: Array, wq: WorldQuery, es: EdgeSet, n: int, seed_: int) -> void:
	lead = 0.75
	for before: String in ["let go", "pressed"]:
		for wait: float in [-1.0, 0.0]:
			var rows := []
			for i in n:
				var rng := RandomNumberGenerator.new()
				rng.seed = seed_ * 100003 + i
				var t := make(rng, places, wq, es)
				if t.is_empty(): continue
				t.l = -rng.randf_range(0.05, 0.6) - (0.0 if before == "let go" else float(t.load))
				rows.append(go(sim, t, wait >= 0.0))
			var c := func(f: Callable) -> int: return rows.filter(f).size()
			var m := float(rows.size())
			var mean := func(key: String, of: Array) -> float: return of.reduce(func(s, r): return s + float(r[key]), 0.0) / maxf(of.size(), 1.0)
			var ons := rows.filter(func(r): return r.lock)
			var pm := rows.filter(func(r): return r.pop_man)
			var pf := rows.filter(func(r): return not r.pop_man and r.pop_v > 0.0)
			print("L before Space is %-8s %s: on the edge %3d of %3d (%4.1f %%), another %d; manual before the jump in %3d (%5.1f ticks of those), ticks in all %5d, after the jump %4d; fell %2d, stumbled %2d, line lost %2d; popped out of a manual %3d at %.2f m/s, on it %2.0f %%; not: %3d at %.2f m/s; stays on %.2f s; no jump %d; L answered after %.1f ticks (most %d)" % [before, "no help" if wait < 0.0 else "help", ons.size(), rows.size(), 100.0 * ons.size() / m, c.call(func(r): return r.other), c.call(func(r): return r.man > 0), mean.call("man", rows.filter(func(r): return r.man > 0)), rows.reduce(func(s, r): return s + r.man, 0), rows.reduce(func(s, r): return s + r.man_after, 0), c.call(func(r): return r.bail), c.call(func(r): return r.stum), c.call(func(r): return r.bail or r.stum), pm.size(), mean.call("pop_v", pm), 100.0 * pm.filter(func(r): return r.lock).size() / maxf(pm.size(), 1.0), pf.size(), mean.call("pop_v", pf), mean.call("stay", ons), c.call(func(r): return r.pop_v == 0.0), mean.call("l_answer", rows.filter(func(r): return r.l_answer >= 0)), rows.map(func(r): return int(r.l_answer)).max()])


## What is asked for with the stick towards the edge, as t114 asks for it: 60 of each.
static func ask(sim: SkaterSim, places: Array, wq: WorldQuery, es: EdgeSet) -> void:
	var out := []
	for id: String in ["board", "noseslide", "smith"]:
		var n := [0, 0, 0]
		for i in 60:
			var rng := RandomNumberGenerator.new()
			rng.seed = 5000000 + i
			var t := make(rng, places, wq, es)
			if t.is_empty(): continue
			t.k0 = rng.randf_range(-0.25, -0.05)
			t.l = t.k0 + rng.randf_range(-0.05, 0.05)
			t.load = maxf(t.load, 0.3)
			t.e = t.e * 0.85
			t.kx = float(RECIPES[id][0]) * t.side
			t.ky = float(RECIPES[id][1])
			var r := go(sim, t, true)
			n[0] += 1
			n[1] += int(r.lock)
			n[2] += int(r.lock and r.type == ("feeble" if id == "smith" and t.bar else id))
		out.append("%s %d of %d on the edge, %d it" % [id, n[1], n[0], n[2]])
	print("ask: %s" % "; ".join(out))


## Coming at it: on the edge, on top of it, or neither.
static func steep(rows: Array) -> void:
	for h: bool in [false, true]:
		var of := rows.filter(func(r): return r.help == h)
		for a: Array in [[35, 45], [45, 50], [50, 55], [55, 60], [60, 70], [70, 80], [80, 91]]:
			var q := of.filter(func(r): return r.a >= a[0] and r.a < a[1])
			if q.is_empty(): continue
			var n := float(q.size())
			var c := func(f: Callable) -> int: return roundi(100.0 * q.filter(f).size() / n)
			print("%s %2d to %2d deg, %3d tries: on the edge %2d %%, on top of it %2d %%, fell %2d %%, stumbled %2d %%, else %2d %%" % ["with   " if h else "without", a[0], a[1], q.size(), c.call(func(r): return r.lock or r.other), c.call(func(r): return not r.lock and not r.other and r.top and not r.why.begins_with("bail")), c.call(func(r): return r.why.begins_with("bail") and not r.lock), c.call(func(r): return r.why.begins_with("stumble") and not r.lock and not r.top), c.call(func(r): return not r.lock and not r.other and not r.top and not r.why.begins_with("bail") and not r.why.begins_with("stumble"))])


## Wallrides and lips with the same hands: L down any time from 0.6 s before to 0.1 s after.
func walls(n: int) -> void:
	var hold := Node3D.new()
	root.add_child(hold)
	var k = load("res://tests/kit.gd").new(hold)
	k.plane("concrete", -90, -90, 90, 90, -20.0)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("concrete", Vector3(-12, 0, -80), Vector3(-10, 4, 80), false)
	k.quarter("concrete", Vector3(40, 0, -10), Vector3(0, 0, -1), 24.0, 2.0, 78.0)
	k.commit()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in k.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width, false, "", e.get("group", 0))
	es.build()
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(hold.get_world_3d()), es)
	for helped: bool in [false, true]:
		var by := {}
		for i in n:
			var rng := RandomNumberGenerator.new()
			rng.seed = 91000 + i
			for what: String in ["wall", "lip"]:
				var v := rng.randf_range(3.5, 8.0)
				var a := deg_to_rad(rng.randf_range(0.0, 35.0))
				var l := rng.randf_range(-0.6, 0.1)
				var off := rng.randf_range(0.35, 1.3)
				var d := Vector3(-sin(a), 0, -cos(a))
				var at := 0.9
				if what == "wall":
					sim.reset(Vector3(-10 + off, 0, 20) - d * v * at, d, v, 3)
				else:
					v = rng.randf_range(4.5, 7.5)
					a = deg_to_rad(rng.randf_range(-20.0, 20.0))
					d = Vector3(sin(a), 0, -cos(a))
					sim.reset(Vector3(40, 0, -10) - d * 5.0, d, v, 3)
					at = 5.0 / v + 0.45
				sim.push_rest = 9.0
				var aim := AimHelp.new()
				aim.setup(sim)
				var got := ""
				for t in 340:
					var s := t * DT
					var inp := SimInput.new()
					inp.pop = what == "wall" and s > at - 0.4 and s < at
					inp.lock = s > at + l and s < at + l + 1.6
					sim.push_rest = 9.0
					if helped: aim.step(inp)
					sim.tick(inp, DT)
					for e in sim.events:
						if got == "" and (e.e in ["wall", "lock", "stall", "missed", "bail", "stumble"] or e.e == "land" and what == "wall"):
							got = e.e if e.e != "missed" else "missed %s" % e.why
					sim.events.clear()
					if got in ["wall", "lock", "stall", "bail"]: break
				var key := "%s%s" % [what, (" beside him %.1f to %.1f m" % [floorf(off / 0.3) * 0.3, floorf(off / 0.3) * 0.3 + 0.3]) if what == "wall" else (" L %s" % ("before" if l < -0.1 else "late"))]
				if not by.has(key): by[key] = {}
				by[key][got] = int(by[key].get(got, 0)) + 1
		for q in by: print("%s %s: %s" % ["with   " if helped else "without", q, by[q]])


static func table(rows: Array) -> void:
	for h: bool in [false, true]:
		var of := rows.filter(func(r): return r.help == h)
		if of.is_empty():
			continue
		var share := func(q: Array) -> String: return "%3d of %3d (%2.0f %%)" % [q.filter(func(r): return r.lock).size(), q.size(), 100.0 * q.filter(func(r): return r.lock).size() / maxf(q.size(), 1.0)]
		print("\n%s: %s on the edge; fell %d, on another edge %d" % ["WITH the help" if h else "without", share.call(of), of.filter(func(r): return r.why.begins_with("bail")).size(), of.filter(func(r): return r.other).size()])
		for e: Array in [[0.0, 0.3], [0.3, 0.5], [0.5, 0.7], [0.7, 0.9], [0.9, 1.2]]:
			print("   %.1f to %.1f m: %s" % [e[0], e[1], "   ".join([[0, 5], [5, 15], [15, 25], [25, 36]].map(func(a): return "%2d-%2d deg %s" % [a[0], a[1], share.call(of.filter(func(r): return r.e >= e[0] and r.e < e[1] and r.a >= a[0] and r.a < a[1]))]))])
		print("   by L: %s" % "   ".join([[-0.7, -0.3], [-0.3, 0.0], [0.0, 0.11]].map(func(l): return "%.1f to %.1f s: %s" % [l[0], l[1], share.call(of.filter(func(r): return r.l >= l[0] and r.l < l[1]))])))
		print("   by speed: %s" % "   ".join([[3.0, 5.0], [5.0, 7.0], [7.0, 9.1]].map(func(l): return "%.0f to %.0f: %s" % [l[0], l[1], share.call(of.filter(func(r): return r.v >= l[0] and r.v < l[1]))])))
		print("   by timing: %s" % "   ".join([[-0.16, -0.05], [-0.05, 0.05], [0.05, 0.16]].map(func(l): return "%.2f to %.2f: %s" % [l[0], l[1], share.call(of.filter(func(r): return r.early >= l[0] and r.early < l[1]))])))
		var by := {}
		for r in of:
			if not by.has(r.name): by[r.name] = []
			by[r.name].append(r)
		print("   by edge: %s" % "   ".join(by.keys().map(func(k): return "%s %s" % [k, share.call(by[k])])))
		var why := {}
		for r in of:
			if not r.lock: why[r.why] = int(why.get(r.why, 0)) + 1
		print("   why not: %s" % why)
		if h:
			var w: Array = of.map(func(r): return r.get("worst", 0))
			w.sort()
			print("   Space's answer (ticks from its press to the crouch): most %d; not at all in %d (a tap over before)" % [of.map(func(r): return int(r.answer)).max(), of.filter(func(r): return r.answer < 0).size()])
			print("   its dearest tick (us): middle %d, 90 %% %d, most %d; stick held %.1f ticks a try; POP held back in %d tries (%.1f ticks), let go in %d" % [w[w.size() / 2], w[int(w.size() * 0.9)], w[-1], of.reduce(func(s, r): return s + r.x, 0) / float(of.size()), of.filter(func(r): return r.get("held", 0) > 0).size(), of.reduce(func(s, r): return s + r.get("held", 0), 0) / maxf(1.0, of.filter(func(r): return r.get("held", 0) > 0).size()), of.filter(func(r): return r.get("forced", 0) > 0).size()])


## The level's straight level edges that have open ground of one height beside them: [{poly, s0, s1, h, bar, side...}].
static func edges_with_room(es: EdgeSet, wq: WorldQuery, names: Array = []) -> Array:
	var out := []
	for P: EdgeSet.Poly in es.polys:
		if P.kind not in ["ledge", "rail"] or P.length < 2.5 or P.pts.size() > 3:
			continue
		if not names.is_empty() and not P.name in names:
			continue
		var a := P.pts[0]
		var b := P.pts[P.pts.size() - 1]
		var tan := (b - a).normalized()
		if absf(tan.y) > 0.03 or absf(P.length - a.distance_to(b)) > 0.05:
			continue
		var rgt := tan.cross(Vector3.UP).normalized()
		var sides := []
		var o0 := P.out_at(P.length * 0.5)
		for o: Vector3 in ([o0] if o0 != Vector3.ZERO else [rgt, -rgt]):
			# the ground 0.6 and 1.6 m out, along it and three metres before its ends
			var h := -1.0
			var ok := true
			for s in 9:
				var p := a.lerp(b, s / 8.0)
				for d: float in [0.5, 1.2]:
					if not wq.ray(p + o * d + Vector3.UP * 0.2, p + o * d - Vector3.UP * 1.4) or wq.hit_n.y < 0.99:
						ok = false
						break
					var g := p.y - wq.hit_pos.y
					if h < 0.0: h = g
					if absf(g - h) > 0.02: ok = false
				if not ok:
					break
			if ok and h > 0.15 and h < 0.95:
				sides.append([o, h])
		for s in sides:
			out.append({"poly": P.id, "a": a, "b": b, "tan": tan, "o": s[0], "h": s[1], "length": P.length, "bar": P.bar(), "sides": sides.size()})
	return out


## One try, or {} when the place does not have the room for it.
static var in_line := false      # (as if he were in a line already)
static var late := 0.0
static var lead := 0.45          # s he rolls before Space goes down
static var tap := false


static func make(rng: RandomNumberGenerator, places: Array, wq: WorldQuery, es: EdgeSet, keys := false, from_deg := 0.0, to_deg := 35.0) -> Dictionary:
	for tries in 60:
		var p: Dictionary = places[rng.randi() % places.size()]
		var t := {"poly": p.poly, "bar": p.bar, "h": p.h}
		t.a = rng.randf_range(from_deg, to_deg)
		t.e = rng.randf_range(0.0, 1.1) if t.a > 5.0 else rng.randf_range(0.27, 1.1)
		t.v = rng.randf_range(3.5, 9.0)
		t.load = rng.randf_range(0.25, 0.6)
		t.early = rng.randf_range(-0.15, 0.15)
		if tap:
			t.load = rng.randf_range(0.04, 0.2)
		if late > 0.0:
			# (and Space is let go that much too late: he holds it past where he should jump)
			t.early = rng.randf_range(0.3, 0.3 + late)
			t.load = rng.randf_range(0.9, 1.4)
		t.l = rng.randf_range(-0.6, 0.1)
		t.kx = 0.0
		t.ky = 0.0
		if keys:
			t.kx = [0.0, 0.0, 1.0, -1.0][rng.randi() % 4]
			t.ky = [0.0, 1.0, -1.0][rng.randi() % 3]
			t.k0 = rng.randf_range(-0.5, 0.35)
		var dirn := 1.0 if rng.randf() < 0.5 else -1.0
		var tan: Vector3 = p.tan * dirn
		var o: Vector3 = p.o
		var d := tan * cos(deg_to_rad(t.a)) - o * sin(deg_to_rad(t.a))
		# where he would come down beside the edge, and how long the jump is: a full one, to the height of the edge
		var along := rng.randf_range(0.3, maxf(p.length * 0.6, 0.5))
		var E: Vector3 = (p.a if dirn > 0.0 else p.b) + tan * along
		var j := SkaterSim.jump_of(SkaterSim.POP_V_MAX * 0.97)
		var T := SkaterSim.arc_down(j.x, j.y, j.z, p.h)
		if T <= 0.1:
			continue
		var down := E + o * float(t.e) - Vector3(0, p.h, 0)
		var pop := down - d * float(t.v) * T + d * float(t.v) * float(t.early)
		var start := pop - d * float(t.v) * (float(t.load) + lead)
		# open level ground all the way, and nothing at the knees
		var good := true
		var n := int((pop - start).length() / 0.35) + 1
		for i in n + 1:
			var q := start.lerp(pop, i / float(n))
			if not wq.ray(q + Vector3.UP * 0.5, q - Vector3.UP * 0.3) or absf(wq.hit_pos.y - down.y) > 0.02 or wq.hit_n.y < 0.99:
				good = false
				break
			if wq.touch(q + Vector3.UP * 0.4, 0.28):
				good = false
				break
		if not good or wq.ray(start + Vector3.UP * 0.4, pop + Vector3.UP * 0.4):
			continue
		# (and over the edge he finds no wall)
		if wq.ray(down + Vector3.UP * (p.h + 0.5) + o * 0.3, down + Vector3.UP * (p.h + 0.5) - o * 0.4):
			continue
		t.pos = start
		t.dir = d
		t.side = 1 if o.dot(d.cross(Vector3.UP)) < 0.0 else -1      # (+1: the edge is on his right)
		return t
	return {}


static func go(sim: SkaterSim, t: Dictionary, help: bool) -> Dictionary:
	sim.reset(t.pos, t.dir, t.v, 3)
	sim.push_rest = 9.0
	var r := {"lock": false, "why": "nothing", "other": false, "kind": "", "type": "", "x": 0, "stay": 0.0, "top": false, "near": false}
	var aim: RefCounted = null
	if help:
		aim = load(HELP).new()
		aim.setup(sim)
	r.man = 0
	r.changed = 0
	r.man_after = 0
	r.bail = false
	r.stum = false
	r.pop_v = 0.0
	r.pop_man = false
	r.answer = -1
	r.l_answer = -1
	r.left = -1
	var l_at := -1
	var inp := SimInput.new()
	var t_up: float = lead + float(t.load)
	var t_l := t_up + float(t.l)
	for i in int(3.6 / DT):
		var s := i * DT
		inp.clear()
		inp.pop = s >= lead and s < t_up
		var pops := inp.pop
		inp.lock = s >= t_l and s < t_l + 2.2
		if inp.lock and l_at < 0: l_at = i
		if t.has("k0") and s > t_up + float(t.k0) and s < t_up + float(t.get("k1", 9.0)):
			inp.x = float(t.kx)
			inp.y = float(t.ky)
		sim.push_rest = 9.0
		if aim != null:
			var x0 := inp.x
			var raw := [inp.x, inp.y, inp.bits()]
			if t.get("in_line", false): aim._trick_t = 0.0
			var p0 := inp.pop
			var us := Time.get_ticks_usec()
			aim.step(inp)
			us = Time.get_ticks_usec() - us
			r.worst = maxi(int(r.get("worst", 0)), us)
			r.x += int(inp.x != x0)
			r.changed += int(raw != [inp.x, inp.y, inp.bits()])
			r.held = int(r.get("held", 0)) + int(inp.pop and not p0)
			r.forced = int(r.get("forced", 0)) + int(p0 and not inp.pop)
		if aim != null and r.l_answer < 0 and inp.lock: r.l_answer = i - l_at
		sim.tick(inp, DT)
		# (Space's answer: ticks from its press to the crouch)
		if r.answer < 0 and pops and sim.loading: r.answer = i - int(ceil(lead / DT - 1e-6))
		if sim.manual != 0:
			if r.pop_v == 0.0: r.man += 1
			else: r.man_after += 1
		for e in sim.events:
			if e.e == "pop" and r.pop_v == 0.0:
				r.pop_v = e.v
				r.left = i
			if e.e == "manual_end" and e.why == "pop": r.pop_man = true
			r.bail = r.bail or e.e == "bail"
			r.stum = r.stum or e.e == "stumble"
			match e.e:
				"lock":
					if not r.lock and e.kind != "kerb":
						r.kind = e.kind
						r.type = e.get("type", "")
						r.lock = int(sim.grind_poly) == int(t.poly)
						r.other = not r.lock
						if r.other:
							# (right beside it, the same way: the back of the same ledge is the same thing to a person)
							var P: EdgeSet.Poly = sim.edges.polys[sim.grind_poly]
							var Q: EdgeSet.Poly = sim.edges.polys[int(t.poly)]
							var far := 99.0
							for qi in Q.pts.size() - 1:
								far = minf(far, sim.pos.distance_to(Geometry3D.get_closest_point_to_segment(sim.pos, Q.pts[qi], Q.pts[qi + 1])))
							r.near = far < 0.3 and absf((P.pts[1] - P.pts[0]).normalized().dot((Q.pts[1] - Q.pts[0]).normalized())) > 0.97
				"missed":
					r.why = "missed %s" % e.why
				"bail", "stumble":
					if not r.lock: r.why = "%s %s" % [e.e, e.get("why", "")]
				"land":
					if not r.lock and r.why == "nothing": r.why = "landed"
				"pop":
					if not r.lock and s > t_up + 0.4: r.why = "late pop"
		sim.events.clear()
		r.top = r.top or sim.state == SkaterSim.S.RIDE and sim.grounded and sim.pos.y > t.pos.y + t.h - 0.06 and s > 0.5
		if sim.state == SkaterSim.S.GRIND: r.stay += DT
		elif r.lock or r.other or sim.state == SkaterSim.S.BAIL or s > t_up + 1.5:
			break
	return r
