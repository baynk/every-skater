extends TestCase
## Something touches him, and it is seen (the rehearsal's worst thing 5: "things stop him like glass ... none looked like anything"; play tells
## it: events brush, knock, stumble). A brush at the height of the shoulder: a hand goes to the wall and comes off, the trunk gives away from it,
## the more the harder. Low down the knees take it. In the air the trunk is thrown the way he was pushed. A stumble that pushed him sideways
## ends with a foot on the ground on that side; straight ahead a hand meets the wall. All against the same ride in which he is not told (the
## simulation is the same one, tick for tick). Limits: what can be seen at all, and what would be too much for a brush.

const ST := preload("res://tests/stance.gd")
const WA := preload("res://tests/wall_audit.gd")
const F := Vector3(0, 0, -1)


## One ride: 60 drawn pictures a second. `hide`: events the picture is not told. `told`: called with every event and the time.
## `put`: called as put.call(t) before each picture, returns events to tell besides.
func _ride(sim: SkaterSim, goofy: bool, at: Vector3, dir: Vector3, speed: float, secs: float, script: Array, hide: Array, put := Callable(), near := false) -> Array:
	sim.goofy = goofy
	sim.reset(at, dir, speed, 7)
	sim.push_rest = 99.0
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	var inp := SimInput.new()
	var out: Array = []
	var k := 0
	for f in int(secs * 60.0):
		var t := f / 60.0
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		var tell: Array = []
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				tell.append(e)
				if not e.e in hide:
					an.on_event(e)
			sim.events.clear()
		if put.is_valid():
			for e: Dictionary in put.call(t, sim):
				tell.append(e)
				if not e.e in hide:
					an.on_event(e)
		an.update(1.0 / 60.0, 1.0)
		var d := ST.take(an, sim, t)
		var xf := an.global_transform
		d.events = tell
		d.state = sim.state
		d.loading = sim.loading
		var pel: Vector3 = xf * ((d.joints.hip_l + d.joints.hip_r) * 0.5)
		d.pel = pel
		d.trunk_w = (xf * (d.joints.neck as Vector3) - pel).normalized()
		d.sho_w = (xf.basis * ((d.joints.sho_r as Vector3) - (d.joints.sho_l as Vector3))).normalized()
		var P := WA.parts(an.rig)
		d.hands = [xf * (P["hand l"][0] as Vector3), xf * (P["hand l"][1] as Vector3), xf * (P["hand r"][0] as Vector3), xf * (P["hand r"][1] as Vector3)]
		d.feet_w = [xf * ((P["sole l"][0] as Vector3).lerp(P["sole l"][1], 0.5)), xf * ((P["sole r"][0] as Vector3).lerp(P["sole r"][1], 0.5))]
		var bx := xf * an.board.transform
		d.board = bx
		d.hips_b = bx.affine_inverse() * pel
		d.feet_b = [bx.affine_inverse() * (d.feet_w[0] as Vector3), bx.affine_inverse() * (d.feet_w[1] as Vector3)]
		d.sim = Transform3D(Basis(sim.fwd.cross(sim.up), sim.up, -sim.fwd), sim.pos)
		d.lead = sim.vel
		d.deep = 0.0
		d.part = ""
		if near:
			for p: Array in WA.in_place(an, sim, sim.wq):
				if p[1] > d.deep:
					d.deep = p[1]
					d.part = p[0]
		out.append(d)
		if sim.state == SkaterSim.S.BAIL:
			break
	holder.remove_child(an)
	an.free()
	return out


func _first(fr: Array, ev: String) -> int:
	for i in fr.size():
		for e: Dictionary in fr[i].events:
			if e.e == ev:
				return i
	return -1


## Largest of what `f` gives over pictures a..b of both.
func _most(a: Array, b: Array, from: int, to: int, f: Callable) -> float:
	var m := -INF
	for i in range(maxi(from, 0), mini(to, mini(a.size(), b.size()))):
		m = maxf(m, f.call(a[i], b[i]))
	return m


## What of him was in it, and when: {part: [pictures after the first frame of `from`, mm]}
func _parts(fr: Array, from := 0) -> Dictionary:
	var r := {}
	for i in range(from, fr.size()):
		if fr[i].deep > 0.030:
			if not r.has(fr[i].part):
				r[fr[i].part] = []
			r[fr[i].part].append("%d:%.0f" % [i - from, fr[i].deep * 1000.0])
	return r


func _elbows(fr: Array, from: int, to: int) -> Array:
	var v := 0.0
	for i in range(maxi(from, 1), mini(to, fr.size())):
		for s: String in ["wri_l", "wri_r"]:
			v = maxf(v, (fr[i].joints[s] as Vector3).distance_to(fr[i - 1].joints[s]) * 60.0)
	return [v]


