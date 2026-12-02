class_name Goals
extends RefCounted
## Something to do, in the words of whoever skates there. Every goal is met by one banked line (a few by a whole run), is checked
## from what the simulation says happened and what the score says the line was, and once done stays done.

signal done(g: Dictionary)

## id, district ("" is the whole place), what to do, and how it is told that it has been done
const LIST := [
	{"id": "plaza_rail", "zone": "plaza", "text": "Grind the Gauge Rail end to end", "need": {"k": "whole", "on": ["Gauge Rail"]}},
	{"id": "plaza_into", "zone": "plaza", "text": "Flip into a planter, grind two metres of it", "need": {"k": "into", "m": 2.0, "on": ["Planter One", "Planter Two", "West Tree Planter", "East Tree Planter"]}},
	{"id": "plaza_manual", "zone": "plaza", "text": "Manual across the Weighbridge", "need": {"k": "manual", "on": ["The Weighbridge"], "m": 3.5}},
	{"id": "plaza_guide", "zone": "plaza", "text": "Pop, then Lock: ten metres of the Guide Wall", "need": {"k": "grind", "on": ["Guide Wall"], "m": 10.0}},
	{"id": "plaza_pool", "zone": "plaza", "text": "Over the Gauge Pool, ramp to ramp", "need": {"k": "gap", "name": "Over the Pool"}},

	{"id": "set_flip", "zone": "doubleset", "text": "Flip down the Upper Eight", "need": {"k": "gap", "name": "Upper Eight", "flip": true}},
	{"id": "set_both", "zone": "doubleset", "text": "Both eights in one line", "need": {"k": "all", "on": ["Upper Eight", "Lower Eight"]}},
	{"id": "set_hubba", "zone": "doubleset", "text": "A hubba, top to bottom", "need": {"k": "whole", "on": ["West Hubba", "East Hubba"]}},

	{"id": "court_manual", "zone": "forecourt", "text": "Manual across the Mosaic", "need": {"k": "manual", "on": ["The Mosaic"], "m": 2.6}},
	{"id": "court_rail", "zone": "forecourt", "text": "The Bus Rail end to end", "need": {"k": "whole", "on": ["Bus Rail"]}},
	{"id": "court_line", "zone": "forecourt", "text": "Both eights and the Mosaic in one line", "need": {"k": "all", "on": ["Upper Eight", "Lower Eight", "The Mosaic"]}},
	{"id": "court_off", "zone": "forecourt", "text": "Off the forecourt into the channel", "need": {"k": "gap", "name": "Off the Forecourt"}},

	{"id": "basin_stairs", "zone": "basin", "text": "Flip down the Basin Seventeen", "need": {"k": "gap", "name": "Basin Seventeen", "flip": true}},
	{"id": "basin_hip", "zone": "basin", "text": "Grab the hip, face to face", "need": {"k": "gap", "name": "Basin Hip Transfer", "grab": true}},
	{"id": "basin_air", "zone": "basin", "text": "Two metres above the basin", "need": {"k": "air", "zone": "basin", "kinds": ["quarter", "hip"], "m": 2.0}},
	{"id": "basin_walls", "zone": "basin", "text": "Three of the basin's walls in one line", "need": {"k": "some", "zone": "basin", "kinds": ["quarter", "hip"], "n": 3}},
	{"id": "basin_high", "zone": "basin", "text": "A grab, 2.5 m above the East Wall", "need": {"k": "air", "on": ["Basin East Wall"], "m": 2.5, "grab": true}},

	{"id": "pipe_through", "zone": "penstocks", "text": "Through a penstock in the middle of a line", "need": {"k": "through", "on": ["West Penstock", "East Penstock"], "m": 4.5}},
	{"id": "pipe_drop", "zone": "penstocks", "text": "Off a headwall into the basin", "need": {"k": "gap", "name": "Headwall Drop"}},

	{"id": "hall_marble", "zone": "hall", "text": "Marble, Crane Rail, marble", "need": {"k": "all", "on": ["Marble One", "Crane Rail", "Marble Two"]}},
	{"id": "hall_balcony", "zone": "hall", "text": "Down the Balcony Sixteen and into Pit One", "need": {"k": "all", "on": ["Balcony Sixteen", "Pit One"]}},
	{"id": "hall_spout", "zone": "hall", "text": "Out of Pit One by the spout", "need": {"k": "gap", "name": "Spout Gap"}},
	{"id": "hall_air", "zone": "hall", "text": "Three metres above Pit Two", "need": {"k": "air", "on": ["Pit Two"], "m": 3.0}},

	{"id": "terrace_flip", "zone": "terrace", "text": "Flip off the terrace", "need": {"k": "gap", "name": "Off the Terrace", "flip": true}},
	{"id": "terrace_hubba", "zone": "terrace", "text": "A draft hubba, top to bottom", "need": {"k": "whole", "on": ["West Draft Hubba West", "West Draft Hubba East", "Middle Draft Hubba West", "Middle Draft Hubba East", "East Draft Hubba West", "East Draft Hubba East"]}},
	{"id": "terrace_under", "zone": "terrace", "text": "Both undercroft ledges in one line", "need": {"k": "all", "on": ["Undercroft Ledge West", "Undercroft Ledge East"]}},

	{"id": "channel_weir", "zone": "channel", "text": "Over the Weir in switch", "need": {"k": "gap", "name": "Over the Weir", "switch": true}},
	{"id": "channel_piers", "zone": "channel", "text": "Three viaduct piers in one line", "need": {"k": "some", "on": ["Viaduct Pier One", "Viaduct Pier Two", "Viaduct Pier Three", "Viaduct Pier Four"], "n": 3}},
	{"id": "channel_pipe", "zone": "channel", "text": "The Pipe Bridge end to end", "need": {"k": "whole", "on": ["Pipe Bridge"]}},
	{"id": "channel_baffles", "zone": "channel", "text": "Two baffles in one line", "need": {"k": "some", "on": ["Baffle 1", "Baffle 2", "Baffle 3", "Baffle 4", "Baffle 5", "Baffle 6"], "n": 2}},

	{"id": "elbow_steps", "zone": "elbow", "text": "From the Elbow's deck to the steps", "need": {"k": "gap", "name": "Elbow to the Steps"}},
	{"id": "elbow_grab", "zone": "elbow", "text": "A grab out of the Elbow", "need": {"k": "air", "on": ["The Elbow"], "grab": true}},

	{"id": "spill_flip", "zone": "spillway", "text": "Flip across the Flip Gap", "need": {"k": "gap", "name": "Flip Gap", "flip": true}},
	{"id": "spill_ledges", "zone": "spillway", "text": "Training Wall, Lane Ledge, Landing Ledge", "need": {"k": "all", "on": ["Training Wall", "Lane Ledge", "Landing Ledge"]}},
	{"id": "spill_wall", "zone": "spillway", "text": "Ride the Sluice Gates", "need": {"k": "wall", "on": ["Sluice Gates"], "m": 1.5}},
	{"id": "spill_sill", "zone": "spillway", "text": "A grab off the Crest Sill", "need": {"k": "gap", "name": "Off the Sill", "grab": true}},

	{"id": "haul_grinds", "zone": "haulroad", "text": "Three different grinds on the Haul Road", "need": {"k": "grinds", "zone": "haulroad", "n": 3}},
	{"id": "haul_drop", "zone": "haulroad", "text": "Off the Haul Road, turning", "need": {"k": "gap", "name": "Haul Road Drop", "spin": 180}},
	{"id": "haul_long", "zone": "haulroad", "text": "Ten metres of parapet in one grind", "need": {"k": "grind", "on": ["Haul Parapet Middle", "Haul Parapet Bottom", "Landing Parapet", "Haul Kerb"], "m": 10.0}},

	{"id": "out_hip", "zone": "outfall", "text": "The outfall's hip, face to face", "need": {"k": "gap", "name": "Outfall Hip Transfer"}},
	{"id": "out_spans", "zone": "outfall", "text": "Three spans of the River Parapet in one line", "need": {"k": "some", "on": ["River Parapet 1", "River Parapet 2", "River Parapet 3", "River Parapet 4", "River Parapet 5", "River Parapet 6"], "n": 3}},
	{"id": "out_stage", "zone": "outfall", "text": "The Landing Stage and the Fish Steps", "need": {"k": "all", "on": ["Fish Steps Six", "Landing Stage"]}},

	{"id": "fish_steps", "zone": "fishladder", "text": "Six Fish Steps in one line, a trick over each", "need": {"k": "all", "on": ["Fish Steps One", "Fish Steps Two", "Fish Steps Three", "Fish Steps Four", "Fish Steps Five", "Fish Steps Six"]}},
	{"id": "fish_rail", "zone": "fishladder", "text": "The whole Eel Rail, every kink of it", "need": {"k": "whole", "on": ["Eel Rail"]}},
	{"id": "fish_walls", "zone": "fishladder", "text": "Both pool walls in one line", "need": {"k": "all", "on": ["Pool Wall West", "Pool Wall East"]}},
	{"id": "fish_screens", "zone": "fishladder", "text": "A flip out of the Screens Quarter", "need": {"k": "air", "on": ["Screens Quarter"], "flip": true}},

	{"id": "places_5", "zone": "", "text": "A line of five obstacles", "need": {"k": "places", "n": 5}},
	{"id": "places_8", "zone": "", "text": "A line of eight obstacles", "need": {"k": "places", "n": 8}},
	{"id": "places_11", "zone": "", "text": "A line of eleven obstacles", "need": {"k": "places", "n": 11}},
	{"id": "line_5k", "zone": "", "text": "5,000 in one line", "need": {"k": "value", "n": 5000}},
	{"id": "line_15k", "zone": "", "text": "15,000 in one line", "need": {"k": "value", "n": 15000}},
	{"id": "run_30k", "zone": "", "text": "30,000 in two minutes", "need": {"k": "total", "n": 30000}},
	{"id": "link_basin", "zone": "", "text": "Link the plaza to the basin", "need": {"k": "zones", "all": ["plaza", "basin"]}},
	{"id": "plaza_down", "zone": "", "text": "The Guide Wall and down the stairs in one line", "need": {"k": "all", "on": ["Guide Wall", "Basin Hubba South"]}},
	{"id": "link_river", "zone": "", "text": "Link the basin to the channel", "need": {"k": "zones", "all": ["basin", "channel"]}},
	{"id": "zones_4", "zone": "", "text": "Four districts in one line", "need": {"k": "zones", "n": 4}},
	{"id": "mix", "zone": "", "text": "A flip, a grab, a grind, a manual: one line", "need": {"k": "mix"}},
	{"id": "switch_4", "zone": "", "text": "Four obstacles in switch in one line", "need": {"k": "switch", "n": 4}},
	{"id": "differ_10", "zone": "", "text": "Ten tricks in a line, no two the same", "need": {"k": "differ", "n": 10}},
	{"id": "clean", "zone": "", "text": "Two minutes without a fall, 3,000 or more", "need": {"k": "clean", "n": 3000}},
]

