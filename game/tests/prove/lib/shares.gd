extends RefCounted
## Programs that run in shares and can be stopped at any time: one row of JSON a piece of work, in HEAD_<i>of<n>.jsonl. They are gone on with in
## any number of shares: what any share of any number has done is done, and time that is for all of them together is counted over all of them.


## Every whole row of every share of this head ("surf_<level>_<sim>_v<programs>"): [[share, shares, row], ...].
static func rows(out: String, head: String) -> Array:
	var got: Array = []
	for f in DirAccess.get_files_at(out):
		if not (f.begins_with(head + "_") and f.ends_with(".jsonl")):
			continue
		var of := f.trim_prefix(head + "_").trim_suffix(".jsonl").split("of")
		if of.size() != 2 or not of[0].is_valid_int() or not of[1].is_valid_int():
			continue
		for line in FileAccess.get_file_as_string(out.path_join(f)).split("\n", false):
			var json := JSON.new()                  # (a line that was cut off is no error)
			if json.parse(line) == OK and json.data is Dictionary:
				got.append([int(of[0]), int(of[1]), json.data])
	return got


## What is done: {number: true} of what the rows call `key`.
static func done(out: String, head: String, key: String) -> Dictionary:
	var d := {}
	for r: Array in rows(out, head):
		if r[2].has(key):
			d[int(r[2][key])] = true
	return d


## To go on writing there, on a line of its own.
static func open(path: String) -> FileAccess:
	if not FileAccess.file_exists(path):
		return FileAccess.open(path, FileAccess.WRITE)
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f.get_length() > 0:
		f.seek(f.get_length() - 1)
		var last := f.get_8()
		f.seek_end()
		if last != 10:
			f.store_string("\n")
	f.seek_end()
	return f


## Is piece `c` one for share `me` of `of`, when only every so many-th is done?
static func mine(c: int, me: int, of: int, every := 1) -> bool:
	return c % every == 0 and (c / every) % of == me


## How many of `total` seconds, meant for all shares together, are left for share `me` of `of`: what the rows say was used (their `field`, times
## `each`) is taken off; what was used with another number of shares, in equal parts.
static func left(out: String, head: String, me: int, of: int, total: float, field: String, each := 1.0) -> float:
	var own := 0.0
	var others := 0.0
	for r: Array in rows(out, head):
		var t := float(r[2].get(field, 0.0)) * each
		if r[1] != of:
			others += t
		elif r[0] == me:
			own += t
	return maxf((total - others) / of - own, 0.0)


## Is the turn over (--turn SECONDS, counted from when the engine was started; 0: there is none), or is there no time left in it for a piece of so many seconds?
## A program that stops for that ends with MORE: there is more to do, start it again.
const MORE := 3

static func over(turn: String, piece := 0.0, now := -1) -> bool:
	var t := float(turn)
	return t > 0.0 and (now if now >= 0 else Time.get_ticks_msec()) / 1000.0 + piece >= t