## Along a wall, his shoulder against it: hand to it and off, trunk away from it, more for more, and nothing of him in it.
func test_a_brush_at_the_shoulder() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0, 0, -50), Vector3(1, 2.5, 20), false)
	k.box("granite", Vector3(-41, 0, -50), Vector3(-40, 2.5, 20), false)
	var sim := await make_sim(k)
	var lean := {}
	for goofy: bool in [false, true]:
		for right: bool in [true, false]:
			for sp: float in [2.5, 4.5]:
				for into: float in [0.7, 1.3]:
					var sd := 1.0 if right else -1.0
					var a := asin(minf(into / sp, 0.55))
					var d := Vector3(sin(a) * sd, 0, -cos(a))
					var at := Vector3(0.0 if right else -40.0, 0, 2.0) - d * 2.0 - Vector3(0.25 * sd, 0, 0)
					var on := _ride(sim, goofy, at, d, sp, 2.2, [], [], Callable(), true)
					var off := _ride(sim, goofy, at, d, sp, 2.2, [], ["brush"], Callable(), true)
					var who := "%s, wall %s, %.1f m/s, %.1f into it" % ["goofy" if goofy else "regular", "right" if right else "left", sp, into]
					var b := _first(on, "brush")
					check(b > 0, who + ": no brush")
					if b < 0:
						continue
					var n := Vector3(-sd, 0, 0)
					var tr := _most(on, off, b, b + 24, func(p, q): return ((p.trunk_w as Vector3) - q.trunk_w).dot(n))
					var deg := rad_to_deg(tr)
					lean["%s %s %.1f %.1f" % ["g" if goofy else "r", "R" if right else "L", sp, into]] = snappedf(deg, 0.1)
					check(deg >= lerpf(3.0, 6.0, (into - 0.7) / 0.6), who + ": the trunk gives %.1f degrees" % deg)
					check(deg <= 22.0, who + ": the trunk is thrown %.1f degrees by a brush" % deg)
					check(absf(_most(on, off, b + 50, b + 60, func(p, q): return rad_to_deg((p.trunk_w as Vector3).angle_to(q.trunk_w)))) < 4.0, who + ": and the trunk")
					# not through it, and not flung
					var bad := on.filter(func(p): return p.deep > 0.030).size() - off.filter(func(p): return p.deep > 0.030).size()
					check(bad <= 2, who + ": %d pictures more in the wall %s" % [bad, _parts(on, b)])
					var v: float = _elbows(on, b, b + 40)[0]
					check(v < 6.0, who + ": a hand at %.1f m/s" % v)
	info["lean"] = lean


## A ledge at the shins: the knees and hips give, the arms come out; he does not stand there.
func test_a_brush_at_the_shins() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0, 0, -50), Vector3(1, 0.45, 20), false)
	k.box("granite", Vector3(-41, 0, -50), Vector3(-40, 0.45, 20), false)
	var sim := await make_sim(k)
	var got := {}
	for goofy: bool in [false, true]:
		for right: bool in [true, false]:
			for into: float in [0.7, 1.3]:
				var sd := 1.0 if right else -1.0
				var a := asin(into / 4.0)
				var d := Vector3(sin(a) * sd, 0, -cos(a))
				var at := Vector3(0.0 if right else -40.0, 0, 2.0) - d * 2.0 - Vector3(0.25 * sd, 0, 0)
				var on := _ride(sim, goofy, at, d, 4.0, 2.0, [], [], Callable(), true)
				var off := _ride(sim, goofy, at, d, 4.0, 2.0, [], ["brush"], Callable(), true)
				var who := "%s, ledge %s, %.1f into it" % ["goofy" if goofy else "regular", "right" if right else "left", into]
				var b := _first(on, "brush")
				check(b > 0, who + ": no brush")
				if b < 0:
					continue
				var down := _most(on, off, b, b + 20, func(p, q): return (q.pel as Vector3).y - (p.pel as Vector3).y)
				var arms := _most(on, off, b, b + 24, func(p, q): return maxf(minf(p.off_l, 0.5) - minf(q.off_l, 0.5), minf(p.off_r, 0.5) - minf(q.off_r, 0.5)))
				got["%s %s %.1f" % ["g" if goofy else "r", "R" if right else "L", into]] = [snappedf(down * 100, 0.1), snappedf(arms * 100, 0.1)]
				check(down >= lerpf(0.020, 0.030, (into - 0.7) / 0.6), who + ": the hips give %.0f mm" % (down * 1000))
				check(arms >= 0.05, who + ": an arm goes out by %.0f mm" % (arms * 1000))
				check(on.filter(func(p): return p.deep > 0.030).size() - off.filter(func(p): return p.deep > 0.030).size() <= 2, who + ": in it")
	info["down and out (cm)"] = got


