extends TestCase
## What is said is said in words a newcomer understands (the rehearsal: "same spot", "flat ground", "4th time", "2nd Kickflip", Knocked, Clipped
## and Caught, "late pop", "caught 0.02 s up" were not understood). The score and the simulation keep their own words; what is written is made
## plain here. Written before it.

const Plain := preload("res://src/ui/plain.gd")


func test_why_something_pays_less() -> void:
	# (until round 4 each had its own words, and one of three degrees before it: "six small grey reasons", the fresh critic; "I never planned by them", the fresh player. One reason, where it matters: t124. The obstacle that was
	# used is not "done before": Nov 30, beside a trick that had not been)
	for k: Array in [["flat ground", ""], ["same spot", "same obstacle"], ["same place", "in one place"], ["late pop", ""],
			["2nd time", "done before"], ["4th time", "done before"], ["2nd Kickflip", "done before"], ["3rd Frontside Shove-It", "done before"], ["11th 180", "done before"], ["", ""]]:
		check(Plain.why(k[0]) == k[1], "'%s': '%s'" % [k[0], Plain.why(k[0])])
	check(Plain.why("same spot", 0.5) == "same obstacle", Plain.why("same spot", 0.5))
	check(Plain.why("2nd time", 0.7) == "", "where it hardly matters nothing is said: " + Plain.why("2nd time", 0.7))
	check(Plain.why("", 0.5) == "", "nothing is nothing")


## Every word the score can give for it is known here.
func test_every_reason_of_the_score_is_known() -> void:
	var src := FileAccess.get_file_as_string("res://src/score/line_score.gd")
	var r := RegEx.create_from_string("\\[(?:flat|sp|t|lt), \"([^\"]+)\"\\]")
	var all := r.search_all(src).map(func(m): return m.get_string(1))
	check(all.size() >= 4, "reasons in the score: %s" % str(all))
	for w: String in all:
		check(Plain.why(w) != w, "'%s' is made plain" % w)


func test_what_a_knock_was() -> void:
	for k: Array in [["Knocked the ledge", "Bumped into the ledge"], ["Clipped the block", "Touched the block in the air"], ["Caught a ledge", "Tripped over a ledge"], ["Caught the kerb", "Tripped over the kerb"],
			["Hung up", "Got stuck on the edge"], ["Hung up on the coping", "Got stuck on the coping"], ["Wedged in", "Got stuck"], ["Looped out of the manual", "Leaned too far back"],
			["Went over the nose", "Leaned too far forward"], ["Landed sideways", "Landed sideways"], ["Came down on the stairs", "Came down on the stairs"], ["Hit the wall", "Hit the wall"]]:
		check(Plain.fell(k[0]) == k[1], "'%s': '%s'" % [k[0], Plain.fell(k[0])])


## What practice says of the last pop and the last flip.
func test_how_it_was_in_practice() -> void:
	check(Practice.caught(0.02) == "caught 0.02 s before the ground", Practice.caught(0.02))
	check(Practice.caught(0.0) == "caught at the ground", Practice.caught(0.0))
	var p := Practice.new()
	p.session = null
	check(Practice.popped(0.35, 0.4, true) == "35 %, held 0.40 s, went by itself", Practice.popped(0.35, 0.4, true))
	check(Practice.popped(1.0, -1.0, false) == "100 %", Practice.popped(1.0, -1.0, false))
	p.free()


## With a gamepad "the stick up" is push everywhere else: the manual's lesson said "Let go of the stick up" (the last critic's words on round 5, "Let go of the stick up").
func test_the_lesson_of_the_manual_with_a_gamepad() -> void:
	for l: Array in Coach.LESSONS:
		if l[0] == "manual":
			check(Coach.words(l[2], true).begins_with("Let go of the stick, hold Y"), "gamepad: '%s'" % Coach.words(l[2], true))
			check(Coach.words(l[2], false).begins_with("Let go of W, hold L"), "keys: '%s'" % Coach.words(l[2], false))
	for l: Array in Coach.LESSONS:
		check(not Coach.words(l[2], true).contains("the stick up, hold") and not Coach.words(l[2], true).contains("of the stick up"), "'%s'" % Coach.words(l[2], true))


## A lesson says what the simulation does: LOCK with the jump or a moment after it, close to the edge, and leaning to it helps.
func test_the_lesson_of_the_edge() -> void:
	var t := ""
	for l: Array in Coach.LESSONS:
		if l[0] == "lock":
			t = Coach.words(l[2], false)
	# (Ryan, Nov 29: "if I roll up to a ledge, like, how do I grind?": three words, since the game comes onto the edge by itself for who holds it; before that it said close, lean, let go)
	check(t == "Beside an edge: Space, hold L", "in three words: '%s'" % t)
	# (how to push is before the jump since the third fresh person of Nov 29)
	check(Coach.words(Coach.LESSONS[2][2], true) == "Beside an edge: A, hold Y" and Coach.LESSONS[2][0] == "lock" and Coach.LESSONS[1][0] == "pop", "with a gamepad, right after the jump: '%s'" % Coach.words(Coach.LESSONS[2][2], true))
	var g := Coach.words(Coach.PLACES["Guide Wall"], false)
	check(g == "Beside the Guide Wall: Space, hold L", "the Guide Wall: '%s'" % g)
	Ink.load_fonts()
	for l: Array in Coach.LESSONS + [["", "", Coach.LAST], ["", "", Coach.LATE], ["", "", Coach.PLACES["Guide Wall"]]]:
		for line: String in Coach.words(l[2], false).split("\n"):
			# (larger than it was, and so a little further in: it goes from where he is)
			check(Ink.width(line, Hud.LESSON, Ink.cond) <= 1920.0 * 0.385, "'%s' has room beside him: %.0f" % [line, Ink.width(line, Hud.LESSON, Ink.cond)])


