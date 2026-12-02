extends TestCase
## Big airs, after the three judges of the final pairs of round 4 (rounds/05/briefs/judges_on_our_movement.md): "posture not turned to the wall", "going up the body stays upright as on flat ground",
## "turns like a doll on a stick, squatting with the board flat", "the grab pose is held almost still", "comes in nearly straight-legged", "the hand comes off the board and the trunk folds flat over
## straight legs". What is asked: up a wall he flies out over the line of him is nearer to the wall's normal than it is to people's middle (tracked, steeper than 42 degrees: the head 0.1 to 0.6 m ahead of
## the front foot, which is 10 to 26 degrees); he is deep at the foot of it and pushes; a spin's axis lies over and the board is not flat; what is held in an air that does not turn goes on changing:
## in no three tenths of a second less than nine centimetres; and out of a long jump with a turn in it he lets go of the board before he lies flat over it.

const A := preload("res://tests/air_audit.gd")
const J := [RiderRig.HIPS, RiderRig.UCHEST, RiderRig.NECK, RiderRig.HEAD, RiderRig.LUA, RiderRig.LLA, RiderRig.LH, RiderRig.RUA, RiderRig.RLA, RiderRig.RH, RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.RUL, RiderRig.RLL, RiderRig.RF]

static var _pipe_sim: SkaterSim


func _pipe() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.pipe_kit(k)
	return await make_sim(k)


func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))


## One wall and the air over it: every picture from 0.7 s before the lip to 0.3 s after the wheels. `to`: which way a straight air comes round (1, -1, 0; 9: as it does).
func _fly(sim0: SkaterSim, v: float, turn: int, grab: String, goofy: bool, to := 9) -> Array:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), v, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	if to < 2:
		an.lip_told = to
	var who := A.Piper.new()
	# (with the stick forward at the lip he would go out over the deck: those are put in his hand, as in t89)
	who.grab = "indy" if grab in ["nose", "mute", "crail", "lien"] else grab
	who.turn = turn
	var inp := SimInput.new()
	var out: Array = []
	var lip := -1.0
	var down := -1.0
	for f in 420:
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
		var t := f / 60.0
		var air: bool = sim.state == SkaterSim.S.AIR and sim.vert_air
		if air and lip < 0.0 and sim.vel.y > 2.0:
			lip = t
		if lip >= 0.0 and down < 0.0 and not air:
			down = t
		if down >= 0.0 and t > down + 0.3:
			break
		var gx := an.global_transform
		var P := {}
		for j: int in J:
			P[j] = gx * (an.rig.g[j] as Transform3D).origin
		var feet: Vector3 = (P[RiderRig.LF] + P[RiderRig.RF]) * 0.5
		var u := sim.up
		var fw := (sim.vel - u * sim.vel.dot(u)).normalized()
		var line: Vector3 = P[RiderRig.HEAD] - feet
		var trunk: Vector3 = P[RiderRig.NECK] - P[RiderRig.HIPS]
		var bt := an.board.global_transform
		var sh: Array = []
		for j: int in J:
			sh.append(P[j] - P[RiderRig.HIPS])
		out.append({"t": t, "air": air, "steep": _ang(u, Vector3.UP), "vy": sim.vel.y, "lt": sim.land_t if sim.land_known else 9.0, "gw": an.grab_w, "at": sim.air_t, "spin": absf(sim.spin_total),
			"fore": rad_to_deg(atan2(line.dot(fw), line.dot(u))), "trunk": rad_to_deg(atan2(trunk.dot(fw), trunk.dot(u))), "sky": _ang(trunk, Vector3.UP), "line": _ang(P[RiderRig.NECK] - feet, Vector3.UP),
			"board": _ang(bt.basis.y, Vector3.UP), "hip": (P[RiderRig.HIPS] as Vector3).distance_to(bt * Vector3(0, RiderAnimator.DECK, 0)), "shape": sh,
			"knee": 0.5 * (_ang(P[RiderRig.LUL] - P[RiderRig.LLL], P[RiderRig.LF] - P[RiderRig.LLL]) + _ang(P[RiderRig.RUL] - P[RiderRig.RLL], P[RiderRig.RF] - P[RiderRig.RLL]))})
	an.queue_free()
	for r: Dictionary in out:
		r.t = float(r.t) - lip
	return out.filter(func(r): return float(r.t) >= -0.7) if lip >= 0.0 else []


