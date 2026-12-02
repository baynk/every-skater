extends TestCase
## Behind the title somebody skates: tapes that are kept with the game, in turn, seen by the game's own camera with him where no words are,
## and the place by itself between two of them. It is nobody's run: nothing is counted, learned, kept or felt. Written before it.

const Attract := preload("res://src/game/attract.gd")

var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
	Rumble.last = []
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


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
	await _f(10)


## Somebody rolls from the start and does what `does` says ({tick: [x, buttons]}), and where he was in every tick.
func _tape(seconds: float, does := {}, z := 12.0) -> Dictionary:
	var at := {"pos": [0.6, 0.0, z], "dir": [0, 0, -1], "speed": 5.0}
	var s: Session = main.session
	var bytes := PackedByteArray()
	var path: Array = []
	var n := [0]
	var now := [SimInput.new()]
	s.begin(at, 120.0)
	# (the title's rides are tapes without a word of their speed: Usual, t180. This one is ridden as they were.)
	s.sim.fast = false
	s.ext = func(inp: SimInput, _dt: float) -> void:
		path.append(s.sim.pos)
		inp.clear()
		for k: int in does:
			if n[0] >= k and n[0] < k + int(does[k][1]):
				inp.set(String(does[k][0]), true)
		Session.pack(inp, bytes)
		n[0] += 1
	while n[0] < int(seconds * 120.0):
		await tree.process_frame
	s.ext = Callable()
	s.running = false
	bytes.resize(int(seconds * 120.0) * 3)
	return {"at": at, "tape": bytes, "from": 0.0, "to": seconds, "path": path}


## ... a jump in the first second.
func _jump(seconds := 4.0) -> Dictionary:
	return await _tape(seconds, {60: ["pop", 40]})


func _where() -> Vector3:
	return main.session.sim.pos


func test_somebody_skates_behind_the_title() -> void:
	await _game()
	var a := await _jump()
	main.attract.list = [a]
	main.go("title")
	await _f(2)
	var s: Session = main.session
	check(main.attract.on and main.attract.playing == 0 and s.running and s.anim.visible, "he is there at once")
	check(not main.hud.visible and main.screens.visible and main.screens.page == "title", "the title and nothing else of the game's words")
	var air := 0
	var same := 0
	for i in 60 * 3:
		await tree.process_frame
		same += int((a.path[mini(s.ticks, a.path.size() - 1)] as Vector3).distance_to(_where()) < 0.0005)
		air += int(s.sim.state == SkaterSim.S.AIR)
		var c: Camera3D = main.get_viewport().get_camera_3d()
		if i > 10 and i % 30 == 0:
			check(c != null and c.global_position.distance_to(s.cam.global_position) < 0.001 and absf(c.fov - s.cam.fov) < 0.01, "%d: seen from where the game's camera is" % i)
			var chest: Vector3 = s.anim.global_transform * s.anim.rig.bone_global(RiderRig.CHEST).origin
			var x := c.unproject_position(chest).x / c.get_viewport().get_visible_rect().size.x
			check(x > 0.60 and x < 0.76, "%d: he is right of the words: %.2f of the width" % [i, x])
	check(same > 60 * 3 - 4, "he goes where he went then: %d of %d pictures" % [same, 60 * 3])
	check(air > 10, "and jumps where he jumped: %d pictures in the air" % air)


func test_nothing_of_it_counts() -> void:
	await _game()
	var a := await _jump(9.0)
	main.attract.list = [a]
	var s: Session = main.session
	Controls.last_device_pad = true
	Rumble.last = []
	main.go("title")
	await _f(30)
	var before := JSON.stringify(main.scores)
	var known := str(main.coach.known)
	var saves: int = main.saves
	var sc: LineScore = s.score
	await _f(60)
	for g: int in [1, 2, 3, 4, 5]:
		sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": s.sim.pos, "t": 0.0})
		sc.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": g})
	sc.gaps_landed.append("A gap")
	sc.gaps_banked.append("A gap")
	s._tell()
	await _f(2)
	sc.bank()
	s._tell()
	await _f(90)
	check(sc.lines.size() > 0, "(a line was banked)")
	check(str(main.coach.known) == known and main.coach.late == 0, "no lesson is done by it: %s" % str(main.coach.known))
	check(Rumble.last.is_empty(), "nothing is felt: %s" % str(Rumble.last))
	check(s.goals.got.is_empty() and s.goals.fresh.is_empty() and main.hud.notices.is_empty(), "no goal is done by it: %s" % str(s.goals.got))
	main._on_chosen("place")
	await _f(5)
	main._on_chosen("cancel")
	await _f(5)
	main._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(JSON.stringify(main.scores) == before, "nothing is kept: %s" % JSON.stringify(main.scores).left(300))
	check(main.mode == "title" and main.attract.on, "(it goes on: %s)" % main.mode)
	check(main.saves - saves <= 1, "nor written: %d times" % (main.saves - saves))
	main.go("run")
	await _f(5)
	check(sc.total == 0 and sc.lines.is_empty() and sc.gaps_banked.is_empty() and not sc.open and sc.time_left > 119.0, "a run begins with nothing: %d, %.1f s" % [sc.total, sc.time_left])
	check(not main.attract.on and s.playing.is_empty() and s.listening and not sc.free, "and is his own")
	check(_where().distance_to(Vector3(0.6, 0.0, 12.0)) < 1.0, "from its start: %s" % str(_where()))
	check(main.get_viewport().get_camera_3d() == s.cam, "seen as it is skated")
	check(not s.cam.keeps_mid, "and looked past: it is only behind the title that he keeps the middle")
	main._note_found()
	check(JSON.stringify(main.scores) == before, "still nothing is kept: %s" % JSON.stringify(main.scores).left(300))
	# (what he does himself counts as ever)
	sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": 2, "pos": s.sim.pos, "t": 0.0})
	sc.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": 2})
	s._tell()
	sc.bank()
	main._note_found()
	check((main.scores.spots as Dictionary).keys() == ["2"], "his own line counts: %s" % str(main.scores.spots))


