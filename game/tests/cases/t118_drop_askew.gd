extends TestCase
## Over a sharp top edge, askew (prover, Nov 29, A: 1 of 2,272 drop-ins, basin/The Slip: both trucks up to 8.7 and 3.4 cm in the corner of the deck, six ticks): the middle of the
## board goes down over the edge as far as its underside lies on it, and the less it is tipped along itself over it, the deeper both trucks are. Who comes straight is as he was, to the bit.
## Written before the code. On skater_sim.gd ed5c3acd (before): red at the prover's run (6 ticks, 3.4 and 8.7 cm), swept at that place (16 ticks, the shallower 5.4 cm at 58 degrees and 1 m/s), at
## a top of 48 degrees (7 ticks, 3.4 cm at 60 degrees); green at 75 and 84, at a ledge, a wall, decks of 35 and 60 (nobody drops in there: no curved wall below).

const DT := 1.0 / 120.0
const AXLE := 0.19
const SUNK := 0.030               # as driver.gd has it: both trucks so deep ...
const SUNK_TICKS := 6             # ... for so many ticks


## How deep each truck is in what is over it (m): [front, back], 0 and less: not at all.
static func deep(sim: SkaterSim) -> Array:
	var out := []
	for k: float in [AXLE, -AXLE]:
		var c := sim.pos + sim.fwd * k
		if not sim.wq.ray(c + sim.up * 0.45, c) or sim.wq.hit_n.dot(sim.up) < 0.5:
			out.append(0.0)
		else:
			out.append((sim.wq.hit_pos - c).dot(sim.up))
	return out


## A curved wall whose top is `deg` degrees steep, with a deck behind it: its sharp top is at z 0, at height h (returned).
static func top(k: TestKit, deg: float, h := 1.5, deck := 8.0) -> float:
	var r := h / (1.0 - cos(deg_to_rad(deg)))
	k.plane("concrete", -14, -40, 14, -r * sin(deg_to_rad(deg)) + 0.02)
	k.quarter("concrete", Vector3(0, 0, -r * sin(deg_to_rad(deg))), Vector3(0, 0, 1), 24.0, r, deg, deck)
	return h


## One drop-in over such a top, `askew` degrees off straight at it (to both sides), at v m/s. {dropped, most: both trucks over 3 cm for so many ticks, least: what the shallower
## truck comes to, deeper: the other one, run: [[pos, up, fwd, vel]...]}
static func roll(sim: SkaterSim, h: float, askew: float, v: float, seed_ := 3) -> Dictionary:
	var d := Vector3(sin(deg_to_rad(askew)), 0, -cos(deg_to_rad(askew)))
	var at := Vector3(0, h, 0) - d * (v * 0.5)
	sim.reset(at, d, v, seed_)
	sim.push_rest = 9.0
	var r := {"dropped": false, "most": 0, "least": 0.0, "deeper": 0.0, "run": [], "bail": false}
	var row := 0
	for i in 200:
		sim.push_rest = 9.0
		sim.tick(SimInput.new(), DT)
		for e in sim.events:
			r.dropped = r.dropped or e.e == "drop_in"
			r.bail = r.bail or e.e == "bail"
		sim.events.clear()
		if i < 160: r.run.append([sim.pos, sim.up, sim.fwd, sim.vel])
		# (as driver.gd counts: whenever he rolls on the ground, over the edge or not)
		var dd := deep(sim)
		var m: float = minf(dd[0], dd[1])
		if sim.drop_t >= 0.0:
			r.least = maxf(r.least, m)
			r.deeper = maxf(r.deeper, maxf(dd[0], dd[1]))
		row = row + 1 if m > SUNK and sim.state == SkaterSim.S.RIDE and sim.grounded else 0
		r.most = maxi(r.most, row)
	return r


var h_top := 1.5


## What stands there: a curved wall whose top is so steep, a straight slope so steep ("deck"), a ledge (0.45 m) or a wall (1.5 m) with a square edge.
func _sim(deg: float, what := "curve") -> SkaterSim:
	var k := TestKit.new(holder)
	match what:
		"curve":
			h_top = top(k, deg)
		"deck":
			h_top = 1.5
			k.plane("concrete", -14, -40, 14, -h_top / tan(deg_to_rad(deg)) + 0.02)
			k.bank("concrete", Vector3(0, 0, -h_top / tan(deg_to_rad(deg))), Vector3(0, 0, 1), 24.0, h_top, deg, 8.0)
		"ledge", "wall":
			h_top = 0.45 if what == "ledge" else 1.5
			k.plane("concrete", -14, -40, 14, 12)
			k.box("concrete", Vector3(-12, 0, 0), Vector3(12, h_top, 10))
	return await make_sim(k)


