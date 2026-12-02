extends TestCase
## A first start: nothing of the place has ever been drawn on this Mac, and making it can take a minute. The title is there meanwhile, over a picture
## of the place; its pages answer; who begins to skate sees the controls, and it begins by itself when the place is ready. Nothing blinks, and on a Mac that
## has it all nothing of it is seen. How far the place is is made up here (main.fake). Written before it.

const Warm := preload("res://src/ui/warm.gd")

var main: Node
var drive: Node
var far := {"ready": false, "progress": 0.0, "he": false}             # he: he has been read too


func finish() -> void:
	if drive != null:
		drive.opts.erase("warm")
	Ink.spy = null
	Controls.last_device_pad = false
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(6)


## `known`: what is here has been made ready before. `slow`: the interface is made ready as well.
func _game(known := false, slow := false, until := "title", most := 1500) -> int:
	drive = tree.root.get_node_or_null("Drive")
	if slow:
		drive.opts["warm"] = "1"
	far = {"ready": false, "progress": 0.0, "he": false}
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	main.set("fake", far)
	# (counted from the start of the program, which this one began long ago: t45's other tests take longer than that together)
	main.set("long_ms", 1 << 30)
	if known:
		main.settings.ready = Warm.stamp()
	holder.add_child(main)
	for i in most:
		if main.mode == until:
			return i
		await tree.process_frame
	return -1


func _words() -> Array:
	main.test_texts(true)
	await _f(2)
	return main.test_texts().map(func(t): return String(t[0]))


func _choose(id: String) -> void:
	for i in main.screens.items.size():
		if main.screens.items[i].id == id:
			main.screens.sel = i
	main._on_chosen(id)
	await _f(4)


func test_the_title_does_not_wait_for_the_place() -> void:
	var took := await _game()
	check(took >= 0, "the title comes though nothing of the place is there (after %d pictures)" % took)
	check(not main.placed, "(the place is not)")
	check(main.still != null and main.still.visible and main.still.alpha() > 0.999, "a picture of it stands there")
	check(main.still.picture() != null and main.still.picture().get_width() >= 1920, "one of ours, large enough: %s" % str(main.still.picture()))
	var r: Rect2 = main.still.box().get_global_rect()
	check(r.encloses(Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)), "over all of the window: %s" % r)
	check(main.still.layer < main.ui.layer and main.still.layer > -8, "under the words and over the place: %d" % main.still.layer)
	check(not main.attract.on and not main.session.running, "nobody skates behind it")
	var w := await _words()
	check(w.has("EVERY") and w.has("SKATER") and w.has("Two-minute run") and w.has("Settings"), "the title says what it says: %s" % str(w))
	check(not w.any(func(x): return x.to_lower().contains("ready")), "and nothing of what goes on behind it: %s" % str(w))
	# it stands still
	var a: Array = []
	for i in 40:
		await tree.process_frame
		a.append([main.still.alpha(), main.still.box().get_global_rect()])
	check(a.all(func(x): return x == a[0]), "it does not move and does not blink")


func test_its_pages_answer() -> void:
	await _answers()


## ... and when he has been put there, and only the looks of the place are not.
func test_its_pages_answer_when_he_is_there() -> void:
	far.he = true
	await _answers(true)


func _answers(he := false) -> void:
	await _game()
	far.he = he
	for i in 120:
		await tree.process_frame
		if not he or main.session.embodied:
			break
	await _f(4)
	check(main.session.embodied == he, "(he is %s)" % ("there" if he else "not there"))
	for p: Array in [["settings", "settings"], ["controls", "howto"], ["place", "place"], ["credits", "credits"]]:
		await _choose(p[0])
		check(main.mode == p[1] and main.screens.page == p[1], "%s: %s, %s" % [p[0], main.mode, main.screens.page])
		check(main.still != null and main.still.alpha() > 0.999, "%s: over the picture" % p[0])
		var w := await _words()
		check(p[0] == "place" or not w.is_empty(), "%s has words" % p[0])
		check(not w.any(func(x): return x.begins_with("Getting ready")), "%s: nobody has asked to skate" % p[0])
		await _f(12)
		await _tap("esc")
		check(main.mode == "title" and main.screens.page == "title", "and back from %s: %s" % [p[0], main.mode])
	# something is set, and it stays
	await _choose("settings")
	var was: String = main.settings.lessons
	main._settings_key("lessons:+")
	check(main.settings.lessons != was, "a setting can be changed: %s" % main.settings.lessons)
	main._settings_key("lessons:-")
	main._on_chosen("cancel")
	await _f(4)
	# another start can be chosen; there is no going to look at it yet
	if main.starts().size() > 1:
		main._on_chosen("run:+")
		await _f(3)
		check(main.seen_start.is_empty() and main.still.alpha() > 0.999, "another start is chosen by its name")


