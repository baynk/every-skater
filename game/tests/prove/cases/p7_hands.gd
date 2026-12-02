extends TestCase
## The hands that search for lines know what can go wrong: a kerb trips whoever just rides at it, a spin there is no time
## for, a grab held too long and a flick too late are falls.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")


func _world(s: Synth):
	for c in holder.get_children():
		c.free()
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _hands(w, with_places := false) -> Skills:
	var r := Rig.new()
	r.setup(w)
	var pl := Places.new()
	if with_places:
		pl.setup(w)
	else:
		pl.w = w
	var sk := Skills.new()
	sk.setup(r, pl)
	return sk


func _at(x: float, y: float, z: float, deg := 0.0, speed := 4.6) -> Dictionary:
	var a := deg_to_rad(deg)
	return {"pos": [x, y, z], "dir": [sin(a), 0.0, cos(a)], "speed": speed, "spawn": -1, "name": "", "vars": {"push_rest": 0.0}}


## A yard, and 15 cm higher a pavement with two ledges on it: one right behind the kerb, one further on (so far that the nine metres of
## run-up before the jump begin in the yard: 10.4 since the jump's law of the 26th of November, whose jumps are shorter, 11.0 before).
func _kerbs(h := 0.15) -> Synth:
	var s := Synth.new()
	s.part("yard")
	s.floor_(-30, -40, 30, 0)
	s.part("pavement")
	s.box(Vector3(-30, -1, 0), Vector3(30, h, 40))
	for q: Array in [[1, "Near", 0.0, 3.2], [2, "Far", 12.0, 10.4]]:
		s.group = q[0]
		s.part(q[1], "granite", q[0])
		var x: float = q[2]
		var z: float = q[3]
		s.box(Vector3(x - 1.2, h - 0.05, z), Vector3(x, h + 0.36, z + 5.0))
		s.edge([Vector3(x, h + 0.36, z), Vector3(x, h + 0.36, z + 5.0)], Vector3(1, 0, 0), q[1])
		s.edge([Vector3(x - 1.2, h + 0.36, z), Vector3(x - 1.2, h + 0.36, z + 5.0)], Vector3(-1, 0, 0), q[1])
		s.meta.groups[str(q[0])] = {"name": q[1], "zone": "lot", "kind": "ledge"}
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [0.0, 0.0, -24.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
	return s


func test_a_kerb_on_the_way_is_gone_up() -> void:
	var said := {}
	for h: float in [0.07, 0.15, 0.185]:
		var w = await _world(_kerbs(h))
		var sk := _hands(w)
		for v: float in [3.2, 4.6, 6.4, 7.6]:
			for deg: float in [0.0, 25.0, -50.0]:
				for back: float in [3.0, 6.5]:
					var d := Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg)))
					var from := Vector3(-8, 0, 0) - d * (back / maxf(d.z, 0.3))
					sk.rig.begin(_at(from.x, 0.0, from.z, deg, v), 120.0)
					var r := sk.go_to(Vector3(-8, h, 0) + d * 12.0, v, 4.0)
					var up: bool = sk.sim.pos.y > h - 0.02 and sk.sim.pos.z > 2.0
					check(r.ok and up, "kerb of %.3f m at %.1f m/s, %.0f degrees, from %.1f m: %s at %s" % [h, v, deg, back, sk.bailed if sk.bailed != "" else ("stumbled" if sk.stumbled else "rode"), sk.sim.pos])
					said["%.3f %.1f" % [h, v]] = said.get("%.3f %.1f" % [h, v], 0) + int(r.ok and up)
	info["got up, of 6"] = said


