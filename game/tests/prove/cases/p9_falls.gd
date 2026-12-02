extends TestCase
## Falls made everywhere (falls.gd), watched (guard.gd): a fall that goes through something, comes too near to anything, hangs in the air,
## ends on nothing or gets up where nobody can stand is seen, and nothing is told of one that is sound.

const Yard := preload("res://tests/prove/lib/yard.gd")
const Falls := preload("res://tests/prove/lib/falls.gd")


## Nothing stops a body that has fallen.
class Sinks extends SkaterSim:
	func _tick_bail(_i: SimInput, dt: float) -> void:
		bail_t += dt
		vel.y -= G * dt
		pos += vel * dt
		if bail_t > DOWN_T:
			respawn()


## Stays where he fell, be it in the air.
class Hangs extends SkaterSim:
	func _tick_bail(_i: SimInput, dt: float) -> void:
		bail_t += dt
		vel.y -= G * dt
		if bail_t > DOWN_T:
			respawn()


## As it was until the 26th of November (R3): a ball straight over the wheels, be they on a wall.
class Old extends SkaterSim:
	func _bail(why: String, into := Vector3.ZERO) -> void:
		super._bail(why, into)
		set("bail_off", Vector3.UP * 0.3)

	func _tick_bail(_i: SimInput, dt: float) -> void:
		bail_t += dt
		vel.y -= G * dt
		var motion := vel * dt
		var f := wq.sweep(pos + Vector3.UP * 0.3, motion, 0.25)
		if f < 1.0:
			var n := wq.hit_n
			pos += motion * maxf(0.0, f - 0.01)
			var vn := vel.dot(n)
			if vn < 0.0:
				vel -= n * vn * 1.1
			if n.y > 0.5:
				_drag_down(dt)
		else:
			pos += motion
		if wq.ray(pos + Vector3.UP * 0.30, pos - Vector3.UP * 0.01) and wq.hit_n.y > 0.5:
			pos.y = wq.hit_pos.y
			vel.y = maxf(vel.y, 0.0)
			_drag_down(dt)
		respawn_ready = bail_t > 0.55
		if (respawn_ready and (_pressed & B_POP)) or bail_t > DOWN_T:
			respawn()


## A ball that starts a foot's length off what he was on, goes two centimetres at a time, and is out of whatever it touches before it goes on.
class Sound extends SkaterSim:
	var c := Vector3.ZERO
	var keep := 0.10

	func _bail(why: String, into := Vector3.ZERO) -> void:
		if state != S.BAIL:
			c = pos + up * 0.3
		super._bail(why, into)
		set("bail_off", c - pos)

	func _tick_bail(_i: SimInput, dt: float) -> void:
		bail_t += dt
		vel.y -= G * dt
		var steps_ := maxi(1, int(ceil(vel.length() * dt / 0.02)))
		for k in steps_:
			c += vel * (dt / steps_)
			for j in 5:
				if not wq.touch(c, keep):
					break
				var n := wq.hit_n
				c += n * (maxf(keep - (c - wq.hit_pos).length(), 0.0) + 0.0005)
				if vel.dot(n) < 0.0:
					vel = vel.slide(n)
				if n.y > 0.5:
					_drag_down(dt / steps_)
		pos = c - Vector3.UP * 0.3
		if wq.ray(c, pos) and wq.hit_n.y > 0.5:
			pos.y = wq.hit_pos.y
		set("bail_off", c - pos)
		respawn_ready = bail_t > 0.55
		if (respawn_ready and (_pressed & B_POP)) or bail_t > DOWN_T:
			respawn()


## The same, but no more than three centimetres off anything.
class Near extends Sound:
	func _init() -> void:
		keep = 0.03


## Gets up wherever he lies, be it in the air or against a wall.
class Rises extends Sound:
	func respawn() -> void:
		super.respawn()
		pos = c + Vector3(0.0, 0.3, 0.0)


func _world(s):
	for k in holder.get_children():
		k.free()
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## Its floor, fence, walls, vault, steps, shelf, and a ramp that gets vertical.
func _yard():
	var s = Yard.make()
	s.part("vert")
	s.quarter_x(-20, -8, 8, 2.2, 90.0)
	# (solid: a deck behind it, a wall at either end)
	s.part("behind the vert")
	s.box(Vector3(-17.8, 0, -8), Vector3(-17.2, 2.2, 8))
	s.box(Vector3(-20, 0, 8), Vector3(-17.2, 2.2, 8.3))
	s.box(Vector3(-20, 0, -8.3), Vector3(-17.2, 2.2, -8))
	return s


func _fall_about(w, sim: SkaterSim) -> Dictionary:
	var f := Falls.new()
	f.setup(w, sim)
	for p: Dictionary in w.patches():
		var name: String = w.objects[p.o].name
		if int(p.i) % (1 if name == "vert" else (9 if name in ["wall", "vault", "step", "shelf", "deck"] else 67)) == 0:
			f.do_patch(p)
	for e in w.edges.polys.size():
		f.do_edge(e)
	var r := f.result()
	var got := {}
	for k: String in r.faults:
		var q: Dictionary = r.faults[k]
		got[q.check] = int(got.get(q.check, 0)) + int(q.n)
	r.got = got
	return r