var list: Array = LIST
var lines: Array = []            # what a program has linked, to be found: {id, zone, places: [obstacles, in order], secs}
var score: LineScore
var atlas: Atlas
var got := {}                    # id -> true; kept between runs
var fresh: Array = []            # done in this run, in order
var off := false                 # who skates is nobody (behind the title): nothing is done by it
var _spots := {}                 # goal -> name -> numbers
var _facts: Array = []           # what has been done in the line: {k, at, ...}
var _since := 0.0                # when what is being done now began
var _air := {}
var _into := {}                  # the air that led into the grind
var _man := {}                   # obstacle -> metres, of the manual under way
var _man_m := 0.0
var _wall := {}
var _roll := {}                  # obstacle -> metres rolled on it in the open line
var _rolled := {}                # ... and when last
var _grinding := false


func setup(sc: LineScore, a: Atlas, of: Array = LIST) -> void:
	score = sc
	atlas = a
	# a place that is not this one (the lot) has only those that need no names
	list = of.filter(func(g): return _wrong(g, a) == "")
	lines = lines.filter(func(l): return (l.places as Array).all(func(p): return a.groups.has(int(p))))
	begin()


## The lines of the place, from the file they are in.
static func read_lines(path: String) -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return d.get("lines", []) if d is Dictionary else []


