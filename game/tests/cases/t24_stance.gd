extends TestCase
## The body between the tricks. A critic who counted frames said: he stands upright with his arms hanging for a third of the time,
## and holds one and the same balance pose for a tenth of it (rounds/01/pairs/verdict.md, item 1). tests/stance.gd counts what he
## counted (and was set on his own counts); tools/anim/stance_people.py counts the same in tracked skaters. Where a limit comes from
## people it says so; where it comes from the critic it is what he asks for, which is more than easy-going people do.
## tests/stance_audit.gd measures whole runs in the level the same way.

const ST := preload("res://tests/stance.gd")
const F := Vector3(0, 0, -1)
const ROLLING := ["roll", "carve", "push", "brake", "land"]

# the critic: "never both hanging for more than half a second"; in the other game five or six seconds of 99. What he saw was a stiff man: ours
# of then stood still with it. Tracked people have both hands down and the hips up for 73 % of rolling, 91 % of carving, 60 % of pushing (2.7 s,
# 5.3 s, 1.2 s at a stretch), but shoulders, hips, knees and hands work meanwhile. So it is the share of time in which he stands about AND does
# not work that may be no more than this (people: 0.0 to 4.9 %, 0.36 s at the longest; --works). Before November 27 this limit was on standing
# about by itself, and that kept one arm up in the air for 0.8 s at a time
const STAND_PC := 5.0
const STAND_LONG := 0.50
# ... and of it in all no more than people (91 % of a carve), for no longer than they do (5.3 s, where that piece of film ends). Until November 27 these were
# 60 % (the kind of riding with the least of it) and 2.0 s: whoever may not have his arms down as long as people have holds one up, and Ryan, who it is
# for, saw that before anything else: "the guy looks a little bit weird as he rides with his arms up in the air ... I just don't think that people really
# skate like that". What makes a post of a man is that he does not move meanwhile: that is STAND_PC, and it stays
const ABOUT_PC := 91.0
const ABOUT_LONG := 5.3
# (both hands hanging close to him, lower than his hips: people who roll 54.5 %, 2.43 s at the longest, which is all of that piece of film; carving 70.8 %,
# 5.3 s. It said 1.2 s, half of it, for no other reason than that he should not)
const HANG_PC := 54.0
const HANG_LONG := 2.4
# people: longest 0.40 s rolling, 0.28 s in a carve, 0.07 s in a manual (tracked points shake by more than a held pose moves)
const HELD := 0.70
# people, degrees a second (trunk, arms): manual 67 166, nose manual 106 204, on an edge 101 152, sliding on one 77 189. He has to work
# for his balance at six tenths of that at least, and at no more than one and a half times as hard, which would be twitching
const WORK := {"manual": [40.0, 110.0, 100.0, 260.0], "nose": [50.0, 160.0, 110.0, 310.0], "grind": [45.0, 155.0, 90.0, 270.0]}
# how far people move within so many seconds (tests/stance.gd travel: the hand that goes further (m), shoulders (deg), hips over the feet
# (m)), a mean of all such moments: a manual 0.76 30 0.14, a nose manual 0.83 42 0.20, along an edge 0.47 27 0.12 (within 0.35 s: few
# people stand there longer), across one 0.62 15 0.09; rolling 0.31 21 0.09. Six tenths of that at least: whoever moves less stands there
# like a post, however fast his arms tremble
const TRAVEL := {"manual": [0.70, 0.76, 30.0, 0.14], "nose manual": [0.70, 0.83, 42.0, 0.20], "along": [0.35, 0.47, 27.0, 0.12], "across": [0.35, 0.62, 15.0, 0.09], "roll": [0.70, 0.31, 21.0, 0.09]}
# people crouching for a pop, the lowest moment of forty crouches (work: tools/anim/stance_people.py --crouch): trunk 27 to 67 degrees over
# (the middle 49), trunk to thighs 44 to 99 (71), hips 0.43 to 0.73 (0.63), knees 43 to 90 (72), the lower hand 0.14 to 0.37 m under the hips
# ... the higher hand 0.19 m under the hips in the middle of them, 0.09 in nine of ten (one 0.17 over them). Ours over the whole of a crouch
# that is held: at least a little under them
const CROUCH := {"trunk": 67.0, "fold": 44.0, "hip": 0.43, "hand": -0.37, "higher": -0.02}
# people: an upper arm straight ahead for 0.40 s at the longest
const AHEAD := 0.40
# people: both arms out before the chest, share of a ride and longest (s): along an edge and on two wheels 17 % and 0.20 s (0.10 s but for
# one), across an edge 46 % and 0.38 s
const SLEEP := {"along": [0.17, 0.20], "across": [0.46, 0.38]}
# people: one arm stretched out ahead (tests/stance.gd), share and longest (s): rolling, pushing, turning 0.5 %, 0.13 s; along an edge 6 %,
# 0.10 s; over the nose 29 %, 0.36 s; across an edge 20 %, 0.46 s; on two wheels 22 % (52 % over the nose), 0.50 s
const REACH := {"roll": [0.02, 0.20], "along": [0.10, 0.20], "nose": [0.29, 0.36], "across": [0.20, 0.46], "manual": [0.22, 0.50], "nose manual": [0.52, 0.50]}
# people's elbows on an edge, mean of both arms (deg): along it 109 (crook 99, 5-0 108), over the nose 130, across it 127 to 133. Arms as
# straight as that of a doll are not a person's: an eighth more at the most
const ELBOWS := {"along": 123.0, "nose": 146.0, "across": 146.0}
# people who roll, push and turn: both hands less than 25 degrees under their shoulders 1.8 % of the time, 0.37 s at the longest; both elbows
# less than 45 degrees under them 5.9 %, 0.56 s (a push), which is what a scarecrow has all the time. Ours two or three times that at the
# most, for the critic wants the arms away from the body: [share, longest]
const HANDS_UP := [-25.0, 0.04, 0.40]
const ELBOWS_UP := [-45.0, 0.18, 0.84]
# ... and the higher elbow of the two less than 40 degrees under its shoulder 27 % of the time, one elbow for 0.97 s at the longest
const ELBOW_UP := [-40.0, 0.55, 1.20]
# people: hips over the board on an edge, of standing: 50-50 0.70 to 0.97 (0.88), crook 0.69 to 0.81 (0.75), nose 0.64 to 0.90 (0.79), 5-0
# 0.46 to 0.83 (0.68). Ours are no lower than a tenth under what people do on average
const HIPS := {"5050": 0.78, "crook": 0.68, "nose": 0.70, "50": 0.61}
# people's own poses on two wheels or on an edge are 33 degrees apart on average (the nearest pair 20, over nine bones)
const APART := 12.0


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -120, -260, 120, 60)
	return k