func test_in_turn_and_the_place_between() -> void:
	await _game()
	var a := await _tape(2.0)
	var b := await _tape(2.0, {}, 4.0)
	main.attract.list = [a, b]
	main.go("title")
	var turns: Array = []
	var still := 0
	var cams := true
	var dark := 0.0
	var first := -1
	var was := -2
	for i in int(60.0 * (2.0 * (2.0 + Attract.STILL) + 1.0)):
		await tree.process_frame
		var p: int = main.attract.playing
		dark = maxf(dark, main.cut.darkness())
		if p != was:
			turns.append(p)
			was = p
			if p == 0 and first < 0:
				first = i
		if p < 0:
			still += int(first >= 0)
			cams = cams and not main.session.anim.visible and main.get_viewport().get_camera_3d() == main.title_cam and main.title_cam.global_position.distance_to(main.session.cam.global_position) > 0.5
	check(turns == [-1, 0, -1, 1, -1, 0], "one after the other, the place between them, and round again: %s" % str(turns))
	check(first <= 3, "the first is there at once: %d pictures" % first)
	check(dark <= 0.0, "with a straight cut, nothing dark between them: %.2f" % dark)
	check(absf(still - 2.0 * 60.0 * Attract.STILL) < 12.0, "the place has its time: %d pictures" % still)
	check(cams, "and is by itself then, seen from its own cameras")


func test_a_part_of_a_tape() -> void:
	await _game()
	var a := await _jump(6.0)
	a.from = 3.0
	a.to = 5.0
	main.attract.list = [a]
	var s: Session = main.session
	var heard: Array = []
	s.happened.connect(func(e: Dictionary) -> void: heard.append([main.attract.playing, e.e]))
	main.go("title")
	var first := -1
	var seen := 0
	var most := 0
	var last := 0
	for i in 60 * 20:
		await tree.process_frame
		if main.attract.playing < 0:
			if first >= 0:
				break
			most = maxi(most, s.ticks - last)
			last = s.ticks
			check(not s.anim.visible, "nobody is seen before it")
			if failures.size() > 2:
				return
			continue
		if first < 0:
			first = s.ticks
			check(heard.is_empty(), "and nothing is heard of what comes before: %s" % str(heard))
		seen += 1
		check((a.path[mini(s.ticks, a.path.size() - 1)] as Vector3).distance_to(_where()) < 0.0005, "he is where he was then")
		if failures.size() > 2:
			return
	check(first >= 360 and first <= 366, "it begins where it is to begin: tick %d" % first)
	check(absf(seen - (2.0 - Attract.LAST) * 60.0) < 5, "and is as long: %d pictures" % seen)
	check(most > 2 and most <= 14, "what comes before goes by quickly, but not in one picture: %d ticks in one" % most)


func test_one_that_falls_is_not_seen_again() -> void:
	await _game()
	var a := await _tape(3.0)
	var b := await _tape(3.0, {}, 4.0)
	main.attract.list = [a, b]
	main.go("title")
	await _f(40)
	check(main.attract.playing == 0, "(the first is seen)")
	main.test_bail()
	await _f(3)
	check(main.attract.playing < 0 and not main.session.anim.visible, "a tape that does not hold is gone at once")
	var turns := {}
	for i in 60 * 24:
		await tree.process_frame
		turns[main.attract.playing] = true
	check(turns.has(1) and not turns.has(0), "and does not come back: %s" % str(turns.keys()))
	main.session.begin(a.at, 120.0)
	check(not main.session.fall.active, "nobody lies there any more")


