extends TestCase
## The judge has the taste of somebody who films skateboarding: things before plain ground, long and high before short and low, new
## before old, clean before sketchy, and no standing about.

const DRig := preload("res://tests/director/lib/drig.gd")
const Search := preload("res://tests/director/lib/search.gd")


func _it(kind: String, full: float, on := 0, name := "x", t0 := 0.0, t1 := 0.5) -> Dictionary:
	return {"kind": kind, "full": full, "on": on, "name": name, "t0": t0, "t1": t1}


func _air(secs: float, up: float, down := 0.0, quality := 2) -> Array:
	return [0.0, secs, up, down, quality, 3.0, false, 4.0]


func _grind(secs: float) -> Array:
	return [0.0, secs, secs * 5.0, "50"]


func test_things_before_plain_ground() -> void:
	var flat := DRig.fresh_worth(_it("air", 216), _air(0.56, 0.7), [], 0)
	var gap := DRig.fresh_worth(_it("air", 216, 7), _air(0.56, 0.7), [], 0)
	var grind := DRig.fresh_worth(_it("grind", 250, 7), [], _grind(1.0), 0)
	# (Nov 27: a hop over a drain is a hop, whatever it is booked as; what is on an edge, long, high or far down is looked at)
	check(gap > 1.3 * flat and gap < 2.5 * flat, "a flip over something %.2f, the same on plain ground %.2f" % [gap, flat])
	check(grind > 3.0 * flat and grind > 1.8 * gap, "a grind %.2f" % grind)
	var third := DRig.fresh_worth(_it("air", 216), _air(0.56, 0.7), [], 2)
	check(third < 0.5 * flat, "the third in a row on plain ground %.2f" % third)


func test_long_and_high() -> void:
	var one := DRig.fresh_worth(_it("grind", 300, 7), [], _grind(1.0), 0)
	var three := DRig.fresh_worth(_it("grind", 300, 7), [], _grind(3.0), 0)
	check(three > one + 0.8, "three seconds %.2f, one %.2f" % [three, one])
	var low := DRig.fresh_worth(_it("air", 300, 7), _air(0.7, 0.6), [], 0)
	var high := DRig.fresh_worth(_it("air", 300, 7), _air(1.5, 2.3), [], 0)
	check(high > low + 1.5, "high %.2f, low %.2f" % [high, low])
	var down := DRig.fresh_worth(_it("air", 300, 7), _air(1.1, 0.5, 3.0), [], 0)
	check(down > low + 1.0, "a storey down %.2f" % down)
	var wall := DRig.fresh_worth(_it("wall", 100, 7, "Wallride", 0.0, 0.6), [], [], 0)
	check(wall > 2.0, "a wallride of 0.6 s %.2f" % wall)
	var man := DRig.fresh_worth(_it("manual", 60, 0, "Manual", 0.0, 1.0), [], [], 0)
	check(man > 0.2 and man < one, "a manual %.2f" % man)


## Room to be seen: one flip straight after another on plain ground is worth less than the same with a moment of riding between;
## out of a manual or off a ledge it belongs together.
func test_room() -> void:
	check(DRig.room("air", "air", 0.1) < 0.6, "straight after")
	check(DRig.room("air", "air", 0.6) == 1.0, "after a moment")
	check(DRig.room("air", "grind", 0.0) == 1.0 and DRig.room("air", "manual", 0.0) == 1.0, "out of a grind, out of a manual")
	check(DRig.room("manual", "air", 0.0) == 1.0, "into a manual")


## Somebody who stands on two wheels for three seconds is not doing anything new for half of them.
func test_a_long_manual() -> void:
	var got: Array = []
	for d: float in [1.2, 3.2]:
		var r: Object = DRig.new()
		r.sim = SkaterSim.new()
		var it := _it("manual", 100, 0)
		it.t0 = 0.5
		it.t1 = 0.5 + d
		r._item(it)
		got.append(r.idle_pen)
	check(got[0] == 0.0 and got[1] > 0.8, "%s" % [got])


## A short run for one kind of thing: that is worth more in it.
func test_what_a_route_likes() -> void:
	var got: Array = []
	for likes: Dictionary in [{}, {"manual": 3.0}, {"flat": 2.0}]:
		for it: Dictionary in [_it("manual", 100, 7), _it("air", 250, 0)]:
			var r: Object = DRig.new()
			r.sim = SkaterSim.new()
			r.likes = likes
			r._item(it)
			got.append(snappedf(r.show, 0.01))
	check(got[2] > 2.9 * got[0] and got[3] == got[1], "manuals: %s" % [got])
	check(got[4] == got[0] and got[5] > 1.9 * got[1], "plain ground: %s" % [got])