## Keys as a person presses them: a tenth of a second late, all or nothing.
class Keys:
	var past: Array = []

	func balance(sim: SkaterSim, inp: SimInput) -> void:
		past.append(sim.bal + 0.30 * sim.bal_v)
		var q: float = past[maxi(0, past.size() - 7)]
		var d := 0.0 if absf(q) < 0.10 else signf(q)
		if sim.state == SkaterSim.S.GRIND:
			inp.x = -d
		elif sim.manual != 0 and sim.manual_t > 0.12:
			inp.y = d * float(sim.manual)


## Frames of a ride. `script`: [time, action, value]; `each` is called before every drawn frame with (sim, input, time).
func _ride(sim: SkaterSim, goofy: bool, at: Vector3, speed: float, secs: float, script: Array, each := Callable(), setup := Callable()) -> Array:
	sim.goofy = goofy
	sim.reset(at, F, speed, 7)
	if setup.is_valid():
		setup.call()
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
		out.append(ST.take(an, sim, t))
	an.queue_free()
	return out


func _pose(list: Array) -> Array:
	var D: Array = []
	for k in 9:
		var s := Vector3.ZERO
		for f in list:
			s += f.dirs[k]
		D.append(s.normalized())
	return D


func _apart(a: Array, b: Array) -> float:
	var s := 0.0
	for k in a.size():
		s += rad_to_deg((a[k] as Vector3).angle_to(b[k]))
	return s / a.size()


func _mean(list: Array, key: String) -> float:
	var s := 0.0
	for f in list:
		s += float(f[key])
	return s / maxf(list.size(), 1.0)


func _rolls(f: Dictionary) -> bool:
	return f.kind in ROLLING and f.speed > 2.0


# ---- rolling ------------------------------------------------------------------------------------

## Half a minute as it is played: rolling, pushing when slow, pushing hard, carving to and fro, two ollies, a turn, the brake.
func _as_played() -> Array:
	return [[3.0, "y", 1.0], [8.0, "y", 0.0], [10.0, "x", 1.0], [10.7, "x", -1.0], [11.4, "x", 1.0], [12.0, "x", 0.0], [12.4, "pop", true], [12.8, "pop", false],
		[15.5, "x", -0.6], [17.5, "x", 0.6], [19.5, "x", 0.0], [20.0, "pop", true], [20.4, "pop", false], [23.0, "y", -1.0], [23.5, "y", 0.0]]


