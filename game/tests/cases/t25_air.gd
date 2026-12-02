extends TestCase
## Between the crouch and the ride away he moves like the people in research/track (work/bodyb/air_people.py prints what they do,
## tests/air_audit.gd prints what he does): a crouch that is seen, knees that give, a bend and a stretch up a wall, an air in
## which something always moves, shoes that go each its own way in a flip, a board that is turned for a slide in good time, a
## hand on the wall he rides on, arms and head out of what stands beside him.

const A := preload("res://tests/air_audit.gd")
const FLAT := Vector3(13, 0, 40)
const UP := Vector3(-20, 0, -19)


func _flat() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	return k


func _ramps() -> TestKit:
	var k := _flat()
	k.quarter("concrete", Vector3(-20, 0, -30), Vector3(0, 0, -1), 24, 2.4, 86.0, 3.0)
	k.bank("concrete", Vector3(0, 0, -24), Vector3(0, 0, -1), 6, 1.4, 28.0, 4.0)
	k.box("concrete", Vector3(-38.0, 0, 0), Vector3(-30.0, 1.6, 12), true)
	k.box("concrete", Vector3(-58.0, 0, 0), Vector3(-50.0, 3.0, 12), true)
	return k


func _edges() -> TestKit:
	var k := _flat()
	k.box("granite", Vector3(20.0, 0, -16), Vector3(20.6, 0.42, 1), true)
	k.rail("steel", PackedVector3Array([Vector3(30, 0.40, 1), Vector3(30, 0.40, -14)]))
	return k


func _walls() -> TestKit:
	var k := _flat()
	k.box("brick", Vector3(40.0, 0, -40), Vector3(41.0, 5.0, 20), false)
	for i in 8:
		k.box("concrete", Vector3(A.PX - 0.3, 0, -6.0 - i * 7.0), Vector3(A.PX + 0.3, 4.0, -5.4 - i * 7.0), false)
	return k


func _pipe() -> TestKit:
	var k := _flat()
	A.pipe_kit(k)
	return k


## People are 12 cm below their rolling height 0.46 s before the pop (quartiles 0.33 and 0.60, 47 pops), and go 29 cm down
## (28 to 37). Held for 0.3 s he has no time to lose: down the first 12 cm in a tenth of a second.
func test_a_held_pop_is_seen_at_once_and_goes_deep() -> void:
	var sim := await make_sim(_flat())
	for hold: float in [0.2, 0.3, 0.6]:
		var o := A.pop(holder, sim.wq, sim.edges, hold)
		info["%.1f" % hold] = "seen %.3f from %.3f deep %.1f cm" % [o.seen, o.from, o.deep * 100]
		check(float(o.from) >= 0.0 and float(o.from) < 0.105, "held %.1f s: 12 cm down only after %.3f s" % [hold, o.from])
		check(float(o.seen) > hold - 0.09, "held %.1f s: the crouch is seen for %.3f s" % [hold, o.seen])
		check(float(o.deep) > (0.22 if hold < 0.25 else 0.26) and float(o.deep) < 0.46, "held %.1f s: %.1f cm deep" % [hold, o.deep * 100])


## A tap is answered within three pictures, crouch or no crouch.
func test_a_tap_pops_as_soon_as_before() -> void:
	var sim := await make_sim(_flat())
	for hold: float in [0.02, 0.05]:
		var o := A.pop(holder, sim.wq, sim.edges, hold)
		check(float(o.pop_after) < 0.07, "tapped for %.2f s: off the ground %.3f s after the press" % [hold, o.pop_after])


