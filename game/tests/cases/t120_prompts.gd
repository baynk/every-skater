extends TestCase
## Ryan (Nov 29): "I'm having trouble figuring out like the controls. Like, if I roll up to a ledge, like, how do I grind? How do I do like you know, a backside tailslide or whatever."
## At an edge it is drawn which keys grind it, for the side it is on; after the first grind the next thing; nothing else is said then. Written before it.

const Prompts := preload("res://src/ui/prompts.gd")
const EdgeWord := preload("res://src/ui/edge_word.gd")
const Recipes := preload("res://src/ui/recipes.gd")

var sim: SkaterSim
var es: EdgeSet
var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
	Bindings.reset()
	Ink.spy = null
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _place(height := 0.4, out := Vector3(1, 0, 0), kind := "ledge", len := 12.0) -> void:
	es = EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, height, 0), Vector3(0, height, -len)]), kind, "steel", out, Vector3.UP, 0.0, false, "It", 7)
	es.build()
	sim = SkaterSim.new()
	sim.edges = es
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true


func _ride(x: float, z: float, vx := 0.0, vz := -5.0) -> void:
	sim.pos = Vector3(x, 0.0, z)
	sim.vel = Vector3(vx, 0.0, vz)
	sim.fwd = Vector3(vx, 0.0, vz).normalized()


# ---- which keys -----------------------------------------------------------------------------------------

## Every recipe, on both sides, is the simulation's own choice; and what it is called there.
func test_the_recipes_are_the_simulations() -> void:
	var sim_ := SkaterSim.new()
	sim_._in = SimInput.new()
	for rail: bool in [false, true]:
		var P := EdgeSet.Poly.new()
		P.kind = "rail" if rail else "ledge"
		for side: int in [-1, 1]:
			for type: String in Recipes.GRINDS:
				if rail == (type == "smith") and type in ["smith", "feeble"]:
					continue
				var keys := Recipes.stick(type, side)
				sim_._in.x = float(keys.has("right")) - float(keys.has("left"))
				sim_._in.y = float(keys.has("fwd")) - float(keys.has("back"))
				check(sim_._pick_grind(P, false, Vector3.ZERO, Vector3.ZERO, side) == type, "%s on the %s, solid %d: keys %s give %s" % [type, P.kind, side, keys, sim_._pick_grind(P, false, Vector3.ZERO, Vector3.ZERO, side)])


func test_the_stick_is_turned_round_for_him() -> void:
	check(Recipes.stick("tailslide", 1) == ["back", "left"] and Recipes.stick("tailslide", -1) == ["back", "right"], "away from it: %s %s" % [Recipes.stick("tailslide", 1), Recipes.stick("tailslide", -1)])
	check(Recipes.stick("board", 1) == ["right"] and Recipes.stick("board", -1) == ["left"], "toward it")
	check(Recipes.stick("5050", 1).is_empty(), "nothing at all")
	check(Recipes.named("tailslide", false, true) == "backside tailslide" and Recipes.named("tailslide", true, true) == "frontside tailslide", "regular: the edge behind him is backside: %s" % Recipes.named("tailslide", false, true))
	check(Recipes.named("tailslide", false, false) == "frontside tailslide", "the other foot in front: the other way round")
	check(Recipes.named("nose", false, true) == "nosegrind", "a nosegrind is a nosegrind")


# ---- at an edge -----------------------------------------------------------------------------------------

func test_an_edge_beside_him_is_found() -> void:
	# [where he is, the side it is open to]: from there it is found, and the side of its wood is the side it is on
	for c: Array in [[1.5, 1.0, "beside"], [-1.5, -1.0, "the other side"]]:
		_place(0.4, Vector3(float(c[1]), 0, 0))
		_ride(float(c[0]), -3.0)
		var n := Prompts.near(sim)
		check(not n.is_empty(), "%s: found" % c[2])
		if n.is_empty():
			continue
		check(bool(n.right) == (float(c[0]) < 0.0), "%s: it is on his %s: %s" % [c[2], "right" if float(c[0]) < 0.0 else "left", n])
		check(int(n.side) == (1 if bool(n.right) else -1), "%s: and so is its wood: %s" % [c[2], n])
	# from behind its wood it is not
	_place(0.4, Vector3(1, 0, 0))
	_ride(-1.5, -3.0)
	check(Prompts.near(sim).is_empty(), "from behind: %s" % Prompts.near(sim))


