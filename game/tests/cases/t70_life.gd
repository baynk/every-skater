extends TestCase
## He lives as people do, as the camera behind him sees it (three judges, Nov 27, of arms that live: "he freezes between actions: rolling pictures are one pose slid along; a rider
## never stops making small corrections in ankles, knees, hips and hands"; "turns break at the waist: legs lean far, trunk upright on top"; "shoulders do not open first and lead";
## "the head rides rigidly on the trunk"). What goes how far within 0.6 s, across the way he goes, of people (tools/anim/life_people.py; a quarter, the middle, three quarters of all
## their pieces) and of him: between their quarter and their three quarters and a half more (what people do most is not too much; what is tracked of heads jumps by itself, no upper
## bound on those), rolling, in a turn, pushing. In a turn the trunk leans as the legs do (people three degrees less in the middle, ten to twenty in one of ten); the eyes go into it
## first, then the shoulders, then the hips.
const ST := preload("res://tests/stance.gd")
const LF := preload("res://tests/life.gd")
const F := Vector3(0, 0, -1)


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -500, 200, 80)
	return k


func _ride(sim: SkaterSim, goofy: bool, speed: float, secs: float, script: Array, each := Callable()) -> Array:
	sim.goofy = goofy
	sim.reset(Vector3(0, 0, 40), F, speed, 7)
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
		if each.is_valid():
			each.call(sim, inp, t)
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		var d := ST.take(an, sim, t)
		var l := LF.take(an, sim, d)
		l.push = sim.push_t >= 0.0 or an.push_w > 0.1
		l.load = sim.loading
		out.append(l)
	holder.remove_child(an)
	an.free()
	return out


func _steady(v: float) -> Callable:
	return func(s: SkaterSim, _i, _t):
		s.push_rest = 9.0
		if s.state == SkaterSim.S.RIDE and s.vel.length() > 0.1:
			s.vel = s.vel.normalized() * v


func _tell(who: String, fr: Array) -> Dictionary:
	var o := LF.measure(fr)
	for c: String in LF.CH:
		info["%s, %s" % [who, c]] = "0.6 s %.3f  1.0 s %.3f  step %.3f" % [o[c].range06, o[c].range10, o[c].step]
	var an: Array = fr.map(func(f): return f.ankles)
	an.sort()
	var kn: Array = fr.map(func(f): return f.knees)
	kn.sort()
	info["%s, stance" % who] = "ankles %.2f knees %.2f apart (middle), knees to the side %.3f" % [an[an.size() / 2], kn[kn.size() / 2], fr.map(func(f): return f.knees_apart).reduce(func(a, b): return a + b, 0.0) / fr.size()]
	return o


# [a quarter, the middle, three quarters] of people within 0.6 s: rolling at their ease, rolling, in a turn, pushing
const PEOPLE := {
	"ease": {"hips_z": [0.031, 0.048, 0.071], "sho_z": [0.023, 0.072, 0.092], "head_z": [0.031, 0.129, 0.206], "knee": [8.6, 12.4, 18.1], "knees_apart": [0.024, 0.042, 0.059]},
	"roll": {"hips_z": [0.030, 0.048, 0.070], "sho_z": [0.040, 0.074, 0.105], "head_z": [0.043, 0.126, 0.175], "knee": [8.9, 15.0, 21.8], "knees_apart": [0.030, 0.043, 0.062]},
	"carve": {"hips_z": [0.078, 0.114, 0.233], "sho_z": [0.119, 0.170, 0.317], "head_z": [0.144, 0.241, 0.364], "knee": [10.6, 16.1, 24.6], "knees_apart": [0.036, 0.056, 0.086]},
	"push": {"hips_z": [0.052, 0.081, 0.109], "sho_line": [6.3, 14.9, 19.1]}}


func _as(who: String, fr: Array, kind: String) -> void:
	var o := _tell(who, fr)
	for c: String in PEOPLE[kind]:
		var p: Array = PEOPLE[kind][c]
		# (nearer their quarter than their middle; in a turn, of which four people were filmed, their quarter)
		var least := lerpf(float(p[0]), float(p[1]), 0.0 if kind == "carve" else 0.35)
		check(o[c].range06 >= least, "%s: %s goes %.3f within 0.6 s (people %.3f, a quarter of them under %.3f)" % [who, c, o[c].range06, p[1], p[0]])
		if c != "head_z":
			check(o[c].range06 <= float(p[2]) * 1.5, "%s: %s goes %.3f within 0.6 s (people %.3f, three quarters of them under %.3f)" % [who, c, o[c].range06, p[1], p[2]])


