extends TestCase
## Ninety falls, and what real ones are like. Written before the fall it judges was changed. The numbers come from physics (a body
## in cloth slides v^2 / (2 * 0.55 * g): 1.8 m in 0.7 s in a fall filmed at thirty pictures a second), from falls of skaters measured
## picture by picture (research/track/measures_real.md: slip to hand 0.08-0.32 s, hand to hip 0.21 s, hip down to sitting 0.20 s, end of
## the slide to pushing himself up 0.25 s, sitting to both feet 0.60-0.92 s, both feet to upright 0.64-1.44 s) and from what the pair
## critic saw ("ours stops dead, no slide, one arm up like a flag", "he sits up as if pulled by a string", "the crash is late").
## The falls are staged in tests/t26_lab.gd; tests/t26_dump.gd prints them, tests/t26_film.gd makes contact sheets of them.

const Lab := preload("res://tests/t26_lab.gd")
const PIC := 1.0 / 60.0
const MU := 0.55

static var _rows: Array = []
static var _offs: Array = []
static var _balls := 0


func _all() -> Array:
	if _rows.is_empty():
		var lab: Dictionary = await Lab.open(holder)
		for c: Dictionary in Lab.cases():
			var rec: Dictionary = await Lab.stage(lab, c, tree)
			var m: Dictionary = Lab.measure(rec, lab.session.sim.wq)
			# (who steps off has not fallen: he is asked other things)
			(_offs if bool(m.get("walked", false)) else _rows).append(m)
		_balls = lab.session.sim.wq._spheres.size()
	return _rows


func _steps_off() -> Array:
	await _all()
	return _offs


func _named(rows: Array, words: Array) -> Array:
	return rows.filter(func(m: Dictionary) -> bool:
		for w: String in words:
			if String(m.name).begins_with(w):
				return true
		return false)


static func _med(a: Array) -> float:
	if a.is_empty():
		return -1.0
	var b := a.duplicate()
	b.sort()
	return b[b.size() / 2]


static func _share(a: Array, ok: Callable) -> float:
	return float(a.filter(ok).size()) / maxf(1.0, a.size())


## WorldQuery keeps a ball for every radius it was ever asked about: a fall that asks about another one every time (2300 of them in each)
## has the engine out of places for shapes after a hundred falls.
func test_it_asks_about_few_balls() -> void:
	var rows := await _all()
	info["balls"] = _balls
	check(_balls < 150, "%d balls kept after %d falls" % [_balls, rows.size()])


## All of them fall, and there are enough of them.
func test_there_are_falls() -> void:
	var rows := await _all()
	check(rows.size() >= 60, "only %d falls" % rows.size())
	for m: Dictionary in rows:
		check(m.fell, "%s did not fall" % m.name)
		if m.fell:
			check(m.rested or m.kind == "transition", "%s: never comes to rest" % m.name)


## 1. The body goes on with the speed it had: metres from six and more, on the flat.
func test_he_goes_on_with_the_speed_he_had() -> void:
	var rows := await _all()
	var got := []
	var table := {}
	for m: Dictionary in rows:
		if not (m.kind in ["flat", "flip"]) or m.v0 < 5.5:
			continue
		var want: float = m.v0 * m.v0 / (2.0 * MU * 9.81)
		var k: float = m.dist / want
		got.append(k)
		table[m.name] = [snappedf(m.dist, 0.01), snappedf(want, 0.01)]
		between(k, 0.70, 1.30, "%s: %.2f m from %.1f m/s, of %.2f" % [m.name, m.dist, m.v0, want])
	between(_med(got), 0.85, 1.15, "in the middle")
	info["went_of"] = table


## ... further where the ground is smooth, less far in grass.
func test_the_ground_counts() -> void:
	var rows := await _all()
	var d := {}
	for g: String in ["smooth", "wood", "brick", "grass"]:
		# (the mean of four falls: one that rolls goes as far on anything)
		var some := _named(rows, [g + " 7"])
		check(some.size() >= 4, "only %d falls on %s" % [some.size(), g])
		var sum := 0.0
		for m: Dictionary in some:
			sum += m.dist
		d[g] = snappedf(sum / maxf(1.0, some.size()), 0.01)
	check(d["smooth"] > d["brick"] * 1.12, "no further on smooth ground (%.2f) than on brick (%.2f)" % [d["smooth"], d["brick"]])
	check(d["grass"] < d["smooth"] * 0.85, "as far in grass (%.2f) as on smooth ground (%.2f)" % [d["grass"], d["smooth"]])
	info["metres"] = d


## ... and down a bank or stairs to the bottom; hung up, over the thing.
func test_down_to_the_bottom_and_over_the_thing() -> void:
	var rows := await _all()
	for m: Dictionary in _named(rows, ["down bank", "down steep", "stairs 5", "stairs 7", "stairs landed"]):
		check(m.end_y < 0.55, "%s: stays up there, hips at %.2f m" % [m.name, m.end_y])
	for m: Dictionary in _named(rows, ["ledge", "narrow ledge", "kerb", "pad", "bar"]):
		if m.v0 > 5.0:
			var want: float = m.v0 * m.v0 / (2.0 * MU * 9.81)
			check(m.along > 0.45 * want, "%s: %.2f m past where he hung up, of %.2f" % [m.name, m.along, want])


## 2. Feet stopped and the rest not: legs over head.
func test_legs_over_head() -> void:
	var rows := await _all()
	var fast := rows.filter(func(m: Dictionary) -> bool: return (m.kind == "hung" or String(m.why) == "Went over the nose") and m.kind != "down" and m.v0 > 6.6)
	check(fast.size() >= 8, "only %d such falls" % fast.size())
	var spun := fast.map(func(m: Dictionary) -> float: return m.spun)
	between(_med(spun), 250.0, 900.0, "turned in all, in the middle")
	var over := _share(fast, func(m: Dictionary) -> bool: return m.over > 0.10)
	check(over >= 0.6, "both feet over the crown of the head in %.0f %% of them" % (over * 100.0))
	var all := rows.filter(func(m: Dictionary) -> bool: return m.v0 > 6.6)
	var tall := _share(all, func(m: Dictionary) -> bool: return m.foot_up > 0.35)
	check(tall >= 0.5, "a foot 0.35 m over the hips in only %.0f %% of the fast falls" % (tall * 100.0))
	info["spun_over"] = [snappedf(_med(spun), 1.0), snappedf(over, 0.01), snappedf(tall, 0.01)]


## ... no bone is made of wood: he turns in every fast fall.
func test_no_plank() -> void:
	var rows := await _all()
	for m: Dictionary in rows:
		if m.v0 > 6.6 and not (m.kind in ["wall"]):
			check(m.spun > 110.0, "%s: slides like a plank, turned %.0f degrees in all" % [m.name, m.spun])


