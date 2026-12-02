extends TestCase
## The menus answer too: a knock of a wheel as the cursor goes on, a tail set down for what is chosen, softer for the way back, a pop as a run begins. Recordings of
## skateboards like everything else, and under the music. Written before game/src/audio/menu_sound.gd.

const FRAME := 1.0 / 60.0


class Page extends Node:
	signal chosen(id: String)
	var page := "title"
	var sel := 0


class Stand extends Node:
	var mode := "title"
	var screens := Page.new()


func _menus() -> Array:
	var m := Stand.new()
	holder.add_child(m)
	m.add_child(m.screens)
	var s := MenuSound.new()
	m.add_child(s)
	await tree.process_frame
	s._process(FRAME)
	return [m, s]


func test_the_cursor_is_heard() -> void:
	var a := await _menus()
	var m: Stand = a[0]
	var s: MenuSound = a[1]
	if s.takes.is_empty():
		info.skipped = "no library"
		return
	s.played.clear()
	for i in 3:
		m.screens.sel += 1
		for k in 8:
			s._process(FRAME)
	check(s.played.map(func(p): return p.what) == ["move", "move", "move"], "three steps of the cursor: %s" % [s.played])
	check(s.played[0].file != s.played[1].file, "the same recording twice running")
	# a mouse that goes over a list is not a rattle
	s.played.clear()
	for i in 12:
		m.screens.sel += 1
		s._process(FRAME)
	check(s.played.size() <= 6, "twelve lines in a fifth of a second are %d knocks" % s.played.size())
	m.queue_free()


func test_what_is_chosen_is_heard() -> void:
	var a := await _menus()
	var m: Stand = a[0]
	var s: MenuSound = a[1]
	if s.takes.is_empty():
		info.skipped = "no library"
		return
	var got: Array = []
	for id: String in ["settings", "music:+", "cancel"]:
		s.played.clear()
		m.screens.chosen.emit(id)
		if id == "settings":
			m.screens.page = "settings"
			m.screens.sel = 0
		for k in 10:
			s._process(FRAME)
		got.append(s.played.map(func(p): return p.what))
	check(got == [["choose"], ["move"], ["back"]], "a page, a setting, back: %s" % [got])
	# a run begins: the page is gone
	s.played.clear()
	m.screens.chosen.emit("run")
	m.screens.page = ""
	for k in 10:
		s._process(FRAME)
	check(s.played.map(func(p): return p.what) == ["go"], "a run begins: %s" % [s.played.map(func(p): return p.what)])
	m.queue_free()


## Every one of them is skateboarding, softer than a pop of a run and on the bus whose volume is that of the skating.
func test_they_are_recordings_and_soft() -> void:
	var a := await _menus()
	var s: MenuSound = a[1]
	if s.takes.is_empty():
		info.skipped = "no library"
		return
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sfx_manifest.json"))
	var real := {}
	for f in m.files:
		real[f.file] = [bool(f.get("skating", false)), float(f.get("peak_dbfs", 0.0))]
	for what: String in MenuSound.WHAT:
		check(not s.takes[what].is_empty(), "nothing for %s" % what)
		for t: Dictionary in s.takes[what]:
			check(real[t.file][0], "%s is no skateboarding" % t.file)
			check(float(MenuSound.WHAT[what].db) + float(real[t.file][1]) < -11.0, "%s is loud" % what)
	for p in s.find_children("*", "AudioStreamPlayer", true, false):
		check(p.bus == "Skate", "on bus %s" % p.bus)
	a[0].queue_free()