func test_up_the_wall_he_is_turned_to_it() -> void:
	var sim := await _pipe()
	for a: Array in [["regular", 8.5, false], ["goofy", 8.5, true], ["fast", 9.6, false]]:
		var fr := _fly(sim, a[1], 0, "", a[2])
		var up := fr.filter(func(r): return not r.air and float(r.t) < -0.04 and float(r.steep) > 30.0 and float(r.vy) > 2.4)
		check(up.size() >= 6, "%s: he does not ride up" % a[0])
		if up.is_empty():
			continue
		var fore := 0.0
		var tr := 0.0
		var low := INF
		var tall := 0.0
		for r: Dictionary in up:
			fore += float(r.fore) / up.size()
			tr += float(r.trunk) / up.size()
		for r: Dictionary in fr:
			if not r.air and float(r.t) < 0.0:
				low = minf(low, float(r.hip))
			if absf(float(r.t)) < 0.10:
				tall = maxf(tall, float(r.hip))
		info[a[0]] = "head to feet %.0f degrees ahead of the wall's normal, the trunk %.0f; hips %.2f at the foot, %.2f at the lip" % [fore, tr, low, tall]
		check(fore <= 20.0, "%s: up the wall he is %.0f degrees off it, towards the sky (people 10 to 26, the middle 22)" % [a[0], fore])
		check(tr <= 34.0, "%s: up the wall his trunk is %.0f degrees off it" % [a[0], tr])
		check(tall - low >= 0.28, "%s: he pushes %.2f m (from %.2f to %.2f)" % [a[0], tall - low, low, tall])


func test_a_spin_is_not_turned_on_a_pole() -> void:
	var sim := await _pipe()
	for a: Array in [["left", 9.2, -1, false], ["right", 9.2, 1, false], ["right goofy", 9.2, 1, true]]:
		var fr := _fly(sim, a[1], a[2], "", a[3])
		var mid := fr.filter(func(r): return r.air and float(r.at) > 0.35 and float(r.lt) > 0.40)
		check(mid.size() > 20, "%s: no spin" % a[0])
		if mid.is_empty():
			continue
		check(float(mid[-1].spin) > 200.0, "%s: turns %.0f degrees" % [a[0], mid[-1].spin])
		var line := 0.0
		var board := 0.0
		var flat := 0
		for r: Dictionary in mid:
			line += float(r.line) / mid.size()
			board += float(r.board) / mid.size()
			if float(r.board) < 20.0:
				flat += 1
		info[a[0]] = "his line %.0f degrees from the sky, the board %.0f from level, flatter than 20 for %.2f s" % [line, board, flat / 60.0]
		check(line >= 35.0, "%s: he stands on his axis (%.0f degrees from the sky)" % [a[0], line])
		check(board >= 44.0, "%s: the board is %.0f degrees from level" % [a[0], board])
		check(flat <= 6, "%s: the board is flat for %.2f s" % [a[0], flat / 60.0])


func _mean_off(a: Dictionary, b: Dictionary) -> float:
	var s := 0.0
	for i in (a["shape"] as Array).size():
		s += ((a["shape"][i] as Vector3) - (b["shape"][i] as Vector3)).length()
	return s / (a["shape"] as Array).size()


## In an air that nothing turns (to fakie, over a hip) the same picture is not held: between any two pictures 0.3 s apart (or somewhere between them) the joints are 0.09 m from where they were, on average.
func test_what_is_held_goes_on_changing() -> void:
	var sim := await _pipe()
	for g: String in ["indy", "melon", "method", "stale", "tail", "nose", "mute"]:
		var fr := _fly(sim, 8.5, 0, g, false, 0).filter(func(r): return r.air and float(r.gw) > 0.9)
		check(fr.size() > 24, "%s: no hold" % g)
		if fr.size() <= 24:
			continue
		var all := 0.0
		for i in range(0, fr.size(), 3):
			for j in range(i + 3, fr.size(), 3):
				all = maxf(all, _mean_off(fr[i], fr[j]))
		var least := INF
		for i in fr.size() - 18:
			var m := 0.0
			for j in range(3, 19, 3):
				m = maxf(m, _mean_off(fr[i], fr[i + j]))
			least = minf(least, m)
		info[g] = "held %.2f s: the joints go %.2f m in it, in no 0.3 s less than %.3f" % [fr.size() / 60.0, all, least]
		# (a stale's front leg is what is long about it, t94: drawn up and sat over it was bent)
		check(all >= (0.20 if g == "stale" else 0.26), "%s: in %.2f s the joints go %.2f m" % [g, fr.size() / 60.0, all])
		check(least >= 0.09, "%s: held still, %.3f m in 0.3 s" % [g, least])