func test_he_does_not_stand_about_with_his_arms_hanging() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		var fr := _ride(sim, goofy, Vector3(0, 0, 40), 2.5, 27.0, _as_played())
		var roll: Array = fr.filter(_rolls)
		var n := maxf(roll.size(), 1.0)
		var who := "goofy" if goofy else "regular"
		var strict := 100.0 * ST.share(roll, func(f): return ST.stands(f))
		var about := 100.0 * ST.share(roll, func(f): return ST.stands_about(f))
		var long := ST.longest(ST.spells(fr, func(f): return _rolls(f) and ST.stands_about(f)))
		var hang := 100.0 * ST.share(roll, func(f): return ST.hangs(f))
		var hang_long := ST.longest(ST.spells(fr, func(f): return _rolls(f) and ST.hangs(f)))
		var knees := 100.0 * ST.share(roll.filter(func(f): return f.kind != "push"), func(f): return minf(f.knee_l, f.knee_r) > 95.0 and maxf(f.knee_l, f.knee_r) < 150.0)
		info[who] = "%.0f s rolling: stands about %.1f %% (longest %.2f s), both hands hanging %.1f %% (longest %.2f s), knees 95-150 %.0f %%, hips %.2f" % [n / 60.0, about, long, hang, hang_long, knees, _mean(roll, "hip")]
		check(roll.size() > 20 * 60, "%s: only %.0f s of rolling" % [who, n / 60.0])
		check(strict == 0.0, "%s: bolt upright, straight, hanging: %.1f %%" % [who, strict])
		# both hands down is what people do; to stand there like a post with them is not (ST.works)
		var w := ST.works(fr)
		for i in fr.size():
			fr[i].work = w[i]
		for q: Array in [["stands about", func(f): return ST.stands_about(f)], ["both hands hang", func(f): return ST.hangs(f)]]:
			var yes: Callable = q[1]
			var still := 100.0 * ST.share(roll, func(f): return yes.call(f) and f.work < ST.WORK_LEAST)
			var still_long := ST.longest(ST.spells(fr, func(f): return _rolls(f) and yes.call(f) and f.work < ST.WORK_LEAST))
			var ws: Array = roll.filter(yes).map(func(f): return f.work)
			ws.sort()
			info["%s, %s" % [who, q[0]]] = "%d pictures, and nothing much works %.1f %% (longest %.2f s); 5, 25, 50 of 100 of them: %s" % [ws.size(), still, still_long, [0.05, 0.25, 0.5].map(func(u): return snappedf(ws[int(u * (ws.size() - 1))], 0.01) if not ws.is_empty() else -1.0)]
			check(still <= STAND_PC, "%s: %s and nothing much of him works %.1f %% of the time he rolls" % [who, q[0], still])
			check(still_long <= STAND_LONG, "%s: %s like that once for %.2f s" % [who, q[0], still_long])
		check(about <= ABOUT_PC and long <= ABOUT_LONG, "%s: stands about %.1f %% of the time, once for %.2f s" % [who, about, long])
		check(hang <= HANG_PC and hang_long <= HANG_LONG, "%s: both hands hang %.1f %% of the time, once for %.2f s" % [who, hang, hang_long])
		# people: two fifths of easy rolling; the critic: "ankles, knees and hips bent"
		check(knees >= 75.0, "%s: knees bent (95-150) only %.0f %% of the time" % [who, knees])


## Arms hang from shoulders. People who roll, push and turn have one stretched out ahead for 0.5 % of the time, 0.13 s at the longest, both
## out before the chest for 0.1 % (0.03 s), and both hands higher than 25 degrees under the shoulders for UP_PC of it.
func test_he_rolls_with_his_arms_not_held_out() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for q: Array in [["as played", 2.5, 27.0, _as_played()], ["from 2.0 m/s", 2.0, 6.0, []], ["from 3.4 m/s", 3.4, 5.0, []], ["from 4.6 m/s, pushing", 4.6, 5.0, [[0.4, "y", 1.0], [3.0, "y", 0.0]]], ["fast", 9.5, 7.0, []], ["a wide turn", 7.0, 5.0, [[0.4, "x", 0.4]]]]:
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), q[1], q[2], q[3])
			var roll: Array = fr.filter(_rolls)
			var who := "%s, %s" % [q[0], "goofy" if goofy else "regular"]
			var r := ST.longest(ST.spells(fr, func(f): return _rolls(f) and ST.reaches(f)))
			var r_pc := ST.share(roll, func(f): return ST.reaches(f))
			var s := ST.longest(ST.spells(fr, func(f): return _rolls(f) and ST.sleepwalks(f)))
			var s_pc := ST.share(roll, func(f): return ST.sleepwalks(f))
			info[who] = "one stretched out ahead %.1f %% (%.2f s), both out before him %.1f %% (%.2f s)" % [100.0 * r_pc, r, 100.0 * s_pc, s]
			check(r_pc <= REACH.roll[0] and r <= REACH.roll[1], "%s: an arm stretched out ahead %.1f %% of the time, once for %.2f s" % [who, 100.0 * r_pc, r])
			check(s_pc <= REACH.roll[0] and s <= REACH.roll[1], "%s: both arms out before his chest %.1f %% of the time, once for %.2f s" % [who, 100.0 * s_pc, s])
			for w: Array in [["hands", "rise", HANDS_UP], ["elbows", "lift", ELBOWS_UP]]:
				var lim: Array = w[2]
				var is_up := func(f): return minf(f[w[1] + "_l"], f[w[1] + "_r"]) > lim[0]
				var u := ST.longest(ST.spells(fr, func(f): return _rolls(f) and is_up.call(f)))
				var u_pc := ST.share(roll, is_up)
				info[who] += ", both %s over %.0f deg %.1f %% (%.2f s)" % [w[0], lim[0], 100.0 * u_pc, u]
				check(u_pc <= lim[1] and u <= lim[2], "%s: both %s higher than %.0f degrees under his shoulders %.1f %% of the time, once for %.2f s" % [who, w[0], -lim[0], 100.0 * u_pc, u])
			var one := 0.0
			for sd: String in ["l", "r"]:
				one = maxf(one, ST.longest(ST.spells(fr, func(f): return _rolls(f) and f["lift_" + sd] > ELBOW_UP[0])))
			var one_pc := ST.share(roll, func(f): return maxf(f.lift_l, f.lift_r) > ELBOW_UP[0])
			info[who] += ", one elbow over %.0f deg %.0f %% (%.2f s)" % [ELBOW_UP[0], 100.0 * one_pc, one]
			check(one_pc <= ELBOW_UP[1] and one <= ELBOW_UP[2], "%s: an elbow held out, higher than %.0f degrees under its shoulder %.0f %% of the time, once for %.2f s" % [who, -ELBOW_UP[0], 100.0 * one_pc, one])


