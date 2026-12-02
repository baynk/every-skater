extends RefCounted
## A tape played once more from nothing, with the provers' guard looking at every tick (through anything, in anything, no ground under
## him, under the lowest ground, out of the place, badly put down after a fall) and their rig at every eighth of a second (off the map,
## under water, hanging somewhere). What the game kept of a run is looked at with it: did anything break?

const DRig := preload("res://tests/director/lib/drig.gd")
const Guard := preload("res://tests/prove/lib/guard.gd")


class Sim extends SkaterSim:
	var eye = null

	func tick(i: SimInput, dt: float) -> void:
		eye.before()
		super.tick(i, dt)
		eye.after()


## {broke: [{check, tick, at, ...}], ticks, path: [[t, x, y, z]] ten times a second, lowest, falls, stumbles, total, over, end, tricks, zones}
## `downs` is what the game keeps beside a tape with falls in it: when he was up again, and where.
static func play(w, at: Dictionary, secs: float, tape: PackedByteArray, pl = null, sim = null, downs = null) -> Dictionary:
	var s = sim if sim != null else Sim.new()
	var r := DRig.new()
	r.setup(w, s)
	var g := Guard.new()
	g.setup(w, s)
	s.eye = g
	r.hands = Callable()
	if pl != null:
		r.zone_of = pl.district
	r.begin(at, secs)
	s.waits = downs is Array
	g.begin()
	var down_i := 0
	var path: Array = []
	var zones: Array = []
	var lowest := INF
	var way := PackedVector3Array()
	var last := -1
	var n := tape.size() / 3
	for k in n:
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
		lowest = minf(lowest, s.pos.y)
		if (k + 1) % 12 == 0:
			way.append(s.pos)
		if k % 12 == 0:
			path.append([snappedf(k / 120.0, 0.01), snappedf(s.pos.x, 0.001), snappedf(s.pos.y, 0.001), snappedf(s.pos.z, 0.001)])
			if pl != null:
				var z: String = pl.district(s.pos)
				if z != "" and (zones.is_empty() or zones[-1][0] != z):
					zones.append([z, snappedf(k / 120.0, 0.1)])
		if r.score.over and last < 0:
			last = k
	s.eye = null
	g.sim = null
	var broke: Array = []
	for e: Dictionary in g.events:
		broke.append(_js(e))
	for o: Dictionary in r.outs:
		broke.append({"check": o.kind, "tick": o.tick, "at": o.at, "v": o.v, "was": o.state, "is": o.state})
	var tricks: Array = []
	for q: Dictionary in r.landed:
		tricks.append({"t0": snappedf(q.t0, 0.01), "t1": snappedf(q.t1, 0.01), "name": q.name, "full": int(q.full), "on": int(q.on), "what": pl.name_of(int(q.on)) if pl != null and int(q.on) != 0 else "", "kind": q.kind, "line": int(q.line)})
	return {"broke": broke, "counts": g.counts, "ticks": n, "path": path, "zones": zones, "lowest": snappedf(lowest, 0.001), "falls": r.bails, "stumbles": r.stumbles, "total": r.score.total, "over": r.score.over, "over_at": last, "end": [s.pos.x, s.pos.y, s.pos.z], "tricks": tricks, "airs": r.airs, "grinds": r.grinds, "obstacles": r.visits.size(), "idle_most": snappedf(r.idle_most, 0.01), "poor": r.poor, "state": r.state_text(), "way": Marshalls.raw_to_base64(way.to_byte_array()).md5_text(), "ways": way.size()}


static func _js(v):
	if v is Vector3:
		return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _js(v[k])
		return d
	if v is Array:
		return v.map(func(x): return _js(x))
	return v
