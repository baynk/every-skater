extends TestCase
## His arms in the air. A fresh player on the Slip, a kickflip of a second: "the right arm stands straight out at shoulder height, elbow open, the
## same in six pictures from the catch to the landing"; the judges of the first round said it of four pairs of ten ("no arm straight ahead").
## People (work/bodyb/arms_people.py: 33 tracked airs, 64 arms that were seen): 5 degrees of one pose for 0.04 s, nine of ten under 0.10; the
## elbow 140 in the middle (100 to 164); an arm straight out at shoulder height for 0.07 s; the upper arm goes 200 to 240 degrees a second; the two
## arms are each other's mirror image in 2 to 3 pictures of a hundred; at the touchdown they are on their way down, 32 and 16 under the level.

const A := preload("res://tests/arms_audit.gd")


func _place() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.drop_kit(k)
	A.pipe_kit(k)
	return await make_sim(k)


## [name, pictures of the air] of every air, one stance each in turn.
func _all(sim: SkaterSim) -> Array:
	var out: Array = []
	var n := 0
	for a: Array in A.airs():
		for goofy: bool in [n % 2 == 1]:
			var r := A.play(holder, sim.wq, sim.edges, a[1], a[2], a[3], a[4], a[5], goofy, false, Callable(), A.no_push)
			var ta := A.at(r, "pop", 0.2)
			if ta < 0.0:
				ta = A.at(r, "air", 0.2)
			out.append([str(a[0]) + (" goofy" if goofy else ""), A.air_frames(r, ta)])
		n += 1
	for a: Array in A.vert():
		var who := A.Piper.new()
		who.grab = a[1]
		who.turn = a[2]
		who.flip = a[3]
		var r := A.pipe(holder, sim.wq, sim.edges, 8.5, 4.6, who, n % 2 == 1)
		n += 1
		var got: Array = []
		for x: Array in r.events:
			if x[0] == "air" or x[0] == "pop":
				got = A.air_frames(r, x[1])
				if got.size() > 12 and got.any(func(f): return float(f.over) > 1.0):
					break
				got = []
		out.append([a[0], got])
	return out


static var _got: Array = []


func _airs() -> Array:
	if _got.is_empty():
		var sim := await _place()
		_got = _all(sim)
	return _got


func _each(nm: String, ok: Callable) -> void:
	for a: Array in await _airs():
		check((a[1] as Array).size() > 12, "%s: no air" % a[0])
		for k: String in ["f", "b"]:
			var o := A.arm_of(a[1], k)
			if not o.is_empty():
				ok.call("%s, %s arm" % [a[0], "front" if k == "f" else "back"], o)


func test_no_arm_stands_straight_out() -> void:
	await _each("", func(nm: String, o: Dictionary) -> void:
		info[nm] = "%.2f s" % o.level_t
		check(float(o.level_t) <= 0.12, "%s: straight out at shoulder height for %.2f s" % [nm, o.level_t]))


## "A forearm comes up across his own face, elbow at shoulder height: it looks like a dab" (the rehearsal's player, twice). People have an elbow over the shoulder often, in
## 221 of 621 pictures, but then the forearm goes on from it, up or out: hanging from it (12 degrees under the level and more) in 22 of 621, never more than five pictures of one jump.
func test_no_forearm_hangs_from_an_elbow_over_the_shoulder() -> void:
	var all := 0
	var bad := 0
	for a: Array in await _airs():
		for k: String in ["f", "b"]:
			var run := 0
			var most := 0
			for o: Dictionary in a[1]:
				if o["held_" + k]:
					continue
				all += 1
				var hangs: bool = float(o["uaw_" + k]) > 6.0 and float(o["faw_" + k]) < -12.0
				bad += 1 if hangs else 0
				run = run + 1 if hangs else 0
				most = maxi(most, run)
			if most > 0:
				info["%s %s" % [a[0], k]] = most
			check(most <= 5, "%s: the %s forearm hangs from an elbow over the shoulder for %.2f s" % [a[0], "front" if k == "f" else "back", most / 60.0])
	info["of all"] = "%d of %d" % [bad, all]
	check(bad <= 0.035 * all, "a forearm hangs from an elbow over the shoulder in %d of %d pictures" % [bad, all])