## The side is the one the simulation takes: a ledge's solid.
func test_the_side_of_a_ledge_is_its_solid() -> void:
	# (the solid lies at -x: from +x it is on his left)
	_place(0.4, Vector3(1, 0, 0))
	_ride(0.8, -3.0)
	var n := Prompts.near(sim)
	check(not n.is_empty() and int(n.side) == -1 and not bool(n.right), "he is on its open side, going -z: the solid is on his left: %s" % n)
	_ride(0.8, -9.0, 0.0, 5.0)
	n = Prompts.near(sim)
	check(not n.is_empty() and int(n.side) == 1 and bool(n.right), "the other way: on his right: %s" % n)
	# a bar: the side it is on
	_place(0.4, Vector3.ZERO, "rail")
	_ride(0.8, -3.0)
	n = Prompts.near(sim)
	check(not n.is_empty() and int(n.side) == -1 and bool(n.bar), "a rail on his left: %s" % n)


func test_not_where_there_is_nothing_to_grind() -> void:
	_place()
	_ride(4.0, -3.0)
	check(Prompts.near(sim).is_empty(), "too far")
	_ride(1.0, -3.0, -5.0, 0.5)
	check(Prompts.near(sim).is_empty(), "straight at it: nobody grinds across")
	_ride(1.0, -3.0, 0.0, -0.3)
	check(Prompts.near(sim).is_empty(), "he stands")
	_ride(1.0, -11.6)
	check(Prompts.near(sim).is_empty(), "it ends there")
	_ride(1.0, -3.0)
	sim.state = SkaterSim.S.AIR
	check(Prompts.near(sim).is_empty(), "in the air")
	sim.state = SkaterSim.S.RIDE
	check(not Prompts.near(sim).is_empty(), "(there)")
	_place(1.3)
	_ride(1.0, -3.0)
	check(Prompts.near(sim).is_empty(), "too high for a jump")
	_place(0.04)
	_ride(1.0, -3.0)
	check(Prompts.near(sim).is_empty(), "a step, no edge to speak of")
	_place(0.4, Vector3(1, 0, 0), "coping")
	_ride(1.0, -3.0)
	check(Prompts.near(sim).is_empty(), "a lip is for something else")
	_place(0.12, Vector3(1, 0, 0), "kerb")
	_ride(1.0, -3.0)
	check(Prompts.near(sim).is_empty(), "nor a kerb")


## Coming at it on a slant from three metres.
func test_coming_at_it() -> void:
	_place()
	_ride(2.6, -3.0, -3.0, -4.0)
	check(not Prompts.near(sim).is_empty(), "on a slant: %s" % Prompts.near(sim))
	_ride(2.6, -3.0, 3.0, -4.0)
	check(Prompts.near(sim).is_empty(), "away from it")


# ---- what is said ---------------------------------------------------------------------------------------

func test_who_has_never_ground_is_told_one_thing() -> void:
	var p := Prompts.new()
	_place()
	_ride(0.8, -3.0)
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.a > 0.9 and p.say.get("id", "") == "grind", "it says how: %s" % p.say)
	check(p.say.parts == [{"edge": -1}, "Hold", ["pop", "+", "lock"], ", let go of", ["pop"], "grind"], "the side, the keys in their order and one word: %s" % str(p.say.parts))
	# it goes when he is past
	_ride(0.8, -11.9)
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(p.a < 0.01, "gone when he is past: %.2f" % p.a)


func test_the_next_thing_one_at_a_time() -> void:
	var p := Prompts.new()
	check(p.next() == "grind", "first a grind")
	var e := {"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": 7}
	p.kept = {}
	p.on_event({"e": "grind_end", "why": "bail", "type": "5050", "len": 3.0, "dur": 0.6, "group": 7})
	p.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 0.1, "dur": 0.1, "group": 7})
	check(p.next() == "grind", "one that fell or was nothing is none")
	p.on_event(e)
	check(p.made() == 1 and p.next() == "nose", "then the nose: %s" % p.next())
	for t: String in ["nose", "50", "board"]:
		var was := p.next()
		var q := e.duplicate()
		q.type = t
		p.on_event(q)
		check(was == t and p.next() != t, "%s is done: next %s" % [t, p.next()])
	# (a fresh person, Nov 29: "four keys at once about four minutes in. Far too much")
	check(p.made() == 4 and p.next() == "grind", "what wants two directions waits until five have been made: %d, %s" % [p.made(), p.next()])
	p.on_event(e)
	check(p.next() == "tailslide", "then a tailslide: %s" % p.next())
	for t: String in ["tailslide", "noseslide"]:
		var q := e.duplicate()
		q.type = t
		p.on_event(q)
	check(p.next() == "smith" and p.next(true) == "feeble", "on a rail it is called feeble")
	var q := e.duplicate()
	q.type = "feeble"
	p.on_event(q)
	check(p.next() == "crook", "either is done: %s" % p.next())
	for t: String in ["crook", "lip"]:
		q.type = t
		p.on_event(q)
	check(p.next() == "", "all of it has been done: nothing is said any more")