## Tracked landings: knees 134 and 115 at the touchdown (124), lowest 0.20 s after it, upright 0.41 s later, 13 cm down; the big
## ones 36 cm, 0.27 s and 0.58 s.
func test_the_knees_give_after_every_landing_and_come_back() -> void:
	var sim := await make_sim(_ramps())
	var did := {}
	for hold: float in [0.1, 0.3, 0.6]:
		did["ollie %.1f" % hold] = A.pop(holder, sim.wq, sim.edges, hold)
	for d: Array in [["drop 1.6", Vector3(-34, 1.6, 6), 6.0], ["drop 3", Vector3(-54, 3.0, 6), 6.5]]:
		var r := A.play(holder, sim.wq, sim.edges, d[1], 0.0, d[2], 3.6, [])
		did[d[0]] = A.landing_of(r, A.at(r, "land", 0.3))
	for k: String in did:
		var o: Dictionary = did[k]
		var big := k.begins_with("drop")
		info[k] = "touch %.0f gives %.1f cm low %.2f back %.2f" % [o.touch_knees, o.gives * 100, o.low_at, o.back_at]
		check(float(o.touch_knees) > 108.0, "%s: knees already bent to %.0f when the wheels touch" % [k, o.touch_knees])
		check(float(o.gives) > (0.20 if big else 0.10), "%s: the knees give %.1f cm" % [k, o.gives * 100])
		check(float(o.low_at) > 0.11 and float(o.low_at) < 0.31, "%s: lowest %.2f s after the touchdown" % [k, o.low_at])
		check(float(o.back_at) > 0.36 and float(o.back_at) < 0.82, "%s: back up %.2f s after the touchdown" % [k, o.back_at])


## A pump: folded at the foot of it (0.46 to 0.63 of 0.946 m), stretched on the wall (0.92 to 1.0), 33 cm; on a wall ridden to the
## top the tracked ones stretch 20 cm and more. Over the lip the knees come up again.
func test_up_a_wall_he_bends_and_then_stretches() -> void:
	var sim := await make_sim(_ramps())
	for v: float in [6.0, 8.0, 10.0]:
		var o := A.wall(holder, sim.wq, sim.edges, v)
		info["%.0f" % v] = "roll %.2f foot %.2f (%.0f) tall %.2f (%.0f) %.2f s before the lip, lip %.2f, after %.2f" % [o.roll, o.foot, o.foot_knees, o.tall, o.tall_knees, o.tall_before_lip, o.lip, o.after]
		check(float(o.stretch) > 0.18, "%.0f m/s: stretches %.1f cm up the wall" % [v, o.stretch * 100])
		check(float(o.foot_knees) < 105.0, "%.0f m/s: knees %.0f at the foot of it" % [v, o.foot_knees])
		check(float(o.tall_knees) > 135.0, "%.0f m/s: knees %.0f at the tallest" % [v, o.tall_knees])
		if o.air and float(o.get("T", 0.0)) > 0.5:
			check(float(o.tall_before_lip) < 0.22, "%.0f m/s: tallest %.2f s before the lip" % [v, o.tall_before_lip])
			check(float(o.lip) > float(o.foot) + 0.14, "%.0f m/s: at the lip %.2f, at the foot %.2f" % [v, o.lip, o.foot])
			check(float(o.after) < float(o.tall) - 0.15, "%.0f m/s: the knees do not come up after the lip (%.2f, %.2f)" % [v, o.tall, o.after])
			check(float(o.press) < float(o.land_len) - 0.06, "%.0f m/s: the wall coming back does not press him (%.2f, %.2f)" % [v, o.land_len, o.press])