func test_who_wants_to_skate_sees_the_controls_and_it_begins_by_itself() -> void:
	await _game()
	await _choose("run")
	check(main.mode == "howto" and main.screens.before_run, "the controls: %s" % main.mode)
	far.progress = 0.2
	await _f(30)
	var w := await _words()
	check(w.any(func(x): return x.begins_with("Getting ready")), "it says what is waited for: %s" % str(w))
	check(not w.any(func(x): return x.begins_with("Press ") and x.contains("to skate")), "and not to press something that does nothing: %s" % str(w))
	check(w.has("Hold it, then let go"), "on the card that stands before a run: %s" % str(w))
	# it goes forward, and only forward, in steps, and stands between them (what moves all the time is seen to stop when a picture takes seconds, as one does on a first start, and looks
	# like a crash: the coordinator's word of Nov 28; it crept before and this asked for less than 0.03 in a picture); nothing pulses
	var at: Array = []
	var seen: Array = []
	for i in 240:
		far.progress = [0.2, 0.5, 0.45, 0.8][i / 60] + 0.0007 * (i % 60)
		await tree.process_frame
		at.append(main.screens.how_far)
		seen.append(main.screens._go.modulate.a)
	var back := 0.0
	for i in range(1, at.size()):
		back = maxf(back, at[i - 1] - at[i])
	check(back <= 0.0, "it never goes back: %.4f" % back)
	var steps: Array = []
	for x in at:
		if not steps.has(x):
			steps.append(x)
	check(steps.size() <= 12 and steps.size() >= 3, "in steps: %s" % str(steps))
	check(steps.all(func(x): return is_equal_approx(fposmod(x * 12.0 + 0.0001, 1.0), 0.0001) or absf(x * 12.0 - roundf(x * 12.0)) < 0.001), "of a twelfth: %s" % str(steps))
	var moved := 0
	for i in range(1, at.size()):
		moved += int(at[i] != at[i - 1])
	check(moved == steps.size() - 1, "and it stands still between them: %d pictures in which it moved" % moved)
	check(at[-1] > 0.75 and at[0] < 0.25, "from %.2f to %.2f" % [at[0], at[-1]])
	check(seen.all(func(x): return is_equal_approx(x, seen[0])) and seen[0] > 0.8, "and stands there calmly: %s" % str([seen.min(), seen.max()]))
	# Enter does nothing yet
	await _f(10)
	await _tap("enter")
	check(main.mode == "howto", "Enter does not begin what is not there: %s" % main.mode)
	var card: int = main.scores.card
	check(not main.session.embodied, "(he is not there either)")
	far.he = true
	var parts := 0
	for i in 60:
		await tree.process_frame
		parts += int(main.session.anim != null and not main.session.embodied)
		if main.session.embodied:
			break
	check(main.session.embodied and main.mode == "howto", "he comes first: %s" % main.mode)
	check(parts >= 3, "in pieces, a picture at least between: %d" % parts)
	far.progress = 1.0
	far.ready = true
	var n := 0
	var was := 1.0
	var blinks := 0
	while main.mode == "howto" and n < 200:
		await tree.process_frame
		n += 1
		if main.still != null:
			blinks += int(main.still.alpha() > was + 0.001)
			was = main.still.alpha()
	check(main.mode == "run", "and then it begins by itself: %s after %d pictures" % [main.mode, n])
	check(n >= 20 and n <= 90, "in a second, not at once: %d pictures" % n)
	check(int(main.scores.card) == card + 1, "the card has been seen")
	check(main.still == null, "and a run is a straight cut")
	check(main.session.running and main.session.score.time_left > 119.0, "with all of its two minutes: %.1f" % main.session.score.time_left)
	for i in 60:
		await tree.process_frame
		if main.still != null:
			blinks += int(main.still.alpha() > was + 0.001)
			was = main.still.alpha()
	check(main.still == null, "the picture has gone")
	check(blinks == 0, "and it went without coming back: %d" % blinks)
	check(main.session.cam.current, "what is seen is the run")
	check(main.screens.how_far < 0.0, "(nothing is waited for)")


