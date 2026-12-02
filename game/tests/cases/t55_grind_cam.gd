extends TestCase
## A grind is filmed from behind him along the edge, with him in the middle of the picture, as rolling is. Ryan, Dec 1, 22:0x, of the second clip of n353: "is the camera in Tony Hawk Pro Skater
## always behind the skater? Because to me it seems a little odd that if he jumps on a ledge and is grinding it and the camera's like off-center to like the right of him" (theirs: 0.003 and 0.008 of the
## picture off its middle). Until then it was filmed from the open side of the edge, 17 to 38 degrees round, and he on a third (a judge with a filmer's eye, Nov 26: "in grinds it sits straight behind
## the rail, so the trick hides behind his legs and the rail becomes a black stick"): the lens was 1.4 m high and lower then, from 1.5 m and more the edge is seen beside him.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 60.0
const X := -2600.0
var LEN := 14.0


## Filmed from the moment the wheels meet the edge: what the lens does, picture by picture. `side`: where the open side is, +1 right.
func _film(sim: SkaterSim, top: float, v: float, secs: float, keys: Callable, slope := 0.0, came := 0.0, at := 0.0) -> Array:
	var cam := FilmerCam.new()
	# (T62SET="edge_high=0.85" tries other values)
	for kv in OS.get_environment("T62SET").split(",", false):
		cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	cam.sim = sim
	holder.add_child(cam)
	var inp := SimInput.new()
	# half a second of rolling beside it, then he is in the air over it (as t09 puts him there)
	sim.reset(Vector3(X + at + (came if came != 0.0 else 0.0), 0.0, 5.0), F, v)
	cam.snap()
	for i in 30:
		for k in 2:
			sim.tick(inp, DT * 0.5)
			sim.events.clear()
		cam.update(DT, sim.pos + sim.snap_off, sim.up)
	sim.pos = Vector3(X + at, top + 0.12, 2.0 - v * 0.02)
	sim.state = SkaterSim.S.AIR
	sim.air_t = 0.3
	sim.takeoff_kind = "pop"
	sim.takeoff_pos = Vector3(X + at + came, 0.0, 4.0)
	sim.vel = F * v - Vector3.UP * 0.8
	var out: Array = []
	var t := 0.0
	var was_yaw := 0.0
	for i in int(secs / DT):
		inp.clear()
		keys.call(inp, t, sim)
		for k in 2:
			sim.tick(inp, DT * 0.5)
			sim.events.clear()
		cam.update(DT, sim.pos + sim.snap_off, sim.up)
		t += DT
		var lens := cam.global_position
		var p: Vector3 = sim.pos + sim.snap_off
		var go := Vector3(sim.vel.x, 0, sim.vel.z).normalized() if Vector2(sim.vel.x, sim.vel.z).length() > 0.3 else F
		var d := Vector3(lens.x - p.x, 0, lens.z - p.z).normalized()
		var rgt := go.cross(Vector3.UP)
		var ground := 0.0
		var up_on := sim.wq.ray(lens + Vector3.UP * 0.1, lens + Vector3.DOWN * 4.0)
		if up_on:
			ground = sim.wq.hit_pos.y
		var seen := 0
		for q: float in [-0.34, 0.0, 0.34]:
			if not sim.wq.ray(lens, p + sim.up * 0.10 + sim.fwd * q):
				seen += 1
		var n := func(w: Vector3) -> Vector3:
			var l: Vector3 = cam.global_transform.affine_inverse() * w
			var hh := tan(deg_to_rad(cam.fov) * 0.5)
			return Vector3(l.x / (maxf(-l.z, 0.01) * hh * 16.0 / 9.0), l.y / (maxf(-l.z, 0.01) * hh), -l.z)
		var fz := -cam.global_transform.basis.z
		var yaw := atan2(fz.x, fz.z)
		out.append({"t": t, "state": sim.state, "gt": sim.grind_t if sim.state == SkaterSim.S.GRIND else -1.0, "round": rad_to_deg(asin(clampf(d.dot(rgt), -1.0, 1.0))),
			"behind": d.dot(go) < -0.2, "high": lens.y - ground, "over": lens.y - p.y, "seen": seen, "feet": n.call(p), "head": n.call(p + sim.up * 1.5),
			"ahead": n.call(p + go * 4.0), "turn": absf(rad_to_deg(wrapf(yaw - was_yaw, -PI, PI))) if i > 0 else 0.0, "far": lens.distance_to(p)})
		was_yaw = yaw
	cam.queue_free()
	return out


