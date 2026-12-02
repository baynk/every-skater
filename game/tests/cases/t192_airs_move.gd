extends TestCase
## Airs that last, after the last critic and three judges of round 6 (rounds/06/last_critic/verdict_pairs.md, rounds/06/pairs/panel.json): "every air is the same ball of a body", "hangs all of 8.0 to 8.95 s
## in one pose", "a long floaty hang with little change of pose"; of what was filmed beside it they liked "opens the arms, turns, grabs, lets go, spots the wall, comes in with bent knees". What is asked: in
## an air of a second and more he is not in one pose for long (no two pictures of a stretch further apart than a decimetre, as far as the distances of his joints and of the board's ends from each other say
## it: what only turns or tips all of him is not counted), with nothing in his hand; two airs after each other that are pressed alike are not alike; and he has his arms
## open before the wheels are there. (tools/anim/airs_hang.py says the same of saved runs.)
## A spin he holds his board in was asked for it as well (0.70 s; it is 0.77 to 1.00 s as it was) and had it (BigAir.HELD 1.0): three judges of round 7 liked six of them less for it, new 4, old 8, equal 6
## (rounds/07/airs_judges), so it is as it was, and what this asked of it is not asked: not met.

const A := preload("res://tests/air_audit.gd")
const J := [RiderRig.HIPS, RiderRig.UCHEST, RiderRig.HEAD, RiderRig.LUA, RiderRig.LLA, RiderRig.LH, RiderRig.RUA, RiderRig.RLA, RiderRig.RH, RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.RUL, RiderRig.RLL, RiderRig.RF]
const NEAR := 0.10


func _pipe() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.pipe_kit(k)
	return await make_sim(k)


## Airs of one run over the two walls, all pressed alike: of each its pictures. `to`: which way an air comes round (1, -1, 0; 9: as it does).
func _fly(sim0: SkaterSim, v: float, turn: int, grab: String, to: int, many: int) -> Array:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), v, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	if to < 2:
		an.lip_told = to
	var who := A.Piper.new()
	who.grab = "indy" if grab in ["nose", "mute", "crail", "lien"] else grab
	who.turn = turn
	var inp := SimInput.new()
	var out: Array = []
	var now: Array = []
	for f in 360 * many:
		for i in 2:
			sim.push_rest = 99.0
			who.tick(sim, inp)
			if who.grab != grab and sim.grab_id == "indy":
				sim.grab_id = grab
			sim.tick(inp, 1.0 / 120.0)
			if to < 2 and sim.state == SkaterSim.S.AIR and sim.vert_air and sim.air_t < 0.06:
				sim.auto_turn_dir = to
				sim.auto_turn = 180.0 if to != 0 else 0.0
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.AIR and sim.vert_air and sim.vel.y > -99.0:
			var P: Array = []
			for j: int in J:
				P.append((an.rig.g[j] as Transform3D).origin)
			var bt := an.global_transform.affine_inverse() * an.board.global_transform
			P.append(bt * Vector3(0, RiderAnimator.DECK, -0.40))
			P.append(bt * Vector3(0, RiderAnimator.DECK, 0.40))
			var s := PackedFloat32Array()
			for a in P.size():
				for b in range(a + 1, P.size()):
					s.append((P[a] as Vector3).distance_to(P[b]))
			now.append({"at": sim.air_t, "lt": sim.land_t if sim.land_known else 9.0, "s": s, "gw": an.grab_w, "hip": (P[0] as Vector3).distance_to(((P[15] as Vector3) + (P[16] as Vector3)) * 0.5), "hands": (P[5] as Vector3).distance_to(P[8])})
		elif not now.is_empty():
			if float(now[-1].at) > 1.0:
				out.append(now)
			now = []
			if out.size() >= many:
				break
		if sim.state == SkaterSim.S.BAIL:
			break
	an.queue_free()
	return out


func _off(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var s := 0.0
	for i in a.size():
		s += absf(a[i] - b[i])
	return s / a.size()


## The longest time in one pose, between 0.12 s off the lip and 0.06 s before the wheels.
var _hung := 0.0


func _hang(fr: Array) -> float:
	var r := fr.filter(func(x): return float(x.at) > 0.12 and float(x.lt) > 0.06)
	var best := 0.0
	var i := 0
	for j in r.size():
		var k := j - 1
		while k >= i:
			if _off(r[j].s, r[k].s) > NEAR:
				i = k + 1
				break
			k -= 1
		if float(r[j].at) - float(r[i].at) > best:
			best = float(r[j].at) - float(r[i].at)
			_hung = float(r[i].at)
	return best


func _legs(fr: Array) -> float:
	var lo := INF
	var hi := 0.0
	for r: Dictionary in fr:
		if float(r.at) > 0.30 and float(r.lt) > 0.35:
			lo = minf(lo, float(r.hip))
			hi = maxf(hi, float(r.hip))
	return hi - lo


func test_with_nothing_in_his_hand_he_is_not_in_one_pose() -> void:
	var sim := await _pipe()
	for a: Array in [["backside", 9.2, 1], ["frontside", 9.2, -1], ["to fakie", 9.2, 0]]:
		var airs := _fly(sim, a[1], 0, "", a[2], 3)
		check(airs.size() >= 2, "%s: %d airs" % [a[0], airs.size()])
		for i in airs.size():
			var h := _hang(airs[i])
			var l := _legs(airs[i])
			info["%s %d" % [a[0], i]] = "%.2f s long, in one pose for %.2f s (from %.2f), the hips go %.2f m over the board" % [float(airs[i][-1].at), h, _hung, l]
			check(h <= 0.80, "%s %d: in one pose for %.2f s" % [a[0], i, h])
			check(l >= 0.20, "%s %d: his legs do nothing (%.2f m)" % [a[0], i, l])


func test_two_after_each_other_are_not_alike() -> void:
	var sim := await _pipe()
	for a: Array in [["nothing", 9.2, 0, "", 1], ["nothing, frontside", 9.2, 0, "", -1], ["indy, spun", 8.5, 1, "indy", 9], ["tail, spun", 8.5, -1, "tail", 9]]:
		var airs := _fly(sim, a[1], a[2], a[3], a[4], 4)
		check(airs.size() >= 2, "%s: %d airs" % [a[0], airs.size()])
		for i in range(1, airs.size()):
			var d := 0.0
			for u: float in [0.3, 0.45, 0.6, 0.75]:
				d += 0.25 * _off(airs[i][int(u * airs[i].size())].s, airs[i - 1][int(u * airs[i - 1].size())].s)
			info["%s %d" % [a[0], i]] = "%.3f m from the one before it" % d
			check(d >= 0.045, "%s: air %d is the one before it again (%.3f m)" % [a[0], i + 1, d])


func test_his_arms_are_open_before_the_wheels_are_there() -> void:
	var sim := await _pipe()
	for a: Array in [["nothing", 9.2, 0, "", 1], ["indy", 9.2, 0, "indy", 1], ["melon", 9.2, 0, "melon", -1], ["tail to fakie", 9.2, 0, "tail", 0]]:
		var airs := _fly(sim, a[1], a[2], a[3], a[4], 2)
		for i in airs.size():
			var wide := 0.0
			for r: Dictionary in airs[i]:
				if float(r.lt) > 0.12 and float(r.lt) < 0.45:
					wide = maxf(wide, float(r.hands))
			info["%s %d" % [a[0], i]] = "hands %.2f m apart" % wide
			check(wide >= 1.05, "%s %d: his hands are never further than %.2f m from each other as he comes down" % [a[0], i, wide])
