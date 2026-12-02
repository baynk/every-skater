extends TestCase
## His legs as he gets up, goes to his board and steps on to it (Ryan, m48: "a little bit of awkwardness when he gets up or he goes to his board again, almost
## looks like spaghetti legs"), picture by picture. What people's do (tools/falls/legs.py refs: CMU jogging, stopping and getting up, 100STYLE and TH Koeln
## walking): no thigh turns faster than 500 degrees a second in more than 2 pictures of a thousand; a foot that stands has its knee within 50 degrees of straight
## in 999 of a thousand when they walk or run; their ankles do not cross; a knee or an ankle is more than 12 mm out of the middle of its neighbours in 6 of a
## thousand. The whole of it picture by picture: tools/falls/legs.py with tests/t26_legs.gd.

const Lab := preload("res://tests/t26_lab.gd")
const CASES := ["kerb 6.0", "stairs 3.2", "down bank 5", "rail 5 left", "handrail left", "coping", "drop in", "flat 6 nose", "flat 4 crooked"]
const DT := 1.0 / 60.0

static var _n := {}


func _count() -> Dictionary:
	if not _n.is_empty():
		return _n
	var lab: Dictionary = await Lab.open(holder)
	# (he goes to his board also where it lies so far off that he would be put on it: it is his legs that are looked at)
	(lab.session as Session).fall.go_secs = 4.0
	(lab.session as Session).fall.go_by = 7.0
	var of := {}
	for c: Dictionary in Lab.cases():
		of[String(c.name)] = c
	var out := {"up": _none(), "go": _none(), "on": _none()}
	for name_: String in CASES:
		var rec: Dictionary = await Lab.stage(lab, of[name_], tree)
		var fr: Array = rec.frames
		for i in range(2, fr.size() - 1):
			if not bool(fr[i].rising) or not bool(fr[i - 2].rising):
				continue
			var kd := "up"
			if fr[i].has("walk"):
				var must := false
				for f: Dictionary in fr[i].walk.feet:
					must = must or f.must != Vector3.INF
				kd = "on" if must and String(fr[i].walk.mode) == "go" else "go"
			var n: Dictionary = out[kd]
			n.pics += 1
			var p: PackedVector3Array = fr[i].p
			var lat := p[RiderRig.LUL] - p[RiderRig.RUL]
			lat.y = 0.0
			lat = lat.normalized()
			n.crossed += int((p[RiderRig.LF] - p[RiderRig.RF]).dot(lat) < 0.0)
			var knees := []
			var fast := false
			var out_of := false
			for b: Array in [[RiderRig.LUL, RiderRig.LLL, RiderRig.LF], [RiderRig.RUL, RiderRig.RLL, RiderRig.RF]]:
				var was: PackedVector3Array = fr[i - 1].p
				knees.append(rad_to_deg((p[b[1]] - p[b[0]]).angle_to(p[b[2]] - p[b[1]])))
				fast = fast or rad_to_deg((p[b[1]] - p[b[0]]).angle_to(was[b[1]] - was[b[0]])) / DT > 500.0
				for k: int in [b[1], b[2]]:
					out_of = out_of or (p[k] - 0.5 * (Lab._pt(fr[i - 1], k) + Lab._pt(fr[i + 1], k))).length() > 0.012
			n.fast += int(fast)
			n.jumps += int(out_of)
			n.bent += int(minf(knees[0], knees[1]) > 50.0)
	_n = out
	for kd: String in out:
		var n: Dictionary = out[kd]
		for k: String in ["fast", "jumps", "bent", "crossed"]:
			n[k] = snappedf(100.0 * float(n[k]) / maxf(1.0, n.pics), 0.1)
	info["legs"] = out
	return out


static func _none() -> Dictionary:
	return {"pics": 0, "fast": 0, "jumps": 0, "bent": 0, "crossed": 0}


func test_he_gets_up_on_legs() -> void:
	var n: Dictionary = (await _count()).up
	check(n.pics > 600, "he gets up (%d pictures)" % n.pics)
	check(n.fast <= 1.0, "a thigh over 500 degrees a second in %.1f of a hundred pictures of getting up" % n.fast)
	check(n.jumps <= 4.0, "a knee or an ankle 12 mm out of its path in %.1f of a hundred" % n.jumps)


func test_he_goes_on_legs() -> void:
	var n: Dictionary = (await _count()).go
	check(n.pics > 200, "he goes to his board (%d pictures)" % n.pics)
	check(n.bent <= 10.0, "both knees bent by more than 50 degrees in %.1f of a hundred pictures on foot" % n.bent)
	check(n.crossed <= 3.0, "his ankles are crossed in %.1f of a hundred" % n.crossed)
	check(n.fast <= 2.5, "a thigh over 500 degrees a second in %.1f of a hundred" % n.fast)
	check(n.jumps <= 8.0, "a knee or an ankle 12 mm out of its path in %.1f of a hundred" % n.jumps)


func test_he_steps_on_with_legs() -> void:
	var n: Dictionary = (await _count()).on
	check(n.pics > 100, "he steps on to it (%d pictures)" % n.pics)
	check(n.bent <= 15.0, "both knees bent by more than 50 degrees in %.1f of a hundred pictures of stepping on" % n.bent)
	check(n.crossed <= 5.0, "his ankles are crossed in %.1f of a hundred" % n.crossed)
	check(n.fast <= 8.0, "a thigh over 500 degrees a second in %.1f of a hundred" % n.fast)
	check(n.jumps <= 15.0, "a knee or an ankle 12 mm out of its path in %.1f of a hundred" % n.jumps)