## Man and board go over together in what he holds ("where one row tips the axis and keeps the knees in it looks more like a skater, where a row goes upright over a level board it looks stood on a stand",
## three judges of old against new, Nov 30): his line (neck from feet) from the sky and the board from level, over the middle of the hold. A tail that nothing turns is laid back from.
## (An indy and a mute frontside stood here as well; three more judges had those two, and what goes with them, worse than they were, Nov 30, so they are as they were and this does not ask it of them.)
func test_what_he_holds_is_tipped() -> void:
	var sim := await _pipe()
	for a: Array in [["melon backside", "melon", 1, 50.0, 76.0], ["tail to fakie", "tail", 0, 33.0, 33.0]]:
		var fr := _fly(sim, 9.2, 0, a[1], false, a[2]).filter(func(r): return r.air and float(r.gw) > 0.9)
		check(fr.size() > 24, "%s: no hold" % a[0])
		if fr.size() <= 24:
			continue
		var mid := fr.slice(int(0.25 * fr.size()), int(0.85 * fr.size()))
		var line := 0.0
		var board := 0.0
		var kn := 0.0
		for r: Dictionary in mid:
			line += float(r.line) / mid.size()
			board += float(r.board) / mid.size()
			kn += float(r.knee) / mid.size()
		info[a[0]] = "his line %.0f degrees from the sky, the board %.0f from level, knees %.0f" % [line, board, kn]
		check(line >= float(a[3]), "%s: his line is %.0f degrees from the sky" % [a[0], line])
		check(board >= float(a[4]), "%s: the board is %.0f degrees from level" % [a[0], board])
		check(kn <= 90.0, "%s: his knees are %.0f" % [a[0], kn])


func test_he_meets_the_wall_on_bent_legs() -> void:
	var sim := await _pipe()
	for a: Array in [["none", 0, "", 9], ["none backside", 0, "", 1], ["none frontside", 0, "", -1], ["none to fakie", 0, "", 0], ["indy", 0, "indy", 9]]:
		var fr := _fly(sim, 8.5, a[1], a[2], false, a[3]).filter(func(r): return r.air)
		if fr.is_empty():
			check(false, "%s: no air" % a[0])
			continue
		info[a[0]] = "knees %.0f at the wheels" % fr[-1].knee
		check(float(fr[-1].knee) <= 114.0, "%s: he meets the wall on legs of %.0f degrees" % [a[0], fr[-1].knee])


## Off a drop with a turn and the board in his hand (p05 at 4.1 to 4.7 s).
func test_he_does_not_lie_flat_over_his_board() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.box("concrete", Vector3(-60, 0, 0), Vector3(-48, 3.0, 20), false)
	var sim0 := await make_sim(k)
	for g: Array in [["crail", -1.0, 1.0], ["nose", 0.0, 1.0], ["tail", 0.0, -1.0], ["indy", 0.0, 0.0]]:
		for turn: int in [-1, 1]:
			var sim := SkaterSim.new()
			sim.setup(sim0.wq, sim0.edges)
			sim.reset(Vector3(-54, 3.0, 12), Vector3(0, 0, -1), 6.5, 7)
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(sim, Hero.build())
			an.teleport()
			var inp := SimInput.new()
			var worst := 0.0
			var when := 0.0
			var spun := 0.0
			var T := 0.0
			var held := 0.0
			for f in 200:
				for i in 2:
					var air: bool = sim.state == SkaterSim.S.AIR
					inp.pop = sim.pos.z < 10.0 and sim.pos.z > 1.2 and not air
					inp.left = turn < 0 and (air or inp.pop)
					inp.right = turn > 0 and (air or inp.pop)
					inp.x = float(g[1]) if air and sim.air_t > 0.06 and sim.air_t < 0.20 else 0.0
					inp.y = float(g[2]) if air and sim.air_t > 0.06 and sim.air_t < 0.20 else 0.0
					inp.grab = air and sim.air_t > 0.10
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if sim.state == SkaterSim.S.AIR and sim.air_t > 0.15:
					T = maxf(T, sim.air_t)
					spun = maxf(spun, absf(sim.spin_total))
					if an.grab_w > 0.9:
						held += 1.0 / 60.0
					var gx := an.global_transform
					var tr: Vector3 = gx.basis * ((an.rig.g[RiderRig.NECK] as Transform3D).origin - (an.rig.g[RiderRig.HIPS] as Transform3D).origin)
					if sim.land_known and sim.land_t < 0.45 and _ang(tr, Vector3.UP) > worst:
						worst = _ang(tr, Vector3.UP)
						when = sim.land_t
				elif T > 0.5:
					break
			an.queue_free()
			var nm := "%s %s" % [g[0], "left" if turn < 0 else "right"]
			info[nm] = "air %.2f s, turned %.0f, held %.2f s, the trunk %.0f degrees from the sky at the most, %.2f s before the wheels" % [T, spun, held, worst, when]
			check(T > 0.8, "%s: an air of %.2f s" % [nm, T])
			check(held >= 0.15, "%s: held for %.2f s" % [nm, held])
			check(worst <= 55.0, "%s: the trunk is %.0f degrees from the sky, %.2f s before the wheels" % [nm, worst, when])
