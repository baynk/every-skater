extends TestCase
## A line that is worth showing can be kept and watched again, also after the game has been started anew: the film of it goes into a file, and
## comes back as it was. (The rehearsal: "Show somebody the replay of the 7,505 line. I found no way to keep it.") Written before it.

const Keepsakes := preload("res://src/game/keepsakes.gd")
const DIR := "user://kept_test"

var n := 0
var main: Node
var drive: Node


func _clean() -> void:
	var d := DirAccess.open(DIR)
	if d != null:
		for f in d.get_files():
			d.remove(f)


func finish() -> void:
	_clean()
	Controls.last_device_pad = false
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _bot(inp: SimInput, _dt: float) -> void:
	n += 1
	var t := n / 120.0
	var k := fmod(t, 3.1)
	inp.clear()
	inp.pop = k > 0.4 and k < 0.8
	inp.flip = k > 0.86 and k < 1.0
	inp.lock = k > 1.0 and k < 1.9
	inp.x = 0.4 * sin(t * 0.8)


func _session() -> Session:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	n = 0
	s.ext = _bot
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	return s


func _chest(s: Session) -> Vector3:
	return s.anim.global_transform * s.anim.skel.get_bone_global_pose(s.anim.rig.idx[RiderRig.CHEST]).origin


func test_a_film_comes_back_as_it_was() -> void:
	_clean()
	var s := await _session()
	await _f(60 * 9)
	var clip := s.replay.last_clip(6.0)
	clip.title = "The best line of the run"
	clip.line = {"value": 7505, "base": 1501, "mult": 5, "lost": false, "why": "", "items": [], "spots": [1, 2]}
	var was: Array = []
	s.replay.start(clip)
	for k in 20:
		var t: float = clip.t0 + (clip.t1 - clip.t0) * k / 19.0
		s.film.show(t)
		was.append([t, _chest(s), s.anim.board.global_transform.origin, s.film.camera.origin])
	s.replay.stop()
	var events := s.film.between(clip.t0, clip.t1).size()
	var kept := Keepsakes.new()
	kept.dir = DIR
	var id := kept.keep(s.film, clip, {"start": "Headworks"})
	check(id != "", "it is kept")
	check(kept.list().size() == 1, "there is one: %s" % str(kept.list()))
	var e: Dictionary = kept.list()[0]
	check(int(e.value) == 7505 and e.start == "Headworks" and absf(float(e.secs) - float(clip.t1 - clip.t0)) < 0.1 and int(e.tricks) == clip.items.size(), "what it is: %s" % str(e))
	var bytes := FileAccess.open(DIR.path_join(id + ".film"), FileAccess.READ).get_length()
	info["kB"] = bytes / 1024
	check(bytes < 4 * 1024 * 1024, "in a file of %d kB" % (bytes / 1024))
	# somebody else, who has skated something else since
	var other := Keepsakes.new()
	other.dir = DIR
	s.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	s.begin({"pos": [14.0, 0.0, 24.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	await _f(60)
	var c := other.bring(id, s.film)
	check(not c.is_empty() and c.title == clip.title and int(c.line.value) == 7505 and c.items.size() == clip.items.size(), "it is there again: %s" % str(c.keys()))
	check(s.film.between(c.t0, c.t1).size() == events, "with what was heard: %d of %d" % [s.film.between(c.t0, c.t1).size(), events])
	check(s.replay.start(c), "and can be watched")
	var worst := 0.0
	for w: Array in was:
		s.film.show(float(w[0]))
		worst = maxf(worst, _chest(s).distance_to(w[1]))
		worst = maxf(worst, s.anim.board.global_transform.origin.distance_to(w[2]))
		worst = maxf(worst, s.film.camera.origin.distance_to(w[3]))
	check(worst < 0.002, "as it was drawn: %.4f m" % worst)
	s.replay.stop()
	# let go of
	other.drop(id)
	check(other.list().is_empty() and not FileAccess.file_exists(DIR.path_join(id + ".film")), "gone")


func test_what_cannot_be_read_is_not_shown() -> void:
	_clean()
	var s := await _session()
	await _f(60 * 5)
	var clip := s.replay.last_clip(4.0)
	var kept := Keepsakes.new()
	kept.dir = DIR
	var a := kept.keep(s.film, clip, {})
	var b := kept.keep(s.film, clip, {})
	check(a != b and kept.list().size() == 2, "two of them: %s" % str(kept.list()))
	var f := FileAccess.open(DIR.path_join(a + ".film"), FileAccess.WRITE)
	f.store_string("nothing")
	f.close()
	check(kept.bring(a, s.film).is_empty(), "spoilt: nothing")
	check(not kept.bring(b, s.film).is_empty(), "the other one is whole")
	# of a body that is put together otherwise
	s.film._size += 4
	check(kept.bring(b, s.film).is_empty(), "made by another version: nothing")
	s.film._size -= 4
	# no more than there is room for: the oldest goes... but is never taken away by itself: it says so
	kept.most = 2
	check(kept.keep(s.film, clip, {}) == "" and kept.full(), "full: it says so")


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
	check(main.keepsakes.dir == Keepsakes.DIR + "_not_saved", "not the player's own: %s" % main.keepsakes.dir)
	main.keepsakes.dir = DIR
	await _f(10)


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(6)


func _written() -> Array:
	Ink.spy = []
	main.screens.redraw_all()
	main.watch.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.3).map(func(x): return String(x[0]))
	Ink.spy = null
	return w


## Where nothing is to be kept (tests, a game that is driven from outside) the player's own lines are left alone.
func test_the_players_own_are_left_alone() -> void:
	drive = tree.root.get_node_or_null("Drive")
	for save: bool in [false, true]:
		var m: Node = (load("res://src/main.tscn") as PackedScene).instantiate()
		m.set("stage_name", "lot")
		m.set("save_scores", false)
		check(m.kept_dir(save) == (Keepsakes.DIR if save else Keepsakes.DIR + "_not_saved"), "%s: %s" % [str(save), m.kept_dir(save)])
		m.free()
	await _game()
	check(main.keepsakes.dir == DIR or main.keepsakes.dir != Keepsakes.DIR, "not the player's: %s" % main.keepsakes.dir)


## In the game: while it is watched F keeps it, the title leads to what is kept, Enter watches it, and back.
func test_in_the_game() -> void:
	_clean()
	await _game()
	check(not main.screens.items.any(func(x): return x.id == "kept"), "with nothing kept there is nothing about it on the title")
	main.go("run")
	main.session.ext = _bot
	await _f(60 * 8)
	main.go("pause")
	await _f(12)
	main._on_chosen("last")
	await _f(6)
	check(main.mode == "watch", "the last seconds are watched: %s" % main.mode)
	check((await _written()).has("keep it"), "the keys say so: %s" % str(await _written()))
	await _tap("f")
	check(main.keepsakes.list().size() == 1, "kept: %s" % str(main.keepsakes.list()))
	check((await _written()).has("kept"), "and it says so: %s" % str(await _written()))
	await _tap("f")
	check(main.keepsakes.list().size() == 1, "once")
	await _tap("esc")
	main.go("title")
	await _f(12)
	var at: int = main.screens.items.map(func(i): return i.id).find("kept")
	check(at > 0, "the title leads to it: %s" % str(main.screens.items.map(func(i): return i.id)))
	for k in at:
		await _tap("s")
	await _tap("enter")
	await _f(12)
	check(main.mode == "kept" and main.screens.items.size() == 1, "the page: %s" % main.mode)
	await _tap("enter")
	await _f(30)
	check(main.mode == "watch" and main.session.replay.on and main.session.anim.visible, "it is watched: %s" % main.mode)
	check(not (await _written()).has("keep it"), "what is kept is not kept again")
	await _tap("esc")
	await _f(6)
	check(main.mode == "kept" and not main.session.replay.on, "back to the page: %s" % main.mode)
	await _tap("f")
	check(main.keepsakes.list().size() == 1, "F asks first")
	await _tap("f")
	check(main.keepsakes.list().is_empty(), "and then it is let go of")
	await _tap("esc")
	await _f(6)
	check(main.mode == "title", "back: %s" % main.mode)
	main.go("run")
	await _f(30)
	check(main.mode == "run" and main.session.running and not main.session.film.closed, "and a run is a run")
