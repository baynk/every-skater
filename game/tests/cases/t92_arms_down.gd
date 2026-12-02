extends TestCase
## Ryan, Nov 27: "the guy looks a little bit weird as he rides with his arms up in the air ... I just don't think that people really skate like that." After a landing, an edge and a manual
## the arms come down to his sides within half a second and do not stay out; in pops and flips there are no wings (both arms up at one height: the critic of round 2, "Popping").

const A := preload("res://tests/arms_audit.gd")


func _down(nm: String, fr: Array, from: float) -> void:
	# (pictures of riding from 0.5 to 1.1 s after it)
	var w: Array = fr.filter(func(f): return f.t >= from + 0.5 and f.t <= from + 1.1 and f.st == SkaterSim.S.RIDE)
	if w.size() < 12:
		info[nm + " (short)"] = w.size()
		return
	var hi: Array = w.map(func(f): return maxf(f.whs_f, f.whs_b))
	hi.sort()
	var up := w.filter(func(f): return maxf(f.uaw_f, f.uaw_b) > -25.0).size() / float(w.size())
	info[nm] = "higher hand %.2f m under its shoulder in the middle, %.2f at the highest; an upper arm over 25 degrees under the level for %.0f %%" % [-hi[hi.size() / 2], -hi[-1], up * 100.0]
	check(float(hi[hi.size() / 2]) <= -0.22, "%s: half a second later the higher hand is %.2f m under its shoulder" % [nm, -hi[hi.size() / 2]])
	check(up <= 0.10, "%s: half a second later an arm is out for %.0f %% of the time" % [nm, up * 100.0])


func test_the_arms_come_down() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.drop_kit(k)
	k.rail("steel", PackedVector3Array([Vector3(60.0, 0.42, 1), Vector3(60.0, 0.42, -12)]))
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		var g := " goofy" if goofy else ""
		for a: Array in A.airs():
			var r := A.play(holder, sim.wq, sim.edges, a[1], a[2], a[3], a[4] + 1.0, a[5], goofy, false, Callable(), A.no_push)
			var tl := -1.0
			for x: Array in r.events:
				if x[0] == "land" and float(x[1]) > 0.3:
					tl = x[1]
			if tl > 0.0:
				_down("%s%s" % [a[0], g], r.frames, tl)
		for lk: Array in [["5050", 0.0, 0.0], ["5-0", 0.0, -1.0], ["board", 1.0, 0.0]]:
			var sc: Array = [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.02, "x", lk[1]], [1.02, "y", lk[2]], [1.51, "x", 0.0], [1.51, "y", 0.0], [2.4, "lock", false]]
			var r := A.play(holder, sim.wq, sim.edges, Vector3(59.35, 0, 9.0), 4.0, 6.5, 5.0, sc, goofy, false, Callable(), A.no_push)
			var fr: Array = r.frames
			var tl := -1.0
			var was := false
			for f: Dictionary in fr:
				if f.st == SkaterSim.S.GRIND:
					was = true
				elif was and f.st == SkaterSim.S.RIDE and tl < 0.0:
					tl = f.t
			if tl > 0.0:
				_down("off a %s%s" % [lk[0], g], fr, tl)


func test_no_wings() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.drop_kit(k)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for a: Array in A.airs():
			var r := A.play(holder, sim.wq, sim.edges, a[1], a[2], a[3], a[4], a[5], goofy, false, Callable(), A.no_push)
			var ta := A.at(r, "pop", 0.2)
			if ta < 0.0:
				ta = A.at(r, "air", 0.2)
			var fr := A.air_frames(r, ta)
			if fr.size() < 12:
				continue
			var run := 0
			var most := 0
			for f: Dictionary in fr:
				# (both hands near the height of their shoulders or over it, within 12 cm of each other)
				run = run + 1 if minf(f.whs_f, f.whs_b) > -0.06 and absf(float(f.whs_f) - float(f.whs_b)) < 0.12 else 0
				most = maxi(most, run)
			var nm := str(a[0]) + (" goofy" if goofy else "")
			info[nm] = "both hands up at one height for %.2f s" % (most / 60.0)
			check(most <= 6, "%s: both hands are up at one height for %.2f s" % [nm, most / 60.0])