## What is touched on the way says nothing (round 4: t170, t124).
func test_a_brush() -> void:
	check(Plain.why("brushed the wall", 0.8) == "", Plain.why("brushed the wall", 0.8))


# ---- what the page of a run that is over says is what the goals say ----------------------------------

func _quarter(top: float) -> Atlas:
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, top, 0), Vector3(8, top, 0)]), "coping", "steel", Vector3(0, 0, 1), Vector3.UP, 0.0, false, "", 4)
	es.build()
	var a := Atlas.new()
	a.setup({"groups": {"4": {"name": "Wall", "zone": "basin", "kind": "quarter"}, "5": {"name": "Bank", "zone": "basin", "kind": "bank"}}, "zones": [], "spots": [], "gaps": []}, es)
	return a


## An air is as high as it goes over the coping, wherever on the wall he left it: the page and the goal say the same of it.
func test_how_high_an_air_was() -> void:
	var a := _quarter(2.4)
	check(absf(a.over(4, {"vert": true, "height": 1.5, "pos": Vector3(0, 2.0, 0), "drop": 0.4}) - 1.5) < 0.001, "left at the coping: over that")
	check(absf(a.over(4, {"vert": false, "height": 2.1, "pos": Vector3(0, 1.0, 0), "drop": 0.5}) - 1.2) < 0.001, "left a metre below it: only what is over it: %.2f" % a.over(4, {"vert": false, "height": 2.1, "pos": Vector3(0, 1.0, 0), "drop": 0.5}))
	check(absf(a.over(5, {"vert": false, "height": 0.9, "pos": Vector3(0, 1.0, 0), "drop": 0.5}) - 0.9) < 0.001, "no coping: over where he left")
	var l := RunLog.new()
	l.setup(LineScore.new())
	l.atlas = a
	for k: Array in [[4, false, 2.1, 1.2], [4, true, 1.5, 1.5], [5, false, 3.0, 1.5], [0, false, 3.0, 1.5]]:
		l.on_event({"e": "air", "group": k[0], "vert": k[1]})
		l.on_event({"e": "land", "vert": k[1], "height": k[2], "pos": Vector3(0, 1.0, 0), "drop": 0.5})
		check(absf(l.air - k[3]) < 0.001, "%s: the highest is %.2f" % [str(k), l.air])
	# the goal hears the same
	var g := Goals.new()
	var sc := LineScore.new()
	g.setup(sc, a, [{"id": "g", "zone": "", "text": "x", "need": {"k": "air", "on": ["Wall"], "m": 2.0}}])
	sc.open = true
	g.on_event({"e": "air", "group": 4, "vert": false, "kind": "pop"})
	g.on_event({"e": "land", "vert": false, "height": 2.1, "pos": Vector3(0, 1.0, 0), "drop": 0.5, "spin": 0.0, "group": 0})
	check(not g.met(g.list[0].need, {"spots": [], "items": [], "value": 100}), "two metres, less than that over the coping")
	g.on_event({"e": "air", "group": 4, "vert": true, "kind": "pop"})
	g.on_event({"e": "land", "vert": true, "height": 2.1, "pos": Vector3(0, 2.0, 0), "drop": 0.4, "spin": 0.0, "group": 0})
	check(g.met(g.list[0].need, {"spots": [], "items": [], "value": 100}), "two metres over it")


## The player counts four, the page counts three: it says where the fourth has gone.
func test_gaps_of_a_lost_line() -> void:
	for k: Array in [[[], ""], [["Flip Gap"], "Flip Gap went with a line you lost"], [["Flip Gap", "Upper Eight"], "2 more went with lines you lost"]]:
		check(Screens.gaps_gone({"gaps_lost": k[0]}) == k[1], "'%s'" % Screens.gaps_gone({"gaps_lost": k[0]}))
	for k: Array in [[[], "3 of 25"], [["Lower Eight"], "3 of 25   new: Lower Eight"], [["Lower Eight", "Flip Gap", "Off the Sill"], "3 of 25   new: Lower Eight and 2 more"]]:
		var t := Screens.gaps_told({"gaps_found": 3, "gaps_total": 25, "new_gaps": k[0]})
		check(t == k[1], "'%s'" % t)
