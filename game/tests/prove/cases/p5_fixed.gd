extends TestCase
## Things that were wrong in the game once, as small made-up places, with the game's own simulation: they must never be
## wrong again. (They prove nothing about the checkers; those have cases p1 to p4.)

const Synth := preload("res://tests/prove/lib/synth.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Driver := preload("res://tests/prove/lib/driver.gd")


func _world(s: Synth):
	for c in holder.get_children():
		c.free()
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## (Channel floor, level build n12: on z = 24.0 exactly the wheels found no ground at (-35.16, 0.4, 24), start (-36, 0.4, 24) heading
## +x at 4.6 m/s, and "Hung up" further on; 0.2 mm to the side all was well. Two triangles of 94 m meet there, of two
## bodies: each body keeps its corners to a step of its own size, so a ray on the side they share may find neither of
## them. 7,147 of 16,000 rays did. The small triangles far off give the bodies here the size they have there.)
func test_no_ground_is_lost_exactly_on_a_seam_of_long_triangles() -> void:
	var s := Synth.new()
	var y := 0.4
	var a := Vector3(-37, y, 24)
	var b := Vector3(57.2746162, y, 24)
	s.part("north")
	s.tri(b, a, Vector3(12.0, y, 28.0704918))
	for q: Vector3 in [Vector3(-51.5, 0.4, 19.35), Vector3(67.0, 3.2, 35.8)]:
		s.tri(q, q + Vector3(0.1, 0, 0) * (1.0 if q.x < 0.0 else -1.0), q + Vector3(0, 0, 0.1) * (1.0 if q.x < 0.0 else -1.0))
	s.part("south")
	s.tri(a, b, Vector3(21.8500004, y, 23.6659184))
	for q: Vector3 in [Vector3(-37.0, 0.4, 20.5), Vector3(57.2746162, 0.4, 24.0)]:
		s.tri(q, q + Vector3(0.1, 0, 0) * (1.0 if q.x < 0.0 else -1.0), q + Vector3(0, 0, 0.1) * (1.0 if q.x < 0.0 else -1.0))
	var w = await _world(s)
	var none := 0
	for k in 16000:
		var p := Vector3(-36.9 + k * 0.001, y, 24.0)
		if w.ray(p + Vector3.UP * 0.45, p - Vector3.UP * 0.1).is_empty():
			none += 1
	check(none > 100, "the place is still one where plain rays find nothing: %d of 16000" % none)
	var lost := 0
	var told := ""
	for z: float in [24.0, 24.0002]:
		for dir: float in [1.0, -1.0]:
			for v: float in [3.0, 4.6, 8.0]:
				var rig := Rig.new()
				rig.setup(w)
				rig.begin({"pos": [-36.0 if dir > 0.0 else -10.0, y, z], "dir": [dir, 0.0, 0.0], "speed": v}, 120.0)
				for k in 360:
					rig.step()
					for e: Dictionary in rig.events:
						if e.e != "push":
							lost += 1
							if told == "":
								told = "z %.4f going %+.0f at %.1f m/s, tick %d at %s: %s %s" % [z, dir, v, k, rig.sim.pos, e.e, e.get("why", "")]
					if absf(rig.sim.pos.y - y) > 0.004:
						lost += 1
					if rig.bails > 0 or (rig.sim.pos.x + 35.9) * dir < 0.0 and dir < 0.0:
						break
	check(lost == 0, "%d times the ground was not there; the first: %s" % [lost, told])


## (The Weir ran into the levee bank, 34 degrees, with its end 24 cm above it: who came off the end at 2.6 m/s touched the bank
## and stood still at once, the back of the board on the weir. (11.25, 0.85, 29.0) heading +z, level 2527421243.) He grinds up to
## the slope the ledge ends at, and rolls on up it as far as his speed goes: no fall, no stumble, no stop, no hanging there.
func test_a_ledge_that_ends_at_a_bank_is_ridden_out_onto_the_bank() -> void:
	var told := PackedStringArray()
	var n := 0
	for q: Array in [[18.0, 0.3, 0.0], [27.0, 0.45, 0.0], [34.0, 0.85, 0.0], [34.0, 0.85, 0.1], [34.0, 0.85, 0.2354], [34.0, 0.45, 0.2354], [27.0, 0.45, 0.15], [20.0, 0.6, 0.2]]:
		var deg: float = q[0]
		var h: float = q[1]
		var s := Synth.new()
		s.part("floor")
		s.floor_(-30, -30, 30, 30)
		s.part("bank", "concrete", 2)
		# the bank is `q[2]` below the top of the ledge where that ends
		var z0: float = -(h - q[2]) / tan(deg_to_rad(deg))
		var z1 := z0 + 2.4 / tan(deg_to_rad(deg))
		s.quad(Vector3(-6, 0, z0), Vector3(-6, 2.4, z1), Vector3(6, 2.4, z1), Vector3(6, 0, z0))
		s.floor_(-6, z1, 6, z1 + 8.0, 2.4)
		s.group = 1
		s.part("ledge", "granite", 1)
		s.box(Vector3(-0.25, -0.05, -9), Vector3(0.25, h, 0.0))
		s.edge([Vector3(0.25, h, -9), Vector3(0.25, h, 0.0)], Vector3(1, 0, 0), "ledge")
		s.edge([Vector3(-0.25, h, -9), Vector3(-0.25, h, 0.0)], Vector3(-1, 0, 0), "ledge")
		s.edge([Vector3(0.25, h, 0.0), Vector3(-0.25, h, 0.0)], Vector3(0, 0, 1), "ledge")
		s.meta.groups["1"] = {"name": "ledge", "zone": "lot", "kind": "ledge"}
		var w = await _world(s)
		for v: float in [3.0, 3.5, 4.0, 5.0, 7.0, 9.0]:
			for x: float in [0.25, -0.25]:
				n += 1
				var d := Driver.new()
				d.setup(w)
				var vel := Vector3(0, -1.6, v)
				d.start_air(Vector3(x, h, -3.0) - vel * 0.06, vel, Vector3(0, 0, 1))
				d.inp.lock = true
				d.keep_events = true
				var locked := false
				var over := -1
				var said := ""
				var before := 0.0
				var y0 := 0.0
				for k in 480:
					if d.sim.state == SkaterSim.S.GRIND:
						locked = true
						before = d.sim.vel.length()
						y0 = d.sim.pos.y
						d.inp.lock = false
						d.inp.x = clampf(-4.0 * d.sim.bal - 1.2 * d.sim.bal_v, -1.0, 1.0)
					elif locked and over < 0:
						over = k
						d.inp.x = 0.0
					d.events.clear()
					var v0 := d.sim.vel
					d.tick()
					for e: Array in d.events:
						if e[1].e in ["bail", "stumble"] or (e[1].e == "grind_end" and e[1].why == "blocked"):
							said = "%s (%s)" % [e[1].e, e[1].get("why", "")]
					# half of it gone within a tick is no slope (a landing takes what goes into the ground, not what goes along it)
					if over >= 0 and said == "" and v0.length() > 1.2 and d.sim.vel.length() < 0.45 * v0.length():
						said = "from %.2f to %.2f m/s in one tick, %d ticks after the end" % [v0.length(), d.sim.vel.length(), k - over]
					if said != "" or (over >= 0 and k - over > 72):
						break
				if not locked:
					said = "did not lock"
				elif said == "" and d.sim.state != SkaterSim.S.RIDE and before < 8.0:
					said = "not rolling 0.6 s after the end (%s)" % SkaterSim.S.keys()[d.sim.state]
				if said != "":
					told.append("%.0f deg, %.2f m high, %.2f m above the bank, %.1f m/s, %s side: %s at %s" % [deg, h, q[2], v, "right" if x > 0.0 else "left", said, d.sim.pos])
	check(told.is_empty(), "%d of %d: %s" % [told.size(), n, "; ".join(told)])
