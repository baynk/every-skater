extends TestCase
## The blind pairs of m50: "legs flying into a wide split during some flips" (a laser flip, q03 5.05 to 5.2 s; q10 2.05 to 2.2 s). Over all flips, both stances, short and long ones, off the flat and off a
## drop: the knees never more than 65 degrees apart, seen from the hips (and how far the thighs are spread to the sides, in the hips' own frame, is said).

const A := preload("res://tests/air_audit.gd")
const AUDIT := preload("res://tests/touch_audit.gd")
const IDS := ["kickflip", "heelflip", "treflip", "shove", "fs_shove", "laser", "hardflip", "inward"]


func _apart(an: RiderAnimator) -> float:
	var a: Vector3 = (an.rig.g[RiderRig.LLL] as Transform3D).origin - (an.rig.g[RiderRig.LUL] as Transform3D).origin
	var b: Vector3 = (an.rig.g[RiderRig.RLL] as Transform3D).origin - (an.rig.g[RiderRig.RUL] as Transform3D).origin
	return rad_to_deg(a.angle_to(b))


## How far the thighs are spread to the sides, in the hips' own frame (a knee that is drawn up beside a leg that is long is no split).
func _spread(an: RiderAnimator) -> float:
	var B: Basis = ((an.rig.g[RiderRig.HIPS] as Transform3D).basis * (an.rig.rest_g[RiderRig.HIPS] as Transform3D).basis.inverse()).orthonormalized()
	var a := B.inverse() * ((an.rig.g[RiderRig.LLL] as Transform3D).origin - (an.rig.g[RiderRig.LUL] as Transform3D).origin).normalized()
	var b := B.inverse() * ((an.rig.g[RiderRig.RLL] as Transform3D).origin - (an.rig.g[RiderRig.RUL] as Transform3D).origin).normalized()
	return rad_to_deg(asin(clampf(a.x, -1.0, 1.0)) + asin(clampf(-b.x, -1.0, 1.0)))


func _feet(an: RiderAnimator) -> float:
	return (an.rig.g[RiderRig.LF] as Transform3D).origin.distance_to((an.rig.g[RiderRig.RF] as Transform3D).origin)