## The whole list of keys can be asked for, as on any card, and says it too.
func test_the_whole_list_too() -> void:
	await _game()
	await _choose("run")
	main._on_chosen("whole")
	far.progress = 0.4
	await _f(30)
	var w := await _words()
	check(main.screens.whole and w.any(func(x): return x.begins_with("Getting ready")) and not w.any(func(x): return x.begins_with("Press ") and x.contains("to skate")), "%s" % str(w.slice(-4)))
	far.ready = true
	far.he = true
	for i in 120:
		await tree.process_frame
		if main.mode == "run":
			break
	check(main.mode == "run", "it begins from there too")


func test_who_goes_back_is_not_put_on_a_board() -> void:
	await _game()
	await _choose("run")
	await _f(12)
	await _tap("esc")
	check(main.mode == "title" and main.want.is_empty(), "back on the title: %s" % main.mode)
	far.progress = 1.0
	far.ready = true
	far.he = true
	var a: Array = []
	for i in 150:
		await tree.process_frame
		a.append(main.still.alpha() if main.still != null else 0.0)
	check(main.mode == "title" and main.placed, "there he stays: %s" % main.mode)
	check(main.still == null, "the picture has made room for the place")
	check(main.attract.on or main.attract.list.is_empty(), "and somebody skates behind it")
	var up := 0.0
	var step := 0.0
	for i in range(1, a.size()):
		up = maxf(up, a[i] - a[i - 1])
		step = maxf(step, a[i - 1] - a[i])
	check(up <= 0.0001 and step < 0.06, "little by little: %.3f at most in a picture, %.3f back" % [step, up])
	check(main.title_cam.current, "what is seen is what the title shows")
	# and the run begins as ever
	main.scores.card = 3
	await _choose("run")
	check(main.mode == "run", "who has seen the card skates at once: %s" % main.mode)


func test_practice_and_a_place_of_the_plan() -> void:
	await _game()
	await _choose("practice")
	check(main.mode == "howto" and main.screens.before_run, "practice waits on the card too: %s" % main.mode)
	far.ready = true
	far.he = true
	for i in 120:
		await tree.process_frame
		if main.mode == "practice":
			break
	check(main.mode == "practice", "and begins: %s" % main.mode)


func test_a_place_of_the_plan() -> void:
	await _game()
	var at := {"id": "x", "name": "There", "pos": [3.0, 0.0, 5.0], "dir": [0, 0, -1], "speed": 4.0}
	main._open_place("title")
	await _f(3)
	main._start_at(at, "practice")
	await _f(3)
	check(main.mode == "howto" and main.screens.before_run, "on the card: %s" % main.mode)
	await _f(12)
	await _tap("esc")
	check(main.mode == "title", "back from it is the title: %s" % main.mode)
	main._start_at(at, "practice")
	far.ready = true
	far.he = true
	for i in 120:
		await tree.process_frame
		if main.mode == "practice":
			break
	check(main.mode == "practice" and (main.session.sim.pos as Vector3).distance_to(Vector3(3, 0, 5)) < 2.5, "there: %s at %s" % [main.mode, main.session.sim.pos])


