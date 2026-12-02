extends TestCase
## A tree is not for skating (main, Nov 29). The prover got on to a bough of tree 4 on purpose: up the East Brick Bank, off its top, LOCK in the air: he took the TRUNK as a wall for 14 ticks and
## landed on a bough (RIDE, 1.8 m/s). Nobody skates a bough or rides up a trunk: with or without LOCK a trunk is the same bump, and who lands on a bough or rolls on to one falls, at once, with
## a cause of its own. Bark is a ground of its own for that, with wood's numbers. What is no tree is as it was, to the bit (run_md5.gd, smoke, the prover's 182).
## Written before the code. On skater_sim.gd ed5c3acd (with the level's bark): red at the prover's four ways (a trunk ridden as a wall for 14, 11, 0, 7 ticks, boughs ridden for 66, 67, 14, 106),
## in 2,000 wild tries (RIDE 29 ticks, WALL 6), LOCK at bark another run in 67 of 144.

const DT := 1.0 / 120.0
const WHY := "Caught in the tree"


func _key(v: Vector3) -> String:
	return var_to_bytes(v).hex_encode()


## ---- in the level ------------------------------------------------------------------------------------------------------------------------------------

func _level() -> Array:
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
	var trees := {}                                # the bodies that are the six trees (known by the obstacle's name, not by what they are made of)
	for o: Dictionary in lv.col.objects:
		if o.name == "Tree":
			for r: Array in o.ranges:
				for b: StaticBody3D in lv.bodies:
					var a := int(b.get_meta("start"))
					if a >= int(r[0]) and a < int(r[0]) + int(r[1]):
						trees[b] = int(b.get_meta("count"))
	return [lv, sim, trees]


## Only the trees are bark, all of them, and nothing else is.
func test_the_level_says_bark() -> void:
	var l := await _level()
	var lv: Level = l[0]
	var n := 0
	for b: StaticBody3D in lv.bodies:
		var bark := String(b.get_meta("surf")) == "bark"
		n += int(bark)
		check(bark == l[2].has(b), "body from %d: %s, of a tree %s" % [int(b.get_meta("start")), b.get_meta("surf"), l[2].has(b)])
	var t := 0
	for b: StaticBody3D in l[2]: t += int(l[2][b])
	info["bodies, triangles of trees; bodies of bark"] = [l[2].size(), t, n]
	check(n == 4 and t == 3414 and lv.meta.trees.size() == 6, "%d bodies, %d triangles, %d trees" % [n, t, lv.meta.trees.size()])


## What is wrong in this tick, "" if nothing: the ground he rolls on, the edge he is on or the wall he rides is a tree.
static var seen := []


static func wrong(sim: SkaterSim, trees: Dictionary) -> String:
	var q := sim.wq
	match sim.state:
		SkaterSim.S.RIDE:
			for k: float in [0.0, 0.19, -0.19]:
				var c := sim.pos + sim.fwd * k
				# (a trunk he rolls past or bumps into is beside him: what he rolls ON is what a wheel could stand on and touches: in two single ticks of 356,453 a front wheel goes
				#  0.7 and 2.1 cm over the tip of a root, rolling on brick)
				if sim.grounded and q.ray(c + sim.up * 0.20, c - sim.up * 0.005) and trees.has(q.hit_col) and q.hit_n.dot(sim.up) > 0.5:
					seen = [k, snappedf((q.hit_pos - c).dot(sim.up), 0.001), q.hit_n.snapped(Vector3.ONE * 0.01), sim.up.snapped(Vector3.ONE * 0.01), sim.surf, sim.vel.snapped(Vector3.ONE * 0.01), sim.stands]
					return "RIDE"
		SkaterSim.S.WALL:
			for k: float in [0.0, 0.19, -0.19]:
				var c := sim.pos + sim.fwd * k
				if q.ray(c + sim.wall_n * 0.3, c - sim.wall_n * 0.2) and trees.has(q.hit_col):
					return "WALL"
		SkaterSim.S.GRIND:
			if q.ray(sim.pos + Vector3.UP * 0.25, sim.pos - Vector3.UP * 0.25) and trees.has(q.hit_col):
				return "GRIND"
	return ""