## ... and for big airs only, and one in which points do not say where to go (a moment to be filmed, Nov 27).
func test_a_moment_likes_big_airs() -> void:
	var got: Array = []
	for likes: Dictionary in [{}, {"big": 2.0}]:
		for secs: float in [1.5, 0.6]:
			var r: Object = DRig.new()
			r.sim = SkaterSim.new()
			r.likes = likes
			r.airs = [_air(secs, 1.8)]
			r._item(_it("air", 300, 7))
			got.append(snappedf(r.show, 0.001))
	check(absf(got[2] - 2.0 * got[0]) < 0.01 and got[3] == got[1], "%s" % [got])
	check(absf(Search.of_score(90000.0, 0.2) - 0.2 * Search.of_score(90000.0)) < 0.001, "points count less")


## The critic of the ten pairs (rounds/02/pairs/verdict.md): "wheels to the wall ... at least 0.7 s, a clear exit"; what only brushes a wall is nothing.
func test_wheels_on_the_wall() -> void:
	var got: Array = []
	for d: float in [0.12, 0.35, 0.7]:
		got.append(snappedf(DRig.fresh_worth(_it("wall", 140, 7, "Wallride", 1.0, 1.0 + d), [], [], 0), 0.01))
	check(got[0] < 0.5, "a brush: %s" % [got])
	check(got[1] > got[0] + 0.8 and got[2] > got[1] + 1.0 and got[2] > 3.0, "0.35 s, 0.7 s: %s" % [got])


## ... "Air that reads as big": from 1.3 s on (and far, for a gap).
func test_airs_from_1_3_seconds_on() -> void:
	var it := _it("air", 300, 7)
	var got: Array = []
	for secs: float in [1.1, 1.2, 1.35, 1.5]:
		got.append(snappedf(DRig.fresh_worth(it, _air(secs, 1.8), [], 0), 0.01))
	check(got[1] - got[0] < 0.7 and got[2] - got[1] > 1.4, "1.1, 1.2, 1.35, 1.5 s: %s" % [got])
	var far := _air(1.1, 0.6)
	far[7] = 9.0
	check(DRig.fresh_worth(it, far, [], 0) > DRig.fresh_worth(it, _air(1.1, 0.6), [], 0) + 1.0, "nine metres are more than four")


## What other runs have is worth less in this one.
func test_unlike_the_others() -> void:
	var got: Array = []
	for less: Dictionary in [{}, {7: 0.5}]:
		var r: Object = DRig.new()
		r.sim = SkaterSim.new()
		r.less = less
		r._item(_it("grind", 300, 7))
		got.append(r.show)
	check(got[1] < 0.6 * got[0] and got[1] > 0.3 * got[0], "%s" % [got])


## A hand on the board, high up, is what the air is looked at for.
func test_a_hand_on_the_board() -> void:
	var a := _it("air", 400, 7)
	a.name = "Backside 540"
	var b := _it("air", 400, 7)
	b.name = "Backside 540 Method"
	check(DRig.fresh_worth(b, _air(1.5, 2.2), [], 0) > DRig.fresh_worth(a, _air(1.5, 2.2), [], 0) + 0.5, "with a grab")
	check(DRig.fresh_worth(b, _air(0.6, 0.4), [], 0) == DRig.fresh_worth(a, _air(0.6, 0.4), [], 0), "a little hop is a little hop")


## An open line grows faster than a new one: what is in hand is worth more than what is banked, the more the longer the run still is.
func test_in_hand() -> void:
	check(Search.open_worth(120.0, 120.0) == 1.0, "at the end it is what it is")
	check(Search.open_worth(80.0, 120.0) > 1.2 and Search.open_worth(80.0, 120.0) < 1.6, "with a third to go: %.2f" % Search.open_worth(80.0, 120.0))
	check(Search.open_worth(40.0, 120.0) > 1.8 and Search.open_worth(40.0, 120.0) < 3.0, "with two thirds to go: %.2f" % Search.open_worth(40.0, 120.0))
	check(Search.open_worth(2.0, 120.0) <= 3.0, "at the beginning nothing is known")


func test_really_big() -> void:
	var sill := DRig.fresh_worth(_it("air", 400, 7), _air(1.8, 3.4), [], 0)
	var wall := DRig.fresh_worth(_it("air", 400, 7), _air(1.1, 1.2), [], 0)
	check(sill > wall + 6.0, "1.8 s and 3.4 m %.2f, 1.1 s and 1.2 m %.2f" % [sill, wall])
	var high := DRig.fresh_worth(_it("air", 400, 7), _air(1.76, 3.3), [], 0)
	var usual := DRig.fresh_worth(_it("air", 400, 7), _air(1.32, 1.7), [], 0)
	check(high > usual + 5.0, "1.76 s and 3.3 m %.2f, 1.32 s and 1.7 m %.2f" % [high, usual])


