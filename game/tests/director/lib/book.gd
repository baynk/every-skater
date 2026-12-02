extends RefCounted
## What has been learned of a place: for every way onto something the few ways of doing it that landed, also with hands that are off,
## and what they gave. A search that has it looks first where something is known. It is read from a file and never changed by the
## search (what a search learns it writes into a book of its own), so that the same search finds the same run.

const MOST := 6
const NEAR := 5.0                 # metres: what is known of a thing holds so far along it ...
const TURN := 0.6                 # ... and so far round (rad)

var recs := {}                    # key -> [[value, sturdy, secs, prm], ...], best first
var _at := {}                     # how and name -> [[place, angle, key], ...]
var _n := -1                      # ... of so many keys


## The entry by what it is, not by its place in a list.
static func key_of(e: Dictionary, name: String) -> String:
	return "%s|%s|%d|%d|%d|%d" % [e.how, name, roundi(e.at.x * 3.0), roundi(e.at.y * 3.0), roundi(e.at.z * 3.0), roundi(atan2(e.d.x, e.d.z) * 6.0)]


## The key of what is known of it, or of the same thing a few metres on; "" when nothing is.
func nearest(e: Dictionary, name: String) -> String:
	var own := key_of(e, name)
	if recs.has(own):
		return own
	if _n != recs.size():
		_n = recs.size()
		_at = {}
		for k: String in recs:
			var q := k.split("|")
			if q.size() < 6:
				continue
			var kind := q[0] + "|" + q[1]
			if not _at.has(kind):
				_at[kind] = []
			_at[kind].append([Vector3(int(q[2]), int(q[3]), int(q[4])) / 3.0, int(q[5]) / 6.0, k])
	var best := ""
	var bd := 1e9
	var a := atan2(e.d.x, e.d.z)
	for q: Array in _at.get(String(e.how) + "|" + name, []):
		var turn := absf(wrapf(float(q[1]) - a, -PI, PI))
		if turn > TURN:
			continue
		var d: float = Vector3(q[0]).distance_to(e.at)
		if d < NEAR and d + 3.0 * turn < bd:
			bd = d + 3.0 * turn
			best = q[2]
	return best


static func worth(r: Array) -> float:
	return (float(r[0]) - 0.35 * float(r[2])) * (0.4 + 0.6 * float(r[1]))


func add(key: String, value: float, sturdy: float, secs: float, prm: Dictionary) -> void:
	if not recs.has(key):
		recs[key] = []
	var list: Array = recs[key]
	var r: Array = [snappedf(value, 0.01), snappedf(sturdy, 0.01), snappedf(secs, 0.01), prm.duplicate()]
	# (the same trick twice is one)
	for i in list.size():
		if _same(list[i][3], prm):
			if worth(r) > worth(list[i]):
				list[i] = r
			list.sort_custom(func(a, b): return worth(a) > worth(b))
			return
	list.append(r)
	list.sort_custom(func(a, b): return worth(a) > worth(b))
	if list.size() > MOST:
		list.pop_back()


static func _same(a: Dictionary, b: Dictionary) -> bool:
	for k: String in ["flip", "grab", "spin", "stick", "exit", "out_flip", "out_spin", "do", "way", "way_flip", "land", "again_flip", "again_stick", "hold_to", "fakie"]:
		if a.get(k) != b.get(k):
			return false
	return true


## One of what is known of it, the better the likelier; [] when nothing is.
func pick(key: String, rng: RandomNumberGenerator) -> Array:
	if not recs.has(key):
		return []
	var list: Array = recs[key]
	var sum := 0.0
	for r: Array in list:
		sum += maxf(worth(r), 0.1)
	var x := rng.randf() * sum
	for r: Array in list:
		x -= maxf(worth(r), 0.1)
		if x <= 0.0:
			return r
	return list[-1]


func best(key: String) -> float:
	return worth(recs[key][0]) if recs.has(key) else 0.0


func merge(other) -> void:
	for k: String in other.recs:
		for r: Array in other.recs[k]:
			add(k, r[0], r[1], r[2], r[3])


func save(path: String) -> void:
	# in the order of the keys: the same book is the same file
	var out := {}
	var keys: Array = recs.keys()
	keys.sort()
	for k: String in keys:
		out[k] = recs[k]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(var_to_bytes(out).compress(FileAccess.COMPRESSION_GZIP))
	f.close()


func read(path: String) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	recs = bytes_to_var(FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
	return true