## The prover's ways on to a bough: no wall ridden, nothing ridden on it.
func test_the_provers_ways() -> void:
	var l := await _level()
	var sim: SkaterSim = l[1]
	var rows := []
	for g: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://tests/tree_on.json")):
		var n := Vector3(g.n[0], g.n[1], g.n[2])
		var p := Vector3(g.p[0], g.p[1], g.p[2])
		var to := (Vector3(g.aim[0], g.aim[1], g.aim[2]) - p).slide(n)
		var d := to.normalized().rotated(n, float(g.dir))
		sim.reset(p, d, 0.0, 7)
		sim.pos = p + n * 0.001
		sim.up = n
		sim.fwd = d
		sim.vel = d * float(g.speed)
		sim.grounded = true
		sim._contact_prev = true
		sim.events.clear()
		var t: PackedByteArray = Marshalls.base64_to_raw(g.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var inp := SimInput.new()
		var bad := {}
		var fell := ""
		var touched := 0
		for i in t.size() / 3 + 120:
			if i < t.size() / 3:
				inp.x = (t[i * 3] - 128) / 100.0
				inp.y = (t[i * 3 + 1] - 128) / 100.0
				inp.set_bits(t[i * 3 + 2])
			else:
				inp.clear()
			sim.tick(inp, DT)
			for e in sim.events:
				if e.e == "bail" and fell == "": fell = e.why
				touched += int(e.e in ["wall", "bump", "knock", "brush"])
			sim.events.clear()
			var w := wrong(sim, l[2])
			if w != "": bad[w] = int(bad.get(w, 0)) + 1
		rows.append([g.tree, bad, fell, touched])
		check(bad.is_empty(), "tree %d, begun at (%.2f, %.2f, %.2f): %s" % [int(g.tree), p.x, p.y, p.z, bad])
	info["tree, ticks on it, fell, touches"] = rows
	check(rows.size() >= 4, "%d of the prover's ways" % rows.size())


## Two thousand wild tries round the six trees (jumps, LOCK, flips, whatever): nothing ridden that is a tree, no wall, no grind; who has caught in one has fallen in that tick.
func test_two_thousand_wild_tries() -> void:
	var l := await _level()
	var lv: Level = l[0]
	var sim: SkaterSim = l[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1129
	var n := {"tries": 0, "ticks": 0, "caught in the tree": 0, "of these rolling": 0, "bumps near": 0, "in the air within 1 m of a tree": 0, "fell otherwise": 0}
	var bad := {}
	var first := []
	var inp := SimInput.new()
	while n.tries < 2000:
		var tr: Dictionary = lv.meta.trees[n.tries % 6]
		var at := Vector3(tr.pos[0], tr.pos[1], tr.pos[2])
		var a := rng.randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.0, 13.0)
		if not sim.wq.ray(p + Vector3.UP * 1.0, p - Vector3.UP * 6.0) or sim.wq.hit_n.y < 0.6 or l[2].has(sim.wq.hit_col):
			n.ticks += 0
			a = rng.randf()
			continue
		p = sim.wq.hit_pos
		var up := sim.wq.hit_n
		var d := (at - p).slide(Vector3.UP).normalized().rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)).slide(up).normalized()
		sim.reset(p, d, rng.randf_range(2.5, 11.0), int(n.tries))
		sim.events.clear()
		n.tries += 1
		inp.clear()
		var bits := 0
		for i in 240:
			if i % 4 == 0:
				if rng.randf() < 0.06: inp.x = rng.randf_range(-1, 1) if rng.randf() < 0.6 else 0.0
				if rng.randf() < 0.06: inp.y = rng.randf_range(-1, 1) if rng.randf() < 0.6 else 0.0
				if rng.randf() < 0.12: bits ^= SkaterSim.B_POP
				if rng.randf() < (0.05 if (bits & SkaterSim.B_LOCK) else 0.15): bits ^= SkaterSim.B_LOCK
				if rng.randf() < 0.05: bits ^= SkaterSim.B_FLIP
				if rng.randf() < 0.04: bits ^= SkaterSim.B_LEFT
				if rng.randf() < 0.04: bits ^= SkaterSim.B_RIGHT
				inp.set_bits(bits)
			var before := sim.state
			sim.tick(inp, DT)
			n.ticks += 1
			var over := false
			for e in sim.events:
				if e.e == "bail":
					over = true
					if e.why == WHY:
						n["caught in the tree"] += 1
						n["of these rolling"] += int(before == SkaterSim.S.RIDE)
					else: n["fell otherwise"] += 1
				if e.e == "bump" and Vector2(sim.pos.x - at.x, sim.pos.z - at.z).length() < 1.5: n["bumps near"] += 1
			sim.events.clear()
			if sim.state == SkaterSim.S.AIR and sim.wq.touch(sim.pos + sim.up * 0.6, 1.0) and l[2].has(sim.wq.hit_col): n["in the air within 1 m of a tree"] += 1
			var w := wrong(sim, l[2])
			if w != "":
				bad[w] = int(bad.get(w, 0)) + 1
				if first.size() < 6: first.append([n.tries - 1, i, w, sim.pos, seen])
			if over:
				break
	info["n"] = n
	info["on a tree"] = bad
	check(bad.is_empty(), "%s: %s" % [bad, first])
	check(int(n["caught in the tree"]) > 0, "somebody came down in one")