func _held(inp: SimInput, _t: float, _s: SkaterSim) -> void:
	inp.lock = true


func _kit() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", X - 60, -60, X + 480, 30)
	return k


## Where it stands after half a second on the edge: behind him along it, no more than 12 degrees round, at the height it has in rolling (as much lower as it is nearer), the whole board in sight, he in
## the middle of the picture and as large as in the games, what is ahead of him in it.
func test_from_behind_along_it() -> void:
	var k := _kit()
	# the solid to his right (open: left, -1), to his left (open: right, +1)
	var cases: Array = []
	for h: float in [0.16, 0.42, 0.62, 0.85]:
		var a := 20.0 + 60.0 * cases.size()
		k.box("granite", Vector3(X + a, 0, -LEN), Vector3(X + a + 2.0, h, 3.0), true)
		cases.append(["ledge %.2f, stone right" % h, h, a, -1.0, 0.0])
		k.box("granite", Vector3(X + a + 22.0, 0, -LEN), Vector3(X + a + 24.0, h, 3.0), true)
		cases.append(["ledge %.2f, stone left" % h, h, a + 24.0, 1.0, 0.0])
	for came: float in [-1.0, 1.0]:
		var a := 20.0 + 60.0 * cases.size() * 0.5 + 30.0 * came
		a = 250.0 + 20.0 * came
		k.rail("metal", PackedVector3Array([Vector3(X + a, 0.5, 3.0), Vector3(X + a, 0.5, -LEN)]))
		cases.append(["rail, from the %s" % ("left" if came < 0.0 else "right"), 0.525, a, came, came])
	var sim := await make_sim(k)
	for c: Array in cases:
		for v: float in [4.5, 7.0]:
			var came: float = c[4] if c[4] != 0.0 else float(c[3])
			var r := _film(sim, c[1], v, 1.35, _held, 0.0, came, c[2])
			var on: Array = r.filter(func(f): return f.gt > 0.55)
			var name := "%s, %.1f m/s" % [c[0], v]
			if not check_some(on, name):
				continue
			var f: Dictionary = on[on.size() - 1]
			info[name] = [snappedf(f.round, 0.1), snappedf(f.high, 0.01), snappedf(f.over, 0.01), f.seen, snappedf(f.feet.x, 0.01), snappedf(f.far, 0.1)]
			# (17 to 38 degrees round on the open side until Dec 1, 22:0x: Ryan, above)
			check(f.behind and absf(f.round) <= 12.0, "%s: %.0f degrees round (12)" % [name, f.round])
			# (as high over the board as 0.8 of rolling's 1.9 m; no higher than 1.12 m over the edge until Dec 1: Ryan, "it also feels like the camera angle is still very low")
			check(f.over >= 1.2 and f.over <= 1.9, "%s: lens %.2f m over the board (1.2 to 1.9)" % [name, f.over])
			check(f.seen == 3, "%s: %d of three places of the board in sight" % [name, f.seen])
			check(absf(f.feet.y) < 0.95 and absf(f.head.y) < 0.95 and absf(f.feet.x) < 0.12, "%s: he is in the middle of the picture: feet %s head %s" % [name, f.feet, f.head])
			# (the games 0.36 and 0.36 of the height of the picture, our measured rows 0.42 with final10)
			var tall: float = (f.head.y - f.feet.y) * 0.5
			check(tall >= 0.30 and tall <= 0.42, "%s: 1.5 m of him are %.2f of the height of the picture" % [name, tall])
			info[name].append(snappedf(tall, 0.001))
			check(f.ahead.z > 0.0 and absf(f.ahead.x) < 0.97 and absf(f.ahead.y) < 0.97, "%s: what is 4 m ahead is in it: %s" % [name, f.ahead])