func test_falls_everywhere_in_a_yard() -> void:
	var w = await _world(_yard())
	var got := {}
	for who: Array in [["sound", Sound.new()], ["sinks", Sinks.new()], ["hangs", Hangs.new()], ["as it was", Old.new()], ["near", Near.new()], ["rises", Rises.new()]]:
		var r := _fall_about(w, who[1])
		got[who[0]] = r.got
		info[who[0]] = r.got
		if who[0] == "sound":
			info["falls"] = r.by
			info["ends"] = r.ends
			check(int(r.falls) > 300 and int(r.by.get("riding", 0)) > 30 and int(r.by.get("riding steep", 0)) > 20 and int(r.by.get("riding vert", 0)) > 5 and int(r.by.get("flung", 0)) > 60 and int(r.by.get("off an edge", 0)) > 20, "falls of every kind: %s" % [r.by])
			check(int(r.ends.get("ground", 0)) > 100 and int(r.ends.get("got up before", 0)) > 100, "half of them lie to the end: %s" % [r.ends])
			for k: String in r.faults:
				info["sound " + k] = "%d %s" % [r.faults[k].n, str(r.faults[k].examples[0].start).substr(0, 220)]
	check(got["sound"].is_empty(), "nothing is told of falls that are sound: %s" % [got["sound"]])
	var n := func(who: String, what: String) -> int: return int(got[who].get(what, 0))
	check(n.call("sinks", "below the world") > 100 and n.call("sinks", "lying: went through") > 100, "who goes through everything is seen: %s" % [got["sinks"]])
	check(n.call("hangs", "lying: held up") > 20 and n.call("hangs", "lying: on nothing after 2.5 s") > 10 and not got["hangs"].has("lying: went through"), "who hangs is seen: %s" % [got["hangs"]])
	var all := func(who: String, what: Array) -> int: return what.reduce(func(s, q): return s + int(got[who].get(q, 0)), 0)
	check(n.call("as it was", "lying: within 5 cm of something") > 12 and all.call("as it was", ["lying: inside something", "lying: went through", "lying: held up", "lying: on nothing after 2.5 s", "below the world"]) > 4, "what there was is seen: %s" % [got["as it was"]])
	check(n.call("near", "lying: within 5 cm of something") > 100, "who comes too near is seen: %s" % [got["near"]])
	check(all.call("rises", got["rises"].keys().filter(func(q): return String(q).begins_with("got up"))) > 100 and n.call("rises", "got up: no ground under him") > 20, "who gets up in the air is seen: %s" % [got["rises"]])


## The game's own falls in the same yard: nothing is told of them.
func test_the_games_own_falls_are_sound() -> void:
	var w = await _world(_yard())
	var r := _fall_about(w, SkaterSim.new())
	info["falls"] = r.by
	info["ends"] = r.ends
	info["got"] = r.got
	for k: String in r.faults:
		info[k] = "%d %s" % [r.faults[k].n, str(r.faults[k].examples[0].start).substr(0, 260)]
	check(r.got.is_empty(), "falls in the yard: %s" % [r.got])
	check(int(r.ends.get("nothing", 0)) == 0 and int(r.ends.get("did not fall", 0)) == 0, "they end on something: %s" % [r.ends])


## Flung at something a hand's breadth off: no start where his head (he is a metre and a half tall in the air) is in what hangs there (Gatehouse Wall and Hall East Gable, Nov 28: it hung from 1.2 m up,
## 1.3 cm in front of him, and he went through it with his head in the first tick. That is no fall, that is the place I put him in).
func test_nobody_is_flung_from_where_his_head_is_in_something() -> void:
	var s = Yard.make()
	s.part("beam")
	s.box(Vector3(-3, 1.2, -20.5), Vector3(3, 3.0, -20.0))
	var w = await _world(s)
	var f := Falls.new()
	f.setup(w, Sound.new())
	for q: Array in [["beam 1 cm in front of him, over him", Vector3(0, 0.02, -19.987), false], ["a metre away", Vector3(0, 0.02, -19.0), true], ["just under it", Vector3(0, 0.02, -20.2), false]]:
		check(f.room_to_fling(q[1], Vector3(0, 0, -1)) == bool(q[2]), "%s: room %s" % [q[0], f.room_to_fling(q[1], Vector3(0, 0, -1))])
	# (and from where it was there is nothing in front of him any more: the yard is as it is)
	var w2 = await _world(Yard.make())
	var f2 := Falls.new()
	f2.setup(w2, Sound.new())
	check(f2.room_to_fling(Vector3(0, 0.02, -19.987), Vector3(0, 0, -1)), "without the beam there is room")

## A fall that is kept can be had again, tick for tick.
func test_a_fall_can_be_had_again() -> void:
	var w = await _world(_yard())
	var f := Falls.new()
	f.setup(w, Sinks.new())
	for p: Dictionary in w.patches():
		if int(p.i) % 41 == 0:
			f.do_patch(p)
	var n := 0
	for k: String in f.faults:
		for e: Dictionary in f.faults[k].examples:
			f.again(bytes_to_var(var_to_bytes(e.start)))
			n += 1
			check(f.g.events.any(func(q): return q.check == e.check and q.tick == e.tick and q.at == e.at), "again: %s at tick %d" % [e.check, e.tick])
	check(n > 4, "falls had again: %d" % n)