## ... hands and forearms first when there is time, elbows that give, the head kept off the ground.
func test_hands_take_the_first_of_it() -> void:
	var rows := await _all()
	var time := rows.filter(func(m: Dictionary) -> bool: return m.first.has("trunk") and float(m.first.trunk[0]) > 0.25 and m.kind != "wall")
	var lead := time.map(func(m: Dictionary) -> float: return m.get("hand_lead", -1.0))
	between(_med(lead), 0.05, 0.32, "hands before the trunk, in the middle")
	var ok := _share(time, func(m: Dictionary) -> bool: return m.get("hand_lead", -1.0) > 0.02)
	check(ok >= 0.75, "hands first in %.0f %% of %d falls with time for it" % [ok * 100.0, time.size()])
	var reach := _share(time, func(m: Dictionary) -> bool: return m.get("reach", -1.0) > 0.12)
	check(reach >= 0.75, "a hand out for the ground a tenth of a second before the trunk is on it in %.0f %%" % (reach * 100.0))
	var give := _share(time, func(m: Dictionary) -> bool: return m.get("give", -1.0) > 20.0)
	check(give >= 0.6, "an elbow gives by twenty degrees in %.0f %%" % (give * 100.0))
	var soft := _share(rows, func(m: Dictionary) -> bool: return m.head_v < 3.0)
	check(soft >= 0.9, "the head is down at less than 3 m/s in %.0f %%" % (soft * 100.0))
	for m: Dictionary in rows:
		check(m.head_v < 5.5, "%s: the head at %.1f m/s" % [m.name, m.head_v])
	info["lead_first_reach_give_head"] = [snappedf(_med(lead), 0.01), snappedf(ok, 0.01), snappedf(reach, 0.01), snappedf(give, 0.01), snappedf(soft, 0.01)]


## ... and no arm stands up like a flag, lying or sliding.
func test_no_flag() -> void:
	var worst := 0.0
	for m: Dictionary in await _all():
		worst = maxf(worst, maxf(m.flag_air, m.flag_lie))
		# (a hand on his own knee or hip is in the air and no flag: that is what people do with what hurts)
		check(m.flag_air <= 0.10, "%s: an arm in the air for %.2f s while the rest has stopped" % [m.name, m.flag_air])
		check(m.flag_lie <= 0.17, "%s: an arm in the air for %.2f s while he slides" % [m.name, m.flag_lie])
	info["worst"] = worst


## ... he lies low: hands and feet on the ground or near it.
func test_he_lies_as_bodies_lie() -> void:
	for m: Dictionary in await _all():
		if m.kind in ["flat", "flip", "slow", "ground", "drop"] and m.has("hand_high"):
			check(m.hand_high < 0.30, "%s: a hand %.2f m over him" % [m.name, m.hand_high])
			check(m.foot_high < 0.35, "%s: a foot %.2f m over him" % [m.name, m.foot_high])


## ... knees bend the way knees do, nothing snaps straight, nothing twitches, nothing comes apart (as it is drawn: under a blow the
## bodies of the ragdoll give by a little more for a picture or two, which is in `info`).
func test_joints() -> void:
	var rows := await _all()
	for m: Dictionary in rows:
		check(m.knee >= -3.0, "%s: a knee %.0f degrees the wrong way" % [m.name, -m.knee])
		check(m.snap <= 20.0, "%s: %s snaps straight, %.0f degrees in a picture" % [m.name, m.snap_who, m.snap])
		check(m.twitch <= 1.0, "%s: %s twitches %.1f degrees in a picture at rest" % [m.name, m.twitch_who, m.twitch])
		check(m.apart <= 0.02, "%s: a joint drawn %.3f m apart" % [m.name, m.apart])
	var gaps := rows.map(func(m: Dictionary) -> float: return m.gap)
	info["bodies_apart_median_worst"] = [snappedf(_med(gaps), 0.001), snappedf(gaps.max(), 0.001)]


## ... nor does he do the splits (hips let a thigh out to the side 45 degrees; a blow a little more).
func test_no_splits() -> void:
	var rows := await _all()
	var all := []
	for m: Dictionary in rows:
		all.append(m.split)
		check(m.split <= 60.0, "%s: a thigh %.0f degrees out to the side" % [m.name, m.split])
		check(m.split_rest <= 50.0, "%s: lies with a thigh %.0f degrees out to the side" % [m.name, m.split_rest])
	info["thigh_out"] = [snappedf(_med(all), 0.1), snappedf(all.max(), 0.1)]


## ... and nothing rattles at the rate of the ticks, which does not show at sixty pictures a second but does on a faster screen, and spoils
## all the rest (the share of the ticks in which hips or chest turn back what they turned in the one before).
func test_nothing_rattles() -> void:
	var rows := await _all()
	for m: Dictionary in rows:
		check(m.rattle <= 0.12, "%s: hips and chest turn back and forth in %.0f %% of the ticks" % [m.name, m.rattle * 100.0])
	var all := rows.map(func(m: Dictionary) -> float: return m.rattle)
	check(_med(all) <= 0.04, "... in %.1f %% of the ticks at the median" % (_med(all) * 100.0))
	info["rattle_median_worst"] = [snappedf(_med(all), 0.001), snappedf(all.max(), 0.001)]


## ... and when the trunk has come to rest the limbs come down too, soon.
func test_he_settles() -> void:
	var rows := await _all()
	var soon := _share(rows, func(m: Dictionary) -> bool: return m.settle <= 0.6)
	check(soon >= 0.9, "still within 0.6 s of the trunk in only %.0f %%" % (soon * 100.0))
	for m: Dictionary in rows:
		check(m.settle <= 1.0, "%s: a limb still moves %.2f s after the trunk has come to rest" % [m.name, m.settle])


## ... and nothing of him is drawn in the ground or a wall.
func test_nothing_in_the_ground() -> void:
	for m: Dictionary in await _all():
		check(m.deep <= 0.02, "%s: %s %.3f m in something at %.2f s" % [m.name, m.deep_who, m.deep, m.deep_t])
		check(m.deep_rise <= 0.02, "%s: %s %.3f m in something getting up" % [m.name, m.deep_rise_who, m.deep_rise])


## 3. From the last picture on the board to the first off it: nothing jumps, the trunk keeps its speed.
func test_no_jump_at_the_start() -> void:
	for m: Dictionary in await _all():
		check(m.start_p <= 0.03, "%s: %s %.3f m off where it was going" % [m.name, m.start_who, m.start_p])
		# (the board went back by 14 to 25 cm in the first picture of every fall until Nov 28: it began where it had last been drawn; a tick of its way is what nobody sees)
		check(m.start_b <= 0.03 + m.v0 / 120.0 or m.start_b_met, "%s: the board is %.3f m off where it was going" % [m.name, m.start_b])
		# (who is at the wall within three pictures is stopped by it and by nothing else)
		var stopped := false
		for part: String in ["trunk", "shoulder", "head", "hand", "knee"]:
			stopped = stopped or m.kind == "wall" and m.first.has(part) and float(m.first[part][0]) < 0.05
		check(m.start_vt <= 1.3 or stopped, "%s: the trunk's speed jumps by %.1f m/s" % [m.name, m.start_vt])
		# (hung up, into a wall, or down from a height: what stops his feet there is the blow itself)
		if not (m.kind in ["hung", "wall"]) and not String(m.name).contains("landed"):
			check(m.start_v <= 4.5, "%s: %s is braked by %.1f m/s in one picture" % [m.name, m.start_v_who, m.start_v])


## ... and when there is time he tries to save it.
func test_he_tries_to_save_it() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return m.try_time > 0.28)
	check(rows.size() >= 20, "only %d falls with time for it" % rows.size())
	var tried := rows.map(func(m: Dictionary) -> float: return m.tried)
	check(_med(tried) > 0.35, "the hands go %.2f m about the chest, in the middle" % _med(tried))
	info["hands_go"] = snappedf(_med(tried), 0.01)


## A person, not a shop dummy (the player of Nov 26: "sits on an invisible chair, hips and knees at one angle for 48 pictures", "straight as a
## post", "chin and face go into the ground", "turned on to his front one picture later"). In eleven falls that were filmed and tracked
## (tools/falls/real.py) hips and knees are never the same for more than 0.08 s (0.32 s in five get-ups, of one who sits), no trunk turns
## faster than 640 degrees a second, and there is no moment in which nothing of him turns.
func test_he_holds_no_pose_while_he_falls() -> void:
	var rows := await _all()
	var all := []
	for m: Dictionary in rows:
		all.append(m.posed)
		check(m.posed <= 0.32 + PIC + 0.001, "%s: hips and knees as they are for %.2f s while he is still going" % [m.name, m.posed])
	check(_med(all) <= 0.15, "... for %.2f s in the middle" % _med(all))
	info["posed_median_worst"] = [snappedf(_med(all), 0.01), all.max()]


