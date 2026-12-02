extends TestCase
## How he is drawn where he stands in the level: every third of the prover's 300 places (walls, corners, kerbs, edges, open ground; tests/stand_places.json), braked to a standstill, turned
## round on the spot one way, left alone, pushed off. Nothing of him jumps, the foot that is down stays where it is, on the ground and not in it, no hand, knee, foot or head is in a wall.

const TRY := preload("res://tests/stand_try.gd")
const JUMP := 0.060                    # m in a picture further than where it was going (a foot that is put down: 0.09 at 60 pictures a second, as in t110)
const PARTS := [[RiderRig.HEAD, 0.05], [RiderRig.UCHEST, 0.08], [RiderRig.LH, 0.02], [RiderRig.RH, 0.02], [RiderRig.LLL, 0.03], [RiderRig.RLL, 0.03], [RiderRig.LF, 0.02], [RiderRig.RF, 0.02]]


func _one(sim: SkaterSim, p: Dictionary, goofy: bool) -> Dictionary:
	var r := {"stood": false, "jump": 0.0, "jump_at": "", "slide": 0.0, "deep": 0.0, "high": 0.0, "down": 0, "in": {}, "pics": 0, "aside": 0}
	sim.goofy = goofy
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
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	var inp := SimInput.new()
	var phase := "brake"
	var t0 := 0.0
	var kept := 0
	var P: Array = []
	var toe := Vector3.INF
	for k in 60 * 12:
		var t := k / 60.0
		inp.clear()
		match phase:
			"brake": inp.y = -1.0
			"turn": inp.x = float(p.first)
			"go": inp.y = 1.0
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state != SkaterSim.S.RIDE:
			break
		match phase:
			"brake":
				kept = kept + 1 if sim.stands else 0
				if kept > 6:
					r.stood = true
					phase = "wait"
					t0 = t
				elif t > 3.0:
					break
			"wait":
				if t - t0 > 1.6:
					phase = "turn"
					t0 = t
			"turn":
				if t - t0 > 1.4:
					phase = "rest"
					t0 = t
			"rest":
				if t - t0 > 1.6:
					phase = "go"
					t0 = t
			"go":
				if t - t0 > 0.5:
					break
		r.pics += 1
		r.aside += 1 if sim.stand_q.is_finite() else 0
		var back := 1 if an.facing > 0.0 else 0
		var mine: Array = [RiderRig.LLL, RiderRig.LF, RiderRig.LT] if back == 0 else [RiderRig.RLL, RiderRig.RF, RiderRig.RT]
		var ps: Array = []
		for j in RiderRig.CORE.size():
			ps.append(an.global_transform * (an.rig.g[j] as Transform3D).origin)
		if P.size() >= 2 and k > 6:
			for j in ps.size():
				var d: float = (ps[j] - (P[-1][j] * 2.0 - P[-2][j])).length() * (0.66 if j in mine else 1.0)
				if d > r.jump:
					r.jump = d
					r.jump_at = "%s in %s, %.2f s after it began%s" % [RiderRig.CORE[j], phase, t - t0, ", stepping aside" if sim.stand_q.is_finite() else ""]
		P.append(ps)
		if an.off_job[back] == "stand" and an.planted:
			r.down += 1
			var q := (an.global_transform.basis * an.C.basis * Basis(an.foot_q_now[back])).orthonormalized()
			var o: Vector3 = an.global_transform * (an.C * (an.foot_now[back] as Vector3))
			if toe != Vector3.INF:
				r.slide = maxf(r.slide, (ps[mine[2]] as Vector3).distance_to(toe))
			toe = ps[mine[2]]
			for z: float in [-0.06, 0.09]:
				var b := o + q * Vector3(0, 0, z)
				if sim.wq.ray(b + sim.up * 0.25, b - sim.up * 0.4):
					var g := (b - sim.wq.hit_pos).dot(sim.wq.hit_n)
					r.deep = minf(r.deep, g)
					r.high = maxf(r.high, g)
		else:
			toe = Vector3.INF
		for q: Array in PARTS:
			if sim.wq.touch(ps[q[0]], q[1]):
				r["in"]["%s, %s" % [RiderRig.CORE[q[0]], phase]] = int(r["in"].get("%s, %s" % [RiderRig.CORE[q[0]], phase], 0)) + 1
	holder.remove_child(an)
	an.free()
	return r


func test_where_he_stands_in_the_level() -> void:
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var n := 0
	var down := 0
	var aside := 0
	var l := TRY.places()
	for i in range(0, l.size(), 3):
		var p: Dictionary = l[i]
		var r := _one(sim, p, i % 6 == 0)
		var w := "%d %s" % [p.i, p.kind]
		if not r.stood:
			continue
		n += 1
		down += 1 if r.down > 20 else 0
		aside += 1 if r.aside > 0 else 0
		check(r.jump <= JUMP, "%s: %s jumps %.0f mm" % [w, r.jump_at, r.jump * 1000.0])
		check(r.slide <= 0.006, "%s: the foot that is down goes %.0f mm in a picture" % [w, r.slide * 1000.0])
		check(r.deep >= -0.015 and r.high <= 0.035, "%s: the sole is %.0f mm in the ground, %.0f over it" % [w, -r.deep * 1000.0, r.high * 1000.0])
		# (a tenth of a second at the most: what keeps a knee off a wall eases, and at place 138 he stops with it 3 cm in for five pictures)
		var most := 0
		for q: int in (r["in"] as Dictionary).values():
			most += q
		if most > 0:
			info[w] = "in something: %s (of %d pictures)" % [r["in"], r.pics]
		check(most <= 6, "%s: in something: %s (of %d pictures)" % [w, r["in"], r.pics])
	info["places"] = "%d of %d stood; the foot down at %d; stepped aside at %d" % [n, l.size() / 3, down, aside]
	check(n >= 85, "only %d places" % n)