## To touch a thing is not to grind it: nobody sees what it was.
func test_a_touch() -> void:
	var touch := DRig.fresh_worth(_it("grind", 500, 7, "Kickflip to Boardslide"), [], _grind(0.15), 0)
	var grind := DRig.fresh_worth(_it("grind", 500, 7, "Kickflip to Boardslide"), [], _grind(0.9), 0)
	check(touch < 0.6 * grind, "0.15 s %.2f, 0.9 s %.2f" % [touch, grind])


func test_waiting_costs_more_the_longer_it_is() -> void:
	check(DRig.idle(0.8) == 0.0, "nobody minds 0.8 s")
	# (main, Nov 26 22:40: a push, a carve now and then are right, so that it breathes; no more than two waits over 2 s)
	check(DRig.idle(1.8) < 1.0, "room to breathe: 1.8 s %.2f" % DRig.idle(1.8))
	check(DRig.idle(2.6) > 4.0, "2.6 s cost something: %.2f" % DRig.idle(2.6))
	# (Nov 27: whoever has something to do every 1.1 s has no time for a push, and runs of that kind went 5 m/s)
	check(DRig.idle(1.5) == 0.0, "nor a second and a half, with a push in it")
	var a := DRig.idle(1.8)
	var b := DRig.idle(2.2)
	var c := DRig.idle(3.0)
	check(a > 0.0 and b > 2.0 * a and c > 3.0 * b, "1.8 s %.2f, 2.2 s %.2f, 3 s %.2f" % [a, b, c])
	# (main, Nov 27 10:50: no more than 2.5 s without a trick)
	check(DRig.idle(3.5) > 15.0 and DRig.idle(3.5) - DRig.idle(2.5) > 2.0 * DRig.idle(2.5), "2.5 s %.2f, 3.5 s %.2f" % [DRig.idle(2.5), DRig.idle(3.5)])
	# (the ten pairs of Nov 27: "five seconds of plain riding before the first air"; main: none over 2 s)
	check(DRig.idle(2.4) > 3.4, "2.4 s %.2f" % DRig.idle(2.4))


## A run may have a small line in it, low and slow, for some seconds of it (route: slow).
func test_slow_for_some_seconds() -> void:
	var r: Object = DRig.new()
	check(absf(r.walk_at(3.0) - 1.0) < 0.001, "nothing said: as it is")
	r.walk = 0.5
	r.slow_span = [2.0, 9.0]
	check(r.walk_at(1.0) == 0.5 and r.walk_at(9.5) == 0.5, "before and after: the run's")
	check(r.walk_at(2.5) < 0.06, "in it hardly anything: %.2f" % r.walk_at(2.5))
	check(Search.pace_of({"v": 7.0, "slow": [2.0, 9.0]}, 4.0) < 4.7 and Search.pace_of({"v": 7.0, "slow": [2.0, 9.0]}, 12.0) == 7.0 and Search.pace_of({}, 4.0) > 20.0, "nor is he to go faster there")


## Slowly is not how it is done.
func test_speed() -> void:
	check(DRig.slow(7.0) == 0.0 and DRig.slow(6.0) == 0.0, "nobody minds 6 m/s")
	check(DRig.slow(5.0) > 0.0 and DRig.slow(4.0) > 2.0 * DRig.slow(5.0) and DRig.slow(2.5) > 1.8 * DRig.slow(4.0), "5 m/s %.1f, 4 m/s %.1f, 2.5 m/s %.1f a second" % [DRig.slow(5.0), DRig.slow(4.0), DRig.slow(2.5)])
	check(DRig.slow(2.5) >= 3.0, "a walking pace is not skateboarding: %.1f" % DRig.slow(2.5))


## People like to see both stances: whoever has done more than half of it in switch gets less for more of that.
func test_both_stances() -> void:
	var got: Array = []
	for names: Array in [["Switch Kickflip", "Switch Heelflip", "Switch Hardflip"], ["Switch Kickflip", "Heelflip", "Hardflip"], ["Kickflip", "Heelflip", "Hardflip"]]:
		var r: Object = DRig.new()
		r.sim = SkaterSim.new()
		for n: String in names:
			r._item(_it("air", 250, 7 + r.names.size(), n))
		got.append(r.show)
	# (in parts of it, not 0.2: three of one kind in a row are worth 0.72 of what they were)
	check(got[0] < 0.95 * got[1] and absf(got[1] - got[2]) < 0.3, "%s" % [got])