func begin() -> void:
	fresh = []
	# (a run can be begun again in the middle of a grind or a manual)
	_parts_off()
	_clear()
	_since = 0.0


func _clear() -> void:
	_facts = []
	_roll = {}
	_rolled = {}


func _parts_off() -> void:
	_air = {}
	_into = {}
	_man = {}
	_man_m = 0.0
	_wall = {}
	_grinding = false


## Put somewhere else in the middle of it.
func forget() -> void:
	_parts_off()
	_clear()


# ---- what the place has to have for them ------------------------------------------------------------

## Goals that ask for what is not there: "id: what is wrong".
static func problems(a: Atlas) -> Array:
	var out: Array = []
	for g: Dictionary in LIST:
		var w := _wrong(g, a)
		if w != "":
			out.append("%s: %s" % [g.id, w])
	return out


static func _wrong(g: Dictionary, a: Atlas) -> String:
	var n: Dictionary = g.need
	if g.zone != "" and a.zone(g.zone).is_empty():
		return "no district %s" % g.zone
	for nm: String in n.get("on", []):
		if a.spots_named(nm).is_empty():
			return "no obstacle %s" % nm
	if n.has("name") and a.gap(n.name).is_empty():
		return "no gap %s" % n.name
	for z: String in n.get("all", []):
		if a.zone(z).is_empty():
			return "no district %s" % z
	match n.k:
		"whole":
			for nm: String in n.on:
				if a.length(a.spots_named(nm)[0]) < 1.0:
					return "nothing to grind on %s" % nm
		"grind", "into":
			var most := 0.0
			for nm: String in n.on:
				most = maxf(most, a.length(a.spots_named(nm)[0]))
			if most < float(n.get("m", 0.0)):
				return "no edge of %.1f m" % n.m
		"some":
			if _of_kind(n, a).size() < int(n.n):
				return "not so many of them"
		"air":
			if _of_kind(n, a).is_empty():
				return "nothing to fly out of"
		"grinds":
			if a.zone(n.zone).is_empty():
				return "no district %s" % n.zone
	return ""