## Nobody tracked holds one pose (everything within 8 degrees) in an air for more than 0.08 s; in bowl airs the trunk is 4 to 46
## degrees from the vertical, knees fold to 50 to 80 and open for the landing, trunks turn 60 to 150 degrees a second, arms 130
## to 400, knees 80 to 490.
func test_he_never_hangs_in_one_pose_in_the_air() -> void:
	var sim := await make_sim(_ramps())
	var list: Array = [["8.6", UP, 8.6, []], ["10", UP, 10.0, []], ["10 indy", UP, 10.0, [0, 0]], ["10 melon", UP, 10.0, [-1, 0]], ["10 stale", UP, 10.0, [-1, -1]], ["10 method", UP, 10.0, [1, -1]],
		["drop 3", Vector3(-54, 3.0, 6), 6.5, []], ["drop 3 ollie", Vector3(-54, 3.0, 10), 6.5, [[0.6, "pop", true], [1.22, "pop", false]]]]
	for a: Array in list:
		var sc: Array = a[3]
		var grab := sc.size() == 2 and sc[0] is int
		if grab:
			var pre := A.play(holder, sim.wq, sim.edges, a[1], 0.0, a[2], 6.0, [])
			var ta := A.at(pre, "air")
			var tl := A.at(pre, "land", ta)
			sc = [[ta + 0.06, "x", float(a[3][0])], [ta + 0.06, "y", float(a[3][1])], [ta + 0.10, "grab", true], [ta + 0.16, "x", 0.0], [ta + 0.16, "y", 0.0], [tl - 0.20, "grab", false]]
		var r := A.play(holder, sim.wq, sim.edges, a[1], 0.0, a[2], 6.0, sc)
		var o := A.air_of(r)
		if o.is_empty():
			check(false, "%s: no landing" % a[0])
			continue
		info[a[0]] = "T %.2f still %.2f trunk to %.0f (over 75: %.2f) face down %.2f knees %.0f, %.0f at the end, %s" % [o.T, o.still, o.trunk_w, o.flat, o.down, o.knees_min, o.knees_end, o.per_s]
		check(float(o.still) < 0.20, "%s: %.2f s in one pose" % [a[0], o.still])
		check(float(o.down) <= 0.034, "%s: face down for %.2f s" % [a[0], o.down])
		check(float(o.upside) <= 0.0, "%s: trunk over 100 degrees from the vertical for %.2f s" % [a[0], o.upside])
		check(float(o.flat) < 0.12, "%s: trunk over 75 degrees from the vertical for %.2f s" % [a[0], o.flat])
		check(float(o.knees_end) > 104.0, "%s: knees %.0f when the wheels touch" % [a[0], o.knees_end])
		var p: Dictionary = o.per_s
		check(float(p.trunk) > 45.0, "%s: the trunk turns %.0f degrees a second" % [a[0], p.trunk])
		check(maxf(float(p.arm_f), float(p.arm_b)) > 110.0 and minf(float(p.arm_f), float(p.arm_b)) > 60.0, "%s: the arms move %.0f and %.0f degrees a second" % [a[0], p.arm_f, p.arm_b])
		check(minf(float(p.knee_f), float(p.knee_b)) > 70.0, "%s: the knees move %.0f and %.0f degrees a second" % [a[0], p.knee_f, p.knee_b])


## POP held through the bottom of a halfpipe is a pump: the legs fold in the first half of the curve and push through the second
## (tracked: 33 cm, 0.44 to 0.60 m from the deck low, 0.87 to 0.95 tall).
func test_a_pump_folds_in_the_curve_and_pushes_above_it() -> void:
	var sim := await make_sim(_pipe())
	for goofy: bool in [false, true]:
		for v: float in [6.0, 8.5]:
			var who := A.Piper.new()
			var r := A.pipe(holder, sim.wq, sim.edges, v, 9.0 if v < 7.0 else 4.6, who, goofy)
			var o := A.big_air_of(r, 0.35)
			var nm := "%.1f%s" % [v, " goofy" if goofy else ""]
			if o.is_empty():
				check(false, "%s: no air over the coping" % nm)
				continue
			info[nm] = "curve %.2f then %.2f, low %.2f tall %.2f, %.1f m over the coping" % [o.first_half, o.second_half, o.foot, o.tall, o.high]
			check(float(o.second_half) > float(o.first_half) + 0.15, "%s: %.2f in the first half of the curve, %.2f above it" % [nm, o.first_half, o.second_half])
			check(float(o.foot) < 0.66, "%s: legs fold to %.2f" % [nm, o.foot])
			check(float(o.tall) > 0.80, "%s: legs push to %.2f" % [nm, o.tall])


