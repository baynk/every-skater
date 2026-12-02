extends TestCase
## LOCK at every wall (walls.gd), watched (guard.gd): walls are ridden and planted on, left by every way there is, and whoever turns into
## what stands opposite, goes into the wall he is on or is pushed out at the wrong side of something is seen; of sound ones nothing is told.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Walls := preload("res://tests/prove/lib/walls.gd")
const Yard := preload("res://tests/prove/lib/yard.gd")


## Takes any wall there is, whatever stands opposite.
class Careless extends SkaterSim:
	func _start_wall(n: Vector3, at: Vector3, plant := false, reach := 0.14) -> bool:
		var wn := n.normalized()
		if not wq.ray(at + wn * 0.2, at - wn * 0.4):
			return false
		wall_n = wn
		wall_t = 0.0
		wall_plant = 1.5 if plant else 0.0
		pos = wq.hit_pos + wn * 0.002
		vel -= wn * vel.dot(wn)
		state = S.WALL
		legs_t = -1.0
		grab_id = ""
		loading = false
		emit("wall", {"speed": vel.length(), "group": 0, "spin": 0.0, "plant": plant})
		return true

	func _tick_wall(inp: SimInput, dt: float) -> void:
		wall_t += dt
		up = _turn(up, wall_n, 1.0 - exp(-dt / 0.05))
		vel.y -= G * 0.82 * dt
		pos += vel * dt
		fwd = fwd.slide(up).normalized()
		if wall_t > 0.35:
			_leave_wall("end", 0.5, 0.2)


## Sinks into the wall it rides, four centimetres a tick.
class Sinks extends SkaterSim:
	func _tick_wall(inp: SimInput, dt: float) -> void:
		super._tick_wall(inp, dt)
		if state == S.WALL:
			pos -= wall_n * 0.04


## Rides walls with all the room there is asked for before and while.
class Careful extends SkaterSim:
	func _start_wall(n: Vector3, at: Vector3, plant := false, reach := 0.14) -> bool:
		var wn := n.normalized()
		for up_ in [0.0, 0.5]:
			var q := at + Vector3.UP * float(up_)
			if wq.ray(q + wn * 0.02, q + wn * 1.8) or wq.touch_capsule(q + wn * 0.3, q + wn * 1.5, 0.16):
				return false
		return super._start_wall(n, at, plant, reach)

	func _tick_wall(inp: SimInput, dt: float) -> void:
		if wq.ray(pos + wall_n * 0.02, pos + wall_n * 1.7) or wq.touch_capsule(pos + wall_n * 0.3, pos + wall_n * 1.5 + vel * 0.02, 0.16):
			_leave_wall("blocked", 0.3, 0.0)
			return
		super._tick_wall(inp, dt)


func _world(s: Synth):
	for k in holder.get_children():
		k.free()
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## The yard, and a slot of 0.8 m beside a wall 0.6 m thick that is the end of the place, as there was one (R3, 26th of November).
func _place() -> Synth:
	var s = Yard.make()
	s.part("barrier")
	s.box(Vector3(-23.2, 0, -14), Vector3(-22.4, 1.0, -8))
	s.part("far wall")
	s.box(Vector3(-24.0, 0, -15), Vector3(-23.99, 5, -7))
	return s


func _about(w, sim: SkaterSim, only: Array = []) -> Dictionary:
	var f := Walls.new()
	f.setup(w, sim)
	for p: Dictionary in w.patches():
		if only.is_empty() or only.has(w.objects[p.o].name):
			f.do_patch(p)
	var r := f.result()
	var got := {}
	for k: String in r.faults:
		var q: Dictionary = r.faults[k]
		got[q.check] = int(got.get(q.check, 0)) + int(q.n)
	r.got = got
	return r


func test_walls_are_ridden_and_planted_on_and_left_in_every_way() -> void:
	var w = await _world(_place())
	var r := _about(w, SkaterSim.new(), ["wall", "fence", "vault"])
	info["runs"] = r.by
	info["walls"] = r.walls
	info["ends"] = r.ends
	info["skips"] = r.skips
	info["got"] = r.got
	check(int(r.by.get("along", 0)) > 60 and int(r.by.get("at", 0)) > 60 and int(r.by.get("from the ground", 0)) > 30, "flights along walls and at them, and rides beside them: %s" % [r.by])
	check(int(r.walls.get("ride", 0)) > 0.4 * int(r.by.get("along", 1)) and int(r.walls.get("plant", 0)) > 0.3 * int(r.by.get("at", 1)), "most of them get on it: %s of %s" % [r.walls, r.by])
	for how: String in ["end", "pop", "plant"]:
		check(int(r.ends.get(how, 0)) > 5, "walls left by %s: %s" % [how, r.ends])


## What is planted is seen, each by its own word; of a careful one nothing is told.
func test_what_goes_wrong_at_walls_is_seen() -> void:
	var w = await _world(_place())
	var got := {}
	for who: Array in [["careless", Careless.new(), ["barrier", "fence", "far wall"]], ["sinks", Sinks.new(), ["wall", "fence"]], ["careful", Careful.new(), []]]:
		var r := _about(w, who[1], who[2])
		got[who[0]] = r.got
		info[who[0]] = r.got
		info[who[0] + " walls"] = r.walls
		if who[0] == "careful":
			info["slots"] = r.slots
			check(int(r.slots) > 0, "there is a slot in the place, and it is tried: %s" % [r.by])
			for k: String in r.faults:
				info["careful " + k] = "%d %s" % [r.faults[k].n, str(r.faults[k].examples[0]).substr(0, 500)]
	var n := func(who: String, what: String) -> int: return int(got[who].get(what, 0))
	check(n.call("careless", "across something") > 2, "a body across what stands opposite is seen: %s" % [got["careless"]])
	check(n.call("sinks", "went through: board") > 10, "who sinks into the wall he rides is seen: %s" % [got["sinks"]])
	check(got["careful"].is_empty(), "nothing is told of one that asks for room: %s" % [got["careful"]])


## A run that is kept can be had again, tick for tick.
func test_a_run_at_a_wall_can_be_had_again() -> void:
	var w = await _world(_place())
	var f := Walls.new()
	f.setup(w, Sinks.new())
	for p: Dictionary in w.patches():
		if w.objects[p.o].name == "wall":
			f.do_patch(p)
	var n := 0
	for k: String in f.faults:
		for e: Dictionary in f.faults[k].examples:
			f.again(bytes_to_var(var_to_bytes(e.start)))
			n += 1
			check(f.g.events.any(func(q): return q.check == e.check and q.tick == e.tick and q.at == e.at), "again: %s at tick %d" % [e.check, e.tick])
	info["again"] = n
	check(n > 4, "runs had again: %d" % n)


## The game's own, in the same place: what is told of it (nothing once the body asks for room on a wall).
func test_the_games_own_walls_are_sound() -> void:
	var w = await _world(_place())
	var r := _about(w, SkaterSim.new())
	info["runs"] = r.by
	info["walls"] = r.walls
	info["got"] = r.got
	for k: String in r.faults:
		info[k] = "%d %s" % [r.faults[k].n, str(r.faults[k].examples[0].start).substr(0, 400)]
	check(r.got.is_empty(), "walls in the yard: %s" % [r.got])