## The one of the ladder that he will not do does not stand there for ever.
func test_it_does_not_nag() -> void:
	var p := Prompts.new()
	p.kept = {"n": 3, "5050": 3}
	check(p.next() == "nose", "the nose")
	p._told["nose"] = Prompts.ENOUGH
	check(p.next() == "50", "said at so many edges: the next: %s" % p.next())


func test_jump_off_is_said_while_he_grinds() -> void:
	var p := Prompts.new()
	_place()
	sim.state = SkaterSim.S.GRIND
	# (a third of a second on it: at half a second it came "late for a first grind", the fresh player of round 3)
	sim.grind_t = 0.3
	sim.grind_poly = 0
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.say.get("id", "") == "off" and p.say.parts == [["left"], ["right"], "balance", ["pop"], "jump off"], "how he stays on it and gets off: %s" % p.say)
	for i in 2:
		p.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6})
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(p.a < 0.01, "known now: %.2f" % p.a)


func test_it_is_quiet() -> void:
	var p := Prompts.new()
	_place()
	_ride(0.8, -3.0)
	p.on = false
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.a == 0.0, "set off: nothing")
	p.on = true
	for i in 30:
		p.tick(1.0 / 60.0, sim, false)
	check(p.a == 0.0, "something else is said: not now")


func test_the_side_is_in_the_words() -> void:
	var p := Prompts.new()
	p.kept = {"n": 9, "5050": 9, "nose": 1, "50": 1, "board": 1}
	_place()
	_ride(0.8, -3.0)
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.say.parts == [{"edge": -1}, "Hold", ["pop", "+", "lock", "+", "back", "+", "right"], ", let go of", ["pop"], ", keep", ["back", "+", "right"], "try: backside tailslide"], "the edge is on his left: away is right: %s" % str(p.say.parts))
	_ride(0.8, -9.0, 0.0, 5.0)
	p.begin()
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.say.parts == [{"edge": 1}, "Hold", ["pop", "+", "lock", "+", "back", "+", "left"], ", let go of", ["pop"], ", keep", ["back", "+", "left"], "try: frontside tailslide"], "and on his right: %s" % str(p.say.parts))


func test_the_edge_is_marked_until_five_have_been_made() -> void:
	var p := Prompts.new()
	_place()
	_ride(0.8, -3.0)
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.edge_a > 0.9 and int(p.edge.poly) == 0 and int(p.edge.dir) == 1, "marked: %s" % p.edge)
	p.kept = {"n": Prompts.FIVE, "5050": 5}
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(p.edge_a < 0.01, "after five no more")


# ---- on the screen --------------------------------------------------------------------------------------

func _game() -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	main.scores.card = 3
	await _f(10)


func _written() -> Array:
	Ink.spy = []
	main.hud.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.3)
	Ink.spy = null
	return w