func test_he_is_not_turned_over_in_one_picture() -> void:
	var worst := 0.0
	for m: Dictionary in await _all():
		worst = maxf(worst, m.flip)
		check(m.flip <= 18.0, "%s: the trunk turns %.0f degrees in one picture" % [m.name, m.flip])
	info["worst"] = worst


func test_the_face_is_kept_off_the_ground() -> void:
	var rows := await _all()
	var off := _share(rows, func(m: Dictionary) -> bool: return m.face <= 0.05)
	check(off >= 0.95, "the face is kept off the ground while he goes in only %.0f %%" % (off * 100.0))
	var slides := _share(rows, func(m: Dictionary) -> bool: return m.face <= 0.20)
	check(slides >= 1.0, "he goes on it for more than 0.2 s in %.0f %%" % (100.0 - slides * 100.0))
	var lies := _share(rows, func(m: Dictionary) -> bool: return m.face_rest <= 0.30)
	check(lies >= 1.0, "he lies on it in %.0f %% (40 in a hundred until Nov 27)" % (100.0 - lies * 100.0))
	info["off_slides_lies"] = [off, slides, lies]


func test_lying_there_he_is_alive() -> void:
	var all := []
	for m: Dictionary in await _all():
		all.append(m.dead)
		check(m.dead <= 0.35, "%s: nothing of him moves for %.2f s" % [m.name, m.dead])
	info["median_worst"] = [_med(all), all.max()]


func test_his_hands_are_before_him() -> void:
	var rows := await _all()
	var all := rows.map(func(m: Dictionary) -> float: return m.behind)
	check(_med(all) <= 0.10, "the hands are behind his back %.0f %% of the way down, in the middle" % (_med(all) * 100.0))
	var few := _share(rows, func(m: Dictionary) -> bool: return m.behind <= 0.35)
	check(few >= 0.9, "... for more than a third of it in %.0f %% of the falls" % (100.0 - few * 100.0))
	info["median_worst"] = [snappedf(_med(all), 0.01), snappedf(all.max(), 0.01)]


## 4. The rest: lies there, longer after a harder fall, and gets up at a person's speed.
func test_he_lies_and_gets_up_like_a_person() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return m.fell and m.rise_t >= 0.0)
	check(rows.size() >= 60, "gets up in only %d" % rows.size())
	var soft := []
	var hard := []
	var sits := []
	var up := 0
	for m: Dictionary in rows:
		# (a light fall he gets up out of before he has stopped sliding: two of the falls that were measured sit 0.14 and 0.26 s after the hip is down, with the rest of
		# the slide under them, research/track/measures_real.md; and the critic and the numbers of round 3 ask for it: 5.7 s from the fall until he rolls, the games'
		# 1.6. Until then everybody lay there for 0.30 s at least. Who was hurt does)
		between(m.lie, 0.30 if m.hard > 4.8 else 0.0, 1.60, "%s: lies there (seconds)" % m.name)
		check(m.rise_quick <= 215.0, "%s: the trunk is pulled up at %.0f degrees a second (%s)" % [m.name, m.rise_quick, m.get("quick_at", "")])
		# (who sits already has nothing to sit up from)
		if m.get("sit", -1.0) > 0.0 and m.get("sit0", -1.0) > 0.05:
			sits.append(m.sit)
			check(m.sit >= 0.60, "%s: up in %.2f s" % [m.name, m.sit])
		up += int(m.get("stand", -1.0) > 0.0)
		var k: float = maxf(m.trunk_v, 0.45 * m.v0)
		if k < 2.6:
			soft.append(m.lie)
		elif k > 4.0:
			hard.append(m.lie)
	between(_med(sits), 0.70, 1.15, "sitting up, in the middle")
	check(_med(hard) > _med(soft) + 0.2, "lies %.2f s after a hard one and %.2f s after a soft one" % [_med(hard), _med(soft)])
	check(up >= rows.size() * 0.85, "on his feet before he rolls again in %d of %d" % [up, rows.size()])
	info["sit_soft_hard_up"] = [snappedf(_med(sits), 0.01), snappedf(_med(soft), 0.01), snappedf(_med(hard), 0.01), up, rows.size()]


## Down to the water he does not go in the squat of a landing (the critic of round 2: "falls five metres to the water in the riding squat, calm face,
## no arm moves"): half a second above it he falls: arms and legs go, the board leaves his feet.
func test_falling_to_the_water_he_is_not_calm() -> void:
	var lab: Dictionary = await Lab.open(holder)
	var s: Session = lab.session
	var c := {"id": 900, "name": "river", "kind": "drop", "at": Vector3(280, 4.5, 10), "dir": Vector3(0, 0, -1), "speed": 6.0, "go": func(_s, _i, _m): pass,
		"water": [{"name": "River", "level": 0.6, "min": [-1000.0, -1000.0], "max": [1000.0, 1000.0]}]}
	var rec: Dictionary = await Lab.stage(lab, c, tree, 3.0)
	s.sim.water = []
	check(rec.note.has("bail") and String(rec.note.bail.why).begins_with("In the"), "falls into the river: %s" % str(rec.note.get("bail", {}).get("why", "")))
	var fr: Array = rec.frames
	check(fr.size() > 20, "%d pictures of it" % fr.size())
	if fr.size() <= 20:
		return
	var over := 0
	var hands := [0.0, 0.0]
	var feet := [0.0, 0.0]
	var off := 0.0
	for i in range(1, fr.size()):
		if (fr[i].p as PackedVector3Array)[RiderRig.HIPS].y < 0.9:
			break
		over += 1
		for k in 2:
			for e: Array in [[hands, RiderRig.LH if k == 0 else RiderRig.RH, RiderRig.UCHEST], [feet, RiderRig.LF if k == 0 else RiderRig.RF, RiderRig.HIPS]]:
				var a0: Vector3 = (fr[i - 1].q[e[2]] as Quaternion).inverse() * ((fr[i - 1].p as PackedVector3Array)[e[1]] - (fr[i - 1].p as PackedVector3Array)[e[2]])
				var a1: Vector3 = (fr[i].q[e[2]] as Quaternion).inverse() * ((fr[i].p as PackedVector3Array)[e[1]] - (fr[i].p as PackedVector3Array)[e[2]])
				e[0][k] += a0.distance_to(a1)
		var b: Transform3D = fr[i].board
		off = maxf(off, minf(b.origin.distance_to((fr[i].p as PackedVector3Array)[RiderRig.LF]), b.origin.distance_to((fr[i].p as PackedVector3Array)[RiderRig.RF])))
	check(over >= 15, "he falls for %d pictures before he is in it" % over)
	check(minf(hands[0], hands[1]) > 0.35 and minf(feet[0], feet[1]) > 0.20, "hands go %.2f and %.2f m, feet %.2f and %.2f" % [hands[0], hands[1], feet[0], feet[1]])
	check(off > 0.30, "the board leaves his feet: %.2f m" % off)
	info["pictures_hands_feet_board"] = [over, hands, feet, snappedf(off, 0.01)]