func _sweep(sim: SkaterSim, name_: String, rows: Dictionary) -> void:
	var n := [0, 0]
	var worst := [0, 0.0, 0.0, ""]
	for a in range(-60, 61):
		for v: float in [1.0, 1.5, 1.9, 2.5, 3.0, 4.0]:
			var r := roll(sim, h_top, a, v)
			n[0] += 1
			n[1] += int(r.dropped)
			if r.most > worst[0] or r.least > worst[1]: worst = [maxi(worst[0], r.most), maxf(worst[1], r.least), maxf(worst[2], r.deeper), "%d deg at %.1f" % [a, v]]
			check(r.most <= 5, "%s, %d degrees askew at %.1f m/s: %d ticks with both trucks over 3 cm (shallower %.3f, deeper %.3f)" % [name_, a, v, r.most, r.least, r.deeper])
			check(r.least < 0.027, "%s, %d degrees askew at %.1f m/s: the shallower truck comes to %.4f m" % [name_, a, v, r.least])
			check(not (r.bail and r.dropped), "%s, %d degrees askew at %.1f m/s: dropped in and fell" % [name_, a, v])
	rows[name_] = {"tries": n[0], "dropped in": n[1], "longest (ticks), the shallower, the deeper at most (m)": worst}


## Coming askew over a top, 0 to 60 degrees by 1, 1 to 4 m/s, both sides: no six ticks with both trucks deep.
func test_curved_tops() -> void:
	var rows := {}
	for deg: float in [45.0, 46.5, 48.0, 50.0, 55.0, 60.0, 75.0, 84.0]:
		for c in holder.get_children(): c.free()
		_sweep(await _sim(deg), "curve, top %.1f" % deg, rows)
	info["rows"] = rows


func test_a_ledge_a_wall_a_deck_of_35_and_60() -> void:
	var rows := {}
	for what: Array in [["ledge", 90.0], ["wall", 90.0], ["deck", 35.0], ["deck", 60.0]]:
		for c in holder.get_children(): c.free()
		_sweep(await _sim(what[1], what[0]), "%s of %.0f" % what, rows)
	info["rows"] = rows


func _level() -> SkaterSim:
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
	return sim


## Over The Slip's edge where the prover went over it (and 0.5 and 1 m to both sides of there), 0 to 60 degrees by 1, both sides.
func test_the_slip_swept() -> void:
	var sim := await _level()
	var was := _prover(sim)
	check(was.dropped, "the prover's run drops in")
	if not was.dropped:
		return
	var c: Vector3 = was.c
	var e := sim._coping_at(c, 0.10, 0.10)
	check(not e.is_empty(), "the edge is there")
	if e.is_empty():
		return
	var out: Vector3 = (e.out as Vector3).slide(Vector3.UP).normalized()       # (the way over the EDGE: the wall below it faces another way here, 89 degrees off the prover's)
	var tan_ := Vector3(-out.z, 0, out.x)
	var n := [0, 0]
	var worst := [0, 0.0, 0.0, ""]
	for a in range(-60, 61):
		for v: float in [1.0, 1.9, 2.5, 3.0, 4.0]:
			for side: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var d := out.rotated(Vector3.UP, deg_to_rad(a))
				var r := over(sim, c + tan_ * side, d, v)
				n[0] += 1
				n[1] += int(r.dropped)
				if r.most > worst[0] or r.least > worst[1]: worst = [maxi(worst[0], r.most), maxf(worst[1], r.least), maxf(worst[2], r.deeper), "%d deg at %.1f, %.1f m along" % [a, v, side]]
				check(r.most <= 5, "%d degrees askew at %.1f m/s, %.1f m along: %d ticks with both trucks over 3 cm (shallower %.3f, deeper %.3f)" % [a, v, side, r.most, r.least, r.deeper])
				check(r.least < 0.027, "%d degrees askew at %.1f m/s, %.1f m along: the shallower truck comes to %.4f m" % [a, v, side, r.least])
	info["tries, dropped in"] = n
	info["longest (ticks), the shallower, the deeper at most (m)"] = worst