## Low in the middle, not over him, nothing else that is a lesson; the keys of what is in his hands; not in films.
func test_where_it_stands() -> void:
	await _game()
	main.go("run")
	await _f(60)
	var p: Variant = main.hud.prompts
	check(p != null, "the display has them")
	p.say = {"id": "grind", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock"], ", let go of", ["pop"], "grind"], "poly": 0, "hand": 1}
	p.a = 1.0
	p._hold = 99.0
	p.for_test = true
	await _f(4)
	var w := await _written()
	var box := Rect2()
	# ("now" stands on the edge itself since round 4: t124)
	for x: Array in w:
		if String(x[0]) in ["Space", "L", "grind", "Hold", ", let go of", "edge", "+"]:
			box = (x[1] as Rect2) if box.size == Vector2.ZERO else box.merge(x[1])
	var size: Vector2 = main.hud.size
	check(box.size.x > 0.0, "it is written: %s" % str(w.map(func(x): return x[0])))
	check(box.position.y > size.y * 0.8 and box.end.y < size.y - 4.0, "near the bottom: %s" % box)
	check(absf(box.get_center().x - size.x * 0.5) < size.x * 0.22, "near the middle: %s" % box)
	check(main.hud.him.size.x <= 0.0 or not box.intersects(main.hud.him), "not over him: %s %s" % [box, main.hud.him])
	for x: Array in w:
		if String(x[0]) in ["Space", "L", "grind", "Hold", ", let go of", "edge", "+"]:
			continue
		check(not box.intersects(x[1]), "not over '%s'" % x[0])
	check(w.any(func(x): return String(x[0]) == "grind"), "the word")
	Controls.last_device_pad = true
	await _f(4)
	w = await _written()
	check(w.any(func(x): return String(x[0]) == "A") and not w.any(func(x): return String(x[0]) == "Space"), "a gamepad: its own buttons")


func test_it_is_set_off_with_one_row() -> void:
	var s: Dictionary = Options.DEFAULTS.duplicate(true)
	check(s.get("prompts", "") == "On" and s.get("grindhelp", "") == "On", "both on as they come: %s" % s)
	for id: String in ["prompts", "grindhelp"]:
		var rows: Array = Options.items(s, null, false).filter(func(i): return i.id == id)
		check(rows.size() == 1, "a row of the settings: %s" % id)
		check(Options.step(s, id, 1) and s[id] == "Off", "%s off" % id)
		check(Options.step(s, id, 1) and s[id] == "On", "%s on again" % id)
	check(Options.items(s, null, false).filter(func(i): return i.id == "grindhelp")[0].text == "Grind help", "Grind help")
	check(Options.items(s, null, false).filter(func(i): return i.id == "prompts")[0].text == "Prompts", "Prompts")


func test_the_setting_is_the_sessions() -> void:
	await _game()
	if not "aim_help" in main.session:
		info["aim_help"] = "not there yet"
	main.settings.prompts = "Off"
	main._apply_settings()
	check(not main.hud.prompts.on, "Prompts off")
	main.settings.prompts = "On"
	main._apply_settings()
	check(main.hud.prompts.on, "and on")
	if "aim_help" in main.session:
		main.settings.grindhelp = "Off"
		main._apply_settings()
		check(not main.session.aim_help, "Grind help off: nothing helps")
		main.settings.grindhelp = "On"
		main._apply_settings()
		check(main.session.aim_help, "and on")


## No words about "near", "lean" or "fitting" on the pages, the prompts and the lesson of the grind.
func test_plain_words() -> void:
	var bad := RegEx.new()
	bad.compile("(?i)\\b(near|lean\\w*|fitting)\\b")
	var words: Array = []
	for t: Array in Screens.TRICKS + Screens.RECIPE_PAGE:
		words.append_array(_flat(t))
	for type: String in Recipes.GRINDS:
		words.append_array(_flat(Prompts.parts(type, {"side": 1, "right": true, "faces": true})))
	for l: Array in Coach.LESSONS:
		if l[0] in ["lock", "pop", "flip", "grab"]:
			words.append(String(l[2]))
	for w: String in words:
		check(bad.search(w) == null, "no such word: '%s'" % w)


func _flat(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in v:
			out.append_array(_flat(x))
	elif v is String:
		out.append(v)
	return out


## Who has never ground is told where the first edge is in any run, not only the first (Ryan had played for a day), and not more than twice in one.
func test_where_the_first_edge_is_in_any_run() -> void:
	_place(0.45, Vector3(1, 0, 0), "ledge", 8.0)
	var c := Coach.new()
	c.know({}, es)
	c.begin()
	c.on = false
	c.may = true
	c.known["pop"] = true
	_ride(0.0, 60.0, 0.0, -4.0)
	var said := false
	for i in 60 * 6:
		c.tick(1.0 / 60.0, sim)
		said = said or c.asking == "lock" and c.a > 0.5
	check(not said, "with nobody to say it to: '%s'" % c.asking)
	c.grind_too = true
	var text := ""
	for i in 60 * 12:
		c.tick(1.0 / 60.0, sim)
		if c.asking == "lock" and c.a > 0.5:
			text = c.text
			said = true
	check(said and text == "Ride to the lit edge", "who has never ground is told where: '%s'" % text)
	check(c.target is Vector3, "and an arrow points there: %s" % str(c.target))
	c.known["lock"] = true
	for i in 60 * 3:
		c.tick(1.0 / 60.0, sim)
	check(c.a < 0.01, "who has ground is not")


## When the direction is held, as play has measured it with the grind help (Nov 29 01:30, of 80): with L, before Space is let go, a tailslide comes 60 times and a noseslide 72; pressed in the
## air afterwards 7 and 23 of 70. A lipslide is the other way round: away alone before the jump means "not this edge". (Before this the prompt and the page said "as you land".)
func test_the_direction_is_held_before_the_jump() -> void:
	for type: String in Recipes.GRINDS:
		if type == "5050":
			continue
		for side: int in [-1, 1]:
			var p: Array = Prompts.parts(type, {"side": side, "right": side > 0, "faces": true})
			# (letting go of it is the jump)
			var pop := p.find(["pop"])
			check(p[p.find("Hold") + 1].slice(0, 3) == ["pop", "+", "lock"], "%s: Space first, L with it (L alone on the ground is a manual): %s" % [type, str(p)])
			var stick := Recipes.stick(type, side)
			var at := -1
			for i in p.size():
				# (the first of it: what is said twice, "keep", stands after the jump)
				if at < 0 and p[i] is Array and (p[i] as Array).has(stick[0]):
					at = i
			check(pop >= 0 and at >= 0, "%s: the jump and the direction are in it: %s" % [type, str(p)])
			if type == "lip":
				check(at > pop, "a lipslide: the direction after the jump: %s" % str(p))
			else:
				check(at < pop and (p[at] as Array).has("lock"), "%s: the direction with L, before the jump: %s" % [type, str(p)])


## A first grind is a grind; what comes after it is something to try (a fresh person took the name for what that ledge asks for).
func test_the_next_one_is_something_to_try() -> void:
	check(Prompts.parts("grind", {"side": 1, "right": true, "faces": true})[-1] == "grind", "the first: %s" % str(Prompts.parts("grind", {"side": 1, "right": true, "faces": true})))
	for type: String in Recipes.LADDER:
		var last: Variant = Prompts.parts(type, {"side": 1, "right": true, "faces": true})[-1]
		check(last is String and String(last).begins_with("try: "), "%s: '%s'" % [type, last])


## ... and the pages say the same.
func test_the_pages_say_when() -> void:
	var words := " ".join(_flat(Screens.TRICKS[0])) + " " + " ".join(_flat(Screens.RECIPE_PAGE))
	check(Screens.TRICKS[0][0] == "Grind" and not words.contains("as you land on it"), "not as he lands: '%s'" % words)
	check(words.contains("before you jump"), "but before the jump: '%s'" % words)
	check(words.contains("Lipslide"), "and what is different: '%s'" % words)


## It stands there from three metres on, but a jump takes the edge from about one (play's help): when it would, it says so in a word. (Until round 4 the line was quieter until then and the sign said "not yet":
## "small and in grey", and "I do not know what I should wait for".)
func test_it_says_when_it_is_time() -> void:
	await _game()
	main.go("run")
	await _f(60)
	var p: Variant = main.hud.prompts
	p.say = {"id": "grind", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock"], ", let go of", ["pop"], "grind"], "poly": 0, "hand": 1}
	p.a = 1.0
	p._hold = 99.0
	p.for_test = true
	main.hud.lit_for_test = false
	await _f(20)
	var w := await _written()
	check(not w.any(func(x): return String(x[0]) in ["now", "not yet"]), "neither: %s" % str(w.map(func(x): return x[0])))
	check(main.hud._piece("prompt").modulate.a > 0.95, "and it is all there: %.2f" % main.hud._piece("prompt").modulate.a)
	main.hud.lit_for_test = true
	await _f(20)
	w = await _written()
	check(w.any(func(x): return String(x[0]) == "now"), "now: %s" % str(w.map(func(x): return x[0])))
	check(main.hud._piece("prompt").modulate.a > 0.95, "as before: %.2f" % main.hud._piece("prompt").modulate.a)
	# without anything that can tell, it neither says so nor is quiet
	main.hud.lit_for_test = null
	if not "aim" in main.session:
		await _f(20)
		w = await _written()
		check(not w.any(func(x): return String(x[0]) in ["now", "not yet"]) and main.hud._piece("prompt").modulate.a > 0.9, "nothing can tell: %.2f" % main.hud._piece("prompt").modulate.a)


## The far rim of a block is none of his: its wood is on his side of it, and the keys of it are the other way round (a fresh person, Nov 29, read "edge on the left, D" in five pictures).
func test_the_far_rim_is_not_taken() -> void:
	es = EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -12)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "near rim", 7)
	es.add_polyline(PackedVector3Array([Vector3(-0.6, 0.4, 0), Vector3(-0.6, 0.4, -12)]), "ledge", "steel", Vector3(-1, 0, 0), Vector3.UP, 0.0, false, "far rim", 7)
	es.build()
	sim = SkaterSim.new()
	sim.edges = es
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	_ride(0.8, -3.0)
	var n := Prompts.near(sim)
	check(not n.is_empty() and int(n.poly) == 0, "the near rim: %s" % n)
	# he has just been on it
	sim.last_poly = 0
	sim.lock_cool = 9.0
	n = Prompts.near(sim)
	check(n.is_empty(), "and not the far one when the near one is spent: %s" % n)
	# from either side of a block, going either way, the side of the wood is the side the edge is on
	sim.lock_cool = 0.0
	sim.last_poly = -1
	for x: float in [0.8, -1.4]:
		for vz: float in [-5.0, 5.0]:
			_ride(x, -6.0, 0.0, vz)
			n = Prompts.near(sim)
			check(not n.is_empty() and (int(n.side) > 0) == bool(n.right), "x %.1f, vz %.0f: %s" % [x, vz, n])


## What the grind help says a jump would take is what is said: that edge, that side; and "now" is said of it and of no other.
func test_it_is_the_edge_the_jump_would_take() -> void:
	es = EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -12)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "left", 7)
	es.add_polyline(PackedVector3Array([Vector3(2.4, 0.4, 0), Vector3(2.4, 0.4, -12)]), "ledge", "steel", Vector3(-1, 0, 0), Vector3.UP, 0.0, false, "right", 8)
	es.build()
	sim = SkaterSim.new()
	sim.edges = es
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	_ride(1.0, -3.0)
	var p := Prompts.new()
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(int(p.say.poly) == 0 and p.say.parts[0] == {"edge": -1} and not p.takes, "the nearer one, and nobody says it is time: %s %s" % [p.say, p.takes])
	var asked := [0]
	p.ask = func() -> Dictionary:
		asked[0] += 1
		return {"poly": 1, "side": 1, "t": 0.3}
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(int(p.say.poly) == 1 and p.say.parts[0] == {"edge": 1} and p.takes, "the one the jump would take: %s %s" % [p.say, p.takes])
	# (ten times until Nov 30: then "now" is 0.1 s behind, twenty cost 0.03 ms a drawn picture in the mean)
	check(asked[0] >= 18 and asked[0] <= 22, "asked twenty times a second: %d" % asked[0])
	p.ask = func() -> Dictionary:
		return {}
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(int(p.say.poly) == 0 and not p.takes, "and the nearer one again when it would take none: %s %s" % [p.say, p.takes])