func test_he_stands_up_when_he_has_all_but_stopped() -> void:
	var sim := await make_sim(_floor())
	var fr := _ride(sim, false, Vector3(0, 0, 40), 0.0, 1.4, [[0.0, "y", -1.0]])
	info["hips at rest"] = _mean(fr.slice(40), "hip")
	check(_mean(fr.slice(40), "hip") > 0.84, "squats at rest: hips %.2f" % _mean(fr.slice(40), "hip"))


func test_no_pose_is_held_while_rolling() -> void:
	var sim := await make_sim(_floor())
	for q: Array in [["coasting", 5.95, 7.0, []], ["slow", 3.4, 4.0, [[0.0, "y", -0.36]]], ["fast", 9.5, 7.0, []], ["a long carve to the right", 6.0, 3.4, [[0.4, "x", 1.0]]], ["a long carve to the left", 6.0, 3.4, [[0.4, "x", -1.0]]], ["a wide turn", 7.0, 5.0, [[0.4, "x", 0.4]]]]:
		var fr := _ride(sim, false, Vector3(0, 0, 40), q[1], q[2], q[3])
		var h := ST.held(fr.slice(20))
		var a := ST.alive(fr.slice(20))
		info[q[0]] = "one pose %.2f s at the longest, trunk %.0f arms %.0f knees %.0f deg/s, hips %.2f" % [h[1], a.trunk, a.arms, a.knees, _mean(fr.slice(40), "hip")]
		check(h[1] <= HELD, "%s: one pose for %.2f s" % [q[0], h[1]])
		if q[0] in ["coasting", "slow", "fast"]:
			_travels(q[0], "roll", fr.slice(20))


## People lean 18 to 29 degrees in a carve with the hips inside and the trunk nearer upright than the legs, and the arms go with it.
func test_a_carve_is_ridden() -> void:
	var sim := await make_sim(_floor())
	var mean := {}
	for goofy: bool in [false, true]:
		for x: float in [-1.0, 1.0]:
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), 6.5, 1.9, [[0.3, "x", x]]).slice(50)
			var who := "%s, %s" % ["goofy" if goofy else "regular", "right" if x > 0.0 else "left"]
			mean[who] = _pose(fr)
			var knees := (_mean(fr, "knee_l") + _mean(fr, "knee_r")) * 0.5
			var fold := 0.0
			var legs := 0.0
			var tr := 0.0
			for f in fr:
				var J: Dictionary = f.joints
				var pel: Vector3 = (J.hip_l + J.hip_r) * 0.5
				var ank: Vector3 = (J.ank_l + J.ank_r) * 0.5
				var thigh: Vector3 = ((J.knee_l + J.knee_r) * 0.5 - pel).normalized()
				fold += rad_to_deg((f.tr as Vector3).angle_to(thigh)) / fr.size()
				legs += rad_to_deg(Vector2((pel - ank).x, (pel - ank).y).angle_to(Vector2(0, 1))) / fr.size()
				tr += rad_to_deg(Vector2((f.tr as Vector3).x, (f.tr as Vector3).y).angle_to(Vector2(0, 1))) / fr.size()
			info[who] = "knees %.0f, trunk to thighs %.0f, legs %.0f and trunk %.0f deg over, hands %.2f %.2f over the hips, %.2f %.2f off the trunk" % [knees, fold, legs, tr, _mean(fr, "hand_l"), _mean(fr, "hand_r"), _mean(fr, "off_l"), _mean(fr, "off_r")]
			between(knees, 88.0, 150.0, who + ": knees")
			check(fold >= 62.0, "%s: folded double, trunk to thighs %.0f" % [who, fold])
			# (Until November 27 an arm had to be off the trunk and a hand over the hips here, and the arms had to differ from one turn to the other by 14
			# degrees: limits without a person behind them. Tracked people carve with both hands under the waist for 91.5 % of 12 s, both arms within 35 degrees of
			# the trunk for 85 %: tools/anim/arms_people.py, t67_arms_down)
	for g: String in ["regular", "goofy"]:
		var d := _apart((mean[g + ", right"] as Array).slice(5), (mean[g + ", left"] as Array).slice(5))
		var all_ := _apart(mean[g + ", right"] as Array, mean[g + ", left"] as Array)
		info[g + ", left against right"] = "arms %.0f deg, all of him %.0f" % [d, all_]
		check(all_ >= APART, "%s: one and the same body in both carves (%.0f deg)" % [g, all_])