func test_names_without_their_stance() -> void:
	check(DRig.plain("Switch Frontside 50-50") == "50-50", DRig.plain("Switch Frontside 50-50"))
	check(DRig.plain("Fakie Backside 180") == "180", DRig.plain("Fakie Backside 180"))
	# (Nov 28: to fakie on purpose is said, "and the same trick for all that"; a rock to fakie and a wallride to fakie are tricks of their own)
	check(DRig.plain("Switch Melon to Fakie") == "Melon" and DRig.plain("Air to Fakie") == "Air", DRig.plain("Switch Melon to Fakie"))
	check(DRig.plain("Rock to Fakie") == "Rock to Fakie" and DRig.plain("Wallride to Fakie") == "Wallride to Fakie", DRig.plain("Rock to Fakie"))


## The end: something in hand when the horn goes is better than nothing, and something big better than something small.
func test_the_end() -> void:
	var r: Object = DRig.new()
	r.score = LineScore.new()
	r.seconds = 120.0
	r.score.horn_t = 0.0
	check(Search.ending(r) == 0.0, "nothing in hand")
	r.score.horn_t = 1.5
	r.landed = [_it("manual", 40, 0, "Manual", 119.5, 120.3)]
	var small: float = Search.ending(r)
	r.landed = [_it("grind", 500, 7, "Kickflip to 50-50", 118.0, 122.0)]
	r.grinds = [_grind(4.0)]
	var big: float = Search.ending(r)
	check(small > 0.0 and big > small + 2.0, "a manual %.1f, a grind of 4 s %.1f" % [small, big])
	r.landed = [_it("grind", 500, 7, "Kickflip to 50-50", 100.0, 104.0)]
	check(Search.ending(r) < small + 0.01, "one that was over long before is none")
	# ... and so does one that was over two or three seconds before the horn: rolled away, nothing after it, the line still open
	r.score.horn_t = 0.0
	r.landed = [_it("air", 600, 7, "Frontside 720", 115.5, 117.4)]
	r.airs = [_air(1.86, 3.6)]
	var rolled: float = Search.ending(r)
	check(rolled > 8.0 + DRig.idle(2.6), "a big one rolled away from: %.1f" % rolled)
	r.landed = [_it("air", 600, 7, "Frontside 720", 110.0, 112.0)]
	check(Search.ending(r) <= 0.01, "not eight seconds of nothing")
	r.landed = [_it("air", 600, 7, "Frontside 720", 115.5, 117.4), _it("manual", 40, 0, "Manual", 117.6, 118.4)]
	check(Search.ending(r) < rolled - 6.0, "a small thing after it spoils it: %.1f" % Search.ending(r))


## (what the judge of round 1 disliked: "the same manual"; and v1 had 17 manuals and 17 flips on plain ground)
func test_too_many_manuals() -> void:
	var r: Object = DRig.new()
	r.sim = SkaterSim.new()
	var got: Array = []
	for k in 14:
		# (each into something else, so that nothing but their number counts)
		var b: float = r.show
		var m := _it("manual", 60, 0, ["Manual", "Nose Manual"][k % 2], k * 4.0, k * 4.0 + 0.8)
		r._item(m)
		got.append(snappedf(r.show - b, 0.01))
		r._item(_it("grind", 200, 100 + k, "Grind %d" % k, k * 4.0 + 1.0, k * 4.0 + 2.0))
	check(got[0] > 0.2, "the first is something: %s" % [got])
	check(got[7] <= 0.0 and got[12] < -0.3, "the eighth nothing any more, the thirteenth less: %s" % [got])


