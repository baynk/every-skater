extends TestCase
## The engine's translation of our shaders in a box (src/art/made.gd): it is put where the engine looks, only on a Mac like the one it was made on, and never outside the cache.

const Made := preload("res://src/art/made.gd")


func _dir(n: String) -> String:
	var d := ProjectSettings.globalize_path("res://.godot").path_join("t106_%d_%s" % [OS.get_process_id(), n])
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _wipe(d: String) -> void:
	for s in DirAccess.get_directories_at(d):
		_wipe(d.path_join(s))
	for s in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(s))
	DirAccess.remove_absolute(d)


func _write(p: String, t: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(t)
	f.close()


func test_there_and_back() -> void:
	var d := _dir("a")
	_write(d + "/from/SceneRD/aa/1.metal.cache", "one")
	_write(d + "/from/SceneRD/aa/2.metal.cache", "two, longer")
	_write(d + "/from/SkyRD/bb/3.metal.cache", "")
	check(Made.pack(d + "/from", d + "/box.bin") == 3, "three files")
	_write(d + "/label.json", JSON.stringify({"made_on": Made.stamp()}))
	_write(d + "/to/SceneRD/aa/1.metal.cache", "the engine's own")
	var n: int = await Made.unpack(Engine.get_main_loop().root, d + "/box.bin", d + "/label.json", d + "/to")
	check(n == 2, "%d put there" % n)
	check(FileAccess.get_file_as_string(d + "/to/SceneRD/aa/1.metal.cache") == "the engine's own", "what is there stays")
	check(FileAccess.get_file_as_string(d + "/to/SceneRD/aa/2.metal.cache") == "two, longer", "as it was")
	check(FileAccess.file_exists(d + "/to/SkyRD/bb/3.metal.cache"), "an empty one as well")
	_wipe(d)


func test_another_mac_translates_itself() -> void:
	var d := _dir("b")
	_write(d + "/from/SceneRD/aa/1.metal.cache", "one")
	Made.pack(d + "/from", d + "/box.bin")
	for on: String in ["macOS 11.0.0, abc, Apple M1, 3.0", ""]:
		_write(d + "/label.json", JSON.stringify({"made_on": on}))
		var n: int = await Made.unpack(Engine.get_main_loop().root, d + "/box.bin", d + "/label.json", d + "/to")
		check(n == 0 and not DirAccess.dir_exists_absolute(d + "/to"), "nothing is put there (%s)" % on)
	check(await Made.unpack(Engine.get_main_loop().root, d + "/none.bin", d + "/label.json", d + "/to") == 0, "no box")
	_wipe(d)


func test_never_outside() -> void:
	var d := _dir("c")
	var f := FileAccess.open(d + "/box.bin", FileAccess.WRITE)
	f.store_buffer("SHADERS1".to_ascii_buffer())
	f.store_32(1)
	f.store_pascal_string("../out.txt")
	f.store_64(3)
	f.store_buffer("bad".to_ascii_buffer())
	f.close()
	_write(d + "/label.json", JSON.stringify({"made_on": Made.stamp()}))
	check(await Made.unpack(Engine.get_main_loop().root, d + "/box.bin", d + "/label.json", d + "/to") == 0 and not FileAccess.file_exists(d + "/out.txt"), "outside the cache")
	_write(d + "/short.bin", "SHADERS1")
	check(await Made.unpack(Engine.get_main_loop().root, d + "/short.bin", d + "/label.json", d + "/to") == 0, "a box cut off")
	_wipe(d)


func test_the_box_is_whole() -> void:
	var l: Dictionary = Made.label()
	if l.is_empty():
		return                                       # (a worktree without one: the engine translates as ever)
	check(FileAccess.file_exists(Made.BOX) and FileAccess.get_file_as_bytes(Made.BOX).size() == int(l.bytes) and int(l.files) > 60, "the box: %s" % l)
	check(Made.texts().length() == 64 and Made.texts() == Made.texts(), "a mark of the shaders' texts")


func test_what_is_known() -> void:
	var d := _dir("d")
	check(not Made.known(d + "/made.txt"), "a first start")
	Made.know(d + "/made.txt")
	check(Made.known(d + "/made.txt"), "and then no more")
	_write(d + "/made.txt", "macOS 11.0, abc")
	check(not Made.known(d + "/made.txt"), "on another system it is one again")
	_wipe(d)