func test_rolling_lives() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		_as("roll 4 m/s, " + w, _ride(sim, goofy, 4.0, 14.0, [], _steady(4.0)).slice(60), "ease")
		_as("roll 7 m/s, " + w, _ride(sim, goofy, 7.0, 14.0, [], _steady(7.0)).slice(60), "roll")


func test_pushing_lives() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		_as("push, " + ("goofy" if goofy else "regular"), _ride(sim, goofy, 4.0, 12.0, [[0.2, "push", true]]).slice(40), "push")


func test_a_turn_is_one_line() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		var w := "goofy" if goofy else "regular"
		for v: float in [4.0, 6.0, 8.0]:
			var fr := _ride(sim, goofy, v, 12.0, [[0.4, "x", 0.6], [2.8, "x", -0.6], [5.2, "x", 0.9], [7.6, "x", -0.9]], _steady(v)).slice(60)
			if v == 6.0:
				_as("carve 6 m/s, " + w, fr, "carve")
			var ds: Array = []
			var lg: Array = []
			for f: Dictionary in fr:
				if absf(f.legs_side) > 10.0:
					ds.append((f.lean_side - f.legs_side) * signf(f.legs_side))
					lg.append(absf(f.legs_side))
			check(ds.size() > 60, "%s, %.0f m/s: no turn (%d pictures)" % [w, v, ds.size()])
			if ds.size() <= 60:
				continue
			ds.sort()
			lg.sort()
			info["a line, %s, %.0f m/s" % [w, v]] = "legs %.0f deg over (middle), the trunk %.0f %.0f %.0f more than they (10, 50, 90 of 100)" % [lg[lg.size() / 2], ds[ds.size() / 10], ds[ds.size() / 2], ds[ds.size() * 9 / 10]]
			check(ds[ds.size() / 2] >= -8.0, "%s, %.0f m/s: the trunk leans %.0f degrees less than the legs (people 3)" % [w, v, -ds[ds.size() / 2]])
			check(ds[ds.size() / 10] >= -20.0, "%s, %.0f m/s: one picture in ten has the trunk %.0f degrees more upright than the legs (people 10 to 20)" % [w, v, -ds[ds.size() / 10]])


## The same ride with the turn and without: what differs is the turn's.
func test_the_eyes_lead_a_turn() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for x: float in [0.8, -0.8]:
			var who := "%s, %s" % ["goofy" if goofy else "regular", "right" if x > 0.0 else "left"]
			var a := _ride(sim, goofy, 5.0, 4.0, [[2.0, "x", x]], _steady(5.0))
			var b := _ride(sim, goofy, 5.0, 4.0, [], _steady(5.0))
			var when := {}
			var far := {}
			for c: String in ["yaw_head", "yaw_sho", "yaw_hip"]:
				var d: Array = []
				for i in mini(a.size(), b.size()):
					d.append(rad_to_deg(angle_difference(deg_to_rad(b[i][c]), deg_to_rad(a[i][c]))))
				var end := 0.0
				for i in range(170, 190):
					end += float(d[i]) / 20.0
				far[c] = end
				when[c] = 9.0
				for i in range(120, 190):
					if float(d[i]) * signf(x) > 0.5 * absf(end):
						when[c] = (i - 120) / 60.0
						break
			info[who] = "half of the way after %.2f %.2f %.2f s (head, shoulders, hips), all of it %.0f %.0f %.0f deg" % [when.yaw_head, when.yaw_sho, when.yaw_hip, far.yaw_head, far.yaw_sho, far.yaw_hip]
			check(far.yaw_head * signf(x) >= 18.0, "%s: the head turns %.0f degrees into it" % [who, far.yaw_head * signf(x)])
			check(far.yaw_sho * signf(x) >= 8.0, "%s: the shoulders open %.0f degrees into it" % [who, far.yaw_sho * signf(x)])
			check(when.yaw_head + 0.03 <= when.yaw_sho, "%s: the shoulders go %.2f s after it, the head %.2f" % [who, when.yaw_sho, when.yaw_head])
			check(when.yaw_sho <= when.yaw_hip + 0.001, "%s: the hips go %.2f s after it, the shoulders %.2f" % [who, when.yaw_hip, when.yaw_sho])