## A Mac that has it all: the loading page stands until everything is there, and then the title with the place.
func test_where_it_is_known_nothing_of_it_is_seen() -> void:
	main = null
	var seen := false
	await _game(true, false, "nothing", 1)
	for i in 90:
		await tree.process_frame
		seen = seen or main.still != null or main.mode != "boot"
	check(not seen and main.screens.page == "boot", "the loading page stands: %s" % main.mode)
	var was: float = main.screens.progress
	far.progress = 0.6
	await _f(4)
	check(main.screens.progress > was, "and says how far it is: %.2f, %.2f" % [was, main.screens.progress])
	far.ready = true
	far.he = true
	for i in 30:
		await tree.process_frame
		seen = seen or main.still != null
	check(main.mode == "title" and main.placed and not seen, "then the title, with the place and no picture over it: %s" % main.mode)


## It was known, and yet it takes long (the system threw away what it had made): nobody waits before a black page for longer than that.
func test_where_it_was_known_and_takes_long() -> void:
	await _game(true, false, "nothing", 1)
	await _f(20)
	check(main.mode == "boot", "(%s)" % main.mode)
	main.long_ms = 0
	await _f(20)
	check(main.mode == "title" and not main.placed and main.still != null, "the title over the picture: %s" % main.mode)
	far.ready = true
	far.he = true
	await _f(150)
	check(main.mode == "title" and main.placed and main.still == null, "and then the place")


## What the interface needs is made ready before the title is there (no page of it waits for a sign of its type).
func test_the_interface_is_ready_before() -> void:
	var took := await _game(false, true)
	check(took >= 0 and main.warm != null and main.warm.over and not main.placed, "made ready, then the title: %d" % took)
	await _f(3)
	check(not main.warm.covers(), "nothing covers it")
	check(Warm.is_first(main.settings), "that all is known is kept when all is there")
	far.ready = true
	far.he = true
	await _f(10)
	check(not Warm.is_first(main.settings), "then it is")


## A recording, a driven game, a film: nothing of this.
func test_where_pictures_are_counted_all_is_as_it_was() -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	check(main.mode == "title" and main.placed and main.still == null and main.screens.how_far < 0.0, "the place is there with the title")
	main.scores.card = 0
	await _choose("run")
	var w := await _words()
	check(main.mode == "howto" and w.any(func(x): return x.begins_with("Press ") and x.contains("to skate")), "the card asks for a key: %s" % str(w))
	await _f(60)
	check(main.mode == "howto", "and waits for it: %s" % main.mode)


## The place comes where it was in the picture: the camera stands where that was taken and sees as much of it as the window shows of it.
func test_the_picture_comes_to_life() -> void:
	const Still := preload("res://src/ui/still.gd")
	var views: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../tools/ui/still_views.json")))
	var v: Array = views[0]
	check(Still.EYE.is_equal_approx(Vector3(v[1][0], v[1][1], v[1][2])) and Still.AT.is_equal_approx(Vector3(v[2][0], v[2][1], v[2][2])) and is_equal_approx(Still.FOV, v[3]) and is_equal_approx(Still.SHIFT, v[4]), "where it was taken from: %s" % str(v))
	await _game()
	var pic: Texture2D = main.still.picture()
	check(is_equal_approx(float(pic.get_width()) / pic.get_height(), Still.WIDE), "its shape: %s" % pic.get_size())
	# (what is seen at the middle of the window's edges is what lies there in the picture)
	for w: Vector2 in [Vector2(1920, 1080), Vector2(1440, 900), Vector2(3024, 1964), Vector2(1280, 1024)]:
		var c := Camera3D.new()
		holder.add_child(c)
		Still.stand(c, w)
		var high := minf(1.0, Still.WIDE / (w.x / w.y))
		near(tan(deg_to_rad(c.fov) * 0.5), tan(deg_to_rad(Still.FOV) * 0.5) * high, 0.0001, "%s" % w)
		c.queue_free()
	far.he = true
	far.ready = true
	var seen := 0
	for i in 200:
		await tree.process_frame
		if main.still != null and main.still.alpha() < 0.98:
			seen += 1
			check(main.title_cam.current and main.title_cam.global_position.distance_to(Still.EYE) < 0.01, "while it goes the camera stands there: %s" % main.title_cam.global_position)
		if main.still == null:
			break
	check(seen > 40, "little by little: %d pictures" % seen)