## Little hops, wherever they are, are something for a while only (the runs of Nov 26 had 44 to 52 of them and 8 to 13 grinds); one that
## comes straight out of a grind belongs to it.
func test_enough_of_little_hops() -> void:
	var r: Object = DRig.new()
	r.sim = SkaterSim.new()
	# (0.7 m: from Nov 28 on a pop of 0.5 m is worth a fifth less by itself)
	r.airs = [_air(0.6, 0.7)]
	var got: Array = []
	for k in 24:
		var b: float = r.show
		r._item(_it("air", 280, 300 + k, "Hop %d" % k, k * 4.0, k * 4.0 + 0.6))
		got.append(snappedf(r.show - b, 0.01))
		r._item(_it("grind", 200, 100 + k, "Grind %d" % k, k * 4.0 + 1.5, k * 4.0 + 2.5))
	check(got[0] > 0.8 and got[10] > 0.5, "the first ones are something: %s" % [got])
	check(got[17] <= 0.05 and got[22] < -0.2, "the eighteenth is nothing, and then less")
	# high ones are not hops
	r.airs = [_air(1.4, 2.2)]
	var b: float = r.show
	r._item(_it("air", 400, 900, "Backside 360", 100.0, 101.4))
	check(r.show - b > 3.0, "a real one after all of them: %.2f" % (r.show - b))
	# out of a grind
	var q: Object = DRig.new()
	q.sim = SkaterSim.new()
	q.airs = [_air(0.6, 0.5)]
	for k in 12:
		q._item(_it("grind", 200, 100 + k, "Grind %d" % k, k * 4.0 + 0.5, k * 4.0 + 1.5))
		q._item(_it("air", 280, 100 + k, "Out %d" % k, k * 4.0 + 1.5, k * 4.0 + 2.1))
	check(q.hops < 8.0, "twelve flips out of grinds are not twelve hops: %.1f" % q.hops)
	# on plain ground it is one and a half
	var p: Object = DRig.new()
	p.sim = SkaterSim.new()
	p.airs = [_air(0.6, 0.5)]
	for k in 4:
		p._item(_it("air", 280, 0, "Flip %d" % k, k * 4.0, k * 4.0 + 0.6))
	check(p.hops == 6.0, "four flips on plain ground: %.1f" % p.hops)


func test_too_much_plain_ground() -> void:
	var r: Object = DRig.new()
	r.sim = SkaterSim.new()
	var got: Array = []
	for k in 16:
		var b: float = r.show
		r._item(_it("air", 250, 0, "Flip %d" % k, k * 4.0, k * 4.0 + 0.6))
		got.append(snappedf(r.show - b, 0.01))
		r._item(_it("grind", 200, 100 + k, "Grind %d" % k, k * 4.0 + 1.0, k * 4.0 + 2.0))
	check(got[0] > 0.4, "the first is something: %s" % [got])
	check(got[9] <= 0.05 and got[14] < -0.2, "the tenth nothing any more: %s" % [got])


## Round in a circle to come back to something is what people do who do not know a way on.
func test_turning_round() -> void:
	var cost: Array = []
	for rate: float in [0.0, 0.5, 1.5, 3.0]:
		var r: Object = DRig.new()
		var got := 0.0
		# (a second of turning, and what is thought of it in the second after it)
		for k in 240:
			got += r.turned(rate / 120.0 if k < 120 else 0.0)
		cost.append(snappedf(got, 0.01))
	check(cost[0] == 0.0 and cost[1] < 0.05, "a carve costs nothing: %s" % [cost])
	check(cost[2] < 0.5 and cost[3] > 1.0, "a turn round in a second does: %s" % [cost])


## (until Nov 27 five seconds of one grind were more than twice one. The judges of round 2's pairs, all three, about 5.8 s round a ledge:
## "one pose at one speed", "cut it to about two seconds", "stays in one grind"; so a second more is worth something up to 2.4 s only.)
func test_a_long_grind_is_what_is_watched() -> void:
	var one := DRig.fresh_worth(_it("grind", 250, 7), [], _grind(1.0), 0)
	var two := DRig.fresh_worth(_it("grind", 300, 7), [], _grind(2.4), 0)
	check(two > 1.5 * one, "two seconds and a half %.2f, one %.2f" % [two, one])
	# (Nov 27, the LOCK step's first runs: 8 grinds of 64 tricks, none of 1.1 s, and flips off banks for 400 to 700 points)
	var bank := DRig.fresh_worth(_it("air", 500, 7), _air(0.9, 0.9), [], 0)
	check(two > bank + 1.0, "two seconds and a half on an edge %.2f, a flip off a bank %.2f" % [two, bank])


func test_one_pose_for_five_seconds_is_too_long() -> void:
	var two := DRig.fresh_worth(_it("grind", 300, 7), [], [0.0, 2.4, 14.0, "50", 0.0, 30.0, 2.4], 0)
	var five := DRig.fresh_worth(_it("grind", 380, 7), [], [0.0, 5.0, 28.0, "50", 0.0, 30.0, 5.0], 0)
	check(five < two - 1.0, "five seconds in one pose %.2f, two and a half %.2f" % [five, two])
	# with a kink in it it is another thing
	var kink := DRig.fresh_worth(_it("grind", 380, 7), [], [0.0, 5.0, 28.0, "50", 0.0, 30.0, 2.5], 0)
	check(kink > two, "... with a kink half way %.2f" % kink)