## Feet over the bolts, one on each half of the board, unless one of them is pushing, dragging on the ground, or on its way.
func test_feet_stand_apart() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		var fr := _ride(sim, goofy, Vector3(0, 0, 40), 2.5, 27.0, _as_played())
		var least := 9.0
		var off := 0
		var n := 0
		for i in range(30, fr.size()):
			var f: Dictionary = fr[i]
			if not (f.kind in ["roll", "carve", "land"]) or f.since_land < 0.25:
				continue
			# (a foot that is being put back)
			var busy := false
			for j in range(maxi(0, i - 20), i + 1):
				if fr[j].kind == "brake" or fr[j].push and i - j <= 12:
					busy = true
			if busy:
				continue
			n += 1
			least = minf(least, f.feet)
			var z0: float = minf(f.joints.ank_l.z, f.joints.ank_r.z)
			var z1: float = maxf(f.joints.ank_l.z, f.joints.ank_r.z)
			if z0 > -0.08 or z1 < 0.08:
				off += 1
		info["goofy" if goofy else "regular"] = "least %.2f m apart, %d of %d pictures with both on one half" % [least, off, n]
		check(least > 0.30, "feet %.2f m apart" % least)
		check(off == 0, "both feet on one half of the board in %d of %d pictures" % [off, n])


# ---- landing ---------------------------------------------------------------------

## People: to the lowest in 0.20 s (0.13 to 0.30), up again in 0.40 s (0.3 to 0.7); the knees come back to a bent stance.
## (Fast enough that he does not push within the time that is measured: whoever pushes stands up on one leg, people to 0.93.)
func test_a_landing_gives_way_to_the_stance() -> void:
	var k := _floor()
	k.box("granite", Vector3(-3, 0, 0), Vector3(3, 0.9, 30), false)
	var sim := await make_sim(k)
	for q: Array in [["an ollie on the flat", Vector3(8, 0, 20), 6.0, [[0.6, "pop", true], [1.0, "pop", false]]], ["a drop of 0.9 m", Vector3(0, 0.9, 6), 6.5, []], ["an ollie down 0.9 m", Vector3(0, 0.9, 10.5), 7.0, [[0.8, "pop", true], [1.25, "pop", false]]]]:
		var fr := _ride(sim, false, q[1], q[2], 4.4, q[3])
		var got := false
		for i in range(1, fr.size()):
			if fr[i - 1].kind == "other" and fr[i].kind == "land" and fr[i].pos.y < 0.2:
				var r := ST.landing(fr, i)
				if r.size() != 4:
					continue
				got = true
				info[q[0]] = "lowest after %.2f s, up again in %.2f s, hips %.2f then %.2f" % r
				between(r[0], 0.07, 0.30, q[0] + ": to the lowest")
				between(r[1], 0.25, 0.75, q[0] + ": up again")
				check(r[2] <= r[3] - 0.05, "%s: the knees give %.2f" % [q[0], r[3] - r[2]])
				check(r[3] <= 0.82, "%s: stands up to %.2f" % [q[0], r[3]])
				break
		check(got, q[0] + ": no landing seen")