func test_pages_over_it() -> void:
	await _game()
	var a := await _tape(8.0)
	main.attract.list = [a]
	main.go("title")
	await _f(20)
	for id: String in ["settings", "credits", "controls", "place"]:
		main._on_chosen(id)
		await _f(12)
		check(main.mode != "title", "(%s is open)" % id)
		check(main.attract.on and main.session.running, "%s: it goes on behind the page" % id)
		main._on_chosen("cancel" if id != "settings" else "done")
		await _f(4)
		if main.mode != "title":
			main._on_chosen("cancel")
			await _f(4)
		check(main.mode == "title", "%s: back at the title: %s" % [id, main.mode])
		check(main.attract.playing == 0 and main.session.ticks > 20, "%s: where it was" % id)
	main._on_chosen("run")
	await _f(10)
	check(main.mode == "howto" and main.attract.on, "the card before a run stands over it too")
	main._on_chosen("accept")
	await _f(10)
	check(main.mode == "run" and not main.attract.on and main.session.playing.is_empty(), "then it is over")
	main.go("pause")
	await _f(5)
	main._on_chosen("settings")
	await _f(10)
	check(not main.attract.on and not main.session.running, "over a pause everything stands still")
	main._on_chosen("done")
	await _f(4)
	main._on_chosen("title")
	await _f(5)
	check(main.mode == "title" and main.attract.on and main.attract.playing == 0, "and at the title it begins again")
	main._on_chosen("practice")
	await _f(5)
	check(main.mode == "practice" and not main.attract.on and main.session.playing.is_empty() and main.session.listening, "practice is his own too")


## It lies behind the music.
func test_how_loud() -> void:
	await _game()
	var a := await _tape(4.0)
	var i := AudioServer.get_bus_index("Skate")
	main._apply_settings()
	var full := AudioServer.get_bus_volume_db(i)
	main.attract.list = [a]
	main.go("title")
	await _f(5)
	check(absf(AudioServer.get_bus_volume_db(i) - full - Attract.BACK) < 0.01, "the skating lies behind the music: %.1f and %.1f dB" % [AudioServer.get_bus_volume_db(i), full])
	main._apply_settings()
	check(absf(AudioServer.get_bus_volume_db(i) - full - Attract.BACK) < 0.01, "also when something is set")
	main.go("run")
	await _f(3)
	check(absf(AudioServer.get_bus_volume_db(i) - full) < 0.01, "and is as it was when he skates: %.1f" % AudioServer.get_bus_volume_db(i))


func test_without_tapes() -> void:
	await _game()
	main.attract.list = []
	main.go("title")
	await _f(30)
	check(not main.attract.on and not main.session.running and not main.session.anim.visible, "without tapes the title is the place by itself")
	check(main.get_viewport().get_camera_3d() == main.title_cam, "from its own cameras")


## The list as it is kept: what is not there, or cannot be read, is left out.
func test_the_list() -> void:
	await _game()
	var a := await _tape(2.0)
	var dir := OS.get_user_data_dir().path_join("title_test")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("one.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"at": a.at, "seconds": 120.0, "total": 0, "lines": [], "tape": Marshalls.raw_to_base64(a.tape)}))
	f.close()
	f = FileAccess.open(dir.path_join("broken.json"), FileAccess.WRITE)
	f.store_string("{no")
	f.close()
	f = FileAccess.open(dir.path_join("tapes.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"about": "x", "tapes": [{"file": "one.json"}, {"file": "gone.json"}, {"file": "broken.json"}, {"file": "one.json", "from": 0.5, "to": 1.5}, {"file": "one.json", "from": 1.8}]}))
	f.close()
	var got: Array = Attract.read(dir.path_join("tapes.json"))
	check(got.size() == 2, "two of five can be shown: %d" % got.size())
	if got.size() == 2:
		check(got[0].tape == a.tape and got[0].from == 0.0 and absf(got[0].to - 2.0) < 0.01, "whole: %s" % str(got[0].to))
		check(got[1].from == 0.5 and got[1].to == 1.5, "a part")
	check(Attract.read(dir.path_join("not there.json")).is_empty(), "no list, no tapes")
	for n: String in ["one.json", "broken.json", "tapes.json"]:
		DirAccess.remove_absolute(dir.path_join(n))
	DirAccess.remove_absolute(dir)
	# the game's own, if it has one
	for t: Dictionary in Attract.read(Attract.LIST):
		check(t.tape.size() >= int(t.to * 120.0) * 3 and t.to - t.from >= Attract.LEAST, "a tape of the game: %.1f to %.1f s" % [t.from, t.to])