## 2.8 m over the coping, 1.7 s: something always moves; the board held is let go in time; the body is out of its tuck before the
## wheels are down, the legs meet the wall long and give; in a turn shoulders and face are ahead of the board and the body stays up.
## (Bowl airs: trunk 4 to 46 degrees from the vertical; hand off 0.38 s before. Eyes: within the 45 degrees that eyes and a nod
## make up for, and 20 for what a nose has to be short of straight down.)
func test_a_big_air_is_lived_through() -> void:
	var sim := await make_sim(_pipe())
	for a: Array in [["none", "", 0, false], ["none goofy", "", 0, true], ["indy", "indy", 0, false], ["indy goofy", "indy", 0, true], ["melon", "melon", 0, false], ["method", "method", 0, false], ["tail", "tail", 0, false], ["stale", "stale", 0, false], ["mute", "mute", 0, false],
			["turn left", "", -1, false], ["turn right", "", 1, false], ["turn left goofy", "", -1, true], ["indy turn", "indy", 1, false]]:
		var who := A.Piper.new()
		who.grab = a[1]
		who.turn = a[2]
		var r := A.pipe(holder, sim.wq, sim.edges, 8.5, 4.6, who, a[3])
		var o := A.big_air_of(r, 1.5)
		if o.is_empty():
			check(false, "%s: no big air" % a[0])
			continue
		info[a[0]] = "%.1f m T %.2f still %.2f trunk %.0f (over 75 %.2f) face down %.2f knees %.0f end %.0f len %.2f %.2f %.2f press %.2f held %.2f off %.2f eyes %.0f leads %.0f %.0f %s" % [o.high, o.T, o.still, o.trunk_w, o.flat, o.down, o.knees_min, o.knees_end, o.tuck, o.open_30, o.open_0, o.press, o.held, o.hand_off, o.eyes, o.get("lead_sho", 0.0), o.get("lead_look", 0.0), o.per_s]
		check(float(o.still) < 0.20, "%s: %.2f s in one pose" % [a[0], o.still])
		check(float(o.upside) <= 0.0, "%s: trunk over 100 degrees from the vertical for %.2f s" % [a[0], o.upside])
		check(float(o.flat) < 0.12, "%s: trunk over 75 degrees from the vertical for %.2f s" % [a[0], o.flat])
		check(float(o.knees_min) < 70.0, "%s: knees only drawn up to %.0f" % [a[0], o.knees_min])
		check(float(o.knees_end) > 104.0, "%s: knees %.0f when the wheels touch" % [a[0], o.knees_end])
		check(float(o.open_30) > float(o.tuck) + 0.05, "%s: still drawn up 0.30 s before the wheels are down (%.2f, %.2f)" % [a[0], o.tuck, o.open_30])
		check(float(o.press) < float(o.open_0) - 0.15, "%s: lands at %.2f and is pressed to %.2f only" % [a[0], o.open_0, o.press])
		check(float(o.eyes) < 66.0, "%s: looks %.0f degrees past where he comes down" % [a[0], o.eyes])
		if a[1] != "":
			check(float(o.held) > 0.70, "%s: the board held for %.2f s" % [a[0], o.held])
			check(float(o.hand_off) > 0.20, "%s: the hand comes off %.2f s before the wheels touch" % [a[0], o.hand_off])
		if a[2] != 0:
			check(o.has("lead_sho") and float(o.lead_sho) > 5.0, "%s: the shoulders are %.0f degrees ahead of the board" % [a[0], o.get("lead_sho", 0.0)])
			check(o.has("lead_look") and float(o.lead_look) > 5.0, "%s: the face is %.0f degrees ahead of the board" % [a[0], o.get("lead_look", 0.0)])
		else:
			check(float(o.down) <= 0.05, "%s: face down for %.2f s" % [a[0], o.down])
		var p: Dictionary = o.per_s
		check(float(p.trunk) > 45.0, "%s: the trunk turns %.0f degrees a second" % [a[0], p.trunk])
		check(maxf(float(p.arm_f), float(p.arm_b)) > 110.0 and minf(float(p.arm_f), float(p.arm_b)) > 60.0, "%s: the arms move %.0f and %.0f degrees a second" % [a[0], p.arm_f, p.arm_b])
		check(minf(float(p.knee_f), float(p.knee_b)) > 70.0, "%s: the knees move %.0f and %.0f degrees a second" % [a[0], p.knee_f, p.knee_b])
		var arms := {}
		A.arms_of(A.span(r, o.ta, o.tl), arms)
		check(int(arms.bent) <= int(arms.n) * 2 * 0.02, "%s: a hand by the head on a bent arm in %d of %d" % [a[0], arms.bent, arms.n * 2])
		check(int(arms.hook) <= 2, "%s: an arm over the head in %d frames" % [a[0], arms.hook])


