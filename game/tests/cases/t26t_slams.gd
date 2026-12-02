extends TestCase
## Slams (round 5: the pair judges of round 4 on p10: "he stays upright with one arm out until he hits, no try to save it, hands hardly brace", "rigid straight body", "the body slides slowly
## and straightens like a board", "lies straight"; theirs "a violent scorpion, feet over head: loose and painful"). What is asked is what people do who were filmed and tracked falling
## (tools/falls/real_rest.py, real_loose.py; research/track). t26 asks what must not be (through anything, limbs that flop, a face on the ground ...); this asks that there is life in it.

const Lab := preload("res://tests/t26_lab.gd")

static var _rows: Array = []


func _all() -> Array:
	if _rows.is_empty():
		var lab: Dictionary = await Lab.open(holder)
		for c: Dictionary in Lab.cases():
			var rec: Dictionary = await Lab.stage(lab, c, tree)
			var m: Dictionary = Lab.measure(rec, lab.session.sim.wq)
			if m.fell and not bool(m.get("walked", false)):
				_rows.append(m)
	return _rows


static func _med(v: Array) -> float:
	v = v.duplicate()
	v.sort()
	return float(v[v.size() / 2]) if not v.is_empty() else -1.0


## Nobody lies or slides laid out (both knees and both hips open over 150 degrees): not for as long as one sees it. People: in none of 218 pictures of seven falls.
func test_nobody_lies_laid_out() -> void:
	var rows := await _all()
	for m: Dictionary in rows:
		check(m.laid <= 0.30, "%s: lies laid out for %.2f s" % [m.name, m.laid])
	var lies := 0.0
	var laid := 0.0
	for m: Dictionary in rows:
		lies += float(m.lies_pics)
		laid += float(m.laid_share) * float(m.lies_pics)
	check(laid / maxf(1.0, lies) <= 0.03, "in %.1f of a hundred pictures of lying he is laid out (people: 0)" % (100.0 * laid / maxf(1.0, lies)))
	info["laid_share"] = laid / maxf(1.0, lies)


## ... and he is bent as they are: from the crown to the farther ankle 0.55 to 0.97 of what he is stood up, 0.69 in the middle of the seven.
func test_he_lies_bent() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return float(m.long) > 0.0)
	var l := rows.map(func(m: Dictionary) -> float: return m.long)
	check(_med(l) <= 0.80, "%.2f of his height from the crown to the farther ankle, in the middle" % _med(l))
	info["long_median"] = _med(l)


## Hands and feet go past his hips as people's do: hands 2.8 m/s in the middle before his hips are down and 2.2 in the half second after it, feet 2.2 and 1.5 (real_loose.py, 11 falls).
func test_limbs_go_on_by_themselves() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return m.v0 > 4.0 and m.v0 < 9.0)
	check(rows.size() >= 30, "only %d" % rows.size())
	for e: Array in [["hands_b", 2.2, 3.6], ["hands_a", 1.7, 3.2], ["feet_b", 1.7, 3.4], ["feet_a", 1.2, 2.6]]:
		var x := _med(rows.map(func(m: Dictionary) -> float: return m[e[0]]))
		between(x, e[1], e[2], "%s: how fast, past his hips, in the middle" % e[0])
		info[e[0]] = snappedf(x, 0.01)


## He folds no faster than people do and no further (round 6, the pair judges of round 5 on r02: "the body curls into a ball faster than it should", "the legs fold over the back in a
## doll-like way"): eleven people who fell close their hips by 323 degrees a second at most (250 in the middle), hips and knees together by 596 (420), and the thigh comes to 31 degrees of
## the trunk at the nearest (46 in the middle): tools/falls/real_fold.py.
## (Not those who come down from a height or a steep bank on to their feet: their legs take a landing, hips and knees together by a right angle and a half in the 0.12 s it takes to stop from
## five metres a second. None of the eleven did that.)
func test_he_folds_as_people_do() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return m.v0 > 4.0 and m.v0 < 9.0 and not m.kind in ["drop", "transition", "bank", "air"] and not String(m.name).begins_with("drop") and not String(m.name).begins_with("down"))
	for e: Array in [["fold_hip", 323.0], ["fold_both", 596.0]]:
		var v := rows.map(func(m: Dictionary) -> float: return m[e[0]])
		check(_med(v) <= float(e[1]), "%s: %.0f degrees a second in the middle (people: %.0f at most)" % [e[0], _med(v), e[1]])
		for m: Dictionary in rows:
			check(m[e[0]] <= float(e[1]) * 1.5, "%s: %s %.0f degrees a second at %.2f s" % [m.name, e[0], m[e[0]], m[String(e[0]) + "_at"]])
		info[e[0]] = [snappedf(_med(v), 1.0), snappedf(v.max(), 1.0)]
	var least := rows.map(func(m: Dictionary) -> float: return m.fold_least)
	for m: Dictionary in rows:
		check(m.fold_least >= 25.0, "%s: a thigh %.0f degrees from his trunk (people: 31)" % [m.name, m.fold_least])
	info["fold_least"] = [snappedf(_med(least), 1.0), snappedf(least.min(), 1.0)]


## Who goes fast tumbles: between 4 and 9 m/s his trunk is turned by more than this in the middle (degrees; `spun` of the lab, all the way until he has come to rest).
func test_who_goes_fast_tumbles() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return m.v0 > 4.0 and m.v0 < 9.0 and m.kind in ["flat", "flip", "ground", "hung", "rail", "drop", "ledge", "kerb", "bar", "pad"])
	check(rows.size() >= 25, "only %d" % rows.size())
	var x := _med(rows.map(func(m: Dictionary) -> float: return m.spun))
	check(x >= 330.0, "his trunk is turned by %.0f degrees in the middle" % x)
	info["spun_median"] = x