## ... on his palms: a hand that carries him as he gets up is on the ground (the critic of round 2: "hands stop 10 to 15 cm above the ground").
func test_hands_that_carry_him_are_on_the_ground() -> void:
	var rows := await _all()
	var bears := 0
	var hovers := 0
	for m: Dictionary in rows:
		bears += int(m.bears)
		hovers += int(m.hovers)
		check(m.hover <= 12, "%s: a hand that carries him is over the ground for %d pictures" % [m.name, m.hover])
	check(bears > 500 and hovers <= bears * 0.05, "%d of %d pictures of a hand that carries him are over two centimetres above the ground" % [hovers, bears])
	info["hovers_of"] = [hovers, bears]


## ... and is back on the board where he lies.
func test_he_rolls_again_where_he_lies() -> void:
	for m: Dictionary in await _all():
		if m.has("back") and not m.blocked:
			check(m.back <= 1.5, "%s: back on the board %.1f m from where he is" % [m.name, m.back])


## ... and the way his chest faces (the judge: "put back facing another way than he was riding"; 75 degrees off in the middle until Nov 27).
func test_he_rolls_the_way_he_faces() -> void:
	var off := []
	for m: Dictionary in await _all():
		if m.has("faces") and not m.blocked and (not m.tight or m.kind in ["flat", "flip", "slow", "ground", "drop", "rail", "hung"]):
			off.append(m.rolls)
			check(m.faces <= 45.0, "%s: his chest is turned by %.0f degrees in the cut" % [m.name, m.faces])
	check(off.size() >= 60, "only %d" % off.size())
	info["rolls_off_chest_median"] = _med(off)


## Put on his board again with a cut he stands there, and nothing moves him until he pushes, and looks along open ground ("he is put back rolling at things:
## out of the river he rolls by himself into the end of the quarter pipe; facing the hubba wall, fell again at once; facing the side of a ramp, fell again at
## once", the player of round 3). Who has stepped on to it rolls on.
func test_he_is_put_back_standing() -> void:
	var lab: Dictionary = await Lab.open(holder)
	var s: Session = lab.session
	var n := 0
	var frees := []
	for c: Dictionary in Lab.cases():
		if not (c.name in ["flat 8 manual", "flat 6 sideways", "ledge 7.0", "drop 1.5 at 7", "wall 7.0", "wall slant 30", "stairs 5.0", "quarter low"]):
			continue
		var rec: Dictionary = await Lab.stage(lab, c, tree, 9.0, 0.7)
		check(rec.note.has("up"), "%s: not back on" % c.name)
		if not rec.note.has("up"):
			continue
		n += 1
		var p0: Vector3 = s.sim.pos
		var fast := 0.0
		for i in 60:
			await tree.process_frame
			fast = maxf(fast, s.sim.vel.length())
		check(fast < 0.02 and s.sim.pos.distance_to(p0) < 0.02 and s.sim.state == SkaterSim.S.RIDE, "%s: put on his board he goes %.2f m/s" % [c.name, fast])
		# (as far as it is free the way he looks, and as far as it would be all round)
		var there: float = s.sim._room(s.sim.pos, s.sim.fwd, 9.0)
		var most := 0.0
		for k in 12:
			most = maxf(most, s.sim._room(s.sim.pos, s.sim.fwd.rotated(Vector3.UP, TAU * k / 12.0), 9.0))
		frees.append(there)
		check(there >= minf(most * 0.55, 6.0), "%s: he looks at something %.1f m away, and it is free for %.1f m the other way" % [c.name, there, most])
		# and he pushes when he is told to (the lab keeps him from pushing by himself)
		s.sim.push_rest = 0.0
		s.ext = func(inp: SimInput, _dt: float):
			inp.clear()
			inp.push = true
		for i in 60:
			await tree.process_frame
		s.ext = Callable()
		check(s.sim.vel.length() > 0.5, "%s: told to push he goes %.2f m/s" % [c.name, s.sim.vel.length()])
		s.running = false
	check(n >= 7, "only %d put back" % n)
	info["free_before_him"] = frees.map(func(x: float) -> float: return snappedf(x, 0.1))


## The critic of round 3, worst thing 3: "lies on his back with one leg straight up and stays so for half a second", "dives over a crest, stands on his hands
## with both legs up, and folds", "both feet stiff in the air, moving no more". A leg goes up in a fall, and comes down again (a third of a second up and down
## is what one takes that is thrown up 0.5 m); one that is let down takes no longer than an arm does (test_no_flag).
func test_no_leg_stays_up() -> void:
	var worst := [0.0, 0.0, 0.0]
	for m: Dictionary in await _all():
		if not m.has("leg_up"):
			continue
		worst = [maxf(worst[0], m.leg_up), maxf(worst[1], m.leg_stiff), maxf(worst[2], m.upside)]
		check(m.leg_up <= 0.27, "%s: a leg stands up for %.2f s while he is down: %s" % [m.name, m.leg_up, m.leg_up_at])
		check(m.leg_stiff <= 0.17, "%s: a foot in the air does not move for %.2f s while he lies: %s" % [m.name, m.leg_stiff, m.leg_stiff_at])
		check(m.upside <= 0.20, "%s: stands on his hands, both legs up, for %.2f s (%s)" % [m.name, m.upside, m.upside_at])
	info["worst_up_stiff_upside"] = worst


## ... and he is on his feet soon, by himself (the same: "four to five seconds of 120"; what is asked for: 2.0 s in the middle and 3.5 s at most, from the fall).
func test_he_is_on_his_feet_soon() -> void:
	# (who is put on his board before he has stood up stands from then on)
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return m.fell and (m.rise_t >= 0.0 and m.get("stand", -1.0) > 0.0 or m.down_t > 0.0))
	check(rows.size() >= 80, "gets up in only %d" % rows.size())
	var all := rows.map(func(m: Dictionary) -> float: return m.rise_t + m.stand if m.rise_t >= 0.0 and m.get("stand", -1.0) > 0.0 else m.down_t)
	check(_med(all) <= 2.0, "on his feet after %.2f s in the middle" % _med(all))
	var late := all.filter(func(x: float) -> bool: return x > 3.5).size()
	check(late == 0, "on his feet after more than 3.5 s in %d of %d falls (the last after %.2f s)" % [late, all.size(), all.max()])
	info["on_his_feet_median_worst"] = [snappedf(_med(all), 0.01), snappedf(all.max(), 0.01)]


## ... with POP twice, sooner, and also where he lies (once, and he gets up and goes: test_space_while_he_lies).
func test_pop_is_straight_back_on() -> void:
	var lab: Dictionary = await Lab.open(holder)
	for c: Dictionary in Lab.cases():
		if not (c.name in ["flat 8 manual", "flat 6 sideways", "ledge 7.0", "drop 1.5 at 7", "stairs 5.0"]):
			continue
		var rec: Dictionary = await Lab.stage(lab, c, tree, 9.0, 1.2)
		var m: Dictionary = Lab.measure(rec, lab.session.sim.wq)
		check(m.fell and rec.note.has("up"), "%s: not back on" % c.name)
		if rec.note.has("up"):
			between(m.down_t, 1.4, 1.6, "%s: back on (seconds after the fall)" % c.name)
			if not m.blocked:
				check(m.back <= 1.8, "%s: back on %.1f m from where he is" % [c.name, m.back])