## He lets go of the board before the wheels touch, whatever the thumb does (people: 0.38 s before).
func test_the_hand_is_off_the_board_before_the_wheels_touch() -> void:
	var sim := await make_sim(_ramps())
	for a: Array in [["quarter", UP, 9.0, []], ["drop 3 ollie", Vector3(-54, 3.0, 10), 6.5, [[0.6, "pop", true], [1.22, "pop", false]]]]:
		var pre := A.play(holder, sim.wq, sim.edges, a[1], 0.0, a[2], 6.0, a[3])
		var ta := A.at(pre, "air")
		var tl := A.at(pre, "land", ta)
		var sc: Array = (a[3] as Array) + [[ta + 0.12, "grab", true], [tl - 0.017, "grab", false]]
		var r := A.play(holder, sim.wq, sim.edges, a[1], 0.0, a[2], 6.0, sc)
		var o := A.air_of(r)
		if o.is_empty():
			check(false, "%s: no landing" % a[0])
			continue
		info[a[0]] = "T %.2f held %.2f off %.2f before" % [o.T, o.held, o.hand_off]
		check(float(o.held) > 0.15, "%s: held for %.2f s" % [a[0], o.held])
		check(float(o.hand_off) > 0.12, "%s: the hand comes off %.2f s before the wheels touch" % [a[0], o.hand_off])


## Where people's shoes are while the board turns (cm, + = toe side of its middle line): kickflip front -8 to -27, back -18 to +16;
## heelflip front +8 to +25, back -31 to +12; tre front -25, back +40; the back knee folds to 40 to 65.
func test_each_shoe_leaves_to_its_own_side_in_a_flip() -> void:
	var sim := await make_sim(_flat())
	# id: front from, to, back from, to
	var want := {"kickflip": [-30, -8, -6, 18], "heelflip": [6, 30, -32, 6], "shove": [-16, 16, -18, 18], "fs_shove": [-16, 16, -18, 18], "treflip": [-30, -8, 8, 42], "laser": [6, 36, -42, -6], "hardflip": [-30, -6, -24, 12], "inward": [6, 38, -24, 24]}
	for goofy: bool in [false, true]:
		for id: String in want:
			var o := A.flip(holder, sim.wq, sim.edges, id, goofy)
			var w: Array = want[id]
			var nm := id + (" goofy" if goofy else "")
			info[nm] = "front %.0f back %.0f same %.0f %% up %.0f %.0f back knee %.0f hips %.0f" % [o.front * 100, o.back * 100, o.same * 100, o.up_f * 100, o.up_b * 100, o.knee_b, o.hip_side * 100]
			check(int(o.n) > 5, "%s: did not turn" % nm)
			check(float(o.same) < 0.12, "%s: both shoes on one side of the board for %.0f %% of it" % [nm, o.same * 100])
			between(float(o.front) * 100.0, w[0], w[1], "%s: front shoe" % nm)
			between(float(o.back) * 100.0, w[2], w[3], "%s: back shoe" % nm)
			check(float(o.knee_b) < 66.0, "%s: the back knee only comes to %.0f" % [nm, o.knee_b])
			if int((SkaterSim.FLIPS[o.get("id", id)] as Dictionary).roll) != 0:
				check(float(o.gap) > 0.16, "%s: the shoes are %.1f cm apart across the board" % [nm, o.gap * 100])