## The critic: "a crouched carve folds him double: chest on the thighs, head past the nose, a hand near the floor". Straight on, in a turn,
## and out of a landing, where the knees are bent already.
func test_a_crouch_is_not_folded_double() -> void:
	var k := _floor()
	k.box("granite", Vector3(-3, 0, 0), Vector3(3, 0.9, 30), false)
	k.box("granite", Vector3(17, 0, 0), Vector3(23, 2.0, 30), false)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for d: Array in [["rolling", 40.0, 0.0, 22.0, 0.0], ["an ollie on the flat", 10.0, 0.0, 22.0, 0.0], ["a drop of 0.9 m", 0.0, 0.9, 6.0, 0.0], ["a drop of 2 m", 20.0, 2.0, 6.0, 0.0]]:
			for x: float in [0.0, 1.0, -1.0]:
				var st := {"down": -1.0 if d[0] != "rolling" else 0.5}
				var each := func(s, inp, t):
					if st.down < 0.0 and t > 0.75 and s.state == SkaterSim.S.RIDE and s.since_land < 1.2:
						st.down = t
					if st.down >= 0.0 and t >= st.down:
						inp.pop = t > st.down + 0.02 and t < st.down + 0.92
						inp.x = x if t > st.down + 0.02 else 0.0
				var fr := _ride(sim, goofy, Vector3(d[1], d[2], d[3]), 6.5, 3.0, [[0.3, "pop", true], [0.7, "pop", false]] if d[0] == "an ollie on the flat" else [], each)
				var lo: Array = fr.filter(func(f): return f.kind == "load" and (f.t > 0.8 or d[0] == "rolling"))
				var who := "%s, out of %s, %s" % ["goofy" if goofy else "regular", d[0], "straight on" if x == 0.0 else ("turning right" if x > 0.0 else "turning left")]
				check(lo.size() > 20, "%s: only %d pictures" % [who, lo.size()])
				var w := {"trunk": 0.0, "fold": 180.0, "hip": 9.0, "hand": 9.0}
				for f in lo:
					var J: Dictionary = f.joints
					var thigh: Vector3 = ((J.knee_l + J.knee_r) * 0.5 - (J.hip_l + J.hip_r) * 0.5).normalized()
					w.fold = minf(w.fold, rad_to_deg((f.tr as Vector3).angle_to(thigh)))
					w.trunk = maxf(w.trunk, f.trunk)
					w.hip = minf(w.hip, f.hip)
					w.hand = minf(w.hand, minf(f.hand_l, f.hand_r))
				var higher := 0.0
				for f in lo.slice(18):
					higher += maxf(f.hand_l, f.hand_r) / maxf(lo.size() - 18, 1)
				info[who] = "trunk up to %.0f deg over, trunk to thighs down to %.0f, hips down to %.2f, the lower hand %.2f, the higher one %.2f" % [w.trunk, w.fold, w.hip, w.hand, higher]
				check(higher <= CROUCH.higher, "%s: a hand held up, %.2f m over the hips" % [who, higher])
				check(w.trunk <= CROUCH.trunk, "%s: trunk %.0f deg over" % [who, w.trunk])
				check(w.fold >= CROUCH.fold, "%s: folded double, trunk to thighs %.0f deg" % [who, w.fold])
				check(w.hip >= CROUCH.hip, "%s: sits on his heels, hips %.2f" % [who, w.hip])
				check(w.hand >= CROUCH.hand, "%s: a hand %.2f m under the hips" % [who, -w.hand])


# ---- two wheels ---------------------------------------------------------------------------------

func _manual(sim: SkaterSim, goofy: bool, nose: bool, secs := 3.0) -> Array:
	var keys := Keys.new()
	var script := [[0.5, "y", 1.0], [0.52, "lock", true], [0.60, "y", 0.0]] if nose else [[0.52, "lock", true]]
	var fr := _ride(sim, goofy, Vector3(0, 0, 40), 7.0, secs + 0.5, script, func(s, inp, t): if t > 0.60: keys.balance(s, inp))
	return fr.filter(func(f): return f.kind == ("nose" if nose else "manual"))