## The taste for ten seconds that are looked at (pairs of m50: held shapes, standing like a post, light pops); and how it is put back.
func test_the_taste_for_moments() -> void:
	var keep := {"HELD_TO": DRig.HELD_TO, "FLIPPED": DRig.FLIPPED, "POP": DRig.POP, "IDLE_FROM": DRig.IDLE_FROM, "FREE_IDLE": DRig.FREE_IDLE, "MANUAL_PART": DRig.MANUAL_PART, "STANDS": DRig.STANDS}
	var held := _it("air", 500, 7, "Indy")
	var flip := _it("air", 500, 7, "Heelflip Indy")
	var long := _air(1.6, 2.4)
	long.append(1.2)
	var short := _air(1.6, 2.4)
	short.append(0.7)
	var pop_hi := _air(0.7, 0.95)
	var pop_lo := _air(0.7, 0.45)
	var same := [DRig.fresh_worth(flip, long, [], 0) - DRig.fresh_worth(held, long, [], 0), DRig.idle(1.9), DRig.fresh_worth(_it("air", 300, 7), pop_hi, [], 0) / DRig.fresh_worth(_it("air", 300, 7), pop_lo, [], 0), DRig.fresh_worth(held, long, [], 0) - DRig.fresh_worth(held, short, [], 0)]
	DRig.taste_moments()
	var other := [DRig.fresh_worth(flip, long, [], 0) - DRig.fresh_worth(held, long, [], 0), DRig.idle(1.9), DRig.fresh_worth(_it("air", 300, 7), pop_hi, [], 0) / DRig.fresh_worth(_it("air", 300, 7), pop_lo, [], 0), DRig.fresh_worth(held, long, [], 0) - DRig.fresh_worth(held, short, [], 0)]
	DRig.HELD_TO = keep.HELD_TO
	DRig.FLIPPED = keep.FLIPPED
	DRig.POP = keep.POP
	DRig.IDLE_FROM = keep.IDLE_FROM
	DRig.FREE_IDLE = keep.FREE_IDLE
	DRig.MANUAL_PART = keep.MANUAL_PART
	DRig.STANDS = keep.STANDS
	check(absf(same[0]) < 0.001 and other[0] > 1.0, "a flip in it counts %.2f (%.2f before)" % [other[0], same[0]])
	check(other[1] > same[1] + 1.0, "1.9 s without anything cost %.2f (%.2f before)" % [other[1], same[1]])
	check(other[2] > same[2] + 0.3, "a high pop against a low one: %.2f times (%.2f before)" % [other[2], same[2]])
	check(other[3] < 0.3 * same[3] + 0.001, "a hand held 1.2 s is not worth more than one of 0.7: %.2f (%.2f before)" % [other[3], same[3]])


## Who crawls along an edge is no picture (the search of Nov 28, 16:40: 3.7 s on the River Parapet, 7 m; a grind of 3.5 s over 16 m is one).
func test_a_crawl_on_an_edge_costs() -> void:
	var crawl := DRig.fresh_worth(_it("grind", 400, 7), [], [0.0, 3.65, 7.0, "smith", 0.0, 9.0, 3.0], 0)
	var short := DRig.fresh_worth(_it("grind", 300, 7), [], [0.0, 1.0, 5.0, "smith", 0.0, 9.0, 1.0], 0)
	var long := DRig.fresh_worth(_it("grind", 400, 7), [], [0.0, 3.0, 14.0, "50", 0.0, 16.0, 3.0], 0)
	check(crawl < short - 1.0, "3.7 s over 7 m %.2f, 1.0 s over 5 m %.2f" % [crawl, short])
	check(long > short + 1.0, "3 s over 14 m %.2f" % long)
	# (the slow line at the beginning: 1.4 s at 3.3 m/s costs nothing)
	var small: Array = [0.0, 1.4, 4.6, "50", 0.0, 5.0, 1.4]
	var keep := DRig.CRAWL
	var now := DRig.fresh_worth(_it("grind", 250, 7), [], small, 0)
	DRig.CRAWL = 0.0
	check(absf(now - DRig.fresh_worth(_it("grind", 250, 7), [], small, 0)) < 0.001, "the small line")
	DRig.CRAWL = keep


## An edge is taken from where it begins (t07: "the rail, which the line builds to, is half a second at its very end").
func test_a_rail_from_its_beginning() -> void:
	var all := DRig.fresh_worth(_it("grind", 250, 7), [], [0.0, 1.2, 7.0, "50", 0.4, 7.6, 1.2], 0)
	var end := DRig.fresh_worth(_it("grind", 250, 7), [], [0.0, 0.5, 2.8, "50", 4.8, 7.6, 0.5], 0)
	check(all > 1.6 * end, "all of it %.2f, its end %.2f" % [all, end])
	var long := DRig.fresh_worth(_it("grind", 250, 7), [], [0.0, 2.2, 12.0, "50", 15.0, 40.0, 2.2], 0)
	var short := DRig.fresh_worth(_it("grind", 250, 7), [], [0.0, 2.2, 12.0, "50", 0.0, 12.0, 2.2], 0)
	check(absf(long - short) < 0.02, "twelve metres of forty are as good as twelve of twelve: %.2f %.2f" % [long, short])


