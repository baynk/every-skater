extends TestCase
## Falls at every twelfth of the places of the real level (tests/t26_where.gd; tests/t26_places.gd runs all of them). Part of t26_falls.gd until Nov 28:
## the two together took as long as a short job may.

const Where := preload("res://tests/t26_where.gd")

static var _where: Array = []    # the falls of every twelfth place


## Ryan, Nov 26: "Sometimes he falls through something." Every twelfth of the 614 places of tests/t26_places.gd: nothing of him or of the
## board in anything he could not be in, nothing through anything, and he ends on the ground in the place.
func test_nothing_goes_through_anything() -> void:
	var rows := await _spots()
	var ridden: Array[String] = []   # he was in something by more than 3 cm before he fell: riding's, not the fall's
	var n := 0
	var pics := 0
	var over := 0
	var stood := 0
	for f: Dictionary in rows:
		if not f.began or bool(f.staged):
			continue
		n += 1
		pics += int(f.frames)
		over += int(f.over3)
		var where := "%d %s, %s, %s" % [f.id, f.name, f.way, f.at]
		# (what the rider was in already when he fell is not the fall's: he comes out of it in the first pictures. It is counted by itself, below)
		if float(f.before[0]) > 0.03:
			ridden.append("%d %s, %s at %.1f m/s (%s): %s %.3f m in something at %s" % [f.id, f.name, f.way, f.v, f.why, f.before[1], f.before[0], f.before[2]])
		var through: Array = (f.through as Array).filter(func(e: Array) -> bool: return float(e[1]) > 0.06 or float(f.before[0]) <= 0.03)
		check(through.is_empty(), "%s: through something: %s" % [where, through.slice(0, 2)])
		# (what the rider was in already when he fell is not the fall's)
		check(int(f.over8) == 0 or float(f.before[0]) > 0.03, "%s: more than 8 cm in something for %d pictures: %s" % [where, f.over8, f.worst])
		check(float(f.end_lie[0]) <= 0.03 or not bool(f.rose) and int(f.frames) < 60, "%s: lies %.3f m in something (%s)" % [where, f.end_lie[0], f.end_lie[1]])
		check(float(f.floats) == 0.0, "%s: hangs %.2f m over anything" % [where, f.floats])
		check(not bool(f.get("out", false)), "%s: out of the place" % where)
		if f.has("turned"):
			stood += 1
			check(float(f.turned) <= 45.0 or bool(f.tight), "%s: his chest is turned by %.0f degrees as he rolls again" % [where, f.turned])
			check(float(f.free) >= 3.5, "%s: rolls at something %.1f m away" % [where, f.free])
	check(n >= 45, "only %d falls" % n)
	for l in ridden:
		print("     in something BEFORE the fall: " + l)
	check(ridden.size() <= 3, "%d of %d were more than 3 cm in something before they fell: %s" % [ridden.size(), n, ridden])
	info["in_something_before"] = ridden
	check(over <= pics * 0.005, "more than 3 cm in something in %.2f %% of %d pictures" % [100.0 * over / maxf(1.0, pics), pics])
	check(stood >= 25, "only %d stood there" % stood)
	info["falls_pictures_over3_stood"] = [n, pics, over, stood]


## Who goes to his board is filmed on; where there is no way to it there is a cut, and it is one: from another side, not the same picture with him
## somewhere else in it (an editor's rule: 30 degrees; before: 54 of 251 cuts in all places turned it by less, 42 by less than 20).
func test_a_cut_is_a_cut() -> void:
	var n := 0
	var same := []
	var jumps := []
	var far := []                # cut to more than 120 degrees from where it looked (across the line: he goes the other way)
	var blind := []              # ... to where he, or his board, is not seen
	var in_ := []
	# (one fall in three is a cut: of eighteen a tenth is one; every sixth place, then)
	await _spots()
	var w: RefCounted = Where.new()
	await w.open(holder, tree)
	for c: Dictionary in w.cases():
		if int(c.id) % 12 == 6:
			await w.play(c, 6.5)
	# (the tenth is a tenth of all who are put on their board, as it was: most of them come up on to it without a cut since round 6, and one of the four that are left is more than a tenth)
	var put := 0
	for f: Dictionary in _where + w.falls:
		if not f.has("cut_turn"):
			continue
		put += int(bool(f.get("put", false)))
		if bool(f.hop):
			if float(f.cut_turn) > 20.0:
				jumps.append([f.id, f.cut_turn])
			continue
		n += 1
		if float(f.cut_turn) < 30.0:
			same.append([f.id, f.cut_turn])
		if float(f.cut_turn) > 120.0:
			far.append([f.id, f.cut_turn])
		if false in f.cut_sees:
			blind.append([f.id, f.cut_sees])
		if bool(f.cut_in):
			in_.append(f.id)
	check(jumps.is_empty(), "he rolls on and the picture jumps: %s" % str(jumps))
	check(same.size() <= put * 0.1, "%d of %d cuts look the same way as before: %s" % [same.size(), n, str(same)])
	check(far.size() <= put * 0.1, "%d of %d cuts look back: %s" % [far.size(), n, str(far)])
	check(blind.size() <= put * 0.1, "%d of %d cuts do not see him and his board: %s" % [blind.size(), n, str(blind)])
	check(in_.is_empty(), "the lens is in something after a cut: %s" % str(in_))
	info["put_cuts_same_far_blind_in"] = [put, n, same.size(), far.size(), blind.size(), in_.size()]


func _spots() -> Array:
	if _where.is_empty():
		var w: RefCounted = Where.new()
		await w.open(holder, tree)
		for c: Dictionary in w.cases():
			# (and 304: between a bank and the front of the Undercroft his shin was drawn half a metre into the ground and back)
			if int(c.id) % 12 == 0 or int(c.id) == 304:
				await w.play(c, 6.5)
		_where = w.falls
	return _where