static func _of_kind(n: Dictionary, a: Atlas) -> Array:
	var out: Array = []
	for nm: String in n.get("on", []):
		out.append_array(a.spots_named(nm))
	if n.has("zone"):
		for id: int in a.zone(n.zone).get("groups", []):
			if not n.has("kinds") or (n.kinds as Array).has(a.groups[id].kind):
				out.append(id)
	return out


# ---- what happens -----------------------------------------------------------------------------------

func _now() -> float:
	return score.now


## Every event of the simulation, before the score hears of it.
func on_event(e: Dictionary) -> void:
	match e.e:
		"air":
			_manual_over()
			if not _grinding:
				_since = _now()
			_air = {"flips": [], "grabs": [], "vert": bool(e.get("vert", false)), "group": int(e.get("group", 0)), "switch": _switch()}
		"catch":
			if not _air.is_empty():
				_air.flips.append(String(e.id))
		"grab":
			if not _air.is_empty():
				_air.grabs.append(String(e.id))
		"land":
			if not _air.is_empty():
				_fact("air", {"flips": _air.flips, "grabs": _air.grabs, "spin": _turned(e), "m": atlas.over(_air.group, e), "vert": _air.vert, "from": _air.group, "to": int(e.get("group", 0)), "switch": _air.switch})
			_air = {}
		"lock":
			_manual_over()
			if _air.is_empty():
				_since = minf(_since, _now()) if score.open else _now()
			_into = _air
			_into["spin"] = _turned(e)
			_air = {}
			_grinding = true
		"grind_end":
			_grinding = false
			if e.get("why", "") != "bail" and LineScore._grind_counts({"stall": e.get("stall", false), "dur": float(e.get("dur", 0.0)), "len": float(e.get("len", 0.0))}):
				_fact("grind", {"type": String(e.get("type", "")), "m": float(e.get("len", 0.0)), "on": int(e.get("group", 0)), "flips": _into.get("flips", []), "grabs": _into.get("grabs", []), "spin": int(_into.get("spin", 0))})
			_into = {}
		"manual":
			if not score.open:
				_since = _now()
			_man = {}
			_man_m = 0.0
		"manual_end":
			if e.get("why", "") in ["bail", "stumble"]:
				_man = {}
				_man_m = 0.0
			_manual_over()
		"wall":
			if not score.open:
				_since = _now()
			_wall = {"on": int(e.get("group", 0)), "m": 0.0}
		"wall_end":
			if not _wall.is_empty():
				_fact("wall", _wall)
			_wall = {}
		"bail":
			_parts_off()


