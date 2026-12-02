extends RefCounted
## Which edge he would come down on if he jumped now with LOCK, worked out beforehand from where he is and how he rolls, with the laws of the
## simulation (SkaterSim._aim_arc): an edge whose height the jump reaches, not squarer to it than it is taken, and no further beside his
## way than a lean goes. Nothing of it changes anything: it is only shown (Hud), so that how near, how square and how soon is right is seen
## before the jump. (The fresh critic of round 2: "nothing on the screen shows BEFORE the jump how near, how square or how fast is right".)

const LEAST_V := 1.8             # m/s: slower than that he does not come far enough
const STEP := 0.15               # m/s between two jumps that are tried
const ACROSS_T := 0.11           # s
const HELD := 0.10               # how much of it (t78 on play's simulation: 308 of 338 named with the lean are taken; with 0.25 320 of 382)
static var _law := {}


## A number of the simulation's, or what it was before there was such a law.
static func _of(name: String, or_else: String, value: float) -> float:
	if _law.is_empty():
		_law = (load("res://src/sim/skater_sim.gd") as GDScript).get_script_constant_map()
	return float(_law.get(name, _law.get(or_else, value)))


## {poly, s (where on it, m), off (how far beside it he would come down, m; + right of his way), own (he needs not lean), hand (the side to lean to: -1 left, 1 right),
## takes (as he is now: he needs not, or leans), t (s)}, or {}.
static func find(sim: SkaterSim) -> Dictionary:
	if sim.state != SkaterSim.S.RIDE or not sim.loading or not sim.grounded or sim.up.y < 0.9 or sim.stumble_t > 0.0:
		return {}
	var hv := Vector3(sim.vel.x, 0.0, sim.vel.z)
	var speed := hv.length()
	if speed < LEAST_V:
		return {}
	var way := hv / speed
	var right := way.cross(Vector3.UP)
	var v := lerpf(SkaterSim.POP_V_MIN, SkaterSim.POP_V_MAX, sim._load_power(maxf(sim.load_t, 0.10)))
	var wait := sim._pop_delay()
	var p0 := sim.pos + hv * wait
	var mn := sim.pos.min(sim.pos + hv * 1.3) - Vector3(1.0, 0.6, 1.0)
	var mx := sim.pos.max(sim.pos + hv * 1.3) + Vector3(1.0, 1.3, 1.0)
	var unasked := _of("UNASKED", "PUSH_OFF", 0.10)
	var rest := _of("AIM_REST", "AIM_TOUCH", 0.14)
	var lean_off := _of("LEAN_OFF", "LEAN_OFF", 0.75)
	var lean_dv := _of("LEAN_DV", "LEAN_DV", 1.0)
	var drift := _of("DRIFT", "DRIFT", 1.5)
	var lies: Dictionary = _law.get("LIES", {})
	var square := cos(deg_to_rad(SkaterSim.LOCK_ANGLE))
	var lean := sim._lean_now()
	var best := {}
	var least := 9.0
	for id in sim.edges.in_box(mn, mx):
		if sim._spent(sim.edges.seg_poly[id], 0.6):
			continue
		var P := sim.edges.polys[sim.edges.seg_poly[id]]
		if P.kind == "coping":
			continue
		var a: Vector3 = sim.edges.seg_a[id]
		var ab: Vector3 = sim.edges.seg_b[id] - a
		var L := ab.length()
		var ht := Vector3(ab.x, 0.0, ab.z)
		if L < 1e-4 or ht.length() < 0.2 * L:
			continue
		ht = ht.normalized()
		var cosang := absf(way.dot(ht))
		if cosang < square:
			continue
		# with the jump he would make, or with the next larger one that gets him there (LOCK makes the jump as large as the edge needs)
		var vn := v
		while vn <= SkaterSim.POP_V_MAX + 0.01:
			var got := _with(vn, sim, P, id, a, ab, L, ht, p0, hv, lies)
			vn += STEP
			if got.is_empty():
				continue
			var off: float = got.off
			var spread := minf(SkaterSim.PUSH_OFF_T + 0.04, float(got.t) * 0.6)
			var over := maxf(float(got.t) - spread * 0.5, 0.02)
			var side := ht.cross(Vector3.UP)
			# (who comes across to it has it as soon as the wood is over it: what he covers to the side in that time)
			var lat := hv.dot(side)
			var across := ACROSS_T * absf(lat) if signf(lat) == signf(off) else 0.0
			# (a stick that is held moves him on in the air: counted carefully)
			if absf(off) > minf(lean_off, lean_dv * over) + rest + across + HELD * drift * float(got.t) * float(got.t):
				continue
			var to_right := off * side.dot(right)
			var cost := absf(off) / over + (1.0 - cosang) * 0.8 + float(got.t) * 0.15
			if cost < least:
				least = cost
				var own := absf(off) <= unasked + across
				var hand := int(signf(to_right)) if not own else 0
				best = {"poly": P.id, "s": got.s, "off": to_right, "own": own, "hand": hand, "takes": own or absf(lean) > 0.35 and signf(lean) == float(hand), "t": got.t}
			break
	return best


## Where he would come down on it with a jump of this size, or {}: {t, s, off (m to its side)}.
static func _with(vn: float, sim: SkaterSim, P: EdgeSet.Poly, id: int, a: Vector3, ab: Vector3, L: float, ht: Vector3, p0: Vector3, hv: Vector3, lies: Dictionary) -> Dictionary:
	var j := SkaterSim.jump_of(vn, 0.0)
	var f := 0.5
	var t := -1.0
	var q := p0
	for k in 3:
		t = SkaterSim.arc_down(j.x, j.y, j.z, a.y + ab.y * f - sim.pos.y + 0.02)
		if t < 0.06:
			return {}
		q = p0 + hv * t
		f = EdgeSet.closest_t(a, a + ab, Vector3(q.x, a.y + ab.y * f, q.z))
	if f <= 0.0 and Vector3(q.x - a.x, 0, q.z - a.z).dot(ht) < -0.04 * L or f >= 1.0 and Vector3(q.x - a.x - ab.x, 0, q.z - a.z - ab.z).dot(ht) > 0.04 * L:
		return {}
	f = clampf(f, 0.0, 1.0)
	var s: float = P.cum[sim.edges.seg_index[id]] + f * L
	var c := a + ab * f
	var side := ht.cross(Vector3.UP)
	var off := Vector3(c.x - q.x, 0.0, c.z - q.z).dot(side)
	var pout := P.out_at(s)
	if pout != Vector3.ZERO:
		off += float(lies.get("5050", 0.0)) * signf(pout.dot(side))
	return {"t": t, "s": s, "off": off}
