class_name Atlas
extends RefCounted
## What there is in the place, by district: obstacles with their names and edges, gaps with where they go from and to, places to
## start from. Read from the level; only the words about the gaps are written by hand.

const RAMPS := ["quarter", "hip", "bowl"]
const ZONES := {"plaza": "Headworks Plaza", "doubleset": "Double Set", "forecourt": "Forecourt", "basin": "Forebay Basin", "penstocks": "Penstocks",
	"hall": "Turbine Hall", "terrace": "Terrace and Undercroft", "channel": "Tailrace Channel", "elbow": "The Elbow", "spillway": "Spillway",
	"haulroad": "Haul Road", "outfall": "Outfall", "fishladder": "Fish Ladder"}
## name -> from where, to where, and how to find it
const GAPS := {
	"Upper Eight": ["the plaza, head of the steps", "the landing between the eights", "Eight stairs. Straight across the plaza, and pop on the last bricks."],
	"Lower Eight": ["the landing between the eights", "the forecourt", "Eight more. Land the first set straight and there is time for a push."],
	"Fish Steps One": ["the head of the fish ladder", "its first landing", "The ladder is one straight line. This is the top of it."],
	"Fish Steps Two": ["the first landing", "the second", "Land the flight above rolling straight, and go again."],
	"Fish Steps Three": ["the second landing", "the third", "Land the flight above rolling straight, and go again."],
	"Fish Steps Four": ["the third landing", "the fourth", "Land the flight above rolling straight, and go again."],
	"Fish Steps Five": ["the fourth landing", "the fifth", "Land the flight above rolling straight, and go again."],
	"Fish Steps Six": ["the fifth landing", "the foot of the ladder", "The last flight, down to the river path."],
	"Basin Seventeen": ["the plaza, west rim of the basin", "the basin floor", "Seventeen stairs between two hubbas. Straight in, and fast."],
	"Balcony Sixteen": ["the control balcony", "the floor of the hall", "Sixteen stairs indoors. The balcony is the run-up."],
	"Balcony Drop": ["the edge of the control balcony", "the floor of the hall", "Between the stairs and the roll-in the balcony just ends."],
	"Flip Gap": ["the Flip Bucket", "the landing slope", "Straight down the spillway. The bucket at the bottom throws you across."],
	"Spout Gap": ["the spout of Pit One", "the hall floor, south side", "Into Pit One, and out by the notch in its south lip."],
	"Over the Weir": ["the channel, one side of the weir", "the other side", "The low wall across the channel. All the way over it."],
	"Basin Hip Transfer": ["one face of the basin's hip", "the other face", "Where the north wall steps back: up one face, down the other."],
	"Outfall Hip Transfer": ["one face of the outfall's hip", "the other face", "The corner at the end of the channel: up one face, down the other."],
	"Headwall Drop": ["a wall above a penstock mouth", "the basin", "The long ledge over the pipe. Leave it on the basin's side."],
	"Parapet Drop": ["the plaza's west parapet", "the fish ladder below", "Behind the start, over the wall."],
	"Elbow to the Steps": ["the deck above the Elbow", "the lower fish ladder", "Up the Elbow on to its deck, and off the far side."],
	"Off the Terrace": ["the south edge of the terrace", "the channel below", "Over a terrace ledge, or between two of them."],
	"Off the Slip": ["the rim of the Slip, west of the basin", "the basin floor", "From the plaza straight at the basin: pop on the rim, past the whole bank."],
	"Over the Pool": ["the ramp west of the Gauge Pool", "the ramp on its far side", "Ramp to ramp. It takes speed and a whole pop: a short one meets the kerb."],
	"Off the Sill": ["the sill on the spillway's crest", "the chute below", "Up over the crest, pop on the sill, and come down on the slope."],
	"Off the Forecourt": ["the forecourt's south edge", "the channel", "The forecourt ends without a kerb. Fast, and a whole pop, past the bank."],
	"Haul Road Drop": ["a break in the haul road's parapet", "the spillway below", "Two breaks in the west parapet: one near the top, one lower down."],
}

var zones: Array = []            # {id, name, groups: [int], gaps: [index into gaps], spawns: [{id, pos, dir, speed}], min: Vector2, max: Vector2}
var groups := {}                 # number -> {id, name, zone, kind, at: Vector3, edges: [PackedVector2Array]}
var gaps: Array = []             # every name once: {name, zone, spot, ways: [[from, to]], from, to, hint}
var _gap_zone := {}              # spot number -> district
var _longest := {}               # obstacle -> metres of its longest edge
var _area := {}
var _top := {}                   # obstacle with a wall to fly out of -> how high its top is