func _work(who: String, kind: String, fr: Array) -> void:
	var w: Array = WORK[kind]
	var a := ST.alive(fr)
	var h := ST.held(fr)
	var over := maxf(ST.longest(ST.spells(fr, func(f): return f.hook_l)), ST.longest(ST.spells(fr, func(f): return f.hook_r)))
	var over_pc := 100.0 * ST.share(fr, func(f): return f.hook_l or f.hook_r)
	var ahead := maxf(ST.longest(ST.spells(fr, func(f): return f.ahead_l < ST.AHEAD)), ST.longest(ST.spells(fr, func(f): return f.ahead_r < ST.AHEAD)))
	info[who] = "%.1f s: trunk %.0f arms %.0f deg/s, one pose %.2f s, over the head %.0f %% (%.2f s), straight ahead %.2f s, hands %.2f %.2f, off %.2f %.2f, knees %.0f %.0f, elbows %.0f %.0f, trunk %.0f, hips %.2f" % [fr.size() / 60.0, a.trunk, a.arms, h[1], over_pc, over, ahead,
		_mean(fr, "hand_l"), _mean(fr, "hand_r"), _mean(fr, "off_l"), _mean(fr, "off_r"), _mean(fr, "knee_l"), _mean(fr, "knee_r"), _mean(fr, "elb_l"), _mean(fr, "elb_r"), _mean(fr, "trunk"), _mean(fr, "hip")]
	between(a.trunk, w[0], w[1], who + ": how much the trunk works (deg/s)")
	between(a.arms, w[2], w[3], who + ": how much the arms work (deg/s)")
	check(h[1] <= HELD, "%s: one pose for %.2f s" % [who, h[1]])
	check(ahead <= AHEAD, "%s: an upper arm straight ahead for %.2f s" % [who, ahead])
	# people do it (a third of a manual and of a grind, two thirds of a slide, three quarters of a nose manual; 0.42 to 0.75 s at a
	# time); on ours the critic calls it an arm hooked over the head
	check(over <= 0.30 and over_pc <= 15.0, "%s: a hand over his head or round it %.0f %% of the time, once for %.2f s" % [who, over_pc, over])
	var sleep := ST.longest(ST.spells(fr, func(f): return ST.sleepwalks(f)))
	var sleep_pc := ST.share(fr, func(f): return ST.sleepwalks(f))
	var most: Array = SLEEP["across" if who in ["board", "lip", "noseslide", "tailslide"] else "along"]
	var reach := ST.longest(ST.spells(fr, func(f): return ST.reaches(f)))
	var reach_pc := ST.share(fr, func(f): return ST.reaches(f))
	var of := who if who == "nose" else ("across" if who in ["board", "lip", "noseslide", "tailslide"] else ("along" if kind == "grind" else who.get_slice(",", 0)))
	info[who] += ", both arms out before him %.0f %% (%.2f s), one stretched out ahead %.0f %% (%.2f s)" % [100.0 * sleep_pc, sleep, 100.0 * reach_pc, reach]
	_travels(who, "along" if of == "nose" else of, fr)
	check(reach_pc <= REACH[of][0] and reach <= REACH[of][1], "%s: an arm stretched out ahead %.0f %% of the time, once for %.2f s" % [who, 100.0 * reach_pc, reach])
	if ELBOWS.has(of):
		var elb := (_mean(fr, "elb_l") + _mean(fr, "elb_r")) * 0.5
		check(elb <= ELBOWS[of], "%s: elbows as straight as %.0f deg" % [who, elb])
	check(sleep_pc <= most[0] and sleep <= most[1], "%s: both arms out before his chest %.0f %% of the time, once for %.2f s" % [who, 100.0 * sleep_pc, sleep])


func _travels(who: String, of: String, fr: Array) -> void:
	var q: Array = TRAVEL[of]
	var d := ST.travel(fr, q[0])
	info[who + ", moves"] = "within %.2f s a hand %.2f m, the other %.2f m, trunk %.0f deg, shoulders %.0f deg, hips over the feet %.3f m" % [q[0], d[0], d[1], d[2], d[3], d[4]]
	check(d[0] >= 0.6 * q[1], "%s: the hands stand still, %.2f m within %.2f s (people %.2f)" % [who, d[0], q[0], q[1]])
	check(d[3] >= 0.6 * q[2], "%s: the shoulders stand still, %.0f deg within %.2f s (people %.0f)" % [who, d[3], q[0], q[2]])
	check(d[4] >= 0.6 * q[3], "%s: he stands like a post, hips %.3f m within %.2f s (people %.2f)" % [who, d[4], q[0], q[3]])


func test_a_manual_is_balanced() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for nose: bool in [false, true]:
			var fr := _manual(sim, goofy, nose)
			var who := ("nose manual" if nose else "manual") + (", goofy" if goofy else "")
			check(fr.size() > 110, "%s: only %d pictures of it" % [who, fr.size()])
			if fr.size() < 60:
				continue
			var st := fr.slice(24)
			_work(who, "nose" if nose else "manual", st)
			# the hands are out, and up from the sides (people: 0.26 and more over the hips, 0.46 and more off the trunk)
			check(minf(_mean(st, "off_l"), _mean(st, "off_r")) > 0.25, "%s: an arm at his side" % who)
			check(minf(_mean(st, "hand_l"), _mean(st, "hand_r")) > 0.08, "%s: a hand down" % who)
			# the weight is over the wheels he rides on (they are 0.19 m from the middle)
			var z := 0.0
			for f in st:
				z += ((f.joints.hip_l as Vector3).z + (f.joints.hip_r as Vector3).z) * 0.5 / st.size()
			info[who + ", hips behind the middle"] = z
			check(z * (-1.0 if nose else 1.0) > 0.08, "%s: hips %.2f m from the middle of the board" % [who, z])


func test_a_nose_manual_is_another_body() -> void:
	var sim := await make_sim(_floor())
	var a := _manual(sim, false, false).slice(24)
	var b := _manual(sim, false, true).slice(24)
	var d := _apart(_pose(a), _pose(b))
	info["apart"] = d
	check(d >= APART, "manual and nose manual are %.0f deg apart" % d)


# ---- on an edge ---------------------------------------------------------------------------------

