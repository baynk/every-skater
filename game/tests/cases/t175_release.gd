extends TestCase
## What a released game takes of its command line, and what its pack has not: the test lot and the bare first shapes of the level.


func test_a_release_has_no_stage_of_the_tests() -> void:
	var m: GDScript = load("res://src/main.gd")
	check(m.asked_stage("lot", true) == "lot", "a build for us takes it")
	check(m.asked_stage("lot", false) == "", "a release does not")
	check(m.asked_stage("", true) == "", "none is none")


func test_a_level_without_its_bare_shapes_loads() -> void:
	# (a level in a folder where there is no vis: no error is written, nothing is drawn)
	var l := Level.new()
	var d := "user://no_vis_%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(d)
	l.dir = d
	l._load_visuals()
	check(l.get_node_or_null("Visuals") != null, "its node is there")
	check(l.get_node("Visuals").get_child_count() == 0, "and empty")
	l.free()
	DirAccess.remove_absolute(d)
