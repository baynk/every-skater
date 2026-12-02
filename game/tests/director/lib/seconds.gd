extends RefCounted
## What is on a tape, second by second (tape_seconds.gd): the tape is played once more from nothing by the plain judge, and of every second is told where he is, in what
## light (sun, shade, under a roof; asked of the place with rays, ten times a second), what he does, how fast and how high, and whether he rides into the sun; beside it
## every trick with the kinds of things it is and what it was done on. "pushes": how often a pushing foot came down in it; "turn": degrees by which the way he rides turned on the ground; "down": seconds of it fallen.

const DRig := preload("res://tests/director/lib/drig.gd")
const Look := preload("res://src/art/look.gd")
const CHEST := 1.2                # m over the wheels: there the light is asked for
const ROOF := 40.0                # m up in which a roof is looked for
const SUN := 140.0                # m towards the sun in which something may stand
const EACH := 12                  # ticks between two looks
const FLIPS := ["Flip", "Kickflip", "Heelflip", "Hardflip", "Shove-It", "Bigspin", "Impossible", "Varial"]
const GRABS := ["Indy", "Stalefish", "Tailgrab", "Method", "Mute", "Nosegrab", "Crail", "Melon", "Airwalk", "Benihana", "Rocket"]


## In what light he is whose wheels are there.
static func light_at(w, p: Vector3, sun: Vector3) -> String:
	var c := p + Vector3.UP * CHEST
	# (a room has a roof, also where nothing of it can be ridden into: the hall's is drawn only, and the sun comes through its windows in patches)
	for v: Dictionary in w.meta.get("volumes", []):
		var a: Array = v.box[0]
		var b: Array = v.box[1]
		if p.x > a[0] and p.x < b[0] and c.y > a[1] and p.y < b[1] and p.z > a[2] and p.z < b[2]:
			return "roof"
	if w.clear(c, c + sun * SUN):
		return "sun"
	return "shade" if w.clear(c, c + Vector3.UP * ROOF) else "roof"


## What kinds of thing a trick is: of what is done (grind, wallride, manual, revert, flip, grab, spin, ollie), and then of what it is done on, as the place calls it.
static func kind_of(name: String, kind: String, on: String) -> Array:
	var words := name.replace(",", "").split(" ")
	var out: Array = []
	match kind:
		"grind", "manual", "revert":
			out.append(kind)
		"wall":
			out.append("wallride")
		"air":
			pass
		_:
			out.append(kind)
	if words.has("Flip") or Array(words).any(func(q: String) -> bool: return q in FLIPS):
		out.append("flip")
	if Array(words).any(func(q: String) -> bool: return q in GRABS):
		out.append("grab")
	if kind == "air":
		var m := RegEx.create_from_string("\\b(360|540|720|900|1080)\\b(?! Flip)").search(name)
		if m != null:
			out.append("spin")
		if out.is_empty():
			out.append("ollie")
	if on != "":
		out.append(on)
	return out


## What the place calls the thing of that name: ledge, rail, stairs, quarter ... A gap of it is called a gap when it has no thing of its own.
static func what_is(w, what: String, name: String) -> String:
	for g: String in w.meta.get("groups", {}):
		if w.meta.groups[g].name == what:
			return w.meta.groups[g].kind
	for g: Dictionary in w.meta.get("gaps", []):
		if g.name == what or name.ends_with(", " + String(g.name)):
			var of := str(int(g.get("group", 0)))
			return w.meta.groups[of].kind if w.meta.get("groups", {}).has(of) else "gap"
	return ""


