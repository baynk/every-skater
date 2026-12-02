extends RefCounted
## The engine translates every material for the graphics card (a third of a second each, in the picture that first wants it) and keeps the result in user://shader_cache. The
## same files, made beforehand on this Mac (tools/build/shaders.py), lie in one box in the game: they are put where the engine looks before anything asks for them.
## Only where everything that the translation goes by is the same: card, system, engine. Anywhere else, and with a box that is missing or old, the engine translates as ever.

const BOX := "res://art/made/shaders.bin"
const LABEL := "res://art/made/shaders.json"
const DIR := "user://shader_cache"

static var put := 0                    ## files that were put there in this start


## What the translation goes by.
static func stamp() -> String:
	return "%s %s, %s, %s, %s" % [OS.get_name(), ".".join(OS.get_version().split(".").slice(0, 2)), Engine.get_version_info().hash.left(9), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()]


static func label(path := LABEL) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return d if d is Dictionary else {}


## A mark of the texts of all shaders and of what the engine adds to them: another text is another translation.
static func texts() -> String:
	var files: Array[String] = []
	for d: String in ["res://art/shaders", "res://src/anim", "res://src/art"]:
		for f in DirAccess.get_files_at(d):
			f = f.trim_suffix(".remap")
			if f.ends_with(".gdshader") or f.ends_with(".gdshaderinc"):
				files.append(d + "/" + f)
	files.sort()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	for f in files:
		var r: Resource = load(f)
		h.update((f.get_file() + "\n" + String(r.get("code")) + "\n").to_utf8_buffer())
	for k: String in ["rendering/anti_aliasing/quality/msaa_3d", "rendering/lights_and_shadows/directional_shadow/size", "rendering/renderer/rendering_method"]:
		h.update(("%s %s\n" % [k, ProjectSettings.get_setting(k)]).to_utf8_buffer())
	return h.finish().hex_encode()


const KNOWN := "user://made.txt"


## Has the engine, on this Mac and for these shaders, made all of it before?
static func known(path := KNOWN) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == _mark()


static func know(path := KNOWN) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(_mark())


static func _mark() -> String:
	return "%s %s" % [stamp(), label().get("texts", "")]


## Puts them there, on a thread; gives how many.
static func unpack(top: Node, box := BOX, what := LABEL, dir := DIR) -> int:
	put = 0
	if not FileAccess.file_exists(box) or label(what).get("made_on", "") != stamp():
		return 0
	var id := WorkerThreadPool.add_task(_unpack.bind(box, dir), true, "shaders")
	while not WorkerThreadPool.is_task_completed(id):
		await top.get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	return put


static func _unpack(box: String, dir: String) -> void:
	var f := FileAccess.open(box, FileAccess.READ)
	if f == null or f.get_buffer(8).get_string_from_ascii() != "SHADERS1":
		return
	for i in f.get_32():
		var name := f.get_pascal_string()
		var n := f.get_64()
		var to := dir.path_join(name)
		# (only into the cache itself, whatever the box says)
		if name.contains("..") or name.begins_with("/") or n > 32 << 20 or f.get_position() + n > f.get_length():
			return
		if FileAccess.file_exists(to):
			f.seek(f.get_position() + n)
			continue
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		var o := FileAccess.open(to, FileAccess.WRITE)
		if o == null:
			return
		o.store_buffer(f.get_buffer(n))
		o.close()
		put += 1


## The box, from a folder (for tools/build/shaders.py).
static func pack(dir: String, box: String) -> int:
	var files: Array[String] = []
	var todo: Array[String] = [""]
	while not todo.is_empty():
		var d: String = todo.pop_back()
		for s in DirAccess.get_directories_at(dir.path_join(d)):
			todo.append(d.path_join(s))
		for s in DirAccess.get_files_at(dir.path_join(d)):
			files.append(d.path_join(s))
	files.sort()
	DirAccess.make_dir_recursive_absolute(box.get_base_dir())
	var f := FileAccess.open(box, FileAccess.WRITE)
	f.store_buffer("SHADERS1".to_ascii_buffer())
	f.store_32(files.size())
	for s in files:
		var b := FileAccess.get_file_as_bytes(dir.path_join(s))
		f.store_pascal_string(s.trim_prefix("/"))
		f.store_64(b.size())
		f.store_buffer(b)
	f.close()
	return files.size()
