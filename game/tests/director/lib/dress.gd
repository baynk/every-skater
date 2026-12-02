extends RefCounted
## What happens in a tape, played once more from nothing by the plain judge: where he was, what was landed when, the lines, the
## big airs and long grinds, how long nothing happened. (And so: is it the same run?)

const DRig := preload("res://tests/director/lib/drig.gd")
const Hands := preload("res://tests/director/lib/hands.gd")


## Plays a tape with nobody's hands in between.
static func play(w, at: Dictionary, secs: float, tape: PackedByteArray, places = null) -> Dictionary:
	var r := DRig.new()
	r.setup(w)
	r.hands = Callable()
	if places != null:
		r.zone_of = places.district
	r.begin(at, secs)
	var path: Array = []
	var evs: Array = []
	var zones: Array = []
	var idle: Array = []
	var speeds := PackedFloat32Array()
	var slow := 0
	var rolled := 0
	var fast := 0
	for k in tape.size() / 3:
		r.inp.x = (tape[k * 3] - 128) / 100.0
		r.inp.y = (tape[k * 3 + 1] - 128) / 100.0
		r.inp.set_bits(tape[k * 3 + 2])
		r.step()
		var v := r.sim.vel.length()
		if k % 12 == 0:
			path.append([snappedf(k / 120.0, 0.01), snappedf(r.sim.pos.x, 0.02), snappedf(r.sim.pos.y, 0.02), snappedf(r.sim.pos.z, 0.02), r.sim.state if r.sim.manual == 0 else 5])
			if places != null:
				var z: String = places.district(r.sim.pos)
				if z != "" and (zones.is_empty() or zones[-1][0] != z):
					zones.append([z, snappedf(k / 120.0, 0.1)])
		if r.sim.state != SkaterSim.S.BAIL:
			rolled += 1
			if r.sim.state == SkaterSim.S.RIDE and r.sim.up.y > 0.9:
				slow += int(v < 4.0)
			fast += int(v > 10.0)
		for e: Dictionary in r.events:
			if e.e in ["bail", "stumble", "pump", "wall", "wall_end", "clip", "hop", "fakie"]:
				evs.append([snappedf(k / 120.0, 0.01), e.e, e.get("why", e.get("gain", ""))])
	var tricks: Array = []
	var last := 0.0
	for q: Dictionary in r.landed:
		tricks.append({"t0": snappedf(q.t0, 0.01), "t1": snappedf(q.t1, 0.01), "name": q.name, "pts": int(q.pts), "full": int(q.full), "on": int(q.on), "what": places.name_of(int(q.on)) if places != null and int(q.on) != 0 else "", "kind": q.kind, "line": int(q.line)})
		if float(q.t0) - last > 1.5:
			idle.append([snappedf(last, 0.1), snappedf(float(q.t0), 0.1)])
		last = maxf(last, float(q.t1))
	var lines: Array = []
	for i in r.line_log.size():
		var l: Array = r.line_log[i]
		lines.append({"t0": snappedf(l[0] / 120.0, 0.01), "t1": snappedf(l[1] / 120.0, 0.01), "value": l[2], "mult": l[3], "tricks": l[4], "why": l[5]})
	return {"total": r.score.total, "falls": r.bails, "stumbles": r.stumbles, "over": r.score.over, "state": r.state_text(), "path": path, "events": evs, "districts": zones, "tricks": tricks, "lines_at": lines, "airs": r.airs, "grinds": r.grinds, "idle": idle, "idle_most": snappedf(r.idle_most, 0.01), "poor": r.poor, "show": snappedf(r.show, 0.01), "worth": snappedf(r.worth(), 0.01), "slow": snappedf(slow / maxf(rolled, 1.0), 0.001), "fast": snappedf(fast / maxf(rolled, 1.0), 0.001), "obstacles": r.visits.size(), "names": r.names.size(), "limits": Hands.limits(tape), "end": [r.sim.pos.x, r.sim.pos.y, r.sim.pos.z], "secs": tape.size() / 360.0}


## In words, for a person.
static func tell(d: Dictionary) -> String:
	var s := "%d points in %d lines (%s), %d tricks, %d obstacles, %d falls, %d stumbles, %d landings not clean; show %.1f; longest wait %.1f s; slower than 4 m/s %.0f %%\n" % [d.total, d.lines_at.size(), ", ".join(d.lines_at.map(func(l): return "%d x%d" % [l.value, l.mult])), d.tricks.size(), d.obstacles, d.falls, d.stumbles, d.poor, d.worth, d.idle_most, 100.0 * float(d.slow)]
	s += "districts: %s\n" % ", ".join(d.districts.map(func(z): return "%s %.0f" % [z[0], z[1]]))
	var line := -1
	for q: Dictionary in d.tricks:
		if int(q.line) != line:
			line = int(q.line)
			s += "-- line %d\n" % line
		s += "   %6.2f-%6.2f  %-34s %4d  %s\n" % [q.t0, q.t1, q.name, q.full, q.what]
	return s