## Who is put somewhere else just after he has hopped on is there, all of him (t05, `flat3 start 1`: a foot 4.3 cm off its joint at the first tick of the next fall).
func test_a_new_start_just_after_a_hop() -> void:
	var lab: Dictionary = await Lab.open(holder)
	var s: Session = lab.session
	for c: Dictionary in Lab.cases():
		if c.name != "kerb 6.0":
			continue
		# (his board lies three metres off: he goes there all the same)
		s.fall.go_secs = 4.0
		s.fall.go_by = 7.0
		var at: Vector3 = c.at
		s.begin({"pos": [at.x, at.y, at.z], "dir": [c.dir.x, c.dir.y, c.dir.z], "speed": c.speed}, 9999.0)
		s.listening = false
		s.sim.rng.seed = 1000 + int(c.id)
		s.sim.push_rest = 99.0
		var m := {"t": 0.0}
		s.ext = func(inp: SimInput, _dt: float):
			inp.clear()
			if s.sim.state != SkaterSim.S.BAIL:
				c.go.call(s.sim, inp, m)
		var down := false
		while s.ticks < 120 * 9 and not (down and s.sim.state != SkaterSim.S.BAIL):
			await tree.process_frame
			down = down or s.sim.state == SkaterSim.S.BAIL
		s.ext = Callable()
		check(not s.fall.left_on.is_empty(), "he has not hopped on (%s)" % s.fall.why_not)
		s.begin({"pos": [at.x, at.y, at.z], "dir": [c.dir.x, c.dir.y, c.dir.z], "speed": 3.0}, 9999.0)
		s.listening = false
		var worst := 0.0
		var rig: RiderRig = s.anim.rig
		for i in 20:
			await tree.process_frame
			for k in 2:
				var shin: float = rig.g[RiderRig.LLL if k == 0 else RiderRig.RLL].origin.distance_to(rig.g[RiderRig.LF if k == 0 else RiderRig.RF].origin)
				worst = maxf(worst, absf(shin - float(rig.len_ll[k])))
			worst = maxf(worst, (s.anim.global_transform * rig.g[RiderRig.HIPS].origin).distance_to(s.sim.pos) - 1.1)
		check(worst < 0.005, "a shin is %.3f m longer than it is, or he is not where he is" % worst)
		s.running = false


## Space while he lies, pressed anew a tenth of a second or more after the blow: he gets up at once and runs, nothing is cut. One that was held since before, or
## pressed in the moment of the blow (who was about to jump), is nothing. (Until round 4 the first half second did not count: "the first of my taps was not
## counted when I pressed early: I tapped twice at once and two seconds later it still said 'Space again'", the player of round 3, rounds/03/player/verdict.md 4.)
func test_space_while_he_lies() -> void:
	var lab: Dictionary = await Lab.open(holder)
	var s: Session = lab.session
	for c: Dictionary in Lab.cases():
		# (one he lies after: who is not hurt is up by himself before anybody has pressed anything)
		if c.name != "wall slant 30":
			continue
		var got := {}
		# (the first of a lab has a tick more or less before its first picture, and is another fall: t102, as in the test after this one. It is not one of them: who held
		# Space, or pressed it at the blow, is 0.00 s off who did not when it is the same fall, and up to 0.46 s off the first one)
		for turn: String in ["first", "none", "held", "blow", "early", "soon", "once", "twice"]:
			var at: Vector3 = c.at
			s.begin({"pos": [at.x, at.y, at.z], "dir": [c.dir.x, c.dir.y, c.dir.z], "speed": c.speed}, 9999.0)
			s.listening = false
			s.sim.rng.seed = 1000 + int(c.id)
			s.sim.water = []
			s.sim.push_rest = 99.0
			s.sim.fell_at = Vector3(0, -999, 0)
			s.sim.fell_t = -99.0
			var m := {"t": 0.0, "down": 0.0, "rise": -1.0, "up": -1.0, "cut": -1.0, "haste": -1.0, "v": 0.0}
			s.ext = func(inp: SimInput, dt: float):
				m.t += dt
				inp.clear()
				if s.sim.state != SkaterSim.S.BAIL:
					if m.down == 0.0:
						c.go.call(s.sim, inp, m)
				else:
					m.down += dt
					if s.fall.rising and m.rise < 0.0:
						m.rise = m.down
					if s.sim.hurried >= 0.0 and m.haste < 0.0:
						m.haste = m.down
					if s.fall.on_his_way():
						m.v = maxf(m.v, s.fall.walk.v.length())
					match turn:
						"held": inp.pop = m.down < 1.1
						"blow": inp.pop = m.down < 0.08
						"early": inp.pop = m.down > 0.2 and m.down < 0.4
						"soon": inp.pop = m.down > 0.15 and m.down < 0.21 or m.down > 0.36 and m.down < 0.42
						"once": inp.pop = m.down > 0.9 and m.down < 1.0
						"twice": inp.pop = m.down > 0.9 and m.down < 1.0 or m.down > 1.2 and m.down < 1.3
			var hear := func(e: Dictionary):
				if e.e == "respawn" and m.up < 0.0:
					m.up = m.down
					m.cut = s.since_put
			s.happened.connect(hear)
			while s.ticks < 120 * 9 and m.up < 0.0:
				await tree.process_frame
			s.happened.disconnect(hear)
			s.ext = Callable()
			s.running = false
			got[turn] = m
		# (a tap in the first half second counts since round 4: the fresh player's first tap did not, main's brief; it was to be nothing, and that limit
		# - "early" within 0.05 s of nothing pressed - asked for the opposite. Who holds it from before the fall, or presses it at the blow, is as before)
		for turn: String in ["held", "blow"]:
			check(got[turn].haste < 0.0 and absf(float(got[turn].rise) - float(got.none.rise)) < 0.05 and float(got[turn].rise) > float(got.once.rise) - 0.02 and float(got[turn].up) > float(got.twice.up) + 0.5, "Space %s: he makes haste at %.2f, gets up at %.2f (%.2f without)" % [turn, got[turn].haste, got[turn].rise, got.none.rise])
		between(got.early.haste, 0.18, 0.25, "Space early: he makes haste (seconds after the fall)")
		check(float(got.early.up) < float(got.none.up) - 0.3, "Space early: rolls at %.2f (%.2f without), cut %.2f" % [got.early.up, got.none.up, got.early.cut])
		between(got.soon.up, 0.54, 0.66, "Space twice at once: back on (seconds after the fall)")
		check(got.once.haste > 0.85 and float(got.once.up) > float(got.twice.up) + 0.5, "Space while he lies: haste at %.2f, cut %.2f" % [got.once.haste, got.once.cut])
		check(float(got.once.rise) < float(got.none.rise) - 0.1 and float(got.once.up) < float(got.none.up) - 0.3, "Space while he lies: up at %.2f, rolls at %.2f (%.2f and %.2f without)" % [got.once.rise, got.once.up, got.none.rise, got.none.up])
		between(got.twice.up, 1.15, 1.30, "Space twice: back on (seconds after the fall)")
		check(got.twice.cut == 0.0, "Space twice: no cut")
		info["rise_and_up"] = [got.none.rise, got.none.up, got.once.rise, got.once.up]


