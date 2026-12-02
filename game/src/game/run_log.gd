class_name RunLog
extends RefCounted
## The lines of a run, the banked and the lost, trick by trick with their times: the score forgets a line that is lost, the player
## does not.

var score: LineScore
var atlas: Atlas
var lines: Array = []            # {items, spots, value, base, mult, lost, why, cause, begin, end, number (of those banked)}
var live := {}                   # what goes on now, as the score says it is worth; worked out once a picture
var shown := 0                   # what the line was worth when it was last looked at, with what went on in it
var air := 0.0                   # the highest air out of a ramp that was landed (m over where he left it), and the obstacle he left
var air_on := 0
var _items: Array = []           # the open line's own lists: the score lets go of them, we do not
var _spots := {}
var _begin := 0.0
var _open := false
var _banked := 0
var _left := 0


func setup(sc: LineScore) -> void:
	score = sc


func clear() -> void:
	lines.clear()
	live = {}
	shown = 0
	_open = false
	_begin = 0.0
	_banked = 0
	_items = []
	_spots = {}
	air = 0.0
	air_on = 0


## Once a drawn picture.
func look() -> void:
	live = score.live()
	if score.open or not live.is_empty():
		shown = int(round(score.base + float(live.get("got", 0.0)))) * (score.mult if score.open else 1)


## Every tick, before what it brought is told.
func tick() -> void:
	if score.open and not _open:
		_open = true
		_begin = score.now
		shown = 0
	if score.open:
		_items = score.items
		_spots = score.spots
	elif _open:
		_open = false


## Something that happens.
func on_event(e: Dictionary) -> void:
	if e.e == "air":
		_left = int(e.get("group", 0))
	elif e.e == "land" and (e.get("vert", false) or atlas != null and atlas._top.has(_left)):
		var h: float = atlas.over(_left, e) if atlas != null else float(e.get("height", 0.0))
		if h > air:
			air = h
			air_on = _left


## Something the score says.
func on_score(f: Dictionary) -> void:
	match f.k:
		"open":
			# (it may be over by now: a trick that comes down after the time is up is a whole line)
			_begin = score.now
			_open = true
			shown = 0
		"bank":
			var l: Dictionary = score.lines[_banked] if _banked < score.lines.size() else {}
			_banked += 1
			lines.append({"items": l.get("items", _items), "spots": l.get("spots", _spots.keys()), "value": int(f.value), "base": int(l.get("base", 0)), "mult": int(f.mult),
				"lost": false, "why": f.why, "cause": f.cause, "begin": _begin, "end": score.now, "number": _banked - 1})
			_close()
		"lost":
			var m := maxi(1, _spots.size())
			var worth := maxi(int(f.value), shown)
			lines.append({"items": _items, "spots": _spots.keys(), "value": worth, "base": int(round(float(worth) / m)), "mult": m,
				"lost": true, "why": f.why, "cause": "", "begin": _begin, "end": score.now, "number": -1})
			_close()


func _close() -> void:
	_items = []
	_spots = {}
	_open = false
	shown = 0


func best() -> Dictionary:
	return _most(false)


func best_lost() -> Dictionary:
	return _most(true)


func _most(lost: bool) -> Dictionary:
	var out := {}
	for l in lines:
		if l.lost == lost and int(l.value) > int(out.get("value", 0)):
			out = l
	return out