## One of them, again and again (try 1541 on level s10's sample, Nov 30; on the old level and the old simulation the same): he comes down with the front truck on the paving and the tail
## on a root. The ground under the middle was the paving's, so it was a landing, with a plane laid over both ends, and he rolled nine ticks on the root before he fell.
func test_one_end_on_a_root() -> void:
	var l := await _level()
	var sim: SkaterSim = l[1]
	var rng := RandomNumberGenerator.new()
	rng.state = 7595509953871882593
	sim.reset(Vector3(4.738699, 5, -25.557915), Vector3(-0.49546653, 0, -0.8686271), 4.762882, 1541)
	sim.events.clear()
	var inp := SimInput.new()
	inp.clear()
	var bits := 0
	var bad := []
	var why := ""
	for i in 240:
		if i % 4 == 0:
			if rng.randf() < 0.06: inp.x = rng.randf_range(-1, 1) if rng.randf() < 0.6 else 0.0
			if rng.randf() < 0.06: inp.y = rng.randf_range(-1, 1) if rng.randf() < 0.6 else 0.0
			if rng.randf() < 0.12: bits ^= SkaterSim.B_POP
			if rng.randf() < (0.05 if (bits & SkaterSim.B_LOCK) else 0.15): bits ^= SkaterSim.B_LOCK
			if rng.randf() < 0.05: bits ^= SkaterSim.B_FLIP
			if rng.randf() < 0.04: bits ^= SkaterSim.B_LEFT
			if rng.randf() < 0.04: bits ^= SkaterSim.B_RIGHT
			inp.set_bits(bits)
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "bail": why = "%d %s" % [i, e.why]
		sim.events.clear()
		var w := wrong(sim, l[2])
		if w != "": bad.append([i, w, sim.pos])
		if why != "": break
	check(bad.is_empty(), "on a tree: %s" % [bad])
	check(why == "175 " + WHY, "he falls as he touches it: %s" % why)


## ---- made things ---------------------------------------------------------------------------------------------------------------------------------------

## A thing of `surf` (no edges): "trunk" a square post 0.6 m wide and 4 m high, "long" a wall of it, "bough" a beam of it 1 m up, "ramp" a slope of it on the floor.
func _made(surf: String, what: String) -> SkaterSim:
	for c in holder.get_children(): c.free()
	var k := TestKit.new(holder)
	k.plane("concrete", -20, -20, 20, 20)
	match what:
		"trunk": k.box(surf, Vector3(-0.3, 0, -0.3), Vector3(0.3, 4, 0.3), false)
		"long": k.box(surf, Vector3(-8, 0, -0.6), Vector3(8, 4, 0.0), false)
		"bough": k.box(surf, Vector3(-4, 0.35, -2.0), Vector3(4, 0.7, 0.0), false)
		"thin": k.box(surf, Vector3(-4, 0.5, -0.06), Vector3(4, 0.6, 0.06), false)
		"ramp": k.quad(surf, Vector3(-3, 0, 0), Vector3(3, 0, 0), Vector3(3, 0.6, -3), Vector3(-3, 0.6, -3))
	return await make_sim(k)


