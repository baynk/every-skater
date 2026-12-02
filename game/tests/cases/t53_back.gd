extends TestCase
## Nobody folds at the hips with a hollow back (RiderRig._roll_under): where both thighs are up the pelvis rolls under the chest, and nothing else of him
## is anywhere else for it.

const MOVES := {
	"ollie": [[0.5, "pop", true], [0.95, "pop", false]],
	"kickflip": [[0.5, "pop", true], [0.95, "pop", false], [0.97, "flip", true], [1.07, "flip", false]],
	"shove": [[0.5, "pop", true], [0.95, "pop", false], [0.97, "y", -1.0], [0.98, "flip", true], [1.08, "flip", false], [1.2, "y", 0.0]],
	"grab": [[0.5, "pop", true], [0.95, "pop", false], [1.0, "grab", true], [1.3, "grab", false]],
}
const UP := 70.0                 # degrees the thighs are up against the pelvis, in the mean
const HOLLOW := 15.0             # and then the chest is bent back over it by no more than this


## For every frame: how far the thighs are up, how far the chest is bent back over the pelvis, and where everything but the pelvis is.
func _watch(sim: SkaterSim, goofy: bool, script: Array) -> Array:
	sim.goofy = goofy
	sim.reset(Vector3(20, 0, 8), Vector3(0, 0, -1), 6.0, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var k := 0
	var out: Array = []
	for f in 150:
		while k < script.size() and float(script[k][0]) <= f / 60.0 + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		var g: Array[Transform3D] = an.rig.g
		var q := func(i: int) -> Basis: return (g[i].basis.orthonormalized() * (Basis(an.rig.corr[i]) * an.rig.rest_g[i].basis.orthonormalized()).inverse()).orthonormalized()
		var inv: Basis = (q.call(RiderRig.HIPS) as Basis).inverse()
		var up: Vector3 = inv * ((q.call(RiderRig.UCHEST) as Basis) * Vector3.UP)
		var lift := 0.0
		for s in 2:
			var t: Vector3 = inv * (g[RiderRig.LLL if s == 0 else RiderRig.RLL].origin - g[RiderRig.LUL if s == 0 else RiderRig.RUL].origin).normalized()
			lift += 0.5 * rad_to_deg(atan2(t.z, -t.y))
		var at: Array = []
		for i in [RiderRig.SPINE, RiderRig.UCHEST, RiderRig.HEAD, RiderRig.LUL, RiderRig.RUL, RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF, RiderRig.LLA, RiderRig.RLA, RiderRig.LH, RiderRig.RH]:
			at.append(an.skel.get_bone_global_pose(an.rig.idx[i]))
		out.append([lift, rad_to_deg(atan2(-up.z, up.y)), at])
	an.queue_free()
	return out


func test_no_hollow_back_with_the_thighs_up() -> void:
	var kit := TestKit.new(holder)
	kit.plane("concrete", -40, -90, 60, 60)
	var sim := await make_sim(kit)
	var seen := {}
	for goofy: bool in [false, true]:
		for m: String in MOVES:
			var on := _watch(sim, goofy, MOVES[m])
			RiderRig.roll = 0.0
			var off := _watch(sim, goofy, MOVES[m])
			RiderRig.roll = 0.9
			var most := -99.0
			var was := -99.0
			var n := 0
			var moved := 0.0
			var arms := 0.0
			for f in on.size():
				# (how far they are up is measured against the pelvis: as it would be without)
				if float(off[f][0]) > UP:
					n += 1
					most = maxf(most, on[f][1])
					was = maxf(was, off[f][1])
				for i in (on[f][2] as Array).size():
					var a: Transform3D = on[f][2][i]
					var b: Transform3D = off[f][2][i]
					if i > 8:
						# (they stay out of the pelvis wherever it is)
						arms = maxf(arms, a.origin.distance_to(b.origin))
						continue
					moved = maxf(moved, maxf(a.origin.distance_to(b.origin), 0.1 * a.basis.orthonormalized().get_rotation_quaternion().angle_to(b.basis.orthonormalized().get_rotation_quaternion())))
			seen["%s%s" % [m, " goofy" if goofy else ""]] = "%d frames, hollow by %.0f without it, %.0f with it; elbows and wrists %.0f mm" % [n, was, most, arms * 1000.0]
			check(most < HOLLOW, "%s%s: bent back over the pelvis by %.1f degrees (%.1f without it)" % [m, " (goofy)" if goofy else "", most, was])
			check(moved < 0.002, "%s%s: something else moved by %.1f mm" % [m, " (goofy)" if goofy else "", moved * 1000.0])
			check(arms < 0.02, "%s%s: an arm moved by %.1f mm" % [m, " (goofy)" if goofy else "", arms * 1000.0])
	info["hollow"] = seen