## ... on the way to a trick too, and crouched for that one where the kerb is right before it.
func test_a_ledge_behind_a_kerb_is_got_to() -> void:
	var w = await _world(_kerbs())
	var sk := _hands(w, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var fell := {}
	var n := {1: [0, 0], 2: [0, 0]}
	for g: int in [1, 2]:
		# (those with their run-up in the yard, along the ledge)
		var all: Array = Array(sk.places.by_group[g]).filter(func(i): return sk.places.entries[i].how == "grind" and sk.places.entries[i].gate.z < -0.6 and sk.places.entries[i].d.z > 0.85)
		check(all.size() > 3, "ways from the yard onto %d: %d" % [g, all.size()])
		for k in 24:
			var e: Dictionary = sk.places.entries[all[k % all.size()]]
			var prm := Skills.draw(e, rng)
			prm.flip = -1
			prm.spin = 0.0
			prm.v = [5.6, 6.2, 7.0][k % 3]
			var at: Vector3 = e.gate - e.d * 2.0
			sk.rig.begin({"pos": [at.x, 0.0, at.z], "dir": [e.d.x, 0.0, e.d.z], "speed": 6.0, "spawn": -1, "name": "", "vars": {}}, 120.0)
			var r := sk.run(e, prm)
			n[g][0] += 1
			n[g][1] += int(r.ok)
			if String(r.why).contains("way") or String(r.why).contains("loading"):
				fell[r.why] = int(fell.get(r.why, 0)) + 1
	info["tries, landed"] = n
	info["did not get there"] = fell
	check(fell.is_empty(), "nobody trips over the kerb: %s" % [fell])
	# (the near one takes one jump over both, from in front of the kerb: not every load is good for that)
	check(n[2][1] >= n[2][0] / 2 and n[1][1] > 0, "they are landed on: %s" % [n])


## A low kerb that is to be locked on to is not jumped over.
func test_a_kerb_to_slap_is_not_jumped() -> void:
	var s := Synth.new()
	s.part("yard")
	s.floor_(-30, -40, 30, 40)
	s.group = 3
	s.part("Kerb", "granite", 3)
	s.box(Vector3(-4, -0.05, -8), Vector3(0, 0.14, 8))
	s.edge([Vector3(0, 0.14, -8), Vector3(0, 0.14, 8)], Vector3(1, 0, 0), "Kerb")
	s.meta.groups["3"] = {"name": "Kerb", "zone": "lot", "kind": "kerb"}
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [6.0, 0.0, -24.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
	var w = await _world(s)
	var sk := _hands(w, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var all: Array = Array(sk.places.by_group[3]).filter(func(i): return sk.places.entries[i].how == "slappy")
	check(all.size() > 0, "ways to slap it: %d" % all.size())
	var locked := 0
	var n := 0
	for i: int in all:
		var e: Dictionary = sk.places.entries[i]
		var prm := Skills.draw(e, rng)
		var at: Vector3 = e.from - e.d * 4.0
		sk.rig.begin({"pos": [at.x, 0.0, at.z], "dir": [e.d.x, 0.0, e.d.z], "speed": 5.5, "spawn": -1, "name": "", "vars": {}}, 120.0)
		var r := sk.run(e, prm)
		n += 1
		locked += int(not sk.grind_over.is_empty() or r.ok)
	info["slapped"] = [n, locked]
	check(locked >= n * 2 / 3, "on the ground on to the kerb: %d of %d" % [locked, n])


# ---- in the air -------------------------------------------------------------------------------------

func _flat_lot() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-60, -60, 60, 60)
	s.part("block")
	s.box(Vector3(20, -0.05, -20), Vector3(28, 0.55, 20))
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [0.0, 0.0, -24.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
	return s


func test_a_spin_is_begun_when_there_is_time_for_it() -> void:
	var w = await _world(_flat_lot())
	var sk := _hands(w)
	var said := {}
	var done := {}
	for spin: float in [180.0, -180.0, 360.0, -360.0, 540.0]:
		for load: float in [0.06, 0.15, 0.30, 0.45]:
			sk.rig.begin(_at(0.0, 0.0, -20.0, 0.0, 6.0), 120.0)
			var r := sk.flat({"do": "spin", "spin": spin, "load": load})
			var what := "%s for %.0f degrees, loaded %.2f s: turned %.0f, %s" % ["fell (%s)" % sk.bailed if sk.bailed != "" else ("stumbled" if sk.stumbled else "landed"), spin, load, sk.landed.get("spin", 0.0), sk.landed.get("quality", "?")]
			check(sk.bailed == "" and not sk.stumbled, what)
			var key := "%.0f" % absf(spin)
			done[key] = int(done.get(key, 0)) + int(absf(sk.landed.get("spin", 0.0)) > absf(spin) - 60.0)
		# off a block without a jump there is a third of a second
		sk.rig.begin(_at(24.0, 0.55, 14.0, 0.0, 6.0), 120.0)
		sk._clear()
		for k in 400:
			if sk.sim.state == SkaterSim.S.AIR or not sk._step():
				break
		sk._to_ground({"spin": spin})
		check(sk.bailed == "" and not sk.stumbled, "off a block, %.0f degrees asked for: %s" % [spin, sk.bailed])
	info["came round"] = done
	check(int(done.get("180", 0)) >= 4, "half turns come round where there is time: %s" % [done])


func test_a_grab_is_let_go_in_time() -> void:
	var w = await _world(_flat_lot())
	var sk := _hands(w)
	var held := 0
	for g in Skills.GRABS.size():
		for load: float in [0.12, 0.30, 0.45]:
			sk.rig.begin(_at(0.0, 0.0, -20.0, 0.0, 6.0), 120.0)
			sk.rig.sim.events.clear()
			sk._clear()
			sk._hands_off()
			sk.inp.pop = true
			for k in int(load * 120.0):
				sk._step()
			sk.inp.pop = false
			var got := -1.0
			var off := -1.0
			var down := -1.0
			for k in 30:
				if sk.sim.state == SkaterSim.S.AIR or not sk._step():
					break
			var t := 0
			while sk.sim.state == SkaterSim.S.AIR and t < 300:
				sk._air_hands({"grab": g}, t)
				sk._step()
				t += 1
				for e: Dictionary in sk.rig.events:
					if e.e == "grab":
						got = sk.sim.time
					elif e.e == "grab_end":
						off = sk.sim.time
					elif e.e == "land":
						down = sk.sim.time
			sk._hands_off()
			check(sk.bailed == "" and not sk.stumbled, "grab %d, loaded %.2f s: %s" % [g, load, sk.bailed])
			if got >= 0.0:
				held += 1
				check(off > 0.0 and down - off > 0.16, "grab %d, loaded %.2f s: let go %.2f s before the ground" % [g, load, down - off])
	info["grabs"] = held
	check(held >= 12, "grabs are made: %d" % held)


func test_a_flick_is_begun_when_there_is_time_for_it() -> void:
	var w = await _world(_flat_lot())
	var sk := _hands(w)
	var flips := 0
	var off_block := 0
	for f in Skills.FLICKS.size():
		for jump: bool in [false, true]:
			# off a block without a jump, a third of a second: for some of them too little; from a jump there is time for all
			sk.rig.begin(_at(0.0, 0.0, -20.0, 0.0, 6.0) if jump else _at(24.0, 0.55, 14.0, 0.0, 6.0), 120.0)
			sk._clear()
			sk._hands_off()
			for k in 400:
				sk.inp.pop = jump and k < 40
				if sk.sim.state == SkaterSim.S.AIR or not sk._step():
					break
			sk._air_start({"flip": f})
			var t := 0
			var any := false
			while sk.sim.state == SkaterSim.S.AIR and t < 300:
				sk._air_hands({"flip": f}, t)
				any = any or sk.inp.flip
				if not sk._step():
					break
				t += 1
			sk._hands_off()
			check(sk.bailed == "" and not sk.stumbled, "%s, flick %d%s: %s" % ["from a jump" if jump else "off a block", f, "" if any else " not begun", sk.bailed])
			var ok := any and sk.bailed == "" and not sk.stumbled and int(sk.landed.get("quality", 0)) == 2
			flips += int(ok and jump)
			off_block += int(any and not jump)
	info["flips landed from a jump, begun off a block"] = [flips, off_block]
	check(flips == Skills.FLICKS.size(), "all of them from a jump: %d" % flips)


# ---- over things ------------------------------------------------------------------------------------

## A block 1.0 m wide and a rail that can be jumped over; a wall, a block 3 m wide and a rail over a drop that cannot.
func _things() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-60, -60, 60, 40)
	var n := 0
	for q: Array in [["Block", Vector3(-4, 0, -0.5), Vector3(4, 0.34, 0.5)], ["Wall", Vector3(-24, 0, -0.15), Vector3(-16, 1.4, 0.15)], ["Wide", Vector3(16, 0, -1.5), Vector3(24, 0.34, 1.5)]]:
		n += 1
		s.group = n
		s.part(q[0], "granite", n)
		s.box(q[1] - Vector3(0, 0.05, 0), q[2])
		s.box_edges(q[1], q[2], q[0])
		s.meta.groups[str(n)] = {"name": q[0], "zone": "lot", "kind": "ledge"}
	s.group = 4
	s.part("Rail", "steel", 4)
	s.bar(Vector3(34, 0.40, 0), Vector3(42, 0.40, 0), 0.03, true, "Rail")
	s.meta.groups["4"] = {"name": "Rail", "zone": "lot", "kind": "rail"}
	s.group = 5
	s.part("Brink", "steel", 5)
	s.bar(Vector3(-44, 0.40, 39.6), Vector3(-36, 0.40, 39.6), 0.03, true, "Brink")
	s.meta.groups["5"] = {"name": "Brink", "zone": "lot", "kind": "rail"}
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [0.0, 0.0, -24.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
	return s


func test_what_is_low_and_narrow_is_jumped_over() -> void:
	var w = await _world(_things())
	var sk := _hands(w, true)
	var by := {}
	for e: Dictionary in sk.places.entries:
		if e.how == "over":
			by[int(e.group)] = int(by.get(int(e.group), 0)) + 1
	info["ways over"] = by
	check(int(by.get(1, 0)) >= 4 and int(by.get(4, 0)) >= 4, "the block and the rail, from both sides: %s" % [by])
	check(not by.has(2) and not by.has(5), "not the wall, not into nothing: %s" % [by])
	# (the wide block only where its corner is cut)
	for e: Dictionary in sk.places.entries:
		if e.how == "over" and int(e.group) == 3:
			check(float(e.wide) <= Places.OVER_W and minf(absf(e.at.x - 16.0), absf(e.at.x - 24.0)) < 1.3 and absf(e.at.z) > 0.2 and absf(e.d.z) < 0.95, "over the wide block: at %s along %s, %.1f m" % [e.at, e.d, e.wide])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := {}
	for g: int in [1, 4]:
		var all: Array = Array(sk.places.by_group[g]).filter(func(i): return sk.places.entries[i].how == "over")
		for k in 20:
			var e: Dictionary = sk.places.entries[all[k % all.size()]]
			var prm := Skills.draw(e, rng)
			sk.rig.begin({"pos": [e.gate.x, 0.0, e.gate.z], "dir": [e.d.x, 0.0, e.d.z], "speed": 6.2, "spawn": -1, "name": "", "vars": {}}, 120.0)
			var r := sk.run(e, prm)
			var past: bool = (sk.sim.pos - e.at).dot(e.d) > 0.3 and absf(sk.sim.pos.y) < 0.05
			n[g] = [int(n.get(g, [0, 0, 0])[0]) + 1, int(n.get(g, [0, 0, 0])[1]) + int(past and not r.fell), int(n.get(g, [0, 0, 0])[2]) + int(r.ok)]
	info["tries, got over, counted"] = n
	for g: int in [1, 4]:
		check(n[g][1] >= 12, "%d: over it and on: %s" % [g, n[g]])


# ---- balance ----------------------------------------------------------------------------------------

func test_the_balance_is_kept_as_a_person_keeps_it() -> void:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-30, -60, 30, 60)
	s.group = 1
	s.part("Long", "steel", 1)
	s.box(Vector3(-1.2, -0.05, -20), Vector3(0, 0.36, 20))
	s.edge([Vector3(0, 0.36, -20), Vector3(0, 0.36, 20)], Vector3(1, 0, 0), "Long")
	s.meta.groups["1"] = {"name": "Long", "zone": "lot", "kind": "ledge"}
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [6.0, 0.0, -50.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
	var w = await _world(s)
	var sk := _hands(w, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# from the beginning of it, to where it is too slow
	var all: Array = Array(sk.places.by_group[1]).filter(func(i): return sk.places.entries[i].how == "grind" and float(sk.places.entries[i].left) > 25.0)
	check(all.size() >= 2, "ways on to its beginning: %d" % all.size())
	var kept: Array = []
	var fell := 0
	var why := {}
	for k in 24:
		var e: Dictionary = sk.places.entries[all[k % all.size()]]
		var prm := Skills.draw(e, rng)
		prm.flip = -1
		prm.spin = 0.0
		prm.exit = "end"
		prm.v = 7.4
		var at: Vector3 = e.gate
		sk.rig.begin({"pos": [at.x, 0.0, at.z], "dir": [e.d.x, 0.0, e.d.z], "speed": 7.4, "spawn": -1, "name": "", "vars": {}}, 120.0)
		var r := sk.run(e, prm)
		if not sk.grind_over.is_empty() or sk.bailed.begins_with("Fell off"):
			kept.append(snappedf(float(sk.grind_over.get("dur", 0.0)), 0.1))
			fell += int(sk.bailed.begins_with("Fell off"))
		elif r.why == "ground for ever":
			kept.append(9.0)
		else:
			why[r.why] = int(why.get(r.why, 0)) + 1
	info["did not get on to it"] = why
	kept.sort()
	info["grinds, of them fallen off, seconds"] = [kept.size(), fell, kept]
	check(kept.size() >= 12 and kept[kept.size() / 2] > 1.5, "long ones: %s" % [kept])
	check(fell <= 1, "fell off it: %d of %d" % [fell, kept.size()])
	var man := [0, 0]
	for k in 24:
		sk.rig.begin(_at(10.0 + 0.2 * k, 0.0, -40.0, 0.0, 6.4), 120.0)
		var r := sk.flat({"do": ["manual", "nose"][k % 2], "dur": 2.0, "exit": "end"})
		man[0] += 1
		man[1] += int(r.ok and float(sk.man_over.get("dur", 0.0)) > 1.9)
	info["manuals of two seconds"] = man
	check(man[1] >= 20, "manuals: %s" % [man])