func _fly(sim0: SkaterSim, id: String, goofy: bool, n: int, hold: float, drop: float) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	if drop > 0.0:
		sim.reset(Vector3(-54, 3.0, 10), Vector3(0, 0, -1), 6.5, 7)
	else:
		sim.reset(Vector3(3 * n, 0, 40), Vector3(0, 0, -1), 6.0, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.air_n = n
	an.teleport()
	var d: Array = A.FLIP_IDS[id]
	var p := 0.4 + hold
	if drop > 0.0:
		p = 1.22
	var keep := 0.12 if drop <= 0.0 else 0.5
	var script := [[p - hold, "pop", true], [p, "pop", false], [p + 0.04, "x", float(d[0])], [p + 0.04, "y", float(d[1])], [p + 0.06, "flip", true], [p + 0.06 + keep, "flip", false], [p + 0.10 + keep, "x", 0.0], [p + 0.10 + keep, "y", 0.0]]
	var inp := SimInput.new()
	var k := 0
	var o := {"most": 0.0, "at": 0.0, "feet": 0.0, "wide": 0.0, "wide_at": 0.0, "clip": "", "tp": -1.0, "tc": -1.0, "tl": -1.0, "shoe": 0, "shoe_deep": 0.0, "shoe_at": 0.0}
	for f in 260:
		var t := f / 60.0
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.push_rest = 9.0
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				if e.e == "pop" and float(o.tp) < 0.0:
					o.tp = t
				elif e.e == "catch" and float(o.tp) > 0.0:
					o.tc = t
				elif e.e == "land" and float(o.tp) > 0.0:
					o.tl = t
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if float(o.tp) > 0.0 and sim.state == SkaterSim.S.AIR:
			var a := _apart(an)
			var w := _spread(an)
			for q: Array in AUDIT.inside(an.rig, an.board.transform):
				if q[0] == "shoe in deck" and float(q[1]) > 0.020:
					o.shoe = int(o.shoe) + 1
					if float(q[1]) > float(o.shoe_deep):
						o.shoe_deep = q[1]
						o.shoe_at = t - float(o.tp)
			if w > float(o.wide):
				o.wide = w
				o.wide_at = t - float(o.tp)
			if a > float(o.most):
				o.most = a
				o.at = t - float(o.tp)
				o.feet = _feet(an)
				o.clip = "%s phase %.2f" % [an.air_clip, sim.flip_phase]
		if float(o.tl) > 0.0 or sim.state == SkaterSim.S.BAIL:
			break
	an.queue_free()
	return o


func test_no_flip_is_a_split() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -120, 90, 60)
	k.box("concrete", Vector3(-58, 0, 4), Vector3(-50, 3.0, 30), false)
	var sim := await make_sim(k)
	for id: String in IDS:
		var worst := 0.0
		var said := ""
		var flat := 0.0
		var wide := 0.0
		var wide_said := ""
		var n := 0
		for goofy: bool in [false, true]:
			for c: Array in [[0, 0.10, 0.0], [1, 0.25, 0.0], [2, 0.40, 0.0], [3, 0.55, 0.0], [4, 0.40, 0.0], [5, 0.55, 3.0], [6, 0.30, 3.0]]:
				var o := _fly(sim, id, goofy, c[0], c[1], c[2])
				n += 1
				if float(c[2]) <= 0.0:
					flat = maxf(flat, o.most)
				if float(o.wide) > wide:
					wide = o.wide
					wide_said = "%s jump %d%s, %.2f s after the pop (down %.2f)" % ["goofy" if goofy else "regular", c[0], " off 3 m" if float(c[2]) > 0.0 else "", o.wide_at, float(o.tl) - float(o.tp)]
				if float(o.most) > worst:
					worst = o.most
					said = "%s jump %d held %.2f s%s: %.2f s after the pop (caught %.2f, down %.2f), feet %.2f m apart, %s" % ["goofy" if goofy else "regular", c[0], c[1], " off 3 m" if float(c[2]) > 0.0 else "", o.at, float(o.tc) - float(o.tp), float(o.tl) - float(o.tp), o.feet, o.clip]
		info[id] = "spread %.0f degrees at the most, %s; between the thighs %.0f degrees at the most of %d (off the flat %.0f); %s" % [wide, wide_said, worst, n, flat, said]
		check(worst <= 65.0, "%s: the knees are %.0f degrees apart, %s" % [id, worst, said])


## And no shoe is in the board that turns under it, whatever closes: pictures of 14 jumps (both stances) with a sole more than 20 mm in the deck (touch_audit: the 8 cm under its top, between its edges). Before
## the splits, with them (m53), and at 99e18431, where this test began: kickflip 8, 20, 2; heelflip 12, 12, 12; treflip 2, 102, 2; laser 6, 6, 6; hardflip 6, 12, 6; the shoves and the inward 0.
const SHOE_MOST := {"kickflip": 0, "heelflip": 0, "treflip": 2, "shove": 0, "fs_shove": 0, "laser": 0, "hardflip": 0, "inward": 0}

func test_no_shoe_goes_into_the_deck() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -120, 90, 60)
	k.box("concrete", Vector3(-58, 0, 4), Vector3(-50, 3.0, 30), false)
	var sim := await make_sim(k)
	for id: String in IDS:
		var n := 0
		var worst := 0.0
		var said := ""
		for goofy: bool in [false, true]:
			for c: Array in [[0, 0.10, 0.0], [1, 0.25, 0.0], [2, 0.40, 0.0], [3, 0.55, 0.0], [4, 0.45, 0.0], [5, 0.55, 3.0], [6, 0.30, 3.0]]:
				var o := _fly(sim, id, goofy, c[0], c[1], c[2])
				n += int(o.shoe)
				if float(o.shoe_deep) > worst:
					worst = o.shoe_deep
					said = "%s jump %d, %.2f s after the pop" % ["goofy" if goofy else "regular", c[0], o.shoe_at]
		info[id] = "%d pictures of 14 jumps with a sole more than 20 mm in the deck, worst %.0f mm %s (at most %d)" % [n, worst * 1000.0, said, SHOE_MOST[id]]
		check(n <= int(SHOE_MOST[id]), "%s: %d pictures (at most %d), %.0f mm, %s" % [id, n, SHOE_MOST[id], worst * 1000.0, said])