## A lip is no edge to balance along: what is said there is the lesson's (a fresh person read "jump off" and "back in" for the same key).
func test_nothing_is_said_on_a_lip() -> void:
	var p := Prompts.new()
	_place(1.5, Vector3(1, 0, 0), "coping")
	sim.state = SkaterSim.S.GRIND
	sim.grind_t = 0.8
	sim.grind_poly = 0
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.a == 0.0, "nothing: %.2f %s" % [p.a, p.say])


## With less of it before him than he needs to read and press, nothing is said (a fresh person let go 0.6 s after "now", and the ledge was behind him).
func test_not_when_it_is_nearly_over() -> void:
	_place(0.4, Vector3(1, 0, 0), "ledge", 6.0)
	_ride(0.8, -2.4, 0.0, -5.0)
	check(Prompts.near(sim).is_empty(), "3.6 m at 5 m/s is 0.7 s: %s" % Prompts.near(sim))
	_ride(0.8, -1.0, 0.0, -5.0)
	check(not Prompts.near(sim).is_empty(), "5 m is a second")
	_ride(0.8, -2.4, 0.0, -3.0)
	check(not Prompts.near(sim).is_empty(), "3.6 m at 3 m/s is more than a second")
	# before it begins the way to it counts, too
	_place(0.4, Vector3(1, 0, 0), "ledge", 2.4)
	_ride(0.8, 2.6, 0.0, -5.0)
	check(not Prompts.near(sim).is_empty(), "a short one before him: %s" % Prompts.near(sim))


