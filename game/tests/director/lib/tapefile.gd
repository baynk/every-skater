extends RefCounted
## Runs on disk, as the game writes and plays them (--tape=ABS.json), with what the director knows about them beside it.


## More than the game writes: path (where he was, four times a second), tricks, lines: for maps and tables.
static func write(path: String, r, more: Dictionary) -> void:
	var d := {"at": plain_at(r.start), "seconds": r.seconds, "total": r.score.total,
		"lines": r.score.lines.map(func(l): return {"value": l.value, "mult": l.mult, "items": l.items.map(func(i): return i.name)}),
		"tape": Marshalls.raw_to_base64(r.tape)}
	if "pressed" in r and not r.pressed.is_empty():
		d.pressed = Marshalls.raw_to_base64(r.pressed)       # (what is pressed on a pad, with the game's help between it and the tape)
	if "hand" in r and r.hand.keys:
		d.hands = "keys"                                      # (pressed with keys, and the game takes keys for something else than a stick)
	d.merge(more)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "", true, true))
	f.close()


static func plain_at(at: Dictionary) -> Dictionary:
	var out := {"pos": at.pos, "dir": at.dir, "speed": at.get("speed", 4.6)}
	for k: String in ["id", "name", "zone"]:
		if at.has(k):
			out[k] = at[k]
	return out


static func read(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary) or not d.has("tape"):
		return {}
	d.bytes = Marshalls.base64_to_raw(d.tape)
	return d
