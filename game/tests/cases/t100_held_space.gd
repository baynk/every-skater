extends TestCase
## Whoever holds Space loads (the critic of round 2, "Popping": "the Space crouch is one frozen shape"). His arms go down past his knees and back as he goes down, they are not still down there
## either, and they go forward and up with the pop. A tap is too short for any of it.

const A := preload("res://tests/arms_audit.gd")


## Every picture of one hold: {t, lt (how long he holds it), air, [wrist - its shoulder, f and b], ahead (hand before its shoulder, the way the chest faces), low (hand under the hips)}
func _hold(sim0: SkaterSim, goofy: bool, secs: float) -> Array:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	sim.reset(Vector3(0, 0, 30), Vector3(0, 0, -1), 6.0, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var out: Array = []
	for f in int((0.5 + secs + 0.5) * 60.0):
		var t := f / 60.0
		inp.set("pop", t >= 0.5 and t < 0.5 + secs)
		for i in 2:
			sim.push_rest = 99.0
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		var gx := an.global_transform
		var g := func(j: int) -> Vector3: return gx * (an.rig.g[j] as Transform3D).origin
		var fw := (gx.basis * Basis(an.qc)).z
		fw = Vector3(fw.x, 0, fw.z).normalized()
		var o := {"t": t - 0.5, "air": sim.state == SkaterSim.S.AIR, "load": sim.loading, "hips": g.call(RiderRig.HIPS)}
		for k in 2:
			var s := k if an.facing > 0.0 else 1 - k
			var w: Vector3 = g.call(RiderRig.LH if s == 0 else RiderRig.RH)
			var sh: Vector3 = g.call(RiderRig.LUA if s == 0 else RiderRig.RUA)
			var n: String = ["f", "b"][k]
			o["w" + n] = w - (o.hips as Vector3)
			o["ahead" + n] = (w - sh).dot(fw)
			o["low" + n] = float(o.hips.y) - w.y
			o["up" + n] = w.y - sh.y
		out.append(o)
	an.queue_free()
	return out


func _median(a: Array, k: String) -> float:
	var v: Array = a.map(func(f): return float(f[k]))
	v.sort()
	return v[v.size() / 2]


func test_the_arms_load_too() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		var nm := "goofy" if goofy else "regular"
		var fr := _hold(sim, goofy, 1.6)
		var early := fr.filter(func(f): return f.t > 0.08 and f.t < 0.14)
		var late := fr.filter(func(f): return f.t > 0.55 and f.t < 1.55)
		for n: String in ["f", "b"]:
			var went := 0.0
			for f: Dictionary in fr.filter(func(f): return f.t > 0.14 and f.t < 0.60):
				went = maxf(went, ((f["w" + n] as Vector3) - (early[0]["w" + n] as Vector3)).length())
			var path := 0.0
			var still := 0
			var most := 0
			for i in range(1, late.size()):
				path += ((late[i]["w" + n] as Vector3) - (late[i - 1]["w" + n] as Vector3)).length()
				var j := i
				while j > 0 and ((late[i]["w" + n] as Vector3) - (late[j - 1]["w" + n] as Vector3)).length() < 0.012:
					j -= 1
				most = maxi(most, i - j)
			info[nm + " " + n] = "the hand goes %.2f m under its shoulder as he loads; held, it is %+.2f m before its shoulder (%+.2f at first) and %.2f under the hips, %.2f m/s, at one place for %.2f s" % [went, _median(late, "ahead" + n), _median(early, "ahead" + n), _median(late, "low" + n), path / (late.size() / 60.0), most / 60.0]
			check(went >= 0.20, "%s %s: the hand goes %.2f m as he loads" % [nm, n, went])
			check(_median(late, "low" + n) >= -0.06, "%s %s: the hand is %.2f m over the hips" % [nm, n, -_median(late, "low" + n)])
			check(path / (late.size() / 60.0) >= 0.10, "%s %s: the hand goes %.2f m a second while he holds it" % [nm, n, path / (late.size() / 60.0)])
			check(most / 60.0 <= 0.34, "%s %s: the hand is at one place for %.2f s" % [nm, n, most / 60.0])
		check(minf(_median(late, "aheadf"), _median(late, "aheadb")) <= -0.06, "%s: no arm is back: %+.2f and %+.2f m before their shoulders" % [nm, _median(late, "aheadf"), _median(late, "aheadb")])
		# with the pop they go forward and up
		var pop := fr.filter(func(f): return f.t > 1.55 and f.t < 1.62)
		var air := fr.filter(func(f): return f.air and f.t > 1.60 and f.t < 1.86)
		check(air.size() > 5, "%s: no jump" % nm)
		if air.size() > 5:
			var up := maxf(_median(air, "upf") - _median(pop, "upf"), _median(air, "upb") - _median(pop, "upb"))
			info[nm + " pop"] = "%.2f m up with the pop" % up
			check(up >= 0.15, "%s: an arm goes %.2f m up with the pop" % [nm, up])
