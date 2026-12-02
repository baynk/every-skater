extends RefCounted
## Lines that were kept, each as the film of what was drawn (Film) in a file of its own, with what it was. A film is of one body: one that is
## put together otherwise cannot show it, and then it is not shown.

const DIR := "user://kept"
const MOST := 24
const FORM := 1
const ROUND := 1.4               # seconds of film before and after that go with it

var dir := DIR
var most := MOST
var rolls := false               # the oldest goes when there is no room: for what nobody keeps in earnest (a game that is driven from outside)


## What is kept, the newest first: [{id, title, value, base, mult, lost, why, start, tricks, places, secs}].
func list() -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_index())) if FileAccess.file_exists(_index()) else null
	if not d is Array:
		return []
	return (d as Array).filter(func(e: Variant) -> bool: return e is Dictionary and FileAccess.file_exists(_path(String(e.get("id", "")))))


func full() -> bool:
	return not rolls and list().size() >= most


func _index() -> String:
	return dir.path_join("list.json")


func _path(id: String) -> String:
	return dir.path_join(id + ".film")


## Keeps it. Returns what it is called, "" when there is no room or it cannot be written.
func keep(film: Film, clip: Dictionary, about: Dictionary) -> String:
	if clip.is_empty() or full():
		return ""
	DirAccess.make_dir_recursive_absolute(dir)
	var all := list()
	var id := "%d" % int(Time.get_unix_time_from_system())
	while all.any(func(e: Dictionary) -> bool: return e.id == id):
		id += "b"
	var one := _cut(film, clip)
	if one.is_empty():
		return ""
	while rolls and all.size() >= most:
		drop(all.pop_back().id)
	var beside := _path(id) + ".new"
	var f := FileAccess.open_compressed(beside, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return ""
	f.store_var(one)
	f.close()
	DirAccess.rename_absolute(beside, _path(id))
	var l: Dictionary = clip.line
	all.push_front({"id": id, "title": String(clip.title), "value": int(l.get("value", 0)), "base": int(l.get("base", 0)), "mult": int(l.get("mult", 1)), "lost": bool(l.get("lost", false)),
		"why": String(l.get("why", "")), "start": String(about.get("start", "")), "tricks": (clip.items as Array).size(), "places": (l.get("spots", []) as Array).size(), "secs": float(clip.t1) - float(clip.t0)})
	_write(all)
	return id


func _write(all: Array) -> void:
	var f := FileAccess.open(_index() + ".new", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(all))
	f.close()
	DirAccess.rename_absolute(_index() + ".new", _index())


func drop(id: String) -> void:
	var all := list().filter(func(e: Dictionary) -> bool: return e.id != id)
	DirAccess.remove_absolute(_path(id))
	_write(all)


## The pictures of it, one after the other, what happened in it and what it was.
func _cut(film: Film, clip: Dictionary) -> Dictionary:
	var a := maxi(film.at(float(clip.t0) - ROUND), 0)
	var b := film.at(float(clip.t1) + ROUND)
	if b - a < 8:
		return {}
	var all := PackedFloat32Array()
	for i in range(a, b + 1):
		all.append_array(film.pics[i])
	var l: Dictionary = (clip.line as Dictionary).duplicate(true)
	return {"form": FORM, "size": film._size, "body": body_of(film), "surfs": Array(film.surfs), "pics": all, "events": film.between(film.pics[a][Film.T] - 0.001, film.pics[b][Film.T]),
		"clip": {"kind": clip.kind, "title": clip.title, "line": l, "t0": float(clip.t0), "t1": float(clip.t1), "items": (clip.items as Array).duplicate(true)}}


## How the body is put together that it is a film of.
static func body_of(film: Film) -> String:
	var sk := film.session.anim.skel
	var names: PackedStringArray = []
	for b in sk.get_bone_count():
		names.append(sk.get_bone_name(b))
	return ("%s|%s|%s" % [",".join(names), str(film._core), str(film._faces)]).md5_text()


## Puts it into the film, in the place of whatever was there. The clip to be watched, {} when it cannot be.
func bring(id: String, film: Film) -> Dictionary:
	var f := FileAccess.open_compressed(_path(id), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var d: Variant = f.get_var()
	f.close()
	if not d is Dictionary or int(d.get("form", 0)) != FORM or int(d.get("size", 0)) != film._size or d.get("body", "") != body_of(film):
		return {}
	var all: PackedFloat32Array = d.pics
	film.clear()
	film.surfs.assign(d.surfs)
	for i in all.size() / film._size:
		film.pics.append(all.slice(i * film._size, (i + 1) * film._size))
	film.events = d.events
	film.closed = true
	return d.clip
