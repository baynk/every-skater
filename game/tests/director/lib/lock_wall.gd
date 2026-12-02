extends RefCounted
## Who holds LOCK while he rides on a slope beside a wall? (The prover's line in _wall_hop, m61: who is rising already is not given the hop on top.)

const DRig := preload("res://tests/director/lib/drig.gd")
const NEAR := 0.5                 # m
const SLOPE := 0.97               # up.y: under it the ground is a slope
const B_LOCK := 8


## Is there a wall (nearly upright) within NEAR of him, at the height of his board and of his hips?
static func beside(w, p: Vector3, up: Vector3) -> bool:
	for h: float in [0.15, 0.6]:
		for i in 16:
			var d := Vector3(cos(TAU * i / 16.0), 0.0, sin(TAU * i / 16.0))
			var q: Vector3 = p + up * h
			var hit: Dictionary = w.ray(q, q + d * NEAR)
			if not hit.is_empty() and absf(hit.normal.y) <= 0.30:
				return true
	return false


## {"lock": ticks with LOCK in RIDE, "slope": of them on a slope, "wall": of them beside a wall: [[from s, ticks, most m/s up]], "rising": ticks of them that rise by 2.5 m/s and more, "hops": wall hops}
static func of(w, at: Dictionary, secs: float, tape: PackedByteArray) -> Dictionary:
	var r := DRig.new()
	r.setup(w)
	r.hands = Callable()
	r.begin(at, secs)
	var out := {"lock": 0, "slope": 0, "wall": [], "rising": 0, "hops": []}
	var last := -9
	for k in tape.size() / 3:
		r.inp.x = (tape[k * 3] - 128) / 100.0
		r.inp.y = (tape[k * 3 + 1] - 128) / 100.0
		r.inp.set_bits(tape[k * 3 + 2])
		if (tape[k * 3 + 2] & B_LOCK) and r.sim.state == SkaterSim.S.RIDE:
			out.lock += 1
			if r.sim.up.y < SLOPE:
				out.slope += 1
				if beside(w, r.sim.pos, r.sim.up):
					if k != last + 1:
						out.wall.append([snappedf(k / 120.0, 0.01), 0, -99.0])
					last = k
					out.wall[-1][1] += 1
					out.wall[-1][2] = maxf(out.wall[-1][2], snappedf(r.sim.vel.y, 0.01))
					out.rising += int(r.sim.vel.y >= 2.5)
		r.step()
		for e: Dictionary in r.events:
			if e.e == "hop" and e.get("wall", false):
				out.hops.append(snappedf(k / 120.0, 0.01))
	return out