func _go(sim: SkaterSim, at: Vector3, d: Vector3, v: float, pop: Array, lock: Array, ticks: int) -> Dictionary:
	sim.reset(at, d, v, 5)
	sim.events.clear()
	var inp := SimInput.new()
	var r := {"md5": "", "wall": 0, "ride_on": 0, "bail": "", "bail_tick": -1, "hop": 0, "land": 0, "up_before": Vector3.UP, "up_after": Vector3.UP, "state": 0}
	var h := ""
	for i in ticks:
		var bits := 0
		if i >= pop[0] and i < pop[1]: bits |= SkaterSim.B_POP
		if i >= lock[0] and i < lock[1]: bits |= SkaterSim.B_LOCK
		inp.set_bits(bits)
		sim.push_rest = 9.0              # (no push of his own: with LOCK held he does not push, wherever he is)
		var u := sim.up
		sim.tick(inp, DT)
		for e in sim.events:
			r.wall += int(e.e == "wall")
			r.hop += int(e.e == "hop" and e.get("wall", false))
			r.land += int(e.e == "land")
			if e.e == "bail" and r.bail == "":
				r.bail = e.why
				r.bail_tick = i
				r.up_before = u
				r.up_after = sim.up
		sim.events.clear()
		h += _key(sim.pos) + _key(sim.vel) + str(sim.state)
	r.md5 = h.md5_text()
	r.state = sim.state
	return r


## LOCK at a wall of bark (a trunk, a flat face as long as one likes) is the run without LOCK, bit for bit; at the same thing of wood he rides it.
func test_lock_at_bark_is_no_lock() -> void:
	var rows := {}
	for what: String in ["long", "trunk"]:
		var n := [0, 0, 0]
		var ride := 0
		for surf: String in ["bark", "wood"]:
			var sim := await _made(surf, what)
			for a: float in [12, 20, 28, 40, 60, 90]:
				for v: float in [4.0, 6.0, 8.0]:
					for jump: bool in [true, false]:
						for off: float in ([0.0] if what == "long" else [0.0, 0.25, 0.4]):
							var d := Vector3(cos(deg_to_rad(a)), 0, -sin(deg_to_rad(a)))
							var at := Vector3(0, 0, 0.35) - d * v * 0.55 + Vector3(off, 0, 0)
							var pop := [10, 34] if jump else [0, 0]
							var with := _go(sim, at, d, v, pop, [30, 150], 150)
							if surf == "wood":
								ride += with.wall + with.hop
								continue
							var without := _go(sim, at, d, v, pop, [0, 0], 150)
							n[0] += 1
							n[1] += int(with.md5 == without.md5)
							check(with.wall == 0 and with.hop == 0, "%s of bark, %.0f degrees at %.0f m/s: %d walls, %d hops on to it" % [what, a, v, with.wall, with.hop])
							check(with.md5 == without.md5, "%s of bark, %.0f degrees at %.0f m/s, jump %s, %.2f m aside: LOCK makes another run of it" % [what, a, v, jump, off])
		rows[what] = {"tries": n[0], "the same with LOCK": n[1], "of wood: ridden": ride}
		check(what != "long" or ride > 5, "%s of wood is ridden %d times" % [what, ride])
	info["rows"] = rows