## Tracked: the board comes round for a slide over a quarter of a second and is there when it meets the edge.
func test_a_slide_is_turned_for_in_good_time() -> void:
	var sim := await make_sim(_edges())
	for k: Array in [["board", 1, 0], ["lip", -1, 0], ["noseslide", 1, 1], ["tailslide", -1, -1]]:
		# (from where he comes down where the board lies in that slide: nobody is moved to an edge any more)
		var sc: Array = [[0.45, "pop", true], [0.85, "pop", false], [0.95, "x", float(k[1])], [0.95, "y", float(k[2])], [1.0, "lock", true], [1.75, "x", 0.0], [1.75, "y", 0.0], [2.6, "lock", false]]
		var r := A.play(holder, sim.wq, sim.edges, A.start_for(sim.wq, sim.edges, Vector3(19.35, 0, 9.0), 4.0, 6.5, sc, k[0]), 4.0, 6.5, 2.6, sc)
		var o := A.slide_of(r)
		if o.is_empty():
			check(false, "%s: no lock" % k[0])
			continue
		info[k[0]] = "%.0f of %.0f at the lock, most %.1f in a frame, over %.2f s, begins %.2f before" % [o.at_lock, o.end, o.step, o.over, o.begins]
		check(float(o.at_lock) > 0.82 * float(o.end), "%s: %.0f of %.0f degrees round when it meets the edge" % [k[0], o.at_lock, o.end])
		check(float(o.step) < 7.0, "%s: %.1f degrees in a frame" % [k[0], o.step])
		check(float(o.begins) > 0.20, "%s: begins %.2f s before it" % [k[0], o.begins])


## On a wall: the hand on it, the body off it, and not one pose. The trunk stays within 50 degrees of the vertical (people: 28 to 32
## on a wall, brc_wallride; the board is flat on it). It was first asked to stay within 62 degrees of the wall's normal, which is
## another thing: people's 30 degrees from the vertical are 60 to 90 from the normal, and a lean along the wall counts too. What
## that was for, that he never leans into the wall, is asked for by itself: never more than 88 from the normal.
func test_a_wallride_has_a_hand_on_the_wall() -> void:
	var sim := await make_sim(_walls())
	for w: Array in [["toes", Vector3(38.2, 0, 0), 14.0, 7.5, false], ["fast", Vector3(38.0, 0, 6), 12.0, 9.0, false], ["heels", Vector3(38.2, 0, 0), 14.0, 7.5, true]]:
		var r := A.play(holder, sim.wq, sim.edges, w[1], w[2], w[3], 3.2, [[0.4, "pop", true], [0.75, "pop", false], [0.8, "lock", true], [1.9, "lock", false]], w[4], true)
		var o := A.wallride_of(r)
		if o.is_empty():
			check(false, "%s: no wallride" % w[0])
			continue
		info[w[0]] = "on it %.2f s, hand %.0f %%, trunk %.0f to %.0f from the vertical, %.0f to %.0f from its normal, still %.2f, inside %d of %d" % [o.T, o.hand * 100, o.up_min, o.up_max, o.lean_min, o.lean_max, o.still, o.in_wall, o.n]
		check(float(o.hand) > 0.55, "%s: a hand on the wall for %.0f %% of it" % [w[0], o.hand * 100])
		check(int(o.in_wall) <= 1, "%s: something is inside the wall in %d frames" % [w[0], o.in_wall])
		check(float(o.still) < 0.35, "%s: %.2f s in one pose" % [w[0], o.still])
		check(float(o.up_max) < 50.0, "%s: the body hangs down the wall (%.0f degrees from the vertical)" % [w[0], o.up_max])
		check(float(o.lean_max) < 88.0, "%s: the body leans into the wall (%.0f degrees from its normal)" % [w[0], o.lean_max])
		# the board goes over to the wall, he does not go over with it: he comes to it above his board on bent legs, upright, and stretches as he
		# rides (tracked: hips 0.66 m from the board at the touch and 0.95 as they leave it, above it all the time; knees 84 at the least, trunk 29 to 32)
		info[w[0]] += "; on to it trunk to %.0f, knees %.0f, hips %.2f from the board and %.2f above it at the least, later %.2f" % [o.in_trunk, o.in_knee, o.low, o.above, o.tall]
		check(float(o.in_trunk) < 50.0, "%s: the body goes over with the board (trunk %.0f degrees from the vertical)" % [w[0], o.in_trunk])
		check(float(o.above) > 0.35, "%s: his hips are only %.2f m above the board that comes to the wall" % [w[0], o.above])
		check(float(o.in_knee) > 60.0, "%s: he sits down on it (knees %.0f)" % [w[0], o.in_knee])
		check(float(o.tall) > 0.68, "%s: he does not stretch on it (hips %.2f m from the board)" % [w[0], o.tall])