## (off an edge or into a grind it ends without a word)
func _manual_over() -> void:
	if _man_m > 1.6:
		_fact("manual", {"on": _man, "m": _man_m})
	_man = {}
	_man_m = 0.0


func _switch() -> bool:
	return score.sim != null and score.sim.switched


## Half turns, as the score counts them.
static func _turned(e: Dictionary) -> int:
	var s := absf(float(e.get("spin", 0.0)))
	var half := int(round(s / 180.0)) * 180
	return half - 180 if s < half - 60.0 else half


func _fact(k: String, d: Dictionary) -> void:
	d["k"] = k
	d["at"] = _now()
	_facts.append(d)
	# (what led to no line is not kept for ever)
	if _facts.size() > 60 and not score.open:
		_facts = _facts.slice(30)


## Every tick: how far he goes on what.
func tick(sim: SkaterSim, dt: float) -> void:
	if sim.state != SkaterSim.S.RIDE:
		if not _wall.is_empty():
			_wall.m += sim.vel.length() * dt
		return
	var m := sim.vel.length() * dt
	if sim.manual != 0:
		_man[sim.surf_group] = float(_man.get(sim.surf_group, 0.0)) + m
		_man_m += m
	if score.open:
		_roll[sim.surf_group] = float(_roll.get(sim.surf_group, 0.0)) + m
		_rolled[sim.surf_group] = _now()


## Everything the score says, in order.
func on_score(f: Dictionary) -> void:
	match f.k:
		"open":
			# of what has been done before, only what the line began with
			_facts = _facts.filter(func(x): return float(x.at) >= _since)
			_roll = {}
			_rolled = {}
		"bank":
			if not score.lines.is_empty():
				_look_at(score.lines[-1])
			_clear()
		"lost":
			_clear()
		"over":
			_look_at_run()


func _look_at(l: Dictionary) -> void:
	if off:
		return
	for g: Dictionary in list:
		if not got.has(g.id) and met(g.need, l):
			_got(g)
	for k: Dictionary in lines:
		if not got.has(k.id) and _goes(k.places, l.spots):
			_got({"id": k.id, "zone": k.zone, "text": line_text(k), "line": true})


## Is one way in the other, in its order?
static func _goes(way: Array, spots: Array) -> bool:
	var i := 0
	for s: Variant in spots:
		if i < way.size() and int(s) == int(way[i]):
			i += 1
	return i == way.size()


func _look_at_run() -> void:
	if score.free or off:
		return
	for g: Dictionary in list:
		if got.has(g.id):
			continue
		match g.need.k:
			"total":
				if score.total >= int(g.need.n):
					_got(g)
			"clean":
				if score.falls == 0 and score.total >= int(g.need.n):
					_got(g)


func _got(g: Dictionary) -> void:
	got[g.id] = true
	fresh.append(g.id)
	done.emit(g)


# ---- is it done? ------------------------------------------------------------------------------------

func _ids(n: Dictionary) -> Array:
	var out: Array = []
	for nm: String in n.get("on", []):
		out.append_array(atlas.spots_named(nm))
	return out


func _any(k: String, f: Callable) -> bool:
	return _facts.any(func(x): return x.k == k and f.call(x))


