extends TestCase
## The way down (blind judges, Nov 27: "legs straight, arms at the sides", "comes down like a lift"; on their tape both hands were 0.33 and 0.40 m under the shoulders, side by side).
## Tracked people (tools/anim/way_down_people.py, wrist over its shoulder): 26 airs: the higher hand is at +0.17 in the middle 0.3 and 0.2 s before the touch (lowest
## quarter -0.13 and +0.09), +0.08 0.1 s before it and 0.19 under it as the wheels are down; the lower one 0.3 to 0.5 m below that. In airs over half a second; a hand that holds the board, an edge or a wall that is coming are another matter.

const A := preload("res://tests/arms_audit.gd")


func test_one_hand_is_up_on_the_way_down() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.drop_kit(k)
	var sim := await make_sim(k)
	var n := 0
	var sum := {0.3: [], 0.2: [], 0.1: []}
	for a: Array in A.airs():
		for goofy: bool in [false, true]:
			var r := A.play(holder, sim.wq, sim.edges, a[1], a[2], a[3], a[4], a[5], goofy, false, Callable(), A.no_push)
			var ta := A.at(r, "pop", 0.2)
			if ta < 0.0:
				ta = A.at(r, "air", 0.2)
			var fr := A.air_frames(r, ta)
			if fr.size() < 12:
				continue
			var T := fr.size() / 60.0
			var nm := str(a[0]) + (" goofy" if goofy else "")
			if T < 0.62:
				continue
			n += 1
			var s := ""
			for b: float in [0.3, 0.2, 0.1]:
				var f: Dictionary = fr[clampi(fr.size() - 1 - int(round(b * 60.0)), 0, fr.size() - 1)]
				var hi := maxf(f.whs_f, f.whs_b)
				var lo := minf(f.whs_f, f.whs_b)
				sum[b].append([hi, lo])
				s += " %+.2f %+.2f (%.1f s)" % [hi, lo, b]
			info[nm] = "T %.2f, higher and lower hand over the shoulder:%s" % [T, s]
	check(n >= 6, "only %d airs over 0.62 s" % n)
	for b: float in [0.3, 0.2, 0.1]:
		var hi: Array = sum[b].map(func(x): return x[0])
		var lo: Array = sum[b].map(func(x): return x[0] - x[1])
		hi.sort()
		lo.sort()
		info["%.1f s before" % b] = "higher hand %+.2f in the middle, %+.2f at the least; the other %.2f under it in the middle" % [hi[hi.size() / 2], hi[0], lo[lo.size() / 2]]
		if b > 0.15:
			check(float(hi[hi.size() / 2]) >= 0.0, "%.1f s before the wheels the higher hand is %+.2f m over its shoulder in the middle (people +0.17)" % [b, hi[hi.size() / 2]])
			check(float(hi[hi.size() / 4]) >= -0.13, "%.1f s before the wheels it is %+.2f in the lowest quarter (people -0.13, +0.09)" % [b, hi[hi.size() / 4]])
			check(float(lo[lo.size() / 2]) >= 0.15, "%.1f s before the wheels the other hand is only %.2f m lower (people 0.3)" % [b, lo[lo.size() / 2]])


const AIR := preload("res://tests/air_audit.gd")


## Out of a big air off a transition as well (film of Nov 27, 20:15: the free arm of an indy and a stalefish still stood over his head as the wheels were down): the free arm is on its way
## down while the other holds, and as the wheels are down no hand is more than 0.20 m over its shoulder (the length of a forearm is 0.27; people off a ledge: 0.19 m under it in the middle,
## +0.08 a tenth before), and half a second later every hand is 0.25 m under it (Ryan's word of Nov 27: after a landing the arms are at his sides in half a second).
func test_no_hand_is_over_his_head_as_the_wheels_are_down() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	AIR.pipe_kit(k)
	var sim0 := await make_sim(k)
	var all := []
	var n := 0
	for g: String in ["none", "indy", "melon", "method", "stale", "tail", "mute", "crail"]:
		for tn: int in [0, 1, -1]:
			var sim := SkaterSim.new()
			sim.setup(sim0.wq, sim0.edges)
			sim.reset(AIR.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), 8.5, 7)
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(sim, Hero.build())
			an.teleport()
			var who := AIR.Piper.new()
			var put := g in ["mute", "crail"]
			who.grab = "indy" if put else ("" if g == "none" else g)
			who.turn = tn
			var inp := SimInput.new()
			var hs := []             # every picture: [seconds to the wheels that are known then, highest hand over its shoulder under the sky, along the trunk]
			var down := -1
			var T := 0.0
			for f in 300:
				for i in 2:
					sim.push_rest = 99.0
					who.tick(sim, inp)
					if put and sim.grab_id == "indy":
						sim.grab_id = g
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if sim.state == SkaterSim.S.BAIL:
					break
				var gx := an.global_transform
				var spine: Vector3 = (gx.basis * ((an.rig.g[RiderRig.UCHEST] as Transform3D).origin - (an.rig.g[RiderRig.HIPS] as Transform3D).origin)).normalized()
				var w := -9.0
				var b := -9.0
				for s in 2:
					var d: Vector3 = gx.basis * ((an.rig.g[RiderRig.LH if s == 0 else RiderRig.RH] as Transform3D).origin - (an.rig.g[RiderRig.LUA if s == 0 else RiderRig.RUA] as Transform3D).origin)
					w = maxf(w, d.y)
					b = maxf(b, d.dot(spine))
				if sim.state == SkaterSim.S.AIR and sim.vert_air:
					T = maxf(T, sim.air_t)
				elif T > 1.0 and down < 0 and sim.state == SkaterSim.S.RIDE:
					down = hs.size()
				hs.append([w, b])
				if down >= 0 and hs.size() > down + 34:
					break
			an.queue_free()
			if down < 20 or hs.size() < down + 33:
				continue
			n += 1
			var nm: String = g + str(["", " right", " left"][tn])
			info[nm] = "T %.2f, the highest hand over its shoulder under the sky (and along the trunk): 0.3 s before %+.2f (%+.2f), 0.1 s %+.2f (%+.2f), wheels down %+.2f (%+.2f), 0.25 s after %+.2f (%+.2f), 0.5 s after %+.2f (%+.2f)" % [T, hs[down - 18][0], hs[down - 18][1], hs[down - 6][0], hs[down - 6][1], hs[down][0], hs[down][1], hs[down + 15][0], hs[down + 15][1], hs[down + 30][0], hs[down + 30][1]]
			all.append([hs[down][0], hs[down][1], hs[down + 30][0], hs[down + 30][1], nm])
	check(n >= 18, "only %d airs" % n)
	for c in 4:
		all.sort_custom(func(x, y): return x[c] < y[c])
		info["all %d" % c] = "%s: %+.2f in the middle, %+.2f at the most (%s)" % [["wheels down, under the sky", "wheels down, along the trunk", "half a second later, under the sky", "half a second later, along the trunk"][c], all[all.size() / 2][c], all[-1][c], all[-1][4]]
		var most: float = [0.20, 0.20, -0.25, -0.25][c]
		check(float(all[-1][c]) <= most, "%s, %s: a hand is %+.2f m over its shoulder (%.2f)" % [all[-1][4], ["wheels down, under the sky", "wheels down, along the trunk", "half a second later, under the sky", "half a second later, along the trunk"][c], all[-1][c], most])
