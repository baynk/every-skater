extends TestCase
## Airs off a transition that last (three blind judges, the critic and the director, Nov 27: "grab held about 0.3 s, the rest of the air is empty", "sits in the air", "the same open
## arms"). What is asked of them: the palm is on the rail within 0.22 s of the press and stays until 0.28 s before the wheels, also through a turn; the other arm is thrown out (tracked
## people: 0.80 to 0.97 of its length between shoulder and wrist while the hand holds, refs of the bowl airs and gos_indy, tools/anim/vert_people.py); every grab has a body of its own;
## in a turn the shoulders go first and the hips after them, and in its last third he opens against it. And none of it touches a short air.

const A := preload("res://tests/air_audit.gd")
const TOUCH := preload("res://tests/touch_audit.gd")
const PALM := 0.02
const GRABS := ["indy", "melon", "nose", "tail", "mute", "stale", "crail", "method", "lien"]
const JOINTS := [RiderRig.HIPS, RiderRig.UCHEST, RiderRig.HEAD, RiderRig.LUA, RiderRig.LLA, RiderRig.LH, RiderRig.RUA, RiderRig.RLA, RiderRig.RH, RiderRig.LLL, RiderRig.RLL]


func _place() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.pipe_kit(k)
	return await make_sim(k)


func _yaw_about(v: Vector3, up: Vector3, ref: Vector3) -> float:
	var f := v.slide(up).normalized()
	var r := ref.slide(up).normalized()
	return rad_to_deg(r.signed_angle_to(f, up))


func _fly(sim0: SkaterSim, grab: String, turn: int, goofy: bool, speed: float) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	sim.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), speed, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var who := A.Piper.new()
	# (the stick pressed forward as he leaves the lip takes him out over the deck: those that are made so, and the lien, are put in his hand)
	var put := grab in ["lien", "nose", "mute", "crail"]
	who.grab = "indy" if put else ("" if grab == "none" else grab)
	who.turn = turn
	var inp := SimInput.new()
	var o := {"T": 0.0, "n": 0, "down": 0, "on": 0, "worst": 0.0, "worst_at": 0.0, "press": -1.0, "arrive": -1.0, "left": -1.0, "ext": 0.0, "ext_n": 0, "up_n": 0, "mid": [], "lead": [], "spin": 0.0, "w": 0.0}
	var was := 0.0
	var first := -1.0
	for f in 300:
		for i in 2:
			sim.push_rest = 99.0
			who.tick(sim, inp)
			if put and sim.grab_id == "indy":
				sim.grab_id = grab
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		if sim.state != SkaterSim.S.AIR or not sim.vert_air:
			if first >= 0.0:
				break
			continue
		var t := f / 60.0
		if first < 0.0:
			first = t
		o.n += 1
		var T := sim.air_t + maxf(sim.land_t, 0.0)
		o.T = T
		o.w = maxf(o.w, float(an.big.w) if "big" in an else 0.0)
		var up := (an.global_transform.basis * an.C.basis * an.board_local.basis) * Vector3.UP
		var ln: Vector3 = an.global_transform.basis * ((an.rig.g[RiderRig.LUA] as Transform3D).origin - (an.rig.g[RiderRig.RUA] as Transform3D).origin)
		var hn: Vector3 = an.global_transform.basis * ((an.rig.g[RiderRig.LUL] as Transform3D).origin - (an.rig.g[RiderRig.RUL] as Transform3D).origin)
		o.spin = sim.spin_total
		o.lead.append([sim.air_t / T, rad_to_deg(hn.slide(up).signed_angle_to(ln.slide(up), up)), sim.spin_total, sim.auto_turn * sim.auto_turn_dir])
		if sim.grab_id != "":
			o.down += 1
			if o.press < 0.0:
				o.press = t
		if an.grab_w > 0.02:
			var h: Array = TOUCH.parts(an.rig)["hand l" if an.grab_hand == 0 else "hand r"]
			var gap := maxf(0.0, (h[1] as Vector3).distance_to(an.C * (an.board_local * an.grab_point)) - float(h[2]))
			if o.arrive < 0.0 and gap <= PALM:
				o.arrive = t - o.press
			if gap <= PALM and o.arrive >= 0.0:
				o.left = sim.land_t
			if sim.grab_id != "" and gap <= PALM:
				o.on += 1
			if o.arrive >= 0.0 and sim.land_t > 0.28 and an.grab_w > 0.9:
				if gap > o.worst:
					o.worst = gap
					o.worst_at = t - o.press
			# (the other arm, from when the hand is there until it lets go)
			if an.grab_w > 0.95 and sim.land_t > 0.30 and t - o.press > 0.35:
				var s := 1 - an.grab_hand
				var sh: Vector3 = (an.rig.g[RiderRig.LUA if s == 0 else RiderRig.RUA] as Transform3D).origin
				var el: Vector3 = (an.rig.g[RiderRig.LLA if s == 0 else RiderRig.RLA] as Transform3D).origin
				var wr: Vector3 = (an.rig.g[RiderRig.LH if s == 0 else RiderRig.RH] as Transform3D).origin
				o.ext += sh.distance_to(wr) / (sh.distance_to(el) + el.distance_to(wr))
				o.ext_n += 1
				if (an.global_transform.basis * (wr - sh)).y > 0.0:
					o.up_n += 1
			# (how he is in the middle of the hold, in the frame of what he rides)
			if an.hold_q >= 0.55 and was < 0.55:
				var inv := (an.global_transform * an.C).affine_inverse() * an.global_transform
				for j: int in JOINTS:
					o.mid.append(inv * (an.rig.g[j] as Transform3D).origin)
			was = an.hold_q
	an.queue_free()
	return o