## Who keeps the direction down on the edge is told to let go of it: it is what tips him over there.
func test_let_go_of_the_direction() -> void:
	var p := Prompts.new()
	_place()
	sim.state = SkaterSim.S.GRIND
	sim.grind_poly = 0
	sim.grind_t = 0.3
	sim._in = SimInput.new()
	sim._in.x = 1.0
	p.kept = {"n": 9, "off": 9}
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.say.get("id", "") == "loose" and p.say.parts == ["Let go of", ["right"]] and p.a > 0.9, "the key that is down: %s %.2f" % [p.say, p.a])
	sim._in.x = 0.0
	for i in 40:
		p.tick(1.0 / 60.0, sim)
	check(p.a < 0.01, "let go of: %.2f" % p.a)
	# what balances him comes and goes: that is no direction kept down
	sim.grind_t = 2.0
	sim._in.x = -1.0
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(p.a < 0.01, "later it is his balance: %.2f %s" % [p.a, p.say])


## Only what is in the picture is spoken of.
func test_only_what_is_in_the_picture() -> void:
	var p := Prompts.new()
	_place()
	_ride(0.8, -3.0)
	p.sees = func(_at: Vector3) -> bool: return false
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.a == 0.0, "out of the picture: %.2f" % p.a)
	p.sees = func(_at: Vector3) -> bool: return true
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.a > 0.9, "in it")


## It said now, he did it, and nothing came and nothing was said: the worst of it (a fresh person, twice). So it is said.
func test_what_was_promised_and_did_not_come_is_told() -> void:
	var p := Prompts.new()
	_place()
	_ride(0.8, -3.0)
	p.ask = func() -> Dictionary: return {"poly": 0, "side": -1, "t": 0.3}
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.takes, "(now)")
	var jump := {"e": "air", "kind": "pop"}
	p.on_event(jump, true)
	p.on_event({"e": "land", "quality": 2})
	check(p.just_missed, "he jumped with L held and came down on the ground")
	p.just_missed = false
	for how: String in ["lock", "missed", "bail"]:
		for i in 12:
			p.tick(1.0 / 60.0, sim)
		p.on_event(jump, true)
		p.on_event({"e": how})
		p.on_event({"e": "land", "quality": 2})
		check(not p.just_missed, "not when %s" % how)
	for i in 12:
		p.tick(1.0 / 60.0, sim)
	p.on_event(jump, false)
	p.on_event({"e": "land", "quality": 2})
	check(not p.just_missed, "nor without L")


