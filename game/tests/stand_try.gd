extends RefCounted
## Somebody brakes to a standstill at a place, turns round on the spot both ways, and pushes off: what comes of it, for t112 and for looking at one.
## The places are the prover's (game/tests/prove/prove_stand.gd, 300 of its list of Nov 28: walls, corners, kerbs, open ground no steeper than 5.7 degrees).

const LIST := "res://tests/stand_places.json"


static func places() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(LIST))


## {stood, ended: [words], self: pushes by himself, moved, yaw: [deg, deg], away, fell, why}
static func go(sim: SkaterSim, p: Dictionary, fps: int, turns := 360.0, each := Callable()) -> Dictionary:
	var r := {"stood": false, "ended": [], "own": 0, "moved": 0.0, "yaw": [0.0, 0.0], "stuck": 0, "away": 0.0, "fell": "", "why": "", "worst": 0}
	var at := Vector3(p.pos[0], p.pos[1], p.pos[2])
	var f := Vector3(p.fwd[0], p.fwd[1], p.fwd[2])
	sim.reset(at, f, 0.0, int(p.seed))
	sim.pos = at
	sim.up = Vector3.UP
	sim.fwd = f
	sim.vel = f * float(p.speed)
	sim.grounded = true
	sim._contact_prev = true
	sim.events.clear()
	var inp := SimInput.new()
	var per := int(120.0 / fps)
	var phase := "brake"
	var t0 := 0
	var yaw := 0.0
	var spot := at
	var last := f
	var kept := 0
	for k in 120 * 24:
		if k % per == 0:
			inp.clear()
			match phase:
				"brake": inp.y = -1.0
				"turn 1": inp.x = float(p.first)
				"turn 2": inp.x = -float(p.first)
				"go":
					if p.hands == "W": inp.y = 1.0
					else: inp.push = true
		var us := Time.get_ticks_usec()
		sim.tick(inp, 1.0 / 120.0)
		r.worst = maxi(r.worst, Time.get_ticks_usec() - us)
		for e in sim.events:
			# (one that has begun with the first tick, before the brakes are on, is none of it)
			if e.e == "push" and phase != "go" and k > 12: r.own += 1
			if e.e == "stand_end" and phase != "go": r.ended.append("%s %.2f" % [e.why, (k - t0) / 120.0])
		sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			r.fell = "%s in %s" % [sim.bail_why, phase]
			return r
		yaw += rad_to_deg(Vector3(last.x, 0, last.z).signed_angle_to(Vector3(sim.fwd.x, 0, sim.fwd.z), Vector3.UP))
		last = sim.fwd
		if each.is_valid(): each.call(k, phase)
		var t := (k - t0) / 120.0
		match phase:
			"brake":
				kept = kept + 1 if sim.stands else 0
				if kept >= 12:
					r.stood = true
					phase = "wait"
					spot = sim.pos
					t0 = k
				elif t > 3.0:
					r.why = "%s %.2f m/s up.y %.4f front %s back %s grounded %s stumble %.2f" % [SkaterSim.S.keys()[sim.state], sim.vel.length(), sim.up.y, sim._hit_front, sim._hit_back, sim.grounded, sim.stumble_t]
					r.at = sim.pos
					# let go: does he push by himself? (who still rolls has not been braked to a standstill)
					inp.clear()
					if sim.vel.length() > 0.35 or sim.state != SkaterSim.S.RIDE: return r
					for i in 240:
						sim.tick(inp, 1.0 / 120.0)
						for e in sim.events: r.own += int(e.e == "push")
						sim.events.clear()
					return r
			"wait":
				# (nothing held)
				r.moved = maxf(r.moved, sim.pos.distance_to(spot))
				if t > 1.0:
					phase = "turn 1"
					t0 = k
					yaw = 0.0
			"turn 1", "turn 2":
				r.moved = maxf(r.moved, sim.pos.distance_to(spot))
				r.yaw[0 if phase == "turn 1" else 1] = snappedf(yaw, 1.0)
				if absf(yaw) > turns or t > turns / 80.0:
					phase = "turn 2" if phase == "turn 1" else "rest"
					t0 = k
					yaw = 0.0
			"rest":
				r.rests = sim.stands
				if t > 1.0:
					phase = "go"
					t0 = k
					spot = sim.pos
			"go":
				r.away = maxf(r.away, Vector2(sim.pos.x - spot.x, sim.pos.z - spot.z).length())
				if r.away > 1.5 or t > 5.0:
					r.away_t = t
					return r
	return r