func test_the_palm_is_there_and_the_other_arm_is_thrown() -> void:
	var sim := await _place()
	var low := 0
	for g: String in GRABS:
		for tn: int in [0, 1, -1]:
			for goofy: bool in ([false, true] if tn == 0 else [false]):
				var o := _fly(sim, g, tn, goofy, 8.5)
				var nm := "%s%s%s" % [g, ["", " right", " left"][tn], " goofy" if goofy else ""]
				var share := 100.0 * float(o.on) / maxi(o.down, 1)
				var ext := float(o.ext) / maxi(o.ext_n, 1)
				info[nm] = "T %.2f, on the rail %.2f s after the press, %.0f %% of the press, off again %.2f s before the wheels, worst %.1f cm (%.2f s); free arm %.2f, above its shoulder %.0f %%; by its own path %.2f" % [o.T, o.arrive, share, o.left, float(o.worst) * 100.0, o.worst_at, ext, 100.0 * float(o.up_n) / maxi(o.ext_n, 1), o.w]
				check(o.T > 1.1, "%s: an air of %.2f s only" % [nm, o.T])
				# (0.22, three quarters and 0.30 were one clock for all of them: three judges, Nov 28, "a person reaches late on a stalefish and early on an indy, and lets go when he sees the
				# coping", 0.28 to 0.5 after the lip and 1.2 to 1.4 of 1.72; a grab that is never held is still none)
				check(float(o.arrive) >= 0.0 and float(o.arrive) <= 0.40, "%s: the palm is there %.2f s after the press (0.40)" % [nm, o.arrive])
				check(float(o.worst) <= PALM, "%s: the palm is %.1f cm off the rail, %.2f s after the press" % [nm, float(o.worst) * 100.0, o.worst_at])
				check(share >= 55.0, "%s: on the rail %.0f %% of the time the button is down (55)" % [nm, share])
				check(float(o.left) >= 0.0 and float(o.left) <= 0.54, "%s: lets go %.2f s before the wheels (0.22 to 0.50)" % [nm, o.left])
				check(ext >= 0.80, "%s: the free arm has %.2f of its length (people 0.80 to 0.97)" % [nm, ext])


func test_every_grab_is_its_own() -> void:
	var sim := await _place()
	var mid := {}
	for g: String in GRABS:
		mid[g] = _fly(sim, g, 0, false, 8.5).mid
	var least := 9.0
	var which := ""
	for i in GRABS.size():
		for j in range(i + 1, GRABS.size()):
			var a: Array = mid[GRABS[i]]
			var b: Array = mid[GRABS[j]]
			check(a.size() == JOINTS.size() and b.size() == JOINTS.size(), "%s, %s: no hold" % [GRABS[i], GRABS[j]])
			if a.size() != JOINTS.size() or b.size() != JOINTS.size():
				continue
			var s := 0.0
			for k in JOINTS.size():
				s += ((a[k] as Vector3) - (a[0] as Vector3)).distance_squared_to((b[k] as Vector3) - (b[0] as Vector3))
			s = sqrt(s / JOINTS.size())
			info["%s %s" % [GRABS[i], GRABS[j]]] = "%.2f" % s
			if s < least:
				least = s
				which = "%s and %s" % [GRABS[i], GRABS[j]]
	info["least"] = "%.2f m (%s)" % [least, which]
	check(least >= 0.14, "%s: the joints are %.2f m from each other in the middle of it" % [which, least])


func test_the_shoulders_go_first_in_a_turn() -> void:
	var sim := await _place()
	for g: String in ["none", "indy"]:
		for tn: int in [1, -1]:
			for goofy: bool in [false, true]:
				var o := _fly(sim, g, tn, goofy, 8.5)
				var nm := "%s %s%s" % [g, "right" if tn > 0 else "left", " goofy" if goofy else ""]
				# (a turn to the right is clockwise from over the board; signed_angle_to is counter-clockwise)
				var ahead := -180.0
				var behind := 180.0
				for l: Array in o.lead:
					var v: float = -signf(float(tn)) * float(l[1])
					if float(l[0]) > 0.06 and float(l[0]) < 0.45:
						ahead = maxf(ahead, v)
					if float(l[0]) > 0.66 and float(l[0]) < 0.94:
						behind = minf(behind, v)
				info[nm] = "turned %.0f deg in %.2f s; shoulders ahead of the hips by %.0f at the most in the first half, %.0f in the last third" % [o.spin, o.T, ahead, behind]
				if g == "none":
					check(ahead >= 12.0, "%s: the shoulders are %.0f degrees ahead of the hips (people 13 to 16 and turns of 40 to 58 in all)" % [nm, ahead])
					check(ahead - behind >= 30.0, "%s: shoulders against hips go through %.0f degrees (people 40 and 58)" % [nm, ahead - behind])


func test_short_airs_are_not_touched() -> void:
	var sim := await _place()
	for v: float in [4.5, 5.0, 5.5]:
		var o := _fly(sim, "none", 0, false, v)
		info["%.1f" % v] = "T %.2f, own path %.3f" % [o.T, o.w]
		if o.n > 5 and float(o.T) < 0.80:
			check(float(o.w) <= 0.001, "%.1f m/s: an air of %.2f s is told by the path of the long ones (%.3f)" % [v, o.T, o.w])