## `lie`: so far in front of the edge (on the side he comes from) the middle of the board lies in that grind; he comes down there.
func _grind(sim: SkaterSim, X: float, goofy: bool, x: float, y: float, secs: float, lie := 0.0) -> Array:
	var keys := Keys.new()
	return _ride(sim, goofy, Vector3(X, 0, 12), 7.5, secs, [[0.0, "lock", true], [0.0, "x", x], [0.0, "y", y], [0.15, "x", 0.0], [0.15, "y", 0.0]],
		func(s, inp, t): if t > 0.2: keys.balance(s, inp),
		func():
			sim.pos = Vector3(X - lie, 0.66, 10.5)
			sim.state = SkaterSim.S.AIR
			sim.air_t = 0.3
			sim.takeoff_kind = "pop"
			sim.takeoff_pos = Vector3(X - 0.5, 0.0, 12.0)
			sim.vel = F * 7.5 - Vector3.UP * 0.6)


func test_every_grind_has_its_own_body_and_works_for_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 40)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.5, 11), Vector3(0, 0.5, -60)]), 0.025, false)
	k.box("granite", Vector3(20.0, 0, -60), Vector3(20.6, 0.5, 11), true)
	var sim := await make_sim(k)
	var mean := {}
	for q: Array in [["5050", 0.0, 0.0, 0.0], ["50", 0.0, 0.0, -1.0], ["nose", 0.0, 0.0, 1.0], ["crook", 0.0, -1.0, 1.0], ["feeble", 0.0, 1.0, -1.0], ["smith", 20.0, 1.0, -1.0],
			["board", 0.0, 1.0, 0.0], ["lip", 0.0, -1.0, 0.0], ["noseslide", 0.0, 1.0, 1.0], ["tailslide", 0.0, -1.0, -1.0]]:
		var fr := _grind(sim, q[1], false, q[2], q[3], 2.6, float(SkaterSim.LIES_BAR[q[0]] if q[1] == 0.0 else SkaterSim.LIES[q[0]]))
		var on: Array = fr.filter(func(f): return f.kind == "grind:" + String(q[0]))
		check(on.size() > 70, "%s: only %d pictures of it (%s)" % [q[0], on.size(), fr.map(func(f): return f.kind).slice(0, 12)])
		if on.size() < 60:
			continue
		var st := on.slice(21)
		mean[q[0]] = _pose(st)
		_work(q[0], "grind", st)
		check(_mean(st, "hip") >= float(HIPS.get(q[0], 0.0)), "%s: he sits too low on it, hips %.2f" % [q[0], _mean(st, "hip")])
	for p: Array in [["5050", "50"], ["5050", "nose"], ["50", "nose"], ["nose", "crook"], ["50", "smith"], ["50", "feeble"], ["smith", "feeble"], ["5050", "crook"], ["board", "noseslide"], ["board", "tailslide"], ["noseslide", "tailslide"]]:
		if mean.has(p[0]) and mean.has(p[1]):
			var d := _apart(mean[p[0]], mean[p[1]])
			info["%s against %s" % p] = snappedf(d, 0.1)
			check(d >= APART, "%s and %s are the same body (%.0f deg apart)" % [p[0], p[1], d])


# ---- slides -------------------------------------------------------------------------------------

## People: hips 0.62 of standing, knees 90 to 120, the arms never at rest; not a scarecrow with straight legs.
func test_a_powerslide_is_sat_into() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for side: String in ["left", "right"]:
			var fr := _ride(sim, goofy, Vector3(0, 0, 40), 9.0, 2.4, [[0.5, side, true], [1.9, side, false]])
			var st: Array = fr.filter(func(f): return f.kind == "slide")
			var who := "%s, %s" % ["goofy" if goofy else "regular", side]
			check(st.size() > 50, "%s: only %d pictures" % [who, st.size()])
			if st.size() < 40:
				continue
			st = st.slice(12, st.size() - 8)
			var h := ST.held(st)
			var a := ST.alive(st)
			info[who] = "%.1f s: hips %.2f, knees %.0f %.0f, hands %.2f %.2f, off %.2f %.2f, elbows %.0f %.0f, trunk %.0f arms %.0f deg/s, one pose %.2f s" % [st.size() / 60.0, _mean(st, "hip"), _mean(st, "knee_l"), _mean(st, "knee_r"), _mean(st, "hand_l"), _mean(st, "hand_r"), _mean(st, "off_l"), _mean(st, "off_r"), _mean(st, "elb_l"), _mean(st, "elb_r"), a.trunk, a.arms, h[1]]
			check(_mean(st, "hip") <= 0.74, "%s: stands up straight in it, hips %.2f" % [who, _mean(st, "hip")])
			check(h[1] <= HELD, "%s: one pose for %.2f s" % [who, h[1]])
			check(a.arms >= 70.0, "%s: the arms do nothing (%.0f deg/s)" % [who, a.arms])
			var scare := ST.longest(ST.spells(st, func(f): return f.elb_l > 150.0 and f.elb_r > 150.0 and f.hand_l > 0.2 and f.hand_r > 0.2))
			check(scare <= 0.4, "%s: both arms straight out for %.2f s" % [who, scare])
