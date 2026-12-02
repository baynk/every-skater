extends TestCase
## What the graphics card needs is made beforehand, on threads: the engine makes it for the project's settings, so these are what is drawn with; and nothing is drawn before it is there.
## (What is made, and when, can only be counted with a card: tools/art/cold.py and firsts.py --load.)

const A := preload("res://src/art/art_director.gd")


func test_the_project_says_what_is_drawn() -> void:
	# the engine makes pipelines beforehand for the project's antialiasing, whatever the window's is
	var code := FileAccess.get_file_as_string("res://src/art/art_director.gd")
	check(code.contains("vp.msaa_3d = Viewport.MSAA_DISABLED"), "the window is drawn without")
	check(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) == Viewport.MSAA_DISABLED, "and the project says so")


# The share of the engine's threads that may make pipelines and whatever else is of little weight (game/project.godot has it, with the numbers). 0.9 was as quick as it gets and left the menu
# standing still for 32 s of a first start, 0.6 (22dd0be8, with this limit down to 0.5 to 0.7 and no reason) was 4 s later there and stood for 25. Three quarters: 62.1 s there and 27.5 s standing
# (rounds/04/world/row5). The limit is the one of before 22dd0be8.
func test_most_threads_make() -> void:
	between(float(ProjectSettings.get_setting("threading/worker_pool/low_priority_thread_ratio")), 0.7, 0.95, "the share of the threads that make pipelines")


func test_waits_for_what_the_engine_was_told() -> void:
	# low-priority work of somebody else's (as the engine's pipelines are) is over when made() is
	var left := [0]
	var lock := Mutex.new()
	var ids: Array[int] = []
	for i in 30:
		ids.append(WorkerThreadPool.add_task(func() -> void:
			OS.delay_msec(20)
			lock.lock()
			left[0] += 1
			lock.unlock(), false, "somebody's"))
	A.progress = 0.4
	await A.made(Engine.get_main_loop().root)
	check(left[0] == 30, "%d of 30 were done" % left[0])
	between(A.progress, 0.4, 0.7, "how far it is")
	for id in ids:
		WorkerThreadPool.wait_for_task_completion(id)


func test_forwards_only() -> void:
	A.progress = 0.95
	var a: Node3D = A.new()
	a.warmed = 0.2
	near(A.progress, 0.95, 0.001, "not back")
	a.warmed = 1.0
	near(A.progress, 1.0, 0.001, "all")
	a.free()


func test_a_primer_is_gone_again() -> void:
	A.primed = false
	var root: Window = Engine.get_main_loop().root
	var had := root.get_child_count()
	await A.prime(root)
	await Engine.get_main_loop().process_frame
	check(root.get_child_count() == had and A.primed, "nothing of it stays")
	var t := Time.get_ticks_msec()
	await A.prime(root)
	check(Time.get_ticks_msec() - t < 5, "and only once")


func test_he_is_read_on_a_thread() -> void:
	Hero.ask()
	var a: Skeleton3D = await Hero.built()
	var b: Skeleton3D = Hero.build()
	check(a != null and b != null and a.get_bone_count() == b.get_bone_count() and a.get_child_count() == b.get_child_count(), "the same figure")
	a.free()
	b.free()
	# asked for and then built at once, by somebody who does not wait
	Hero.ask()
	var c: Skeleton3D = Hero.build()
	check(c != null and c.get_bone_count() > 20, "built without waiting")
	c.free()