## What is pressed while he is down (bots and people press all the time): PUSH held all through it, now and then to a side: he comes up, walks to his
## board and rolls on without a cut. Space while he walks: he runs. Space again: he is put on it. A tape of it is the same run.
func test_what_is_pressed_while_he_walks() -> void:
	var lab: Dictionary = await Lab.open(holder)
	var s: Session = lab.session
	# (the four falls are to be the same one: where a board lies that the camera does not see is another matter, as in t102)
	var filmer_: Variant = s.fall.filmer
	s.fall.filmer = null
	for c: Dictionary in Lab.cases():
		if not c.name in ["flat 4 sideways", "kerb 6.0"]:
			continue
		# (his board lies three metres off: he goes there all the same)
		s.fall.go_secs = 4.0
		s.fall.go_by = 7.0
		var tape := PackedByteArray()
		var was: Array = []
		var downs: Array = []
		var fast := {}
		# (the first of a lab has a tick more or less before its first picture, and is another fall: t102. It is not one of them)
		for turn: String in ["first", "keys", "once", "again", "twice"]:
			var at: Vector3 = c.at
			s.begin({"pos": [at.x, at.y, at.z], "dir": [c.dir.x, c.dir.y, c.dir.z], "speed": c.speed}, 9999.0)
			s.listening = false
			s.sim.rng.seed = 1000 + int(c.id)
			s.sim.water = []
			s.sim.push_rest = 99.0
			s.sim.fell_at = Vector3(0, -999, 0)
			s.sim.fell_t = -99.0
			var m := {"t": 0.0, "foot": -1.0, "down": 0.0, "cut": -1.0, "up": -1.0, "v": 0.0}
			if turn == "again":
				s.play(tape, JSON.parse_string(JSON.stringify(downs)))
			else:
				tape.clear()
				s.ext = func(inp: SimInput, dt: float):
					m.t += dt
					inp.clear()
					if s.sim.state != SkaterSim.S.BAIL:
						if m.down == 0.0:
							c.go.call(s.sim, inp, m)
					else:
						m.down += dt
						if s.fall.on_his_way():
							m.foot = maxf(m.foot, 0.0) + dt
							m.v = maxf(m.v, s.fall.walk.v.length())
						inp.push = true
						inp.x = 0.8 if int(m.down * 2.0) % 3 == 1 else 0.0
						inp.pop = not turn in ["first", "keys"] and m.foot > 0.10 and m.foot < 0.16 or turn == "twice" and m.foot > 0.30 and m.foot < 0.36
					Session.pack(inp, tape)
			var hear := func(e: Dictionary):
				if e.e == "respawn" and m.up < 0.0:
					m.up = m.down
					m.cut = s.since_put
					m.at = m.foot
			s.happened.connect(hear)
			var now: Array = []
			var seen := s.ticks
			while s.ticks < 120 * 9:
				await tree.process_frame
				if s.ticks != seen:
					seen = s.ticks
					now.append([s.ticks, s.sim.pos, s.sim.vel, s.sim.state])
			s.happened.disconnect(hear)
			s.ext = Callable()
			s.running = false
			fast[turn] = m
			if turn == "first":
				continue
			if turn == "keys":
				check(m.foot > 0.0, "he never went to his board (%s)" % s.fall.why_not)
				check(m.up > 0.0 and m.cut > 0.02, "keys held: put on his board with a cut (%s)" % s.fall.why_not)
			elif turn == "once":
				check(m.up > 0.0 and m.cut > 0.02, "Space once while he walks: a cut")
				# (limits row 23, Nov 29: "flat 4 sideways" is asked again. Two of the things asked cannot be asked of it. (1) It is the test that puts him down,
				# t26_lab.gd:_landing calls sim._bail, and what is taped does not know of that: the replay rides on from tick 154 (it did so on main 594e6fc6 as well). (2) His board lies 1.33 m
				# from him when he sets out (kerb 6.0: 4.20), 0.8 m of way: the pace of who is asked to hurry is a runner's from 0.8 m on and 2.7 m/s below; with it
				# he is on it after 3.58 s, without it after 3.58)
				if c.name == "kerb 6.0":
					check(m.v > float(fast.keys.v) + 0.3 and m.up < float(fast.keys.up), "Space while he walks: he does not run (%.2f m/s and up after %.2f s; %.2f m/s and %.2f s without)" % [m.v, m.up, fast.keys.v, fast.keys.up])
				was = now
				downs = s.downs.duplicate(true)
			elif turn == "again":
				var bad := -1
				for i in mini(now.size(), was.size()):
					if now[i][0] == was[i][0] and (now[i][1] != was[i][1] or now[i][2] != was[i][2] or now[i][3] != was[i][3]):
						bad = i
						break
				if c.name == "kerb 6.0":
					check(bad < 0, "the tape is another run from tick %s on" % [now[bad][0] if bad >= 0 else -1])
			else:
				check(m.up > 0.0 and m.cut < 0.02 and float(m.get("at", 9.0)) < 0.36, "Space twice while he walks: he is not put on his board at once (%.2f s after he went)" % float(m.get("at", -1.0)))
		s.fall.filmer = filmer_ if c.name == "kerb 6.0" else null
		info["walks"] = [fast.keys.v, fast.keys.up, fast.once.v, fast.once.up, fast.twice.get("up", -1.0)]


## Who has thrown his board down before him and does not get to it lets it lie (he went on throwing it to nowhere: three of the 653 places, Nov 28).
func test_what_he_carries_he_lets_go_of() -> void:
	var lab: Dictionary = await Lab.open(holder)
	var s: Session = lab.session
	for c: Dictionary in Lab.cases():
		if c.name != "kerb 6.0":
			continue
		# (his board lies three metres off: he goes there all the same)
		s.fall.go_secs = 4.0
		s.fall.go_by = 7.0
		var at: Vector3 = c.at
		s.begin({"pos": [at.x, at.y, at.z], "dir": [c.dir.x, c.dir.y, c.dir.z], "speed": c.speed}, 9999.0)
		s.listening = false
		s.sim.rng.seed = 1000 + int(c.id)
		s.sim.water = []
		s.sim.push_rest = 99.0
		s.sim.fell_at = Vector3(0, -999, 0)
		s.sim.fell_t = -99.0
		var m := {"t": 0.0, "down": 0.0}
		s.ext = func(inp: SimInput, dt: float):
			m.t += dt
			inp.clear()
			if s.sim.state != SkaterSim.S.BAIL and m.down == 0.0:
				c.go.call(s.sim, inp, m)
			elif s.sim.state == SkaterSim.S.BAIL:
				m.down += dt
		var f := s.fall
		var seen := 0
		for i in 60 * 9:
			await tree.process_frame
			if f.on_his_way() and seen == 0 and f.walk.t > 0.2:
				f._got = {"s": 0, "t": 0.6, "F": f.walk.at, "face": Vector3.FORWARD, "E": f.walk.at, "end": 1.0, "stomp": false, "from": f.board_body.global_transform}
				f._carry = 3
				f._throw_t = 0.0
				f._hop.from = f.board_body.global_transform
				f.board_body.freeze = true
				f.t = 50.0
				seen = i
			if seen > 0 and i == seen + 4:
				check(f._carry == 0 and not f.board_body.freeze, "he still holds it (%d, %s)" % [f._carry, f.board_body.freeze])
			if seen > 0 and s.sim.state != SkaterSim.S.BAIL:
				break
		check(seen > 0, "he never went to his board (%s)" % f.why_not)
		check(s.sim.state != SkaterSim.S.BAIL, "he is put on his board again")
		s.ext = Callable()
		s.running = false