func check_some(a: Array, name: String) -> bool:
	check(a.size() > 0, name + ": he is on the edge")
	return a.size() > 0


## A short touch is not worth a walk round him: the picture hardly turns. And nothing is turned quicker than a hand does, on and off.
func test_a_touch_does_not_swing_it() -> void:
	var k := _kit()
	k.box("granite", Vector3(X + 20.0, 0, -2.0), Vector3(X + 22.0, 0.42, 3.0), true)
	k.box("granite", Vector3(X + 60.0, 0, -LEN), Vector3(X + 62.0, 0.42, 3.0), true)
	var sim := await make_sim(k)
	var touch := _film(sim, 0.42, 6.5, 1.6, func(inp: SimInput, t: float, s: SkaterSim):
		inp.lock = t < 0.30, 0.0, -1.0, 20.0)
	check_some(touch.filter(func(f): return f.gt >= 0.0), "a touch")
	var most := 0.0
	var turn := 0.0
	for f: Dictionary in touch:
		if f.state != SkaterSim.S.BAIL:
			most = maxf(most, absf(f.round) if f.t > 0.05 else 0.0)
			turn = maxf(turn, f.turn)
	var held := _film(sim, 0.42, 6.5, 3.4, _held, 0.0, -1.0, 60.0)
	var off: Array = held.filter(func(f): return f.gt < 0.0 and f.t > 1.0)
	for f: Dictionary in held:
		turn = maxf(turn, f.turn)
	info["touch: round, turn a picture; after"] = [snappedf(most, 0.1), snappedf(turn, 0.01), snappedf(off[off.size() - 1].round, 0.1) if off else -1.0]
	check(most < 17.0, "a touch swings it %.0f degrees" % most)
	check(turn < 1.75, "turned %.2f degrees in a picture" % turn)
	check(off.size() > 40 and absf(off[off.size() - 1].round) < 13.0, "and behind him again: %.0f degrees a second after it" % (off[off.size() - 1].round if off else 99.0))


## A bend in the edge, or its going on as another one, does not send it round him: it stays behind, as late as it is in rolling. (Until Dec 1 it stayed 4 degrees and more round on the open side.)
func test_it_stays_behind_round_a_bend() -> void:
	var k := _kit()
	var pts := PackedVector3Array()
	for i in 12:
		pts.append(Vector3(X + 20.0 + 0.9 * sin(maxf(i - 2.0, 0.0) * 0.5), 0.5, 3.0 - i * 1.5))
	k.rail("metal", pts)
	var sim := await make_sim(k)
	var r := _film(sim, 0.525, 6.0, 2.4, _held, 0.0, -1.0, 20.0)
	var on: Array = r.filter(func(f): return f.gt > 0.6)
	if check_some(on, "a rail that bends"):
		var most := 0.0
		for f: Dictionary in on:
			most = maxf(most, absf(f.round))
		info["bends: most round"] = snappedf(most, 0.1)
		check(most < 30.0, "%.0f degrees round where it bends (30)" % most)


## Where there is a wall on the open side it stays where there is room, and he is in sight.
func test_where_there_is_no_room() -> void:
	var k := _kit()
	k.box("granite", Vector3(X + 20.0, 0, -LEN), Vector3(X + 22.0, 0.42, 3.0), true)
	k.box("brick", Vector3(X + 18.0, 0, -LEN - 10.0), Vector3(X + 19.0, 3.0, 10.0), false)
	var sim := await make_sim(k)
	var r := _film(sim, 0.42, 6.0, 1.5, _held, 0.0, -0.4, 20.0)
	var on: Array = r.filter(func(f): return f.gt > 0.4)
	if check_some(on, "a lane"):
		var least := 3
		var near := 99.0
		for f: Dictionary in on:
			least = mini(least, f.seen)
			near = minf(near, f.far)
		info["lane: board in sight, nearest"] = [least, snappedf(near, 0.01)]
		check(least >= 2, "the board is in sight: %d of 3" % least)
		check(near > 1.2, "lens %.2f m from him" % near)