func test_the_engine_is_told_once() -> void:
	# it throws every pipeline away whenever it is told how often to ask for a shadow: nobody but asks() may, and asks() only when it is another number
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	Engine.get_main_loop().root.add_child(vp)
	A.setup_viewport(vp)
	var had: int = A.asked
	A.setup_viewport(vp)
	check(A.asked == had and had >= 0, "the same")
	vp.free()
	var said := 0
	for d: String in ["res://src/art", "res://src/ui", "res://src/game", "res://src/anim", "res://src/cam", "res://src/core", "res://src"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd") and not f in ["shots.gd", "bench.gd", "bench_ab.gd", "sweep.gd", "ingame.gd"]:
				var t := FileAccess.get_file_as_string(d + "/" + f)
				for w: String in ["soft_shadow_filter_set_quality(", "decals_set_filter(", "light_projectors_set_filter(", "lightmaps_set_bicubic_filter("]:
					said += t.count("RenderingServer." + (w if not w.begins_with("soft") else "directional_" + w)) + (t.count("RenderingServer.positional_" + w) if w.begins_with("soft") else 0)
	check(said == 2, "said in %d places (the two of asks())" % said)


func test_bare_he_and_his_board_are_the_same() -> void:
	for q: Array in [[Hero.SCENE, Hero.BARE, 6], [Board.SCENE, Board.BARE, 3]]:
		_same(q[0], q[1], q[2])


func _same(src: String, bare: String, least: int) -> void:
	if not ResourceLoader.exists(bare) or not ResourceLoader.exists(src):
		return
	var a: Node = (load(src) as PackedScene).instantiate()
	var b: Node = (load(bare) as PackedScene).instantiate()
	check(b.get_meta("of", "") == FileAccess.get_md5(src), "%s is made of another %s: godot --headless --path game -s tools/art/gd/bare.gd" % [bare, src])
	var am := a.find_children("*", "MeshInstance3D", true, false)
	var bm := b.find_children("*", "MeshInstance3D", true, false)
	check(am.size() == bm.size() and am.size() >= least, "%d and %d meshes" % [am.size(), bm.size()])
	for i in mini(am.size(), bm.size()):
		var x: MeshInstance3D = am[i]
		var y: MeshInstance3D = bm[i]
		check(x.name == y.name and x.transform.is_equal_approx(y.transform) and x.mesh.get_surface_count() == y.mesh.get_surface_count() and x.mesh.get_blend_shape_count() == y.mesh.get_blend_shape_count(), "%s and %s" % [x.name, y.name])
		for s in x.mesh.get_surface_count():
			var p: Array = x.mesh.surface_get_arrays(s)
			var r: Array = y.mesh.surface_get_arrays(s)
			check((p[0] as PackedVector3Array).size() > 3, "%s: points" % x.name)
			for k in p.size():
				check(p[k] == r[k], "%s: array %d" % [x.name, k])
			check(y.get_active_material(s) == null, "%s wears nothing of the file" % y.name)
			var m: BaseMaterial3D = x.get_active_material(s)
			var w: BaseMaterial3D = y.mesh.get_meta("looks")[s]
			check(m.resource_name == w.resource_name, "%s: %s" % [x.name, m.resource_name])
			for t: String in ["albedo_texture", "normal_texture", "roughness_texture", "normal_scale"]:
				var u: Variant = m.get(t)
				var v: Variant = w.get(t)
				check((u == v) or (u is Resource and v is Resource and u.resource_path == v.resource_path), "%s: %s" % [x.name, t])
	var ab := a.find_children("*", "Skeleton3D", true, false)
	var bb := b.find_children("*", "Skeleton3D", true, false)
	check(ab.size() == bb.size() and range(mini(ab.size(), bb.size())).all(func(j: int) -> bool: return ab[j].get_bone_count() == bb[j].get_bone_count()), "skeletons, bones")
	for j in mini(ab.size(), bb.size()):
		for i in (ab[j] as Skeleton3D).get_bone_count():
			check(ab[j].get_bone_name(i) == bb[j].get_bone_name(i) and ab[j].get_bone_rest(i).is_equal_approx(bb[j].get_bone_rest(i)), "bone %d" % i)
	a.free()
	b.free()


func test_the_mirrors_have_a_place_and_no_more() -> void:
	# a place in the atlas is eight megabytes whether there is a mirror in it or not: 64 of them were 491 MB for one river
	var n := 0
	for w in JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json")).get("water", []):
		n += int(typeof(w) == TYPE_DICTIONARY and w.has("min") and w.has("max"))
	between(float(ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count")), n + 1, n + 4, "places for %d waters and the mirror of nothing" % n)


func test_the_menus_are_asked_before_something_long() -> void:
	var asked := [0]
	A.may_go = func() -> bool:
		asked[0] += 1
		return asked[0] > 3
	var tree := Engine.get_main_loop() as SceneTree
	var n := tree.get_frame()
	await A.hold()
	check(asked[0] == 4 and A.long_ahead and tree.get_frame() - n >= 3, "asked %d times, %d pictures" % [asked[0], tree.get_frame() - n])
	A.may_go = func() -> bool: return false
	var t := Time.get_ticks_msec()
	await A.hold()
	between(Time.get_ticks_msec() - t, 450.0, 700.0, "half a second at most")
	A.may_go = Callable()
	t = Time.get_ticks_msec()
	await A.hold()
	check(Time.get_ticks_msec() - t < 100, "nobody to ask")
	A.long_ahead = false


func test_nothing_is_made_while_much_is_put_in() -> void:
	var go: Callable = A.stay()
	var ran := [0]
	var lock := Mutex.new()
	var ids: Array[int] = []
	for i in 12:
		ids.append(WorkerThreadPool.add_task(func() -> void:
			lock.lock()
			ran[0] += 1
			lock.unlock(), false, "the engine's"))
	for i in 20:
		await Engine.get_main_loop().process_frame
	OS.delay_msec(60)
	check(ran[0] == 0, "%d ran meanwhile" % ran[0])
	go.call()
	for id in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	check(ran[0] == 12, "and then all")
