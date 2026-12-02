extends SceneTree
## Our game measured the way research/measure_games.md measured the others: same events, same definitions, at 60 drawn
## frames a second, on the solved skeleton of the real animator driven by the real simulation.
##   godot --headless --path game -s res://tests/measure_ours.gd -- --json ABS.json [--seed 1]
## tools/measure/compare.py puts the result beside the games.

const FPS := 60
const HEIGHT := 1.80

var audit_script: GDScript = load("res://tests/motion_audit.gd")
var A                                   # an instance, for its scenarios and its test lot
var json_out := ""
var seed0 := 1
var kit_root: Node3D


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		match a[i]:
			"--json":
				json_out = a[i + 1]
				i += 1
			"--seed":
				seed0 = int(a[i + 1])
				i += 1
		i += 1
	_go.call_deferred()


func _build() -> TestKit:
	kit_root = Node3D.new()
	root.add_child(kit_root)
	var kit := TestKit.new(kit_root)
	kit.plane("concrete", -80, -120, 80, 60)
	kit.box("granite", Vector3(20.0, 0, -16), Vector3(20.6, 0.42, 1), true)
	kit.rail("steel", PackedVector3Array([Vector3(30, 0.40, 1), Vector3(30, 0.40, -14)]))
	kit.quarter("concrete", Vector3(-20, 0, -30), Vector3(0, 0, -1), 24, 2.4, 86.0, 3.0)
	kit.box("concrete", Vector3(-38.0, 0, 0), Vector3(-30.0, 1.6, 12), true)
	kit.box("concrete", Vector3(-58.0, 0, 0), Vector3(-50.0, 3.0, 12), true)
	kit.commit()
	return kit