## Past pillars and along a wall, rolling, jumping, grabbing: nothing of him goes into them.
func test_nothing_of_him_is_in_what_stands_beside_him() -> void:
	var sim := await make_sim(_walls())
	var bad := 0
	var all := 0
	for goofy: bool in [false, true]:
		for m: Array in [
				["roll slow", Vector3(A.PX + 0.52, 0, 2), 1.2, 6.0, []], ["roll", Vector3(A.PX + 0.62, 0, 2), 3.0, 5.0, []],
				["ollies", Vector3(A.PX + 0.62, 0, 2), 5.0, 4.0, [[0.6, "pop", true], [1.0, "pop", false], [2.2, "pop", true], [2.6, "pop", false]]],
				["grabs", Vector3(A.PX + 0.62, 0, 2), 5.0, 4.0, [[0.6, "pop", true], [1.0, "pop", false], [1.1, "grab", true], [1.45, "grab", false], [2.2, "pop", true], [2.6, "pop", false], [2.7, "x", -1.0], [2.72, "grab", true], [2.8, "x", 0.0], [3.0, "grab", false]]],
				["ollies along the wall", Vector3(39.72, 0, 14), 5.0, 3.0, [[0.3, "pop", true], [0.7, "pop", false], [1.6, "pop", true], [2.0, "pop", false]]],
				["grab along the wall", Vector3(39.72, 0, 14), 5.0, 3.0, [[0.3, "pop", true], [0.7, "pop", false], [0.78, "grab", true], [1.1, "grab", false]]]]:
			var r := A.play(holder, sim.wq, sim.edges, m[1], 0.0, m[2], m[3], m[4], goofy, true)
			var n := 0
			var worst := {}
			for f: Dictionary in r.frames:
				if not (f["in"] as Array).is_empty():
					n += 1
					for q: Array in f["in"]:
						worst[q[0]] = snappedf(maxf(float(worst.get(q[0], 0.0)), q[1]), 0.001)
			bad += n
			all += r.frames.size()
			if n > 0:
				info["%s%s" % [m[0], " goofy" if goofy else ""]] = "%d of %d %s" % [n, r.frames.size(), worst]
			for k: String in worst:
				check(float(worst[k]) < 0.10, "%s%s: %s %.0f mm inside" % [m[0], " goofy" if goofy else "", k, worst[k] * 1000.0])
	check(bad <= all * 0.004, "something of him is inside a pillar or a wall in %d of %d frames" % [bad, all])


## A hand by the head on a bent arm, "like a man being sworn in": 3 % of tracked arms, most of them in falls nearly had.
func test_no_arm_is_hooked_over_the_head() -> void:
	var sim := await make_sim(_edges())
	var all := {}
	for goofy: bool in [false, true]:
		for hold: float in [0.1, 0.3, 0.6]:
			for lock: Array in [[], [0, 0], [0, -1], [1, 0]]:
				var sc: Array = [[0.85 - hold, "pop", true], [0.85, "pop", false]]
				if not lock.is_empty():
					sc += [[0.95, "x", float(lock[0])], [0.95, "y", float(lock[1])], [1.0, "lock", true], [1.75, "x", 0.0], [1.75, "y", 0.0], [2.6, "lock", false]]
				var r := A.play(holder, sim.wq, sim.edges, Vector3(19.35, 0, 9.0), 4.0, 6.5, 3.4, sc, goofy)
				A.arms_of(r.frames.filter(func(f): return f.st == SkaterSim.S.AIR or f.st == SkaterSim.S.RIDE), all)
	info["arms"] = "%d of %d bent by the head, %d over it" % [all.bent, all.n * 2, all.hook]
	check(int(all.bent) <= int(all.n) * 2 * 0.005, "a hand by the head on a bent arm in %d of %d" % [all.bent, all.n * 2])
	check(int(all.hook) == 0, "an arm over the head in %d frames" % all.hook)
