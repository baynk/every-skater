extends TestCase
## Somebody who brakes to a stand, turns on the spot and goes (stand.gd): who is put through a wall by turning, who drifts, who does not turn, who cannot go away and who falls are said, and of one that
## does what he should nothing is told. (The stand of this test is its own: play's is asked by the program on the level.)

const Yard := preload("res://tests/prove/lib/yard.gd")
const Stand := preload("res://tests/prove/lib/stand.gd")


## Stands where he has braked to: turns by the stick at so many degrees a second, goes when he pushes.
class Fake extends SkaterSim:
	var fake_stands := false
	var fake_hold := Vector3.ZERO
	var fake_fwd := Vector3.FORWARD
	var mode := "good"
	var rate := 140.0
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if state != S.RIDE:
			fake_stands = false
			return
		if not fake_stands and i.y < -0.5 and vel.length() < 0.35:
			fake_stands = true
			fake_hold = pos
			fake_fwd = fwd
		if fake_stands:
			var go := i.y > 0.35 or i.push
			if go and mode != "stuck":
				fake_stands = false
				return
			vel = Vector3.ZERO
			if mode == "through":
				fake_hold += fwd.cross(Vector3.UP) * 0.06 * i.x
			elif mode == "drift":
				fake_hold += fwd * 0.012 * absf(i.x)
			pos = fake_hold
			if mode == "jumps off":
				vel = Vector3(0, 5, 0) if absf(i.x) > 0.5 else Vector3.ZERO
			if mode == "cannot turn":
				fwd = fake_fwd
			else:
				fake_fwd = fake_fwd.rotated(Vector3.UP, -deg_to_rad(rate * dt) * i.x)
				fwd = fake_fwd


func _world(s):
	return await _lot(s)


func _lot(s):
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _run(w, mode: String, kinds: Array, n := 12) -> Dictionary:
	var f := Fake.new()
	f.mode = mode
	var st := Stand.new()
	st.setup(w, f)
	check(st.has_it(), "this one has standing")
	var got := {"faults": {}, "ends": {}, "n": 0, "skips": 0, "kinds": {}, "stood": 0}
	var i := 0
	var done := 0
	while done < n and i < 60:
		var p: Dictionary = st.place(i)
		i += 1
		if p.has("skip"):
			got.skips += 1
			continue
		if not p.kind in kinds:
			continue
		done += 1
		var r: Dictionary = st.go(p)
		got.n += 1
		got.kinds[p.kind] = int(got.kinds.get(p.kind, 0)) + 1
		got.stood += int(r.stood)
		got.ends[r.end] = int(got.ends.get(r.end, 0)) + 1
		for q: Dictionary in r.faults:
			got.faults[q.check] = int(got.faults.get(q.check, 0)) + 1
	return got


func test_what_kind_of_place_it_is() -> void:
	var walls := func(d: Array) -> Dictionary:
		var knee: Array = []
		for i in 12:
			knee.append(d[i] if i < d.size() else INF)
		return {"knee": knee, "wheel": range(12).map(func(_i): return INF), "drop": 0.0}
	var all := func(x: float) -> Array: return range(12).map(func(_i): return x)
	check(Stand.kind_of(walls.call(all.call(INF))) == "open", "nothing round him")
	var w1: Dictionary = walls.call([0.5])
	check(Stand.kind_of(w1) == "wall", "one wall: %s" % Stand.kind_of(w1))
	var w2: Dictionary = walls.call([0.5, INF, INF, 0.6])
	check(Stand.kind_of(w2) == "corner", "two at a right angle: %s" % Stand.kind_of(w2))
	var w3: Dictionary = walls.call([0.5, INF, INF, INF, INF, INF, 0.5])
	check(Stand.kind_of(w3) == "wall", "two that face each other are no corner: %s" % Stand.kind_of(w3))
	var low := {"knee": all.call(INF), "wheel": [0.3] + all.call(INF).slice(1), "drop": 0.0}
	check(Stand.kind_of(low) == "kerb foot", "a low thing: %s" % Stand.kind_of(low))
	var top := {"knee": all.call(INF), "wheel": all.call(INF), "drop": 0.16}
	check(Stand.kind_of(top) == "kerb top", "it falls away: %s" % Stand.kind_of(top))


func test_one_who_stands_as_he_should_is_told_of_nothing() -> void:
	var w = await _world(Yard.make())
	var g := _run(w, "good", ["corner", "wall", "kerb foot", "kerb top", "open"], 24)
	info["good"] = g
	check(g.n >= 12 and g.stood == g.n, "they stand: %s" % [g])
	check(g.faults.is_empty(), "nothing is said: %s" % [g.faults])
	check(int(g.ends.get("got away", 0)) >= g.n * 0.8, "and they get away: %s" % [g.ends])
	check(int(g.kinds.get("corner", 0)) + int(g.kinds.get("wall", 0)) > 0, "near walls: %s" % [g.kinds])


func test_what_goes_wrong_is_said() -> void:
	var w = await _world(Yard.make())
	for q: Array in [["through", ["went through: ", "through "]], ["drift", ["moved while he turned"]], ["cannot turn", ["cannot turn on the spot"]], ["stuck", ["does not get away"]], ["jumps off", ["fell", "stopped standing by itself", "moved while he turned"]]]:
		var g := _run(w, q[0], ["corner", "wall", "kerb foot", "kerb top", "open"], 16)
		info[q[0]] = g
		var said := 0
		for k: String in g.faults:
			for p: String in q[1]:
				if k.begins_with(p):
					said += int(g.faults[k])
		check(said >= 2, "%s: %s" % [q[0], g])


## A place that is in something is none: he is put nowhere that nobody can be (place 102, Nov 28: inside a thing 1.2 m high from the first tick).
func test_nobody_is_put_in_something() -> void:
	var s = Yard.make()
	s.part("block")
	s.box(Vector3(-12, 0, -2), Vector3(-9, 2, 2))
	var w = await _world(s)
	var st := Stand.new()
	st.setup(w, Fake.new())
	check(not st.fits(Vector3(-10.5, 0.01, 0.0)), "in the block")
	check(st.fits(Vector3(-5.0, 0.01, 0.0)), "in the open")
	for i in 40:
		var p: Dictionary = st.place(i)
		if not p.has("skip"):
			check(not w.inside(p.pos + Vector3.UP * 0.3) and not w.inside(p.pos + Vector3.UP * 0.9), "place %d is in nothing: %s" % [i, p.pos])

func test_the_same_start_again_is_the_same_run() -> void:
	var w = await _world(Yard.make())
	var f := Fake.new()
	var st := Stand.new()
	st.setup(w, f)
	var n := 0
	for i in 20:
		var p: Dictionary = st.place(i)
		if p.has("skip"):
			continue
		var a: Dictionary = st.go(bytes_to_var(var_to_bytes(p)))
		var b: Dictionary = st.go(bytes_to_var(var_to_bytes(p)))
		n += 1
		check(a.end == b.end and a.ticks == b.ticks and absf(float(a.moved) - float(b.moved)) < 1e-6, "place %d: %s and %s" % [i, a.end, b.end])
		check(st.place(i) == p, "the same number is the same place: %d" % i)
	check(n > 5, "enough places: %d" % n)