## A grab is looked at as long as the hand is there (t01: "in hand for about 0.4 s", "hold it for the whole arc").
func test_a_grab_that_is_held() -> void:
	var it := _it("air", 400, 7, "Frontside 360 Indy")
	var got: Array = []
	for held: float in [0.0, 0.4, 1.0]:
		var a := _air(1.5, 2.2)
		a.append(held)
		got.append(snappedf(DRig.fresh_worth(it, a, [], 0), 0.01))
	check(got[1] > got[0] + 0.3 and got[2] > got[1] + 0.8, "not held, 0.4 s, 1.0 s: %s" % [got])
	var small := _air(0.7, 0.5)
	small.append(0.4)
	check(DRig.fresh_worth(it, small, [], 0) < got[0] - 1.5, "a little hop is a little hop")


## Big airs straight into each other are what a pool is for.
func test_airs_one_after_another() -> void:
	var got: Array = []
	for gap: float in [1.0, 4.0]:
		var r: Object = DRig.new()
		r.sim = SkaterSim.new()
		for k in 2:
			var t0 := 10.0 + k * (1.4 + gap)
			r.airs = [_air(1.4, 2.0)]
			r._item(_it("air", 350, 7 + k, "Air %d" % k, t0, t0 + 1.4))
		got.append(snappedf(r.show, 0.01))
	check(got[0] > got[1] + 1.0, "a second after the other, four seconds after: %s" % [got])


## Blind pairs of Nov 28 (rounds/02/pairs_3): "three similar airs, each about one slow 180 with a small grab over almost two seconds", "one sitting shape". Turns of 540 and more, and
## each wall another thing.
func test_each_air_another_one_and_turned() -> void:
	var slow := DRig.fresh_worth(_it("air", 600, 7, "Frontside 180 Melon"), _air(1.7, 3.0), [], 0)
	var fast := DRig.fresh_worth(_it("air", 600, 7, "Frontside 720 Melon"), _air(1.7, 3.0), [], 0)
	check(fast > slow + 2.0, "a 720 %.2f, a 180 %.2f" % [fast, slow])
	check(absf(DRig.fresh_worth(_it("air", 300, 7, "360 Flip"), _air(0.7, 0.7), [], 0) - DRig.fresh_worth(_it("air", 300, 7, "Kickflip"), _air(0.7, 0.7), [], 0)) < 0.01, "a 360 flip is no turn")
	var got: Array = []
	for names: Array in [["Frontside 540 Indy", "Switch Backside 540 Indy"], ["Frontside 540 Indy", "Switch Backside 360 Method"]]:
		var r: Object = DRig.new()
		r.sim = SkaterSim.new()
		for k in 2:
			r.airs = [_air(1.6, 2.6)]
			var b: float = r.show
			r._item(_it("air", 600, 7 + k, names[k], 10.0 + k * 6.0, 11.6 + k * 6.0))
			if k == 1:
				got.append(snappedf(r.show - b, 0.01))
	check(got[1] > 1.05 * got[0], "the same turn and grab again %s, others %s" % got)


## ... "flips over something, not on flat; higher pops; a jump up on to or down from things; less upright manual", and nobody rolls off a step in a manual without a pop.
func test_what_the_street_wants() -> void:
	var low := DRig.fresh_worth(_it("air", 250, 7, "Kickflip"), _air(0.55, 0.45), [], 0)
	var high := DRig.fresh_worth(_it("air", 250, 7, "Kickflip"), _air(0.75, 0.95), [], 0)
	check(high > 1.25 * low, "a pop of 0.95 m %.2f, of 0.45 m %.2f" % [high, low])
	var up := DRig.fresh_worth(_it("air", 250, 7, "Kickflip"), _air(0.55, 0.6, -0.45), [], 0)
	check(up > DRig.fresh_worth(_it("air", 250, 7, "Kickflip"), _air(0.55, 0.6), [], 0) + 0.5, "up on to something")
	var flat := DRig.fresh_worth(_it("air", 250, 0, "Kickflip"), _air(0.6, 0.6), [], 0)
	check(flat < 0.4 * high, "on flat ground %.2f" % flat)
	var r: Object = DRig.new()
	r.sim = SkaterSim.new()
	var before: float = r.show
	r.rolled_off(1)
	check(r.show < before - 0.8, "off a step in a manual")
	before = r.show
	r.rolled_off(0)
	check(r.show == before, "off a step with the wheels down")