func setup(meta: Dictionary, edges: EdgeSet) -> void:
	zones = []
	groups = {}
	gaps = []
	_gap_zone = {}
	_longest = {}
	_area = {}
	_top = {}
	var at := {}
	for s: Dictionary in meta.get("spots", []):
		at[int(s.group)] = Vector3(s.pos[0], s.pos[1], s.pos[2])
	var gs: Dictionary = meta.get("groups", {})
	for k: String in gs:
		var g: Dictionary = gs[k]
		groups[int(k)] = {"id": int(k), "name": String(g.get("name", "")), "zone": String(g.get("zone", "")), "kind": String(g.get("kind", "")), "at": at.get(int(k), Vector3.ZERO), "edges": []}
	for p: EdgeSet.Poly in edges.polys:
		if p.group == 0 or not groups.has(p.group):
			continue
		_longest[p.group] = maxf(float(_longest.get(p.group, 0.0)), p.length)
		if groups[p.group].kind in RAMPS:
			for q in p.pts:
				_top[p.group] = maxf(float(_top.get(p.group, -1.0e6)), q.y)
		var flat := PackedVector2Array()
		for q in p.pts:
			flat.append(Vector2(q.x, q.z))
		if p.closed and flat.size() > 2:
			flat.append(flat[0])
		groups[p.group].edges.append(flat)
		if groups[p.group].at == Vector3.ZERO:
			groups[p.group].at = p.pts[p.pts.size() / 2]
	for z: Dictionary in meta.get("zones", []):
		var area := PackedVector2Array()
		for q: Array in z.get("area", []):
			area.append(Vector2(q[0], q[1]))
		if area.is_empty():
			continue
		_area[String(z.name)] = area
		var d := {"id": String(z.name), "name": ZONES.get(z.name, String(z.get("display", z.name)).capitalize()), "groups": [], "gaps": [], "spawns": [], "min": area[0], "max": area[0]}
		for q in area:
			d.min = (d.min as Vector2).min(q)
			d.max = (d.max as Vector2).max(q)
		for g: Dictionary in groups.values():
			if g.zone == d.id:
				d.groups.append(g.id)
		for s: Dictionary in meta.get("spawns", []):
			if s.get("zone", "") == d.id and s.get("id", "") != "start":
				d.spawns.append(s)
		zones.append(d)
	_read_gaps(meta)


## How high an air out of an obstacle went over its top, wherever on its face it was left (what says the landing); without a top: over where he left.
func over(g: int, e: Dictionary) -> float:
	var h := float(e.get("height", 0.0))
	if e.get("vert", false) or not _top.has(g) or not e.has("pos") or not e.has("drop"):
		return h
	return minf(h, (e.pos as Vector3).y + float(e.drop) + h - float(_top[g]))


func _read_gaps(meta: Dictionary) -> void:
	var list: Array = meta.get("gaps", [])
	var by := {}
	for i in list.size():
		var g: Dictionary = list[i]
		var way := [_end(g, "from"), _end(g, "to")]
		if not by.has(g.name):
			var spot := 10000 + i
			if g.get("group") != null and int(g.group) != 0:
				spot = int(g.group)
			var w: Array = GAPS.get(g.name, [])
			var zone := ""
			if groups.has(spot):
				zone = groups[spot].zone
			elif g.get("from_group") != null and groups.has(int(g.get("from_group", 0))):
				zone = groups[int(g.from_group)].zone
			if zone == "":
				zone = district_at(way[0])
			if zone == "":
				zone = district_at(way[1])
			# (one nobody has found words for yet is told by what is at its ends)
			if w.is_empty():
				w = [_end_name(g, "from", way[0]), _end_name(g, "to", way[1]), "The arrow on the plan is the way over it."]
			by[g.name] = {"name": g.name, "zone": zone, "spot": spot, "ways": [], "from": w[0], "to": w[1], "hint": w[2]}
			_gap_zone[spot] = zone
			gaps.append(by[g.name])
			for z: Dictionary in zones:
				if z.id == zone:
					z.gaps.append(gaps.size() - 1)
		by[g.name].ways.append(way)


func _end(g: Dictionary, which: String) -> Vector3:
	if g.get(which + "_group") != null and groups.has(int(g.get(which + "_group", 0))) and groups[int(g[which + "_group"])].at != Vector3.ZERO:
		return groups[int(g[which + "_group"])].at
	var b: Array = g.get(which + "_box", [])
	return (_v(b[0]) + _v(b[1])) * 0.5 if b.size() == 2 else Vector3.ZERO


func _end_name(g: Dictionary, which: String, at: Vector3) -> String:
	var n: int = int(g[which + "_group"]) if g.get(which + "_group") != null else 0
	if groups.has(n):
		return groups[n].name
	return String(zone(district_at(at)).get("name", "the ground"))


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func zone(id: String) -> Dictionary:
	for z: Dictionary in zones:
		if z.id == id:
			return z
	return {}


## The district a place is in, seen from above.
func district_at(p: Vector3) -> String:
	var best := ""
	var size := 1.0e9
	for id: String in _area:
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), _area[id]):
			# (of two over each other the smaller one)
			var z := zone(id)
			var a := ((z.max as Vector2) - (z.min as Vector2))
			if a.x * a.y < size:
				size = a.x * a.y
				best = id
	return best


func zone_of(spot: int) -> String:
	if groups.has(spot):
		return groups[spot].zone
	return _gap_zone.get(spot, "")


## The longest single edge of an obstacle, in metres.
func length(group: int) -> float:
	return float(_longest.get(group, 0.0))


## The numbers an obstacle or gap goes by in a line.
## The obstacles' names by number.
func names() -> Dictionary:
	var out := {}
	for id: int in groups:
		out[id] = groups[id].name
	return out


func spots_named(name: String) -> Array:
	var out: Array = []
	for g: Dictionary in groups.values():
		if g.name == name:
			out.append(g.id)
	for g: Dictionary in gaps:
		if g.name == name and not out.has(g.spot):
			out.append(g.spot)
	return out


func gap(name: String) -> Dictionary:
	for g: Dictionary in gaps:
		if g.name == name:
			return g
	return {}


## The district most of a line's obstacles are in; of two the first.
func zone_of_line(spots: Array) -> String:
	var n := {}
	var best := ""
	for s in spots:
		var z := zone_of(int(s))
		if z == "":
			continue
		n[z] = int(n.get(z, 0)) + 1
	for s in spots:
		var z := zone_of(int(s))
		if z != "" and (best == "" or int(n[z]) > int(n[best])):
			best = z
	return best