## Is a need met by a line (as the score banked it) and by what was done in it?
func met(n: Dictionary, l: Dictionary) -> bool:
	var spots: Array = (l.spots as Array).map(func(x): return int(x))
	match n.k:
		"whole":
			var ids := _ids(n)
			return _any("grind", func(x): return ids.has(x.on) and float(x.m) >= 0.9 * atlas.length(x.on))
		"grind":
			var ids := _ids(n)
			return _any("grind", func(x): return ids.has(x.on) and float(x.m) >= float(n.m))
		"into":
			var ids := _ids(n)
			return _any("grind", func(x): return ids.has(x.on) and not (x.flips as Array).is_empty() and float(x.m) >= float(n.get("m", 0.0)))
		"manual":
			var ids := _ids(n)
			return _any("manual", func(x): return ids.any(func(i): return float((x.on as Dictionary).get(i, 0.0)) >= float(n.m)))
		"wall":
			var ids := _ids(n)
			return _any("wall", func(x): return ids.has(x.on) and float(x.m) >= float(n.m))
		"air":
			var ids := _of_kind(n, atlas)
			return _any("air", func(x): return ids.has(x.from) and float(x.m) >= float(n.get("m", 0.0)) and (not n.get("grab", false) or not (x.grabs as Array).is_empty()) and (not n.get("flip", false) or not (x.flips as Array).is_empty()))
		"through":
			# (and something done after it: what is rolled through at the end of a line is not in the middle of it)
			var to: float = l.items[-1].at if not l.items.is_empty() else 0.0
			return _ids(n).any(func(i): return float(_roll.get(i, 0.0)) >= float(n.m) and float(_rolled.get(i, 0.0)) < to)
		"gap":
			return _gap_met(n, l)
		"all":
			return (n.on as Array).all(func(nm): return atlas.spots_named(nm).any(func(i): return spots.has(i)))
		"some":
			var of := _of_kind(n, atlas)
			return spots.filter(func(i): return of.has(i)).size() >= int(n.n)
		"places":
			return spots.size() >= int(n.n)
		"zones":
			var z := {}
			for s: int in spots:
				var id := atlas.zone_of(s)
				if id != "":
					z[id] = true
			return z.size() >= int(n.get("n", 0)) and (n.get("all", []) as Array).all(func(x): return z.has(x))
		"value":
			return int(l.value) >= int(n.n)
		"grinds":
			var kinds := {}
			for x: Dictionary in _facts:
				if x.k == "grind" and atlas.zone_of(x.on) == n.zone:
					kinds[x.type] = true
			return kinds.size() >= int(n.n)
		"mix":
			return _any("manual", func(_x): return true) and _any("grind", func(_x): return true) \
				and _facts.any(func(x): return x.k in ["air", "grind"] and not (x.flips as Array).is_empty()) and _facts.any(func(x): return x.k in ["air", "grind"] and not (x.grabs as Array).is_empty())
		"switch":
			# (on so many things: four tricks on plain ground came to anybody who had landed backwards and pressed everything)
			var on := {}
			for i: Dictionary in l.items:
				if int(i.spot) != 0 and String(i.name).begins_with("Switch"):
					on[int(i.spot)] = true
			return on.size() >= int(n.n)
		"differ":
			var names := {}
			for i: Dictionary in l.items:
				if names.has(i.name):
					return false
				names[i.name] = true
			return names.size() >= int(n.n)
	return false


## Over a gap, and how: the trick says its name, and what was done over it was done just before.
func _gap_met(n: Dictionary, l: Dictionary) -> bool:
	for i: Dictionary in l.items:
		if not String(i.name).contains(n.name):
			continue
		if n.get("switch", false) and not String(i.name).begins_with("Switch"):
			continue
		for x: Dictionary in _facts:
			if not x.k in ["air", "grind"] or absf(float(x.at) - float(i.at)) > 0.05:
				continue
			if n.get("flip", false) and (x.flips as Array).is_empty():
				continue
			if n.get("grab", false) and (x.grabs as Array).is_empty():
				continue
			if int(x.spin) < int(n.get("spin", 0)):
				continue
			return true
	return false


# ---- for the pages ----------------------------------------------------------------------------------

func of_zone(z: String) -> Array:
	return list.filter(func(g): return g.zone == z).map(func(g): return {"id": g.id, "text": g.text, "done": got.has(g.id)})


## What is still to be done in a district, or anywhere: of those that ask for more and more of the same, the next one only.
func open_of(z: String) -> Array:
	var out: Array = []
	var kinds := {}
	for g: Dictionary in list:
		if g.zone != z or got.has(g.id) or z == "" and kinds.has(g.need.k):
			continue
		kinds[g.need.k] = true
		out.append({"id": g.id, "text": g.text, "done": false})
	return out


## [found, all]
func lines_count() -> Array:
	return [lines.filter(func(l): return got.has(l.id)).size(), lines.size()]


## From where to where, and over how many.
func line_text(l: Dictionary) -> String:
	return "%s to %s, %d obstacles" % [atlas.groups[int(l.places[0])].name, atlas.groups[int(l.places[-1])].name, l.places.size()]


## [done, all]
func count() -> Array:
	return [list.filter(func(g): return got.has(g.id)).size(), list.size()]


func text_of(id: String) -> String:
	for g: Dictionary in list:
		if g.id == id:
			return g.text
	for l: Dictionary in lines:
		if l.id == id:
			return line_text(l)
	return ""