## On to a bough out of the air: a fall of its own cause in the tick he touches it, and the board is not turned. The same of wood: he lands.
func test_landing_on_a_bough() -> void:
	var rows := []
	for what: String in ["bough", "thin"]:
		for surf: String in ["wood", "bark"]:
			var sim := await _made(surf, what)
			for v: float in [3.0, 5.0]:
				# (put in the air over it: a hand above, coming down)
				sim.reset(Vector3(0, 0, 6), Vector3(0, 0, -1), v, 5)
				sim.pos = Vector3(0, 1.6, 0.35 if what == "thin" else -0.5)
				sim.vel = Vector3(0, 0, -v * 0.25)
				sim._to_air("drop")
				sim.events.clear()
				var r := {"bail": "", "land": 0, "i": -1, "on": 0, "turned": 0.0}
				for i in 120:
					var u := sim.up
					sim.tick(SimInput.new(), DT)
					for e in sim.events:
						r.land += int(e.e == "land" and sim.pos.y > 0.3)
						if e.e == "bail" and r.bail == "":
							r.bail = e.why
							r.i = i
							r.turned = rad_to_deg(u.angle_to(sim.up))
					sim.events.clear()
					r.on += int(sim.state == SkaterSim.S.RIDE and sim.pos.y > 0.3)
					if sim.state == SkaterSim.S.BAIL or sim.state == SkaterSim.S.RIDE: break
				rows.append([what, surf, v, r])
				if surf == "bark":
					check(r.bail == WHY and r.on == 0 and r.land == 0, "%s of bark at %.0f m/s: %s" % [what, v, r])
					check(r.turned < 4.0, "%s of bark at %.0f m/s: the board turned by %.1f degrees in that tick" % [what, v, r.turned])
				elif what == "bough":
					check(r.land == 1, "%s of wood at %.0f m/s: %s" % [what, v, r])
	info["rows"] = rows


## Rolling on to it: a fall in that tick. The same of wood: he rolls up it.
func test_rolling_on_to_it() -> void:
	var rows := []
	for surf: String in ["wood", "bark"]:
		var sim := await _made(surf, "ramp")
		for v: float in [1.5, 3.0, 6.0]:
			var r := _go(sim, Vector3(0, 0, 1.5), Vector3(0, 0, -1), v, [0, 0], [0, 0], 200)
			rows.append([surf, v, r.bail, r.bail_tick])
			check(r.bail == (WHY if surf == "bark" else ""), "%s at %.1f m/s: %s" % [surf, v, r.bail])
	info["rows"] = rows


## Wherever a table is asked, bark has wood's numbers.
func test_wood_s_numbers() -> void:
	check(SkaterSim.FRICTION.get("bark") == SkaterSim.FRICTION.wood, "friction")
	check(SkaterSim.GRIND_FRICTION.get("bark") == SkaterSim.GRIND_FRICTION.wood, "grind friction")
	for s: Array in [["res://src/game/fall.gd", "GROUND"], ["res://src/art/fx.gd", "GROUND"], ["res://src/anim/rider_animator.gd", "SURF_WORK"], ["res://src/audio/skate_sound.gd", "ROLL"], ["res://src/audio/skate_sound.gd", "ROLL_AT"]]:
		var c: Dictionary = (load(s[0]) as GDScript).get_script_constant_map()
		check(c[s[1]].has("bark") and c[s[1]].get("bark") == c[s[1]].wood, "%s %s" % s)
	# (no place in the game asks for wood by name without asking for bark too; a foot on his own deck says that it is on wood)
	var left := []
	for f: String in _scripts("res://src"):
		var lines := FileAccess.get_file_as_string(f).split("\n")
		for i in lines.size():
			if lines[i].contains("\"wood\"") and not lines[i].contains("contact.emit") and not lines[i].contains("\"bark\""):
				left.append("%s:%d" % [f, i + 1])
	check(left.is_empty(), "asked for wood alone: %s" % [left])


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for d in DirAccess.get_directories_at(dir): out.append_array(_scripts(dir.path_join(d)))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"): out.append(dir.path_join(f))
	return out


## The words for it, and how he falls: not as somebody who tripped over a thing called "in the tree".
func test_the_words() -> void:
	check(preload("res://src/ui/plain.gd").fell(WHY) == WHY, "says: %s" % preload("res://src/ui/plain.gd").fell(WHY))