func test_no_arm_keeps_one_pose() -> void:
	await _each("", func(nm: String, o: Dictionary) -> void:
		info[nm] = "%.2f s" % o.still
		check(float(o.still) <= 0.101, "%s: in one pose for %.2f s" % [nm, o.still]))


## (Not in the 0.3 s of a kerb's height, in which nothing can be bent, and not the arm that goes to the board and has it. The lower end was 92
## at first: people who turn are at 59 to 71, so 75.)
func test_elbows_are_bent() -> void:
	await _each("", func(nm: String, o: Dictionary) -> void:
		info[nm] = "%.0f (%.0f to %.0f)" % [o.el_med, o.el_min, o.el_max]
		if float(o.n) / 60.0 < 0.4 or o.holds:
			return
		check(float(o.el_med) > 75.0 and float(o.el_med) < 146.0, "%s: the elbow is at %.0f degrees" % [nm, o.el_med]))


func test_the_two_arms_are_no_mirror_images() -> void:
	for a: Array in await _airs():
		var m := A.mirror_of(a[1])
		info[a[0]] = "%.0f %%, %.2f s, %.0f deg off" % [m.share * 100.0, m.t, m.off]
		check(float(m.share) <= 0.12 and float(m.t) <= 0.12, "%s: the arms are mirror images for %.2f s (%.0f %% of the air)" % [a[0], m.t, m.share * 100.0])


## The same jump from places a hand's breadth apart: not one looks like another, and none is another jump.
func test_no_two_jumps_look_the_same() -> void:
	var sim := await _place()
	for a: Array in A.airs():
		if not (a[0] in ["ollie 0.40", "kickflip", "drop 1.6 kickflip", "drop 3.0 ollie"]):
			continue
		var runs: Array = []
		for d: float in [0.0, 0.13, 0.31, 0.52]:
			var r := A.play(holder, sim.wq, sim.edges, (a[1] as Vector3) + Vector3(d, 0, 0), a[2], a[3], a[4], a[5], false, false, Callable(), A.no_push)
			runs.append(A.air_frames(r, A.at(r, "pop", 0.2)))
		for i in runs.size():
			for j in i:
				var n := mini(runs[i].size(), runs[j].size())
				var sum := 0.0
				var most := 0.0
				for f in n:
					for k: String in ["f", "b"]:
						var x: Dictionary = runs[i][f]
						var y: Dictionary = runs[j][f]
						var off := maxf(rad_to_deg((x["ua_" + k] as Vector3).angle_to(y["ua_" + k])), absf(float(x["elb_" + k]) - float(y["elb_" + k])))
						sum += off
						most = maxf(most, off)
				sum /= maxf(2 * n, 1)
				info["%s %d %d" % [a[0], i, j]] = "%.1f in the middle, %.1f at the most" % [sum, most]
				check(sum > 4.0 and most > 9.0, "%s: jumps %d and %d are the same (%.1f degrees, %.1f at the most)" % [a[0], i, j, sum, most])
				check(sum < 22.0, "%s: jumps %d and %d are not the same jump (%.1f degrees)" % [a[0], i, j, sum])


## He comes down with his arms: at the touchdown they are under the level, a tenth of a second later further down.
func test_arms_come_down_with_him() -> void:
	for a: Array in await _airs():
		if str(a[0]).begins_with("vert") or str(a[0]).begins_with("360"):
			continue
		var fr: Array = a[1]
		var e: Dictionary = fr[-1]
		info[a[0]] = "%.0f and %.0f" % [e.uaw_f, e.uaw_b]
		check((float(e.uaw_f) + float(e.uaw_b)) * 0.5 < -12.0 and maxf(e.uaw_f, e.uaw_b) < 12.0, "%s: the arms are %.0f and %.0f degrees over the level at the touchdown" % [a[0], e.uaw_f, e.uaw_b])