## "Now" was the last word of a long line that said the same before it ("I read it as an order and jumped"; "too quiet"; it was gone before he had seen it): it stands by itself, on a bright plate and larger, since round 4 on
## the edge itself (t124); until then that place says what is missing, if anything helps, and the edge itself is thin.
func test_now_stands_apart() -> void:
	await _game()
	main.go("run")
	await _f(60)
	var h: Hud = main.hud
	var p: Variant = h.prompts
	p.say = {"id": "grind", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock", "+", "back", "+", "left"], ", let go of", ["pop"], "try: frontside tailslide"], "poly": 0, "hand": 1}
	p.a = 1.0
	p._hold = 99.0
	p.for_test = true
	h.lit_for_test = false
	h.him_for_test = Rect2(900, 300, 120, 300)
	# (a lesson makes room for it)
	main.coach.on = false
	await _f(30)
	p.beside = 1.4
	for lit: bool in [false, true]:
		h.lit_for_test = lit
		await _f(40)
		var w := await _written()
		var word := "now" if lit else "closer"
		var x: Array = w.filter(func(q): return String(q[0]) == word)
		check(x.size() == 1, "'%s' once: %s" % [word, str(w.map(func(q): return q[0]))])
		if x.is_empty():
			return
		check((h.now_rect() as Rect2).encloses(x[0][1]), "on its plate: %s in %s" % [str(x[0][1]), str(h.now_rect())])
		for q: Array in w:
			if String(q[0]) in ["Hold", ", let go of", "try: frontside tailslide", "Space", "L", "S", "A", "edge"]:
				check((q[1] as Rect2).position.y > h.now_rect().end.y + 12.0, "'%s' is under it: %s, %s" % [q[0], str(q[1]), str(h.now_rect())])
		check(h._piece("now").modulate.a > 0.95, "all there: %.2f" % h._piece("now").modulate.a)
		check(h._piece("prompt").modulate.a > 0.95, "and so is the line: %.2f" % h._piece("prompt").modulate.a)
		if lit:
			check(int(x[0][3]) >= 54, "large: %d" % int(x[0][3]))
			check((x[0][4] as Color).get_luminance() < 0.2, "dark on bright: %s" % str(x[0][4]))
		check(Rect2(Vector2.ZERO, h.size).encloses(h.now_rect()), "in the picture: %s" % str(h.now_rect()))
	# where nothing can tell there is no plate
	h.lit_for_test = null
	p.say.id = "off"
	await _f(10)
	check(not h._piece("now").visible, "nothing can tell")
	# the line on the edge itself
	check(Hud.EDGE_WIDE[1] >= 2.0 * Hud.EDGE_WIDE[0] and Hud.EDGE_THERE[1] > Hud.EDGE_THERE[0] + 0.3, "thin until then, broad and bright now: %s %s" % [str(Hud.EDGE_WIDE), str(Hud.EDGE_THERE)])
	h.him_for_test = null


## He may steer until the jump is held: who did not dare (A and D steer and choose the grind) is told so once, over the first line that has such a direction in it.
func test_steering_is_said_once() -> void:
	await _game()
	main.go("run")
	await _f(60)
	var h: Hud = main.hud
	var p: Variant = h.prompts
	var says := "A and D steer until you hold Space and L"
	p.a = 1.0
	p._hold = 99.0
	p.for_test = true
	h.lit_for_test = false
	h.him_for_test = Rect2(900, 300, 120, 300)
	main.coach.on = false
	p.say = {"id": "grind", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock"], ", let go of", ["pop"], "grind"], "poly": 0, "hand": 1}
	# (to who has ground: with the first line of all it is said since round 6: "I needed it earlier", the last critic; t124 test_steering_comes_with_the_first_line)
	p.kept["n"] = 3
	await _f(30)
	check(not (await _written()).any(func(x): return String(x[0]) == says), "nothing with no direction in it")
	p.say = {"id": "tail", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock", "+", "back", "+", "left"], ", let go of", ["pop"], "try: frontside tailslide"], "poly": 0, "hand": 1}
	await _f(30)
	var w := await _written()
	var x: Array = w.filter(func(q): return String(q[0]) == says)
	check(x.size() == 1, "'%s': %s" % [says, str(w.map(func(q): return q[0]))])
	if x.size() == 1:
		for q: Array in w:
			check(q == x[0] or not (q[1] as Rect2).intersects(x[0][1]), "on nothing: '%s' %s %s" % [q[0], str(q[1]), str(x[0][1])])
		check(int(x[0][3]) >= 30 and (x[0][1] as Rect2).position.y > h.size.y * 0.75, "over the line: %s" % str(x[0][1]))
	# (it goes with the line: where that has no room it is not there either, and nothing counts)
	# (he is over all of the foot of the picture: a lesson stands higher than the line at an edge, since round 4)
	h.him_for_test = Rect2(20, 500, h.size.x - 40.0, h.size.y - 520.0)
	await _f(30)
	check(h._piece("prompt").modulate.a < 0.1 and (not h._piece("steer").visible or h._piece("steer").modulate.a < 0.1), "with the line: %.2f, %.2f" % [h._piece("prompt").modulate.a, h._piece("steer").modulate.a])
	h.him_for_test = Rect2(900, 300, 120, 300)
	await _f(140)
	check(h.once.has("steer"), "it could be read")
	p.a = 0.0
	p._hold = 0.0
	await _f(30)
	p.a = 1.0
	p._hold = 99.0
	await _f(30)
	check(not (await _written()).any(func(q): return String(q[0]) == says), "and not again")
	# nor with a pad's stick by the names of keys
	h.once.erase("steer")
	Controls.last_device_pad = true
	await _f(30)
	check((await _written()).any(func(q): return String(q[0]) == "The stick steers until you hold A and Y"), "a pad: %s" % str((await _written()).map(func(q): return q[0])))
	h.him_for_test = null


## Two edges that are about as near do not take turns (the fourth fresh person saw the arrow of the line go from right to left and back within a second).
func test_the_side_does_not_flip() -> void:
	var p := Prompts.new()
	_place()
	_ride(0.8, -3.0)
	var n := [0]
	# what the grind help says comes and goes
	p.ask = func() -> Dictionary:
		n[0] += 1
		return {"poly": 0, "side": -1, "t": 0.3} if n[0] % 2 == 0 else {}
	var polys := {}
	var said := EdgeWord.new()
	var short := 99.0
	var stood := 0.0
	var nows := 0
	for i in 120:
		p.tick(1.0 / 60.0, sim)
		if not p.say.is_empty():
			polys[int(p.say.poly)] = true
		var was_word := said.word
		said.ask("now" if p.takes else "not yet")
		said.tick(1.0 / 60.0)
		stood += 1.0 / 60.0
		if said.word != was_word:
			if was_word == "now":
				short = minf(short, stood)
			nows += int(said.word == "now")
			stood = 0.0
	check(polys.size() == 1, "one edge: %s" % str(polys.keys()))
	# (until Nov 30 what was now a moment ago was now for 0.25 s more, here: it was true in 76 % of its time. Now the answer is the answer, twenty times a second, and the sign stands for a fifth of a second at least)
	check(nows >= 1 and short >= EdgeWord.NOW_STAYS - 0.02, "and the sign does not blink: it came %d times, the shortest %.2f s" % [nows, short])
	# another edge is the one that would be taken: not for a moment, and then it is
	es.add_polyline(PackedVector3Array([Vector3(1.6, 0.4, 0), Vector3(1.6, 0.4, -12)]), "ledge", "steel", Vector3(-1, 0, 0), Vector3.UP, 0.0, false, "Other", 8)
	es.build()
	p.ask = func() -> Dictionary: return {"poly": 1, "side": 1, "t": 0.3}
	var was := int(p.say.poly)
	for i in 12:
		p.tick(1.0 / 60.0, sim)
	check(int(p.say.poly) == was, "a fifth of a second is nothing: %d" % int(p.say.poly))
	for i in 40:
		p.tick(1.0 / 60.0, sim)
	check(int(p.say.poly) == 1 and p.takes, "then it is spoken of: %d" % int(p.say.poly))


## Far beside it, or against it, what is missing is said (a fourth fresh person: "I could not tell what would have turned a long 'not yet' into 'now'").
func test_not_yet_says_closer() -> void:
	await _game()
	main.go("run")
	await _f(60)
	var h: Hud = main.hud
	var p: Variant = h.prompts
	p.say = {"id": "grind", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock"], ", let go of", ["pop"], "grind"], "poly": 0, "hand": 1}
	p.a = 1.0
	p._hold = 99.0
	p.for_test = true
	h.lit_for_test = false
	# (said when it has been so for a while, and kept: t124; where nothing helps nothing is said)
	for k: Array in [[1.4, "closer"], [0.5, ""], [0.1, "too close"]]:
		p.beside = k[0]
		h.sign.forget()
		await _f(40)
		var w := await _written()
		var got: Array = w.filter(func(x): return String(x[0]) in ["closer", "too close", "not yet", "now"]).map(func(x): return x[0])
		check(got == ([k[1]] if k[1] != "" else []), "%.1f m beside it: %s" % [k[0], str(got)])
	h.lit_for_test = true
	p.beside = 1.4
	await _f(20)
	check((await _written()).any(func(x): return String(x[0]) == "now"), "now is now")