## In the air: thrown the way he was pushed, and he has himself again before he lands.
func test_a_knock_in_the_air() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 60)
	var sim := await make_sim(k)
	var got := {}
	for goofy: bool in [false, true]:
		for side: String in ["left", "right", "back"]:
			var tell := func(t: float, s: SkaterSim) -> Array:
				if s.state == SkaterSim.S.AIR and absf(t - 0.70) < 0.009:
					var r := s.fwd.cross(s.up)
					var n := {"left": -r, "right": r, "back": -s.fwd}[side] as Vector3
					return [{"e": "knock", "n": n, "dv": 2.6, "board": false, "right": side == "left", "front": side == "back"}]
				return []
			var script := [[0.15, "pop", true], [0.48, "pop", false]]
			var on := _ride(sim, goofy, Vector3(0, 0, 10), F, 6.0, 2.0, script, [], tell)
			var off := _ride(sim, goofy, Vector3(0, 0, 10), F, 6.0, 2.0, script, ["knock"], tell)
			var b := _first(on, "knock")
			var who := "%s, pushed %s" % ["goofy" if goofy else "regular", side]
			check(b > 0 and on[b].state == SkaterSim.S.AIR, who + ": not in the air")
			if b < 0:
				continue
			var n: Vector3 = on[b].events.filter(func(e): return e.e == "knock")[0].n
			# (bent over already he goes round less far than he is turned: the angle, if it is that way)
			var deg := rad_to_deg(_most(on, off, b, b + 14, func(p, q): return (p.trunk_w as Vector3).angle_to(q.trunk_w) if ((p.trunk_w as Vector3) - q.trunk_w).dot(n) > 0.0 else 0.0))
			var arm := _most(on, off, b, b + 14, func(p, q): return maxf((p.joints.wri_l as Vector3).distance_to(q.joints.wri_l), (p.joints.wri_r as Vector3).distance_to(q.joints.wri_r)))
			got[who] = [snappedf(deg, 0.1), snappedf(arm, 0.01)]
			check(deg >= 6.0, who + ": the trunk goes %.1f degrees with it" % deg)
			check(deg <= 35.0, who + ": the trunk goes %.1f degrees with it" % deg)
			check(arm >= 0.10, who + ": an arm goes %.2f m" % arm)
			var late := absf(_most(on, off, b + 48, b + 54, func(p, q): return rad_to_deg((p.trunk_w as Vector3).angle_to(q.trunk_w))))
			check(late < 5.0, who + ": 0.8 s later the trunk is still %.1f degrees off" % late)
	info["trunk (deg), arm (m)"] = got


## Into a wall at a slant, too hard: he stumbles, and the foot that catches him is on the ground on the side he is pushed to, not in the wall.
func test_a_stumble_steps_to_where_he_is_pushed() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0, 0, -50), Vector3(1, 2.5, 20), false)
	k.box("granite", Vector3(-41, 0, -50), Vector3(-40, 2.5, 20), false)
	var sim := await make_sim(k)
	var got := {}
	for goofy: bool in [false, true]:
		for right: bool in [true, false]:
			for sp: float in [4.6, 5.6]:
				var sd := 1.0 if right else -1.0
				var a := asin(3.3 / sp)
				var d := Vector3(sin(a) * sd, 0, -cos(a))
				var at := Vector3(0.0 if right else -40.0, 0, 2.0) - d * 2.0 - Vector3(0.25 * sd, 0, 0)
				var on := _ride(sim, goofy, at, d, sp, 2.2, [], [], Callable(), true)
				var who := "%s, wall %s, %.1f m/s" % ["goofy" if goofy else "regular", "right" if right else "left", sp]
				var b := _first(on, "stumble")
				check(b > 0, who + ": no stumble")
				if b < 0:
					continue
				var e: Dictionary = on[b].events.filter(func(x): return x.e == "stumble")[0]
				var n: Vector3 = e.n
				if n.length() < 0.5:
					check(false, who + ": not told where from")
					continue
				# the lowest a foot gets beside the board, and where
				var side := 0.0
				var low := 9.0
				for i in range(b, mini(b + 36, on.size())):
					for j in 2:
						var fb: Vector3 = on[i].feet_b[j]
						var fw: Vector3 = on[i].feet_w[j]
						if absf(fb.x) > 0.12 and fw.y < low:
							low = fw.y
							side = (fw - (on[i].board as Transform3D).origin).dot(n.normalized())
				got[who] = [snappedf(low, 0.001), snappedf(side, 0.01)]
				check(low < 0.03, who + ": no foot on the ground (%.3f m)" % low)
				check(side > 0.08, who + ": the foot is down %.2f m on the side he is pushed to" % side)
				check(on.slice(b).filter(func(p): return p.deep > 0.030).size() <= 4, who + ": in the wall for %s pictures" % _parts(on, b))
				# and both are on it again
				var last: Dictionary = on[on.size() - 1]
				for j in 2:
					check((last.feet_b[j] as Vector3).y > 0.0 and absf((last.feet_b[j] as Vector3).x) < 0.11, who + ": a foot is off at the end")
	info["foot (height, side)"] = got