## The prover's run: a free run over the deck (it is begun in the middle of it: up, way and speed as they were).
func _prover(sim: SkaterSim) -> Dictionary:
	var u := Vector3(0.23684, 0.955502, -0.175851).normalized()
	sim.reset(Vector3(8.429593, 4.976197, -34.96776), Vector3(0.596135, 0.0, 0.802884), 0.0, 25861)
	sim.pos = Vector3(8.429593, 4.976197, -34.96776)
	sim.up = u
	sim.fwd = Vector3(0.596135, 0.0, 0.802884).slide(u).normalized()
	sim.vel = Vector3(1.788405, 0.0, 2.408653)
	sim.grounded = true
	sim._contact_prev = true
	var r := {"dropped": false, "most": 0, "least": 0.0, "deeper": 0.0, "c": Vector3.ZERO, "u": Vector3.UP, "askew": 0.0, "p": 0.0}
	var row := 0
	for i in 90:
		sim.tick(SimInput.new(), DT)
		for e in sim.events:
			if e.e == "drop_in" and not r.dropped:
				r.dropped = true
				r.c = sim.drop_c
				r.u = sim.drop_u
				r.p = rad_to_deg(sim.drop_d.angle_to(sim.drop_f))
				r.askew = rad_to_deg(Vector3(sim.drop_u.x, 0, sim.drop_u.z).angle_to(Vector3(sim.drop_d.x, 0, sim.drop_d.z)))
		sim.events.clear()
		var dd := deep(sim)
		var m: float = minf(dd[0], dd[1])
		if sim.drop_t >= 0.0:
			r.least = maxf(r.least, m)
			r.deeper = maxf(r.deeper, maxf(dd[0], dd[1]))
		row = row + 1 if m > SUNK and sim.state == SkaterSim.S.RIDE and sim.grounded else 0
		r.most = maxi(r.most, row)
	return r


## One roll at the point c of an edge of the level, the way d, at v m/s, from a third of a second before it.
static func over(sim: SkaterSim, c: Vector3, d: Vector3, v: float) -> Dictionary:
	var at := c - d * (v * 0.33)
	if sim.wq.ray(at + Vector3.UP * 0.8, at - Vector3.UP * 0.8):
		at = sim.wq.hit_pos
	sim.reset(at, d, v, 3)
	var r := {"dropped": false, "most": 0, "least": 0.0, "deeper": 0.0}
	var row := 0
	for i in 110:
		sim.push_rest = 9.0
		sim.tick(SimInput.new(), DT)
		for e in sim.events:
			r.dropped = r.dropped or e.e == "drop_in"
		sim.events.clear()
		var dd := deep(sim)
		var m: float = minf(dd[0], dd[1])
		if sim.drop_t >= 0.0:
			r.least = maxf(r.least, m)
			r.deeper = maxf(r.deeper, maxf(dd[0], dd[1]))
		row = row + 1 if m > SUNK and sim.state == SkaterSim.S.RIDE and sim.grounded else 0
		r.most = maxi(r.most, row)
	return r


## The prover's run at The Slip itself.
func test_the_slip() -> void:
	var sim := await _level()
	var r := _prover(sim)
	info["ticks with both over 3 cm; the shallower, the deeper at most (m); askew, pitch (degrees)"] = [r.most, snappedf(r.least, 0.0001), snappedf(r.deeper, 0.0001), snappedf(r.askew, 0.1), snappedf(r.p, 0.1)]
	check(r.dropped, "drops in")
	check(r.most <= 5, "%d ticks with both trucks over 3 cm" % r.most)
	check(r.least < 0.027, "the shallower truck comes to %.4f m" % r.least)


## Who comes straight, or nearly (45 degrees and less off it, tops of 50, 60 and 84 degrees), is bit for bit the run it was: the factor is exactly 1 there.
## (The runs as they were are written down by work/play2/drop_before.gd on skater_sim.gd ed5c3acd, in drop_straight_before.json.)
func test_straight_is_as_it_was() -> void:
	var f := FileAccess.get_file_as_string("res://tests/drop_straight_before.json")
	check(f != "", "the runs from before are there")
	var was: Array = JSON.parse_string(f) if f != "" else []
	var n := 0
	var dropped := 0
	var other := []
	for deg: float in [50.0, 60.0, 84.0]:
		for c in holder.get_children(): c.free()
		var sim := await _sim(deg)
		for w: Dictionary in was:
			if float(w.top) != deg:
				continue
			var r := roll(sim, h_top, float(w.a), float(w.v))
			n += 1
			dropped += int(r.dropped)
			var h := ""
			for q in r.run: h += "%s%s%s%s" % [var_to_bytes(q[0]).hex_encode(), var_to_bytes(q[1]).hex_encode(), var_to_bytes(q[2]).hex_encode(), var_to_bytes(q[3]).hex_encode()]
			if h.md5_text() != w.md5:
				other.append("top %.0f, %s degrees at %.1f" % [deg, w.a, w.v])
	info["runs as they were, of; of them drop-ins"] = [n - other.size(), n, dropped]
	check(n > 150 and dropped > 100 and other.is_empty(), "%d of %d are another: %s" % [other.size(), n, other.slice(0, 6)])