## `downs`: as the game keeps it beside a tape with falls (when he was up again, and where).
static func play(w, at: Dictionary, secs: float, tape: PackedByteArray, places = null, downs = null, sun := Look.SUN_DIR) -> Dictionary:
	var r := DRig.new()
	r.setup(w)
	r.hands = Callable()
	if places != null:
		r.zone_of = places.district
	r.begin(at, secs)
	var s: SkaterSim = r.sim
	s.waits = downs is Array
	var down_i := 0
	var fell: Array = []
	var sec: Array = []
	var now := {}
	var flat_sun := Vector2(sun.x, sun.z).normalized()
	var way := Vector2.ZERO            # (where he rode to a tick ago, on the ground)
	var push_was := -1.0
	for k in tape.size() / 3:
		r.inp.x = (tape[k * 3] - 128) / 100.0
		r.inp.y = (tape[k * 3 + 1] - 128) / 100.0
		r.inp.set_bits(tape[k * 3 + 2])
		if s.waits and s.state == SkaterSim.S.BAIL:
			var up: Array = downs[down_i] if down_i < downs.size() else []
			s.is_up = not up.is_empty() and k + 1 >= int(up[0])
			s.lies_at = Vector3(int(up[1]) / 1000.0, int(up[2]) / 1000.0, int(up[3]) / 1000.0) if up.size() >= 4 else Vector3.INF
			s.lies_dir = Vector3(sin(int(up[4]) / 1000.0), 0, cos(int(up[4]) / 1000.0)) if up.size() >= 5 and int(up[4]) != Session.NO_WAY else Vector3.ZERO
			s.lies_still = up.size() >= 6
			s.taped = true
		r.step()
		for e: Dictionary in r.events:
			if e.e == "respawn":
				down_i += 1
			elif e.e == "bail":
				fell.append([snappedf(k / 120.0, 0.01), e.get("why", "")])
		if k % 120 == 0:
			now = {"n": {}, "light": {}, "v": 0.0, "v_most": 0.0, "high": 0.0, "into_sun": 0.0, "looks": 0, "zone": "", "pos": [], "ticks": 0, "pushes": 0, "turn": 0.0}
			sec.append(now)
		now.ticks += 1
		var st: String = "manual" if s.manual != 0 and s.state == SkaterSim.S.RIDE else SkaterSim.S.keys()[s.state]
		now.n[st] = int(now.n.get(st, 0)) + 1
		var v := s.vel.length()
		now.v += v
		now.v_most = maxf(now.v_most, v)
		if s.push_t >= s.push_down and push_was >= 0.0 and push_was < s.push_down:
			now.pushes += 1
		push_was = s.push_t
		var to := Vector2(s.vel.x, s.vel.z) if s.state == SkaterSim.S.RIDE else Vector2.ZERO
		if to.length() > 1.0 and way.length() > 1.0:
			now.turn += rad_to_deg(absf(way.angle_to(to)))
		way = to
		if k % EACH == 0:
			var l := light_at(w, s.pos, sun)
			now.light[l] = int(now.light.get(l, 0)) + 1
			now.looks += 1
			now.into_sun += Vector2(s.vel.x, s.vel.z).normalized().dot(flat_sun) if v > 1.0 else 0.0
			if s.state == SkaterSim.S.AIR:
				var h: Dictionary = w.ray(s.pos + Vector3.UP * 0.2, s.pos + Vector3.DOWN * 20.0)
				now.high = maxf(now.high, s.pos.y - h.position.y if not h.is_empty() else 0.0)
			if places != null and now.zone == "":
				now.zone = places.district(s.pos)
			if (now.pos as Array).is_empty():
				now.pos = [snappedf(s.pos.x, 0.1), snappedf(s.pos.y, 0.1), snappedf(s.pos.z, 0.1)]
	var tricks: Array = []
	for q: Dictionary in r.landed:
		var what: String = places.name_of(int(q.on)) if places != null and int(q.on) != 0 else ""
		var on := what_is(w, what, q.name)
		tricks.append({"t0": snappedf(q.t0, 0.01), "t1": snappedf(q.t1, 0.01), "name": q.name, "full": int(q.full), "what": what, "on": on, "is": kind_of(q.name, q.kind, on), "kind": q.kind, "line": int(q.line)})
	return {"total": r.score.total, "falls": r.bails, "fell": fell, "over": r.score.over, "state": r.state_text(), "sec": sec.map(_told), "tricks": tricks, "airs": r.airs, "grinds": r.grinds, "ticks": tape.size() / 3}


static func _told(q: Dictionary) -> Dictionary:
	var light := ""
	for l: String in q.light:
		if light == "" or int(q.light[l]) > int(q.light[light]):
			light = l
	var n := func(k: String) -> int: return int(q.n.get(k, 0))
	var doing := "rolls"
	if n.call("BAIL") > 0:
		doing = "falls"
	elif n.call("GRIND") >= 12:
		doing = "grind"
	elif n.call("WALL") >= 6:
		doing = "wallride"
	elif n.call("AIR") >= 20:
		doing = "air"
	elif n.call("manual") >= 20:
		doing = "manual"
	elif q.v / maxf(q.ticks, 1.0) < 0.8:
		doing = "stands"
	return {"zone": q.zone, "pos": q.pos, "light": light, "light_part": snappedf(float(q.light.get(light, 0)) / maxf(q.looks, 1.0), 0.01), "into_sun": snappedf(q.into_sun / maxf(q.looks, 1.0), 0.01), "v": snappedf(q.v / maxf(q.ticks, 1.0), 0.1), "v_most": snappedf(q.v_most, 0.1), "high": snappedf(q.high, 0.01), "doing": doing, "pushes": q.pushes, "turn": snappedf(q.turn, 0.1), "down": snappedf(n.call("BAIL") / 120.0, 0.01)}