## A tape is the same run again, whatever the body does this time: when he is up and where he lies is kept with it. (At other numbers of
## pictures a second: tests/t26_tape.gd.)
func test_a_tape_is_the_same_run() -> void:
	var lab: Dictionary = await Lab.open(holder)
	var s: Session = lab.session
	for c: Dictionary in Lab.cases():
		if not (c.name in ["ledge 9.0", "wall 7.0"]):
			continue
		var tape := PackedByteArray()
		var was: Array = []
		var downs: Array = []
		var longest := 0
		for turn in 2:
			var at: Vector3 = c.at
			s.begin({"pos": [at.x, at.y, at.z], "dir": [c.dir.x, c.dir.y, c.dir.z], "speed": c.speed}, 9999.0)
			s.listening = false
			s.sim.water = []
			s.sim.push_rest = 99.0
			s.sim.fell_at = Vector3(0, -999, 0)
			s.sim.fell_t = -99.0
			if turn == 1:
				s.play(tape, JSON.parse_string(JSON.stringify(downs)))
			else:
				# (he pushes on when he is up, and leans to one side)
				s.ext = func(inp: SimInput, _dt: float):
					inp.clear()
					if s.ticks > 240:
						inp.push = true
						inp.x = 0.35 if s.ticks % 400 < 120 else 0.0
					Session.pack(inp, tape)
			var falls := [0]
			var count := func(e: Dictionary): falls[0] += int(e.e == "respawn")
			s.happened.connect(count)
			var now: Array = []
			var seen := s.ticks
			while s.ticks < 1500:
				await tree.process_frame
				if turn == 1 and s.fall.active:
					# another body than the last time
					for b: RigidBody3D in s.fall.bodies:
						b.linear_velocity += Vector3(sin(s.ticks), cos(s.ticks * 1.7), sin(s.ticks * 2.3)) * 0.4
				if s.ticks != seen:
					seen = s.ticks
					now.append([s.ticks, s.sim.pos, s.sim.vel, s.sim.state])
			s.happened.disconnect(count)
			s.ext = Callable()
			s.running = false
			if turn == 0:
				was = now
				downs = s.downs.duplicate(true)
				check(falls[0] >= 1 and downs.size() == falls[0], "%s: %d falls, %d of them kept with the tape" % [c.name, falls[0], downs.size()])
			else:
				check(falls[0] == downs.size(), "%s: %d falls the second time, %d the first" % [c.name, falls[0], downs.size()])
				var bad := -1
				for i in mini(now.size(), was.size()):
					if now[i][0] == was[i][0] and (now[i][1] != was[i][1] or now[i][2] != was[i][2] or now[i][3] != was[i][3]):
						bad = i
						break
				check(bad < 0, "%s: another run from tick %s on: %s, was %s" % [c.name, now[bad][0] if bad >= 0 else -1, now[bad] if bad >= 0 else [], was[bad] if bad >= 0 else []])
				longest = maxi(longest, mini(now.size(), was.size()))
		info["%s" % c.name] = [downs.size(), longest]


## Slower than three metres a second and upright he steps off and runs it out, or puts a foot down: five people who were tracked doing it
## (research/track: man_side_off, man_step_off, man_sketchy_off, man_kf_off, gos_stumble; tools/falls/real.py) have the first foot down after
## 0.13 to 0.30 s, are never on the ground with anything but their feet, and stand upright after 0.8 to 1.0 s.
func test_who_is_slow_steps_off() -> void:
	var rows := await _steps_off()
	for n: String in ["slow manual", "slow nose", "slow sideways", "slow flip"]:
		check(rows.any(func(m: Dictionary) -> bool: return m.name == n), "%s: he throws himself down at 2.5 m/s" % n)
	var fell := (await _all()).filter(func(m: Dictionary) -> bool: return m.v0 < 2.8 and m.kind in ["slow", "flat", "flip", "ground"])
	check(fell.is_empty(), "%d fall at less than 2.8 m/s on level ground" % fell.size())
	for m: Dictionary in rows:
		var o: Dictionary = m.off
		check(o.low > 0.55, "%s: his hips come down to %.2f m" % [m.name, o.low])
		check(o.up > 0.70, "%s: his trunk leans too far (%.2f)" % [m.name, o.up])
		check(o.steps >= 2, "%s: %d steps" % [m.name, o.steps])
		if o.steps > 0:
			between(o.downs[0], 0.10, 0.35, "%s: the first foot is down (s)" % m.name)
		check(o.slip <= 0.012, "%s: a foot that is down slides %.3f m in a picture" % [m.name, o.slip])
		check(o.short <= 0.02, "%s: a foot %.3f m out of reach" % [m.name, o.short])
		# (or his board lies there and he goes on to it)
		check(o.still > 0.30 and o.still < 1.30 or bool(m.get("hops", false)), "%s: slower than 0.5 m/s after %.2f s" % [m.name, o.still])
		check(o.turn <= 24.0, "%s: %s turns %.0f degrees in a picture" % [m.name, o.turn_who, o.turn])
		check(m.start_p <= 0.03, "%s: %s %.3f m off where it was going" % [m.name, m.start_who, m.start_p])
		check(m.deep <= 0.02 and m.deep_rise <= 0.02, "%s: %.3f m in the ground" % [m.name, maxf(m.deep, m.deep_rise)])
	info["downs_still_end"] = rows.map(func(m: Dictionary) -> Array: return [m.name, m.off.downs, snappedf(m.off.still, 0.01), snappedf(m.off.end, 0.01)])


## From standing he goes to his board and on to it, if it lies near enough, and that is no cut.
func test_he_gets_on_again_on_foot() -> void:
	var rows := (await _all()) + _offs
	var n := 0
	var near_ := 0
	var downs := []
	for m: Dictionary in rows:
		check(not bool(m.get("cut_off", false)), "%s: cut in the middle of the step on to his board, or with it in his hand, after %.2f s" % [m.name, float(m.get("down_t", 0.0))])
		near_ += int(m.has("board_dist") and m.has("back") and (bool(m.get("hops", false)) or m.board_dist < 3.0))
		if not bool(m.get("hops", false)):
			continue
		n += 1
		var h: Dictionary = m.hop
		downs.append(h.down)
		check(h.p <= 0.06, "%s: %s jumps %.3f m as he rolls again" % [m.name, h.who, h.p])
		# (tracked people who step off and walk: 12 to 41 degrees, shins and forearms; tools/falls/real_off.py; their feet, ankle to toe, 10 to 13 in the same five clips)
		check(h.walk_turn <= 24.0, "%s: %s turns %.0f degrees in a picture on foot" % [m.name, h.walk_turn_who, h.walk_turn])
		check(h.turn <= 24.0, "%s: %s turns %.0f degrees in a picture" % [m.name, h.turn_who, h.turn])
		check(h.board <= 0.08 and h.board_turn <= 8.0, "%s: the board jumps %.3f m, %.0f degrees" % [m.name, h.board, h.board_turn])
		check(h.short <= 0.03, "%s: a foot %.3f m out of reach (%s)" % [m.name, h.short, h.short_who])
	check(n >= near_ * 0.5, "on foot in %d of %d whose board lies near" % [n, near_])
	between(_med(downs), 0.8, 3.6, "seconds from the fall until he rolls")
	info["hops_near_all_down"] = [n, near_, rows.size(), snappedf(_med(downs), 0.01)]


## 5. The board goes its own way and is not parked under his shoes.
func test_the_board_goes_its_own_way() -> void:
	var rows := await _all()
	for m: Dictionary in rows:
		check(not m.parked, "%s: parked flat under his shoes" % m.name)
	var fast := rows.filter(func(m: Dictionary) -> bool: return m.v0 > 5.5 and m.kind in ["flat", "flip", "hung"])
	check(_share(fast, func(m: Dictionary) -> bool: return m.board_went > 1.0) >= 0.8, "the board stays where it was let go")