## ... three or four of them, not six (Nov 28, 00:48: a run stayed in Pit One for six airs and 16 s; one visit to it was never old).
func test_not_for_ever_in_one_pool() -> void:
	var r: Object = DRig.new()
	r.sim = SkaterSim.new()
	var got: Array = []
	for k in 6:
		var t0 := 10.0 + k * 3.0
		r.airs = [_air(1.5, 2.4)]
		var b: float = r.show
		r._item(_it("air", 500, 7, "Air %d" % k, t0, t0 + 1.5))
		got.append(snappedf(r.show - b, 0.01))
	check(got[2] > 0.9 * got[1] and got[4] < 0.7 * got[1] and got[5] < 0.5 * got[1], "six airs in one pool: %s" % [got])


## In every ten seconds something of each: air, flip, edge, manual, wall.
func test_all_kinds_inside_ten_seconds() -> void:
	var got: Array = []
	for same: bool in [true, false]:
		var r: Object = DRig.new()
		r.sim = SkaterSim.new()
		r.last_t1 = 20.0
		for k in 4:
			var t0 := 20.5 + k * 2.2
			if same or k == 3:
				r.grinds = [_grind(1.5)]
				r._item(_it("grind", 250, 100 + k, "Grind %d" % k, t0, t0 + 1.5))
			else:
				match k:
					0:
						r.airs = [_air(1.3, 1.6)]
						r._item(_it("air", 300, 100 + k, "Backside 360", t0, t0 + 1.3))
					1:
						r._item(_it("manual", 60, 0, "Manual", t0, t0 + 1.0))
					2:
						r._item(_it("wall", 100, 100 + k, "Wallride", t0, t0 + 0.6))
		# (what the last one, a grind in both, was worth)
		var b: float = r.show
		r._item(_it("grind", 250, 300, "Another", 30.0, 31.5))
		got.append(snappedf(r.show - b, 0.01))
	check(got[1] > 1.25 * got[0], "a grind after four grinds, and after four kinds of things: %s" % [got])


## A little ollie, a turn on the ground: that is still waiting.
func test_a_little_nothing_is_a_wait() -> void:
	var got: Array = []
	for it: Dictionary in [_it("revert", 20, 0, "Revert", 2.0, 2.4), _it("air", 40, 0, "Ollie", 2.0, 2.5), _it("air", 260, 0, "Kickflip", 2.0, 2.5)]:
		var r: Object = DRig.new()
		r.sim = SkaterSim.new()
		r.airs = [_air(0.5, 0.5)]
		r._item(_it("grind", 200, 7, "A", 0.2, 0.6))
		r._item(it)
		got.append(r.last_t1)
	check(got[0] == 0.6 and got[1] == 0.6 and got[2] == 2.5, "%s" % [got])


## Creeping along an edge is not a long grind (Nov 27: 3.2 s for 4 m, 5.4 s for 9 m were what the search found for it).
## (2.4 s instead of 5: what is longer is one pose now)
func test_a_grind_goes_somewhere() -> void:
	var fast := DRig.fresh_worth(_it("grind", 350, 7), [], [0.0, 2.4, 13.0, "50"], 0)
	var slow := DRig.fresh_worth(_it("grind", 350, 7), [], [0.0, 2.4, 2.6, "50"], 0)
	var short := DRig.fresh_worth(_it("grind", 350, 7), [], [0.0, 0.8, 4.0, "50"], 0)
	check(slow < short + 0.1 and fast > slow + 1.3, "13 m in 2.4 s %.2f, 2.6 m in 2.4 s %.2f, 4 m in 0.8 s %.2f" % [fast, slow, short])
	# and it costs what rolling slowly costs
	var r: Object = DRig.new()
	check(r.slow(1.8) > 2.0 and r.slow(6.0) == 0.0, "as rolling does")


## A part builds up: the same thing late in it is worth more than early.
func test_build_up() -> void:
	var got: Array = []
	for t: float in [5.0, 60.0, 112.0]:
		var r: Object = DRig.new()
		r.sim = SkaterSim.new()
		r.seconds = 120.0
		r.last_t1 = t - 0.5
		r._item(_it("grind", 300, 7, "Kickflip to 50-50", t, t + 1.0))
		got.append(snappedf(r.show, 0.01))
	check(got[1] > got[0] * 1.08 and got[2] > got[1] * 1.08, "%s" % [got])