## One play: every drawn frame's joints and state, and every event with the frame it fell in.
func play(wq: WorldQuery, es: EdgeSet, pos: Vector3, deg: float, speed: float, secs: float, script: Array, rseed := 7) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	sim.reset(pos, Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), speed, rseed)
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, _body())
	an.teleport()
	var inp := SimInput.new()
	var sc := script.duplicate()
	sc.sort_custom(func(x, y): return x[0] < y[0])
	var k := 0
	var fr: Array = []
	var ev: Array = []
	for f in int(secs * FPS):
		var t := f / float(FPS)
		while k < sc.size() and float(sc[k][0]) <= t + 1e-6:
			inp.set(sc[k][1], sc[k][2])
			if sc[k][1] == "pop":
				ev.append({"e": "hold" if sc[k][2] else "let_go", "f": f, "t": t})
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				var x: Dictionary = e.duplicate()
				x["f"] = f
				x["snap"] = sim.snap_off.length()
				ev.append(x)
			sim.events.clear()
		an.update(1.0 / FPS, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		var g := an.rig.g
		var X := an.global_transform
		var J := {}
		for n: Array in [["hips", RiderRig.HIPS], ["neck", RiderRig.NECK], ["head", RiderRig.HEAD], ["lsh", RiderRig.LUA], ["rsh", RiderRig.RUA], ["lel", RiderRig.LLA], ["rel", RiderRig.RLA], ["lha", RiderRig.LH], ["rha", RiderRig.RH], ["lhi", RiderRig.LUL], ["rhi", RiderRig.RUL], ["lkn", RiderRig.LLL], ["rkn", RiderRig.RLL], ["lft", RiderRig.LF], ["rft", RiderRig.RF]]:
			J[n[0]] = X * g[n[1]].origin
		var ht: Transform3D = X * g[RiderRig.HEAD]
		J["top"] = ht.origin + X.basis * ((g[RiderRig.HEAD].basis * an.rig.rest_g[RiderRig.HEAD].basis.inverse()) * Vector3(0, 0.22, 0))
		fr.append({"J": J, "st": sim.state, "pos": sim.pos, "vel": sim.vel, "up": sim.up, "fwd": sim.fwd, "board": an.board_xf.origin, "att": [an.contact[0], an.contact[1]], "planted": an.planted, "push_t": sim.push_t, "eye": sim.pos + sim.snap_off})
	an.queue_free()
	return {"fr": fr, "ev": ev}


func _body() -> Skeleton3D:
	return Hero.build()


static func first(ev: Array, kind: String, after := -1) -> Dictionary:
	for e in ev:
		if e.e == kind and int(e.f) > after:
			return e
	return {}


static func hip_over_feet(x: Dictionary) -> float:
	var J: Dictionary = x.J
	var up: Vector3 = x.up
	return ((J.hips as Vector3) - ((J.lft as Vector3) + (J.rft as Vector3)) * 0.5).dot(up)


## Seconds from frame `f0` to the lowest hips, and from there to nine tenths of the way back to rolling height.
static func landing(fr: Array, f0: int, roll: float) -> Dictionary:
	var lo := 9.0
	var fl := f0
	for f in range(f0, mini(f0 + 40, fr.size())):
		if fr[f].st != SkaterSim.S.RIDE:
			break
		var h := hip_over_feet(fr[f])
		if h < lo - 0.0005:
			lo = h
			fl = f
	var fu := -1
	for f in range(fl, mini(fl + 120, fr.size())):
		if fr[f].st != SkaterSim.S.RIDE:
			break
		if hip_over_feet(fr[f]) > lo + 0.9 * (roll - lo):
			fu = f
			break
	var before := hip_over_feet(fr[maxi(0, f0 - 1)])
	return {"down": (fl - f0) / float(FPS), "up": (fu - fl) / float(FPS) if fu >= 0 else -1.0, "lowest": lo / roll, "before": before / roll}


const BODY := ["lsh", "rsh", "lel", "rel", "lhi", "rhi", "lkn", "rkn"]

static func step(fr: Array, f: int) -> float:
	if f < 1 or f >= fr.size():
		return 0.0
	var a: Dictionary = fr[f - 1].J
	var b: Dictionary = fr[f].J
	var fa := ((a.lft as Vector3) + (a.rft as Vector3)) * 0.5
	var fb := ((b.lft as Vector3) + (b.rft as Vector3)) * 0.5
	var s := 0.0
	for j: String in BODY:
		s += (((b[j] as Vector3) - fb) - ((a[j] as Vector3) - fa)).length()
	return s / BODY.size() / HEIGHT


## Is the pose replaced in one frame near a touchdown? Same rule as the games: 7 % of body height, 2.4 times both neighbours.
static func replaced(fr: Array, f0: int) -> Dictionary:
	var worst := 0.0
	var rep := false
	for f in range(f0 - 2, f0 + 6):
		var s := step(fr, f)
		var n := maxf(step(fr, f - 1), step(fr, f + 1))
		worst = maxf(worst, s)
		if s >= 0.07 and s >= 2.4 * n:
			rep = true
	return {"step": worst, "rep": rep}


## Seconds from frame `f0` until the pose is the one he then holds: mean distance of eight joints (relative to the feet)
## from the mean pose 0.55 to 0.80 s later stays under 2 cm plus 15 % of what it was at `f0`. -1 if he leaves before that.
static func settled(fr: Array, f0: int, st: int) -> float:
	var f1 := f0 + 33
	var f2 := f0 + 48
	if f2 >= fr.size():
		return -1.0
	for f in range(f0, f2 + 1):
		if fr[f].st != st:
			return -1.0
	var mean := {}
	for j: String in BODY:
		mean[j] = Vector3.ZERO
	for f in range(f1, f2 + 1):
		var X := _own(fr[f])
		for j: String in BODY:
			mean[j] += X * (fr[f].J[j] as Vector3) / float(f2 - f1 + 1)
	var d := PackedFloat32Array()
	for f in range(f0, f2 + 1):
		var X := _own(fr[f])
		var s := 0.0
		for j: String in BODY:
			s += (X * (fr[f].J[j] as Vector3)).distance_to(mean[j])
		d.append(s / BODY.size())
	var lim := 0.02 + 0.15 * d[0]
	var at := d.size() - 1
	while at > 0 and d[at - 1] < lim:
		at -= 1
	return at / float(FPS)


## World to a frame at his feet, turned with the way he travels.
static func _own(x: Dictionary) -> Transform3D:
	var o := ((x.J.lft as Vector3) + (x.J.rft as Vector3)) * 0.5
	var f: Vector3 = x.fwd
	var z := -f.normalized()
	var xx := (x.up as Vector3).cross(z).normalized()
	return Transform3D(Basis(xx, z.cross(xx), z), o).affine_inverse()


static func stat(a: Array) -> Dictionary:
	if a.is_empty():
		return {"n": 0}
	var s := 0.0
	for x in a:
		s += x
	return {"mean": s / a.size(), "min": a.min(), "max": a.max(), "n": a.size()}


func _go() -> void:
	await process_frame
	var kit := _build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in kit.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	var out := {}

	# rolling stance
	var r := play(wq, es, Vector3(0, 0, 10), 0.0, 6.0, 4.0, [])
	var roll := 0.0
	var n := 0
	for f in range(60, r.fr.size()):
		if r.fr[f].push_t < 0.0:
			roll += hip_over_feet(r.fr[f])
			n += 1
	roll /= n
	out["rolling hip height over the feet, m"] = {"mean": roll, "n": n}

	# --- flat ollies, from a tap to a full load
	var air: Array = []
	var motion: Array = []
	var resp: Array = []
	var apex: Array = []
	var drop: Array = []
	var down: Array = []
	var upp: Array = []
	var low: Array = []
	var bef: Array = []
	for hold: float in [0.05, 0.12, 0.20, 0.30, 0.45]:
		var p := play(wq, es, Vector3(0, 0, 30), 0.0, 6.0, 4.0, [[1.5, "pop", true], [1.5 + hold, "pop", false]])
		var a := first(p.ev, "air")
		var l := first(p.ev, "land")
		var go := first(p.ev, "let_go")
		if a.is_empty() or l.is_empty():
			continue
		air.append(float(l.t) - float(a.t))
		resp.append((int(a.f) - int(go.f) + 1))
		# first upward motion of the hips before the wheels leave
		var fa: int = a.f
		var f0 := fa
		while f0 > 1 and (p.fr[f0].J.hips as Vector3).y - (p.fr[f0 - 1].J.hips as Vector3).y > 0.001:
			f0 -= 1
		motion.append((fa - f0) / float(FPS))
		var top := 0.0
		var lowest := 9.0
		for f in range(int(first(p.ev, "hold").f), fa + 1):
			lowest = minf(lowest, hip_over_feet(p.fr[f]))
		for f in range(fa, int(l.f)):
			top = maxf(top, (p.fr[f].board as Vector3).y)
		apex.append(top)
		drop.append(roll - lowest)
		var q := landing(p.fr, l.f, roll)
		down.append(q.down)
		if q.up >= 0.0:
			upp.append(q.up)
		low.append(q.lowest)
		bef.append(q.before)
	out["ollie: button let go to wheels off, drawn frames"] = stat(resp)
	out["ollie: first upward motion to wheels off, s"] = stat(motion)
	out["ollie: wheels off to touchdown, s"] = stat(air)
	out["ollie: board height at apex, m"] = stat(apex)
	out["ollie: hip drop before the pop, m"] = stat(drop)

	# --- flips on the flat
	var fair_: Array = []
	var turn: Array = []
	var share: Array = []
	var start: Array = []
	var dirs := [[0, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, -1], [-1, 1], [1, 1]]
	for d: Array in dirs:
		for hold: float in [0.15, 0.40]:
			var p := play(wq, es, Vector3(0, 0, 30), 0.0, 6.0, 4.0, [[1.5, "pop", true], [1.5 + hold, "pop", false], [1.54 + hold, "x", float(d[0])], [1.54 + hold, "y", float(d[1])], [1.55 + hold, "flip", true], [1.63 + hold, "flip", false], [1.8 + hold, "x", 0.0], [1.8 + hold, "y", 0.0]])
			var a := first(p.ev, "air")
			var l := first(p.ev, "land")
			var fl := first(p.ev, "flip")
			var c := first(p.ev, "catch")
			if a.is_empty() or l.is_empty() or c.is_empty():
				continue
			fair_.append(float(l.t) - float(a.t))
			turn.append(float(c.t) - float(fl.t))
			share.append((float(c.t) - float(a.t)) / (float(l.t) - float(a.t)))
			start.append(float(fl.t) - float(a.t))
			var q := landing(p.fr, l.f, roll)
			down.append(q.down)
			if q.up >= 0.0:
				upp.append(q.up)
			low.append(q.lowest)
			bef.append(q.before)
	out["flip: wheels off to touchdown, s"] = stat(fair_)
	out["flip: board starts to turn after wheels off, s"] = stat(start)
	out["flip: board turning, s"] = stat(turn)
	out["flip: feet back on board, share of air time"] = stat(share)
	out["landing: touchdown to lowest crouch, s"] = stat(down)
	out["landing: lowest to rolling stance, s"] = stat(upp)
	out["landing: hip height just before, share of rolling"] = stat(bef)
	out["landing: lowest hip height, share of rolling"] = stat(low)

	# --- drops: bigger ones should take longer
	for d: Array in [["1.6 m", Vector3(-34, 1.6, 6)], ["3 m", Vector3(-54, 3.0, 6)]]:
		var p := play(wq, es, d[1], 0.0, 6.0, 4.0, [])
		var l := first(p.ev, "land")
		if not l.is_empty():
			var q := landing(p.fr, l.f, roll)
			out["landing from %s: touchdown to lowest, s" % d[0]] = {"mean": q.down, "n": 1}
			out["landing from %s: lowest hip height, share of rolling" % d[0]] = {"mean": q.lowest, "n": 1}

	# --- vert
	var vair: Array = []
	var over: Array = []
	for sp: float in [8.0, 9.0, 10.0, 11.0]:
		var p := play(wq, es, Vector3(-20, 0, -20), 0.0, sp, 6.0, [[0.5, "pop", true], [1.1, "pop", false]])
		var a := {}
		for e in p.ev:
			if e.e == "air" and e.get("vert", false):
				a = e
				break
		if a.is_empty():
			a = first(p.ev, "air")
		var l := first(p.ev, "land", int(a.get("f", 0)))
		if a.is_empty() or l.is_empty():
			continue
		vair.append(float(l.t) - float(a.t))
		var top := 0.0
		for f in range(int(a.f), int(l.f)):
			top = maxf(top, (p.fr[f].board as Vector3).y - 2.4)
		over.append(top)
	out["vert: coping to wheels on ramp, s"] = stat(vair)
	out["vert: height over coping, m"] = stat(over)

	# --- grinds
	var settle: Array = []
	var pull: Array = []
	for m: Array in [["ledge", Vector3(19.35, 0, 9.0)], ["rail", Vector3(29.35, 0, 9.0)]]:
		for d: Array in [[0, 0], [0, -1], [0, 1], [-1, 1], [1, -1], [1, 0], [-1, 0], [1, 1], [-1, -1]]:
			for when: float in [0.95, 1.0, 1.05]:
				var p := play(wq, es, m[1], 4.0, 6.5, 3.4, [[0.45, "pop", true], [0.85, "pop", false], [when, "lock", true], [when, "x", float(d[0])], [when, "y", float(d[1])], [2.6, "lock", false]])
				var l := first(p.ev, "lock")
				if l.is_empty():
					continue
				var f0: int = l.f
				# how far the drawn board is moved in three frames beyond what its own speed moves it
				var w := 0.0
				for f in range(f0, mini(f0 + 3, p.fr.size() - 1)):
					var va: Vector3 = p.fr[f0 - 1].vel / FPS
					var vb: Vector3 = p.fr[f].vel / FPS
					var mv: Vector3 = (p.fr[f].board as Vector3) - (p.fr[f - 1].board as Vector3)
					w += (mv - Geometry3D.get_closest_point_to_segment(mv, va, vb)).length()
				pull.append(w / 0.80)
				var fs := settled(p.fr, f0, SkaterSim.S.GRIND)
				if fs >= 0.0:
					settle.append(fs)
	out["grind: contact to settled pose, s"] = stat(settle)
	out["grind: pull onto the edge in three frames, board lengths"] = stat(pull)

	# --- manual out of a landing
	var mset: Array = []
	for hold: float in [0.2, 0.35]:
		var p := play(wq, es, Vector3(0, 0, 30), 0.0, 6.0, 4.5, [[1.5, "pop", true], [1.5 + hold, "pop", false], [1.9 + hold, "lock", true], [3.6 + hold, "lock", false]])
		var m := first(p.ev, "manual")
		if m.is_empty():
			continue
		var fs := settled(p.fr, m.f, SkaterSim.S.RIDE)
		if fs >= 0.0:
			mset.append(fs)
	out["manual: touchdown to settled balance, s"] = stat(mset)

	# --- the push: how far the pushing foot slides over the ground, as a share of the way the board goes
	var slide: Array = []
	for sp: float in [2.0, 4.0, 6.0]:
		var p := play(wq, es, Vector3(0, 0, 30), 0.0, sp, 4.0, [[0.2, "y", 1.0]])
		var f := 1
		while f < p.fr.size():
			if p.fr[f].planted and p.fr[f - 1].planted:
				var f1 := f
				while f1 + 1 < p.fr.size() and p.fr[f1 + 1].planted:
					f1 += 1
				# the foot that is lower
				var j := "lft" if (p.fr[f].J.lft as Vector3).y < (p.fr[f].J.rft as Vector3).y else "rft"
				var way := 0.0
				for q in range(f, f1 + 1):
					var d: Vector3 = (p.fr[q].J[j] as Vector3) - (p.fr[q - 1].J[j] as Vector3)
					way += absf(d.dot(p.fr[q].fwd))
				var bd: float = ((p.fr[f1].pos as Vector3) - (p.fr[f - 1].pos as Vector3)).length()
				if bd > 0.15:
					slide.append(way / bd)
				f = f1 + 1
			f += 1
	out["push: share of the board's way the planted foot slides (the ankle turns over it)"] = stat(slide)

	# --- lean in a carve against the lean a balanced rider needs
	var p := play(wq, es, Vector3(0, 0, 30), 0.0, 6.5, 4.0, [[0.5, "x", 1.0]])
	var best := 0.0
	var need := 0.0
	for f in range(60, p.fr.size() - 1):
		var J: Dictionary = p.fr[f].J
		var axis := ((J.neck as Vector3) - ((J.lft as Vector3) + (J.rft as Vector3)) * 0.5).normalized()
		var v0: Vector3 = p.fr[f - 1].vel
		var v1: Vector3 = p.fr[f].vel
		var side := v1.normalized().cross(Vector3.UP)
		var acc := ((v1 - v0) * FPS).dot(side)
		var lean := rad_to_deg(asin(clampf(axis.dot(side), -1.0, 1.0)))
		if absf(lean) > absf(best):
			best = lean
		need = maxf(need, absf(rad_to_deg(atan(acc / 9.81))))
	out["carve: lean of the body, deg"] = {"mean": absf(best), "n": 1}
	out["carve: lean a balanced rider needs, deg"] = {"mean": need, "n": 1}
	out["cruise speed, m/s"] = {"mean": r.fr[-1].vel.length(), "n": 1}

	# --- landings in random play: is the pose replaced in one frame?
	A = audit_script.new()
	var rng := RandomNumberGenerator.new()
	var reps := 0
	var total := 0
	var steps: Array = []
	for s in 14:
		rng.seed = 5000 + seed0 * 100 + s
		var scr: Array = A.random_script(rng, 20.0)
		var q := play(wq, es, [Vector3(0, 0, 10), Vector3(20, 0, 9), Vector3(29.4, 0, 9), Vector3(-20, 0, -18), Vector3(-34, 1.6, 8)][s % 5], 0.0, 5.0, 20.0, scr, s)
		for e in q.ev:
			if e.e == "land" and int(e.f) + 8 < q.fr.size() and int(e.f) > 4:
				total += 1
				var x := replaced(q.fr, e.f)
				steps.append(x.step)
				if x.rep:
					reps += 1
	out["landings in which the pose is replaced in one frame, share"] = {"mean": float(reps) / maxi(total, 1), "n": total}
	out["landings: largest one-frame change of pose, share of body height"] = stat(steps)
	A.free()

	print(JSON.stringify(out, " "))
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()
	quit()
