extends RefCounted
## Lines on disk, as gzipped JSON: every stretch of tape once, every line with the stretch it ends with.

## What lines.gd found, ready to be written.
static func pack(ln) -> Dictionary:
	var nodes := {}
	var list: Array = []
	for l: Dictionary in ln.lines.values():
		var id := int(l.node)
		while id >= 0 and not nodes.has(str(id)):
			var nd: Dictionary = ln.nodes[id]
			nodes[str(id)] = [int(nd.parent), Marshalls.raw_to_base64(nd.seg), Marshalls.raw_to_base64(nd.get("plan", PackedByteArray()))]
			id = int(nd.parent)
		var c: Dictionary = l.duplicate()
		c.erase("save")
		list.append(c)
	return {"nodes": nodes, "lines": list}


static func write(path: String, d: Dictionary) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_buffer(JSON.stringify(d, "", true, true).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)


static func read(path: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(path)
	if b.is_empty():
		return {}
	var d = JSON.parse_string(b.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	return d if d is Dictionary else {}


## All the files in a folder whose names begin with `begin`, every sequence once (the shortest way to it).
static func merge(dir: String, begin: String) -> Dictionary:
	var files: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with(begin) and f.ends_with(".json.gz"):
			files.append(f)
	files.sort()
	var out := {"files": [], "lines": {}}
	for f: String in files:
		var d := read(dir.path_join(f))
		if d.is_empty():
			continue
		var k: int = out.files.size()
		out.files.append(d.nodes)
		for l: Dictionary in d.lines:
			var key := ">".join(ints(l.seq).map(func(x): return str(x)))
			var old: Dictionary = out.lines.get(key, {})
			var times := int(l.times) + int(old.get("times", 0))
			if old.is_empty() or int(l.ticks) < int(old.ticks):
				l.file = k
				out.lines[key] = l
			out.lines[key].times = times
	return out


static func ints(a: Array) -> Array:
	return a.map(func(x): return int(x))


static func tape(m: Dictionary, l: Dictionary) -> PackedByteArray:
	var nodes: Dictionary = m.files[int(l.file)]
	var chain: Array = []
	var id := int(l.node)
	while id >= 0:
		var nd: Array = nodes[str(id)]
		chain.push_front(nd[1])
		id = int(nd[0])
	var t := PackedByteArray()
	for s: String in chain:
		t.append_array(Marshalls.base64_to_raw(s))
	return t


## What was gone for, one after the other ([] for lines kept before that was kept).
static func plan(m: Dictionary, l: Dictionary) -> Array:
	var nodes: Dictionary = m.files[int(l.file)]
	var out: Array = []
	var id := int(l.node)
	while id >= 0:
		var nd: Array = nodes[str(id)]
		if nd.size() > 2 and nd[2] != "":
			out = (bytes_to_var(Marshalls.base64_to_raw(nd[2])) as Array) + out
		id = int(nd[0])
	return out


## A line from where it begins: {start, tape, plan, line_tick (on that tape), at (tick of the whole tape)}. What was skated
## before it (older lines, up to a minute of them) is cut off at the last thing that was done before the line was opened;
## where the line does not come out of what is left as it was, nothing is cut.
static func cut(rig, m: Dictionary, l: Dictionary) -> Dictionary:
	var nodes: Dictionary = m.files[int(l.file)]
	var chain: Array = []
	var id := int(l.node)
	while id >= 0:
		chain.push_front(nodes[str(id)])
		id = int(nodes[str(id)][0])
	var t := PackedByteArray()
	var at := 0
	var plan_ := []
	for nd: Array in chain:
		var seg := Marshalls.base64_to_raw(nd[1])
		var k := t.size() / 3
		t.append_array(seg)
		# (the line is opened by what is done in this one)
		if k < int(l.line_tick) and t.size() / 3 >= int(l.line_tick):
			at = k
			plan_ = []
		if nd.size() > 2 and nd[2] != "":
			plan_ += bytes_to_var(Marshalls.base64_to_raw(nd[2])) as Array
	# (up to two ticks of what came before: see Rig.sure)
	at -= at % 3
	var whole := {"start": l.start, "tape": t, "plan": plan(m, l), "line_tick": int(l.line_tick), "at": 0}
	if at == 0:
		return whole
	rig.begin(l.start, 120.0)
	for k in at:
		rig.inp.x = (t[k * 3] - 128) / 100.0
		rig.inp.y = (t[k * 3 + 1] - 128) / 100.0
		rig.inp.set_bits(t[k * 3 + 2])
		rig.step()
	var start: Dictionary = rig.here(l.start.get("name", ""))
	var rest := t.slice(at * 3)
	var got: Dictionary = rig.replay(start, 120.0, rest)
	if got.bails > 0 or got.stumbles > 0 or got.best_seq != ints(l.seq):
		return whole
	return {"start": start, "tape": rest, "plan": plan_, "line_tick": rig.line_tick, "at": at}
