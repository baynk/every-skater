extends RefCounted
## What is there at the next start. It is written beside what there was and put in its place when it is whole: a game that is stopped in the
## middle of that takes nothing away. What cannot be read is laid aside, not written over.

static var _task := -1


## files: [[path, text], ...]. `soon`: beside the picture.
static func write(files: Array, soon := false) -> void:
	wait()
	var list: Array = files.map(func(f): return [ProjectSettings.globalize_path(f[0]), f[1]])
	if soon:
		_task = WorkerThreadPool.add_task(_write.bind(list), false, "what is kept")
	else:
		_write(list)


## Until it is written.
static func wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func _write(files: Array) -> void:
	for f: Array in files:
		var beside: String = f[0] + ".new"
		var at := FileAccess.open(beside, FileAccess.WRITE)
		if at == null:
			continue
		at.store_string(f[1])
		at.flush()
		var whole := at.get_error() == OK
		at.close()
		if whole:
			DirAccess.rename_absolute(beside, f[0])
		else:
			DirAccess.remove_absolute(beside)


## A Dictionary, or null.
static func read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary:
		return j.data
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path.get_basename() + "_unread." + path.get_extension()))
	return null