## Who skates meanwhile has nothing of the picture over his run.
func test_a_run_in_the_middle_of_it() -> void:
	await _game()
	main.scores.card = 2
	far.he = true
	far.ready = true
	for i in 60:
		await tree.process_frame
		if main.still != null and main.still.alpha() < 0.8:
			break
	check(main.still != null and main.placed, "(it is going)")
	await _choose("run")
	check(main.mode == "run", "the run: %s" % main.mode)
	check(main.still == null and main.session.cam.current and not main.attract.on, "nothing of it is left in it: a straight cut")


## Something is made that the machine does nothing else in for a while. Whoever pressed something before it sees that it was taken: the long piece waits until it is drawn.
func test_a_key_is_seen_before_anything_long() -> void:
	await _game()
	await _f(30)
	far.he = true
	for i in 120:
		await tree.process_frame
		if main.session.embodied:
			break
	await _f(30)
	var was: int = main.screens.sel
	far.began = 0
	far.long = 400
	drive.send_key("s", true)
	var pressed: int = Engine.get_process_frames()
	await _f(3)
	drive.send_key("s", false)
	var moved := -1
	var held_back := false
	for i in 80:
		await tree.process_frame
		if main.screens.sel != was and moved < 0:
			moved = Engine.get_process_frames()
		held_back = held_back or moved > 0 and int(far.began) == 0
		if int(far.began) > 0:
			break
	check(moved > 0, "the cursor moved")
	check(int(far.began) > 0 and held_back, "the long piece came after it, not before: began %d, moved %d, pressed %d" % [int(far.began), moved, pressed])
	check(int(far.began) - moved >= 2, "the picture with it was drawn first: %d" % (int(far.began) - moved))
	# but it is not put off for ever by somebody who does not stop
	var pics := 0
	far.began = 0
	far.long = 10
	while int(far.began) == 0 and pics < 240:
		drive.send_key("s", true)
		await _f(2)
		drive.send_key("s", false)
		await _f(2)
		pics += 4
	check(int(far.began) > 0 and pics < 60, "not for longer than half a second: %d pictures" % pics)


func test_what_may_begin() -> void:
	await _game()
	main.untouched = 0.0
	check(not main.may_go(), "not while somebody has just pressed something")
	main.untouched = 1.0
	main.screens.t = 1.0
	check(main.may_go(), "in quiet it may")
	main.screens.t = 0.0
	check(not main.may_go(), "nor in the picture in which a page comes")


## The title has just come, and the first thing that is made takes seconds in one picture: it waits for the first press and for its answer to be seen, or for four seconds.
func test_the_first_press_is_answered_before_anything_is_made() -> void:
	drive = tree.root.get_node_or_null("Drive")
	for pressed_at: int in [-1, 40]:
		far = {"ready": false, "progress": 0.0, "he": true, "wait": true}
		main = (load("res://src/main.tscn") as PackedScene).instantiate()
		main.set("stage_name", "lot")
		main.set("save_scores", false)
		main.set("fake", far)
		holder.add_child(main)
		for i in 1500:
			if main.mode == "title":
				break
			await tree.process_frame
		var was: int = main.screens.sel
		var n := 0
		while not main.session.embodied and n < 400:
			await tree.process_frame
			n += 1
			if n == pressed_at:
				drive.send_key("s", true)
				await tree.process_frame
				drive.send_key("s", false)
		if pressed_at < 0:
			check(n > 225 and n < 300, "nobody presses: after four seconds: %d pictures" % n)
		else:
			check(n > pressed_at + 12 and n < pressed_at + 60, "somebody presses after %d: after a quarter of a second of quiet: %d pictures" % [pressed_at, n])
			check(main.screens.sel != was, "and the cursor has moved")
		main.queue_free()
		main = null
		for i in 4:
			await tree.process_frame