## Getting up (Ryan, Nov 27: "he does this really weird squat position where his knees go way out ... It just doesn't look like somebody getting off
## the ground or somebody normal"). He goes up over one foot: never a squat (all nine people in CMU's recordings of getting up go through one, knees
## 0.76 to 0.97 m apart, tools/anim/getup_audit.py: they are out; the skater of raw-mayhem-2021 does not, and is what it is keyed after), one foot at
## least its own length before the other as the hips rise, upright within 0.9 s of the last hand on the ground, knees the way feet point, nothing held.
func test_he_gets_up_over_one_foot() -> void:
	var n := 0
	var ups := []
	for m: Dictionary in await _all():
		if not m.has("got_up") or m.get("rise_t", -1.0) < 0.0:
			continue
		var g: Dictionary = m.got_up
		n += 1
		check(g.squat == 0, "%s: a squat for %d pictures, at %s" % [m.name, g.squat, g.squat_at])
		check(g.fore < 0.0 or g.fore >= 0.26, "%s: the feet are %.2f m one before the other as his hips rise" % [m.name, g.fore])
		if g.hand >= 0.0 and g.upright >= 0.0:
			ups.append(g.upright - g.hand)
			check(g.upright - g.hand < 0.9 + 0.001, "%s: %.2f s from the last hand to upright" % [m.name, g.upright - g.hand])
		check(g.knee_off <= 25.0, "%s: a knee points %.0f degrees off its foot (%s)" % [m.name, g.knee_off, g.knee_who])
		check(g.lean <= 0.40, "%s: the trunk is %.2f m off the foot it goes up over" % [m.name, g.lean])
		check(g.held <= 0.25, "%s: a pose of getting up is held for %.2f s (at %.2f)" % [m.name, g.held, g.held_at])
	check(n >= 60, "only %d get up" % n)
	info["hand_to_upright_median"] = snappedf(_med(ups), 0.01)


## Who slides on his front does not stay straight like a plank: he goes over a shoulder, or draws up a knee (beside_vf4.jpg: real ones are on their
## knees a second after the blow; before that was looked for: 48 of 90 falls over half a second of it, 22 over a whole one).
func test_nobody_slides_like_a_plank() -> void:
	var rows := (await _all()).filter(func(m: Dictionary) -> bool: return m.has("plank"))
	var over := rows.filter(func(m: Dictionary) -> bool: return m.plank > 0.5)
	check(over.size() <= rows.size() * 0.2, "%d of %d lie straight on the front for over half a second" % [over.size(), rows.size()])
	for m: Dictionary in rows:
		check(m.plank <= 1.25, "%s: straight on his front for %.2f s (until %.2f)" % [m.name, m.plank, m.get("plank_at", -1.0)])
	info["over_half_a_second"] = [over.size(), rows.size()]


## ... nor does it lie in him, or he in it (the critic of round 2: "the deck's tail inside the hip", "shins through the nose"): no point of the
## deck is more than a centimetre inside a limb for more than three pictures.
func test_the_board_and_he_are_two() -> void:
	var rows := (await _all()) + _offs
	var worst := 0.0
	for m: Dictionary in rows:
		worst = maxf(worst, m.board_in_d)
		check(m.board_in <= 3, "%s: the deck is in his %s for %d pictures (%.3f m at most)" % [m.name, m.board_in_who, m.board_in, m.board_in_d])
	info["worst"] = worst


## ... nor does it stay balanced on a bar or standing on its edge.
func test_the_board_comes_to_lie() -> void:
	for m: Dictionary in await _all():
		check(m.board_hangs <= 0.17, "%s: the board lies across something, %.2f m over the ground at both ends" % [m.name, m.board_hangs])
		check(not m.board_edge, "%s: the board stands on its edge" % m.name)


## 6. The slam is heard when it happens, the board when it hits, and loudness is speed.
func test_the_slam_is_on_time() -> void:
	var n := 0
	var lates := []
	for m: Dictionary in await _all():
		if not m.first.has("hard"):
			continue
		n += 1
		check(m.has("slam_late"), "%s: no slam for a blow at %.1f m/s" % [m.name, m.first.hard[1]])
		if m.has("slam_late"):
			lates.append(absf(m.slam_late))
			check(absf(m.slam_late) <= PIC + 0.002, "%s: the slam is %.3f s late" % [m.name, m.slam_late])
	check(n >= 60, "only %d falls with a blow" % n)
	info["median_worst"] = [snappedf(_med(lates), 0.001), lates.max()]


## ... and what the body tells of it (Fall.contact, for whoever makes the sounds) is in that very tick, with the speed it was.
func test_every_contact_is_told_when_it_is() -> void:
	var n := 0
	var all := []
	for m: Dictionary in await _all():
		all.append(float(m.contacts))
		if m.first.has("hard"):
			n += 1
			check(m.has("contact_late") and absf(m.contact_late) <= 1.5 / 120.0, "%s: the blow is told of %s s late" % [m.name, m.get("contact_late", "never")])
			if m.has("contact_v"):
				between(m.contact_v, 0.75, 1.35, "%s: how hard it was told to be" % m.name)
	check(n >= 60 and _med(all) >= 8.0, "%d blows; %.0f contacts in the middle" % [n, _med(all)])
	info["contacts_median"] = _med(all)


func test_the_board_is_heard_when_it_hits() -> void:
	var n := 0
	for m: Dictionary in await _all():
		if m.first.has("board_hard") and m.has("board_late"):
			n += 1
			check(absf(m.board_late) <= 2.0 * PIC + 0.002, "%s: the board's hit is %.3f s off" % [m.name, m.board_late])
	check(n >= 30, "only %d boards heard" % n)


## Nothing is told that has not been (sound, Nov 27: who stepped off was heard slamming six times in 1.6 s, nine parts again and again with 28 and
## 34 m/s, the last contact of bodies that are put where he goes): on foot only his steps, and no contact faster than he goes himself and 3 m/s.
func test_only_what_has_been_is_told() -> void:
	for m: Dictionary in (await _all()) + _offs:
		check((m.get("told_wrong", []) as Array).is_empty(), "%s: %s" % [m.name, (m.get("told_wrong", []) as Array).slice(0, 4)])


func test_louder_when_harder() -> void:
	var pts := []
	for m: Dictionary in await _all():
		if m.first.has("hard") and m.slam_t >= 0.0:
			pts.append([float(m.first.hard[1]), float(m.slam_db)])
	# how often of two blows the harder is the louder
	var n := 0
	var ok := 0
	for i in pts.size():
		for j in i:
			if absf(pts[i][0] - pts[j][0]) > 0.6:
				n += 1
				ok += int((pts[i][0] > pts[j][0]) == (pts[i][1] > pts[j][1]) or is_equal_approx(pts[i][1], pts[j][1]))
	check(float(ok) / maxf(1.0, n) > 0.85, "the harder of two blows is the louder in %d of %d" % [ok, n])


## Where the blow is in each recording: found again in the recordings themselves.
func test_where_the_blow_is() -> void:
	for file: String in Lab.HIT_AT:
		var w := AudioStreamWAV.load_from_file("res://audio/sfx/" + file)
		check(w != null, "no recording " + file)
		if w == null:
			continue
		var at := _blow(w)
		near(at, Lab.HIT_AT[file], 0.012, "%s: the blow" % file)
		var game: Dictionary = (load("res://src/audio/skate_sound.gd") as GDScript).get_script_constant_map().get("HIT_AT", {})
		near(float(game.get(file, 0.0)), Lab.HIT_AT[file], 0.012, "%s: where the game takes the blow to be" % file)


## The steepest rise of the loudness of a recording within five thousandths of a second: in seconds.
func _blow(w: AudioStreamWAV) -> float:
	var bytes := w.data
	var ch := 2 if w.stereo else 1
	var n := bytes.size() / (2 * ch)
	var hop := int(w.mix_rate * 0.002)
	var env := PackedFloat32Array()
	var i := 0
	while i + hop <= n:
		var sum := 0.0
		for k in hop:
			var v := bytes.decode_s16((i + k) * 2 * ch) / 32768.0
			sum += v * v
		env.append(sqrt(sum / hop))
		i += hop
	var top := 0.0
	for v in env:
		top = maxf(top, v)
	# the first place where it passes a third of the most there is
	for k in env.size():
		if env[k] > top / 3.0:
			return k * 0.002
	return 0.0
