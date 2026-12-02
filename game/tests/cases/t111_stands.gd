extends TestCase
## Ryan, Nov 28: "shouldn't he have the ability to just stop and stand there? For some reason, whenever I stop him, he just auto-skates
## again, pushing forward."
## Braked to a standstill he stands for as long as nobody pushes: no push of his own, no creeping. W or Shift starts him as it always has;
## A and D turn him on the spot; he pops there and stands again. While he rolls he keeps his speed by himself as before, unless the option
## says that he pushes only when he is told to (own_push).
## Written before the code.

const F := Vector3(0, 0, -1)
const FPS := [30, 60, 120]
const NOSE := 0.40


## Rolls at v, S from 0.2 s on until he stands, then nothing. Returns when he stood (s after S), where, and what has happened.
func _brakes(sim: SkaterSim, at: Vector3, dir: Vector3, v: float, fps: int, keys := ["y", -1.0]) -> Dictionary:
	sim.reset(at, dir, v)
	sim.push_rest = 9.0              # (no push of his own between the start and S)
	var r := {"t": -1.0, "ev": [], "p0": Vector3.ZERO}
	run(sim, 0.2, [], fps)
	sim.push_rest = 0.0
	r.p0 = sim.pos
	sim.events.clear()
	run(sim, v / 5.0 + 1.0, [[0.0, keys[0], keys[1]]], fps, func(s):
		for e in s.events: r.ev.append(e)
		s.events.clear()
		if s.get("stands") and r.t < 0.0: r.t = s.time - 0.2)
	return r


## What happens in `secs` of `script`: the events, how far he gets from where he was, how fast he is, whether he stands all the time.
func _then(sim: SkaterSim, secs: float, script: Array, fps: int, each: Callable = Callable()) -> Dictionary:
	var r := {"ev": {}, "far": 0.0, "fast": 0.0, "all": true, "first": {}, "t0": sim.time}
	var p := sim.pos
	sim.events.clear()
	run(sim, secs, script, fps, func(s):
		for e in s.events:
			r.ev[e.e] = int(r.ev.get(e.e, 0)) + 1
			if not r.first.has(e.e): r.first[e.e] = s.time - r.t0
		s.events.clear()
		r.far = maxf(r.far, s.pos.distance_to(p))
		r.fast = maxf(r.fast, s.vel.length())
		r.all = r.all and bool(s.get("stands"))
		if each.is_valid(): each.call(s))
	return r


func test_braked_to_a_standstill_he_stands() -> void:
	var rows := {}
	for surf: String in ["brick", "concrete", "wood"]:
		var k := TestKit.new(holder)
		k.plane(surf, -30, -30, 30, 30)
		var sim := await make_sim(k)
		for fps: int in FPS:
			for v: float in [3.0, 6.0, 8.4]:
				var r := _brakes(sim, Vector3(0, 0, 10), F, v, fps)
				var w := "%s, %.1f m/s, %d a second" % [surf, v, fps]
				rows[w] = [snappedf(r.t, 0.01), snappedf(sim.pos.distance_to(r.p0), 0.01)]
				check(r.t > 0.0 and r.t < v / 6.0 + 0.45, "%s: stands after %.2f s" % [w, r.t])
				var s := _then(sim, 10.0, [], fps)
				check(s.all and s.far < 0.01 and s.fast == 0.0 and not s.ev.has("push"), "%s: let go: stands all the time %s, moved %.3f m, %.2f m/s, %s" % [w, s.all, s.far, s.fast, s.ev])
				# S held at a standstill: nothing
				s = _then(sim, 4.0, [[0.0, "y", -1.0]], fps)
				check(s.all and s.far < 0.01 and s.fast == 0.0, "%s: S held on: %s, moved %.3f m" % [w, s.all, s.far])
		for c in holder.get_children(): c.free()
	info["rows"] = rows


## Only braking stops him: left alone he keeps his speed by himself, from a start at rest too, and one who is slow stands nowhere.
func test_left_alone_he_skates_as_before() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	var sim := await make_sim(k)
	for v: float in [0.0, 0.2, 1.0, 5.0]:
		sim.reset(Vector3(0, 0, 60), F, v)
		var stood := [0]
		var s := _then(sim, 8.0, [], 60, func(q): stood[0] += int(bool(q.get("stands"))))
		check(stood[0] == 0 and s.ev.has("push") and sim.vel.length() > 3.0, "from %.1f m/s, no key: stood %d ticks, %s, %.1f m/s" % [v, stood[0], s.ev, sim.vel.length()])
	# a touch of the brakes is none
	sim.reset(Vector3(0, 0, 60), F, 6.0)
	sim.push_rest = 2.0
	var t := _then(sim, 6.0, [[0.2, "y", -1.0], [0.7, "y", 0.0]], 60)
	check(not t.ev.has("stand") and t.ev.has("push"), "S for half a second at 6 m/s: %s" % t.ev)


## W or Shift: he starts as one who is standing there at the beginning of a run does, as soon after the key and as fast.
func test_he_pushes_off_when_told() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	var sim := await make_sim(k)
	var rows := {}
	for fps: int in FPS:
		for key: Array in [["y", 1.0], ["push", true]]:
			sim.reset(Vector3(0, 0, 20), F, 0.0)
			run(sim, 0.0, [], fps)
			var was := _then(sim, 1.2, [[0.0, key[0], key[1]]], fps)
			var v0 := sim.vel.length()
			for wait: float in [0.0, 0.5, 3.0]:
				_brakes(sim, Vector3(0, 0, 20), F, 4.0, fps)
				check(bool(sim.get("stands")), "he stands")
				_then(sim, wait, [], fps)
				var s := _then(sim, 1.2, [[0.0, "y", 0.0], [0.0, key[0], key[1]]], fps)
				var w := "%s after %.1f s, %d a second" % [key[0], wait, fps]
				rows[w] = [snappedf(float(s.first.get("push", -1.0)), 0.001), snappedf(float(was.first.get("push", -1.0)), 0.001), snappedf(sim.vel.length(), 0.01), snappedf(v0, 0.01)]
				# (S let go and W pressed in one: the brakes are off an eighth of a second later, as now)
				check(s.ev.has("push") and float(s.first.push) <= float(was.first.push) + (0.001 if wait > 0.4 else 0.15), "%s: pushes %s s after the key; at the start of a run %s" % [w, s.first.get("push"), was.first.get("push")])
				check(sim.vel.length() > v0 - (0.05 if wait > 0.4 else 0.6), "%s: %.2f m/s 1.2 s later; at the start of a run %.2f" % [w, sim.vel.length(), v0])
				check(not bool(sim.get("stands")) and sim.vel.dot(F) > 0.5, "%s: and is under way" % w)
	info["push after, as at the start, speed after 1.2 s, as at the start"] = rows


## Where he stands A and D turn him, 120 to 150 degrees a second, about where he is.
func test_he_turns_on_the_spot() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	var sim := await make_sim(k)
	for fps: int in FPS:
		for x: float in [1.0, -1.0]:
			_brakes(sim, Vector3(0, 0, 10), F, 5.0, fps)
			_then(sim, 0.4, [], fps)
			var f0 := sim.fwd
			var deg := [0.0, 0.0]
			var last := [f0]
			var s := _then(sim, 2.0, [[0.0, "x", x]], fps, func(q):
				var d := rad_to_deg((last[0] as Vector3).signed_angle_to(q.fwd, Vector3.UP))
				deg[0] += d
				deg[1] = maxf(deg[1], absf(d) * 120.0)
				last[0] = q.fwd)
			check(s.all and s.far < 0.01 and s.fast == 0.0, "x %.0f: stands on: %s, moved %.3f" % [x, s.all, s.far])
			check(signf(deg[0]) == -x and absf(deg[0]) > 225.0 and deg[1] >= 120.0 and deg[1] <= 150.5, "x %.0f, %d a second: %.0f degrees in 2 s, %.0f a second at most" % [x, fps, deg[0], deg[1]])
			s = _then(sim, 1.0, [], fps, func(q): last[0] = q.fwd)
			check(s.all and s.far < 0.01, "and stands on")
			var d := sim.fwd
			_then(sim, 1.0, [[0.0, "y", 1.0]], fps)
			check(sim.vel.dot(d) > 0.5, "x %.0f: W goes the way he looks: %.2f" % [x, sim.vel.dot(d)])


## Before a wall: he turns round and is off, and nothing of him or of his board goes into it on the way.
func test_before_a_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	k.box("concrete", Vector3(-10, 0, -12), Vector3(10, 3, -10), false)
	k.box("granite", Vector3(-10, 0, 10), Vector3(10, 0.25, 12), false)
	var sim := await make_sim(k)
	var rows := []
	# (before a low ledge too: only the board is as low as it is)
	for fps: int in FPS:
		for off: float in [0.30, 0.45]:
			for at: float in [0.0, 90.0]:
				for x: float in [1.0, -1.0]:
					var dir := (-F).rotated(Vector3.UP, deg_to_rad(at))
					sim.reset(Vector3(0, 0, 10.0 - off), dir, 0.2)
					_then(sim, 0.5, [[0.0, "y", -1.0]], fps)
					var least := [9.0]
					var s := _then(sim, 1.5, [[0.0, "x", x]], fps, func(q):
						for c: Vector3 in [q.pos + q.fwd * NOSE, q.pos - q.fwd * NOSE]:
							least[0] = minf(least[0], 10.0 - c.z))
					check(s.all and least[0] > -0.002, "%.2f m off a ledge, %.0f degrees from straight at it, x %.0f, %d a second: stands %s, %.3f m into it" % [off, at, x, fps, s.all, -least[0]])
	for fps: int in FPS:
		for off: float in [0.30, 0.45, 0.60, 0.90]:
			for at: float in [0.0, 60.0, 90.0, 180.0]:
				for x: float in [1.0, -1.0]:
					var dir := F.rotated(Vector3.UP, deg_to_rad(at))
					sim.reset(Vector3(0, 0, -10.0 + off), dir, 0.2)
					_then(sim, 0.5, [[0.0, "y", -1.0]], fps)
					var w := "%.2f m off it, %.0f degrees from straight at it, x %.0f, %d a second" % [off, at, x, fps]
					var p := sim.pos
					if not bool(sim.get("stands")):
						check(false, "%s: does not stand (%.2f m/s)" % [w, sim.vel.length()])
						continue
					var least := [9.0, 0.0]
					var s := _then(sim, 180.0 / 120.0, [[0.0, "x", x]], fps, func(q):
						# the ends of the board, the body and the head
						for c: Array in [[q.pos + q.fwd * NOSE + Vector3.UP * 0.1, 0.0], [q.pos - q.fwd * NOSE + Vector3.UP * 0.1, 0.0], [q.pos + Vector3.UP * 0.72, 0.15], [q.pos + Vector3.UP * 1.4, 0.12]]:
							least[0] = minf(least[0], float((c[0] as Vector3).z + 10.0 - float(c[1])))
						least[1] = maxf(least[1], q.pos.distance_to(p)))
					check(s.all, "%s: stands all the time: %s" % [w, s.ev])
					check(least[0] > -0.002, "%s: %.3f m into the wall" % [w, -least[0]])
					check(least[1] < 0.45, "%s: moved %.2f m in turning" % [w, least[1]])
					rows.append(snappedf(least[1], 0.01))
					var turned := rad_to_deg(dir.angle_to(sim.fwd))
					check(turned > 100.0 or absf(at) == 90.0 and turned > 60.0, "%s: turned %.0f degrees" % [w, turned])
					# let go he stands where he is
					s = _then(sim, 3.0, [], fps)
					check(s.all and s.far < 0.01, "%s: and stands on: %s, moved %.3f" % [w, s.all, s.far])
					if at == 0.0:
						check(turned > 150.0, "%s: turned %.0f degrees in a second and a half" % [w, turned])
						var z := sim.pos.z
						_then(sim, 2.0, [[0.0, "y", 1.0]], fps)
						check(sim.pos.z > z + 0.8 and sim.state == SkaterSim.S.RIDE, "%s: W takes him away from it: %.2f m" % [w, sim.pos.z - z])
	info["moved (m), most"] = rows.max() if not rows.is_empty() else -1.0


## Where there is no room to turn (a passage no wider than the board is long, a corner) he is not shaken or pushed through, and gets out.
func test_where_it_is_narrow() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	for x0: float in [-20.0, 0.0]:
		k.box("concrete", Vector3(x0 - 2.0, 0, -10), Vector3(x0, 3, 0), false)
		k.box("concrete", Vector3(x0 + 0.7, 0, -10), Vector3(x0 + 2.7, 3, 0), false)
	k.box("concrete", Vector3(0, 0, -12), Vector3(0.7, 3, -5), false)
	var sim := await make_sim(k)
	for fps: int in FPS:
		for at: Array in [[Vector3(-19.65, 0, -5), "a passage"], [Vector3(0.35, 0, -4.5), "its end"]]:
			for x: float in [1.0, -1.0]:
				sim.reset(at[0], F, 0.2)
				_then(sim, 0.5, [[0.0, "y", -1.0]], fps)
				check(bool(sim.get("stands")), "%s: stands" % at[1])
				_then(sim, 3.0, [[0.0, "x", x]], fps)
				_then(sim, 0.3, [], fps)          # (the stick's way back)
				var s := _then(sim, 10.0, [], fps)
				check(s.all and s.far < 0.01, "%s, x %.0f, %d a second: let go he stands still: %s, %.3f m" % [at[1], x, fps, s.all, s.far])
				check(sim.pos.x > float(at[0].x) - 0.35 and sim.pos.x < float(at[0].x) + 0.35 and sim.pos.z > -5.0 - (4.0 if at[1] == "a passage" else 0.0), "%s: on this side of every wall: %s" % [at[1], sim.pos])
				_then(sim, 4.0, [[0.0, "y", 1.0]], fps)
				check(sim.state == SkaterSim.S.RIDE and sim.pos.distance_to(at[0]) > 1.0, "%s, x %.0f, %d a second: W takes him out: %s" % [at[1], x, fps, sim.pos])


## Ridden at a wall and braked, he stands before it, and the wall does not turn him round by itself.
func test_braked_before_a_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	k.box("concrete", Vector3(-10, 0, -12), Vector3(10, 3, -10), false)
	var sim := await make_sim(k)
	for fps: int in FPS:
		for d: float in [1.75, 1.9, 2.2, 2.6]:
			sim.reset(Vector3(0, 0, -10.0 + d + 0.35), F, 4.0)
			var s := _then(sim, 2.0, [[0.0, "y", -1.0]], fps)
			s = _then(sim, 6.0, [], fps)
			check(s.all and s.far < 0.01 and not s.ev.has("push"), "S %.2f m before it, %d a second: stands %s, moved %.3f m, %s, %.2f m off it" % [d, fps, s.all, s.far, s.ev, sim.pos.z + 10.0])


## On what the wheels would not roll down by themselves he stands too; what rolls them rolls him.
func test_slopes() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.bank("concrete", Vector3(0, 0, 0), F, 14.0, 0.6, 2.0, 0.0)
	k.bank("concrete", Vector3(40, 0, 0), F, 14.0, 3.0, 10.0, 0.0)
	var sim := await make_sim(k)
	for fps: int in FPS:
		for deg: float in [0.0, 90.0, 180.0, -50.0]:
			var d := F.rotated(Vector3.UP, deg_to_rad(deg))
			var r := _brakes(sim, Vector3(0, 0.3, -8.6), d, 2.0, fps)
			check(r.t > 0.0, "2 degrees, %.0f from up it: stands" % deg)
			var s := _then(sim, 10.0, [], fps)
			check(s.all and s.far < 0.01, "2 degrees, %.0f from up it, %d a second: %s, moved %.3f m" % [deg, fps, s.all, s.far])
			s = _then(sim, 1.0, [[0.0, "y", 1.0]], fps)
			check(s.ev.has("push") and sim.vel.length() > 0.5, "2 degrees, %.0f: W: %s, %.2f m/s" % [deg, s.ev, sim.vel.length()])
			_brakes(sim, Vector3(40, 1.5, -8.6), d, 2.0, fps)
			s = _then(sim, 2.0, [], fps)
			check(sim.vel.length() > 1.5 and not bool(sim.get("stands")), "10 degrees, %.0f from up it, %d a second: rolls: %.2f m/s, stands %s" % [deg, fps, sim.vel.length(), sim.get("stands")])


## An ollie on the spot is what it was, and after it he stands again. Off it with W held he is away; off something with speed he rolls.
func test_pops_on_the_spot() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	var sim := await make_sim(k)
	for fps: int in FPS:
		sim.reset(Vector3(0, 0, 10), F, 0.0)
		sim.push_rest = 9.0
		var top := [0.0, 0.0]
		_then(sim, 1.6, [[0.1, "pop", true], [0.5, "pop", false]], fps, func(q): top[0] = maxf(top[0], q.pos.y))
		for more: Array in [[], [[0.55, "flip", true], [0.62, "flip", false]], [[0.55, "right", true], [0.8, "right", false]]]:
			_brakes(sim, Vector3(0, 0, 10), F, 4.0, fps)
			_then(sim, 1.0, [], fps)
			top[1] = 0.0
			var p := sim.pos
			var s := _then(sim, 1.9, [[0.1, "pop", true], [0.5, "pop", false]] + more, fps, func(q): top[1] = maxf(top[1], q.pos.y - p.y))
			check(s.ev.has("pop") and s.ev.has("land") and not s.ev.has("push"), "pop on the spot %s: %s" % [more, s.ev])
			if more.is_empty():
				near(top[1], top[0], 0.02, "as high as from a start at rest")
			check(bool(sim.get("stands")) and sim.vel.length() == 0.0, "%s: stands again: %s, %.2f m/s" % [more, sim.get("stands"), sim.vel.length()])
			check(sim.pos.distance_to(p) < 0.30, "%s: came down %.2f m off" % [more, sim.pos.distance_to(p)])
			s = _then(sim, 6.0, [], fps)
			check(s.all and s.far < 0.01 and not s.ev.has("push"), "%s: and stays: %s, %.3f m, %s" % [more, s.all, s.far, s.ev])
		# W held as he comes down: he is off
		_brakes(sim, Vector3(0, 0, 10), F, 4.0, fps)
		var t := _then(sim, 3.0, [[0.1, "pop", true], [0.5, "pop", false], [0.8, "y", 1.0]], fps)
		check(t.ev.has("push") and sim.vel.length() > 1.5, "W held as he comes down: %s, %.2f m/s" % [t.ev, sim.vel.length()])
		# a landing with speed is no standstill
		sim.reset(Vector3(0, 0, 10), F, 3.0)
		t = _then(sim, 4.0, [[0.1, "pop", true], [0.5, "pop", false]], fps)
		check(not t.ev.has("stand") and sim.vel.length() > 2.0, "rolling ollie: %s" % t.ev)


## A fall, a respawn and leaving the ground end it.
func test_what_else_ends_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	var sim := await make_sim(k)
	_brakes(sim, Vector3(0, 0, 10), F, 4.0, 60)
	check(bool(sim.get("stands")), "he stands")
	sim.reset(Vector3(0, 0, 10), F, 0.0)
	check(not bool(sim.get("stands")), "put somewhere else he does not")
	var s := _then(sim, 3.0, [], 60)
	check(s.ev.has("push"), "and pushes as at the start of a run: %s" % s.ev)
	_brakes(sim, Vector3(0, 0, 10), F, 4.0, 60)
	sim._bail("Thrown", F)
	run(sim, 1.0 / 60.0, [], 60)
	check(not bool(sim.get("stands")), "fallen he does not stand")


## Kept and taken up again in the middle of it he stands as he stood.
func test_a_snapshot_keeps_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -30, -30, 30, 30)
	var sim := await make_sim(k)
	_brakes(sim, Vector3(0, 0, 10), F, 4.0, 60)
	_then(sim, 1.0, [], 60)
	var kept := sim.save()
	var p := sim.pos
	_then(sim, 2.0, [[0.0, "y", 1.0]], 60)
	var v := sim.vel
	sim.restore(kept)
	check(bool(sim.get("stands")) and sim.pos == p, "stands again")
	var s := _then(sim, 2.0, [], 60)
	check(s.all and s.far < 0.001, "and on")
	sim.restore(kept)
	_then(sim, 2.0, [[0.0, "y", 1.0]], 60)
	check(sim.vel == v, "and the same run from there: %s, %s" % [sim.vel, v])


## The option "When I push": no push but when W or Shift is held: not at the start, not while he rolls out, not after a landing.
func test_he_pushes_only_when_told_if_that_is_set() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -150, -150, 150, 150)
	var sim := await make_sim(k)
	check(sim.get("own_push") == true, "by himself is how he is")
	sim.set("own_push", false)
	for fps: int in FPS:
		sim.reset(Vector3(0, 0, 140), F, 0.0)
		check(sim.get("own_push") == false, "a new start does not change it")
		var s := _then(sim, 5.0, [], fps)
		check(not s.ev.has("push") and s.far < 0.01 and bool(sim.get("stands")), "at the start: %s, %.3f m" % [s.ev, s.far])
		s = _then(sim, 3.0, [[0.0, "y", 1.0]], fps)
		check(s.ev.has("push") and sim.vel.length() > 2.0, "W: %s, %.1f m/s" % [s.ev, sim.vel.length()])
		s = _then(sim, 60.0, [], fps)
		check(not s.ev.has("push") and bool(sim.get("stands")) and sim.vel.length() == 0.0, "rolled out he stands: %s, %.2f m/s" % [s.ev, sim.vel.length()])
		s = _then(sim, 3.0, [[0.0, "push", true]], fps)
		check(s.ev.has("push") and sim.vel.length() > 2.0, "Shift: %s" % s.ev)
		s = _then(sim, 4.0, [[0.1, "pop", true], [0.5, "pop", false]], fps)
		check(s.ev.has("land") and not s.ev.has("push"), "after a landing: %s" % s.ev)
	sim.set("own_push", true)
	var s := _then(sim, 8.0, [], 60)
	check(s.ev.has("push"), "set back he pushes by himself: %s" % s.ev)


## A session keeps what the option was with the tape: played again it is the same run, whatever the option is by then; and a tape from
## before says that he pushes by himself.
func test_a_tape_plays_the_same() -> void:
	var s := Session.new()
	var i := SimInput.new()
	i.y = 1.0
	i.push = true
	var t := PackedByteArray()
	Session.pack(i, t)
	check(t[2] < 128 and not Session.coasts(t, 0), "a tape from before: by himself")
	Session.pack(i, t, true)
	check(Session.coasts(t, 3), "the option is in the tape")
	var j := SimInput.new()
	Session.unpack(t, 3, j)
	check(j.push and j.bits() == i.bits() and j.y == i.y, "and the keys are what they were")
	check(s.get("own_push") == true, "by himself is how it is")
	s.free()


## The session hands it on every tick, as it is in that tick or as it was when the tape was kept.
func test_the_session_hands_it_on() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	var at := {"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 3.0}
	var ends := []
	var kept := PackedByteArray()
	for what: String in ["when he is told", "that tape", "by himself"]:
		s.begin(at, 60.0)
		s.listening = true
		s.own_push = what != "when he is told"
		if what == "that tape":
			s.play(kept, [])
		var v := 0.0
		for i in 420:
			s.step(1.0 / 120.0, false)
			if what == "when he is told" and i == 240:
				s.own_push = true        # (changed in the middle of a run)
			if i == 239:
				v = s.sim.vel.length()
		if what == "when he is told":
			kept = s.tape.duplicate()
		ends.append([s.sim.pos, s.sim.vel, v])
	check(float(ends[0][2]) < 2.9, "told to, he rolls for two seconds: %.2f m/s" % float(ends[0][2]))
	check((ends[0][1] as Vector3).length() > float(ends[0][2]) + 0.5, "and pushes by himself from where it was changed back: %.2f m/s" % (ends[0][1] as Vector3).length())
	check(ends[0] == ends[1], "the tape is the same run: %s" % [ends])
	check(float(ends[2][2]) > 3.5, "by himself he has pushed in those two seconds: %.2f m/s" % float(ends[2][2]))
	check(Session.coasts(kept, 0) and not Session.coasts(kept, 3 * 300) and s.own_push, "kept tick by tick")
	holder.remove_child(s)
	s.free()


## A whole run with stops in it, played again from its keys.
func test_a_run_with_stops_plays_the_same() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("concrete", Vector3(-10, 0, -12), Vector3(10, 3, -10), false)
	var sim := await make_sim(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var script := []
	var t := 0.3
	while t < 40.0:
		var key: String = ["y", "y", "y", "x", "x", "pop", "left", "push"][rng.randi() % 8]
		var v: Variant = [-1.0, -1.0, 0.0, 1.0][rng.randi() % 4] if key in ["x", "y"] else rng.randf() < 0.5
		script.append([t, key, v])
		t += rng.randf_range(0.1, 0.9)
	var ends := []
	var stood := [0]
	for again in 2:
		sim.reset(Vector3(0, 0, 20), F, 4.0)
		_then(sim, 40.0, script.duplicate(true), 60, func(q): stood[0] += int(bool(q.get("stands"))))
		ends.append([sim.pos, sim.vel, sim.fwd, sim.state])
	check(ends[0] == ends[1], "%s" % [ends])
	check(stood[0] > 240, "he stood %d ticks in it" % stood[0])
	info["stood (ticks in both)"] = stood[0]


## How much room there is where he stands, between what stands there at his left and his right, at the height of the wheels and of the board's ends: the narrowest way across (9: there is nothing).
func _room(sim: SkaterSim) -> float:
	var best := 9.0
	for h: float in [0.05, 0.30]:
		var p := sim.pos + Vector3.UP * h
		for k in 36:
			var d := Vector3.RIGHT.rotated(Vector3.UP, PI * k / 36.0)
			if not sim.wq.ray(p, p + d * 2.0):
				continue
			var a := p.distance_to(sim.wq.hit_pos)
			if sim.wq.ray(p, p - d * 2.0):
				best = minf(best, a + p.distance_to(sim.wq.hit_pos))
	return best


## In the place itself: ridden about from every start (the stick this way and that, pops, dice), then S: wherever he has come to a stop on what
## is no steeper than wheels stand on, he stands, stays there for five seconds to the millimetre, turns round, and W starts him.
func test_in_the_level() -> void:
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
	var rng := RandomNumberGenerator.new()
	var n := {"stands": 0, "on a slope": 0, "fell or in the air": 0, "pushed": 0, "goes": 0, "turn stops": 0, "no room to turn": 0}
	var odd := []
	for k in lv.meta.spawns.size() * 8:
		rng.seed = 900 + k
		var sp: Dictionary = lv.meta.spawns[k % lv.meta.spawns.size()]
		sim.reset(Vector3(sp.pos[0], sp.pos[1], sp.pos[2]), Vector3(sp.dir[0], sp.dir[1], sp.dir[2]), 4.0, 5 + k)
		var script := []
		var t := 0.0
		while t < 6.0:
			script.append([t, "x", [-1.0, 0.0, 0.0, 1.0][rng.randi() % 4]])
			if rng.randf() < 0.25:
				script.append([t + 0.1, "pop", true])
				script.append([t + 0.4, "pop", false])
			t += rng.randf_range(0.3, 1.0)
		script.append([6.2, "x", 0.0])
		script.append([6.2, "pop", false])
		run(sim, rng.randf_range(1.0, 6.2), script, 60)
		run(sim, 4.0, [[0.0, "y", -1.0]], 60)
		var w := "%s, dice %d, at (%.1f %.1f %.1f)" % [sp.get("name", k), k, sim.pos.x, sim.pos.y, sim.pos.z]
		if sim.state != SkaterSim.S.RIDE or sim.stumble_t > 0.0:
			n["fell or in the air"] += 1
			continue
		if not sim.stands:
			n["on a slope"] += 1
			if sim.up.y > 0.998 and sim.vel.length() < 0.3:
				odd.append("%s: does not stand: %.2f m/s, up.y %.4f" % [w, sim.vel.length(), sim.up.y])
			continue
		n["stands"] += 1
		var s := _then(sim, 5.0, [], 60)
		if not s.all or s.far > 0.001 or s.ev.has("push"):
			odd.append("%s: stands %s, moved %.4f m, %s" % [w, s.all, s.far, s.ev])
			continue
		var p := sim.pos
		var f0 := sim.fwd
		s = _then(sim, 1.3, [[0.0, "x", 1.0]], 60)
		if s.ev.has("stand_end"):
			n["pushed"] += 1         # (turned a truck out over an edge)
			continue
		if s.far > 0.45:
			odd.append("%s: is %.2f m from where he was when he has turned" % [w, s.far])
		# (the turn stops where there is less room than his board is long: between the two walls of the fish ladder's head, 0.51 m apart at the wheels and 0.78 m at 0.3 m; he goes on with W, which is asked below. That is measured, place
		# by place, and nowhere else may it stop)
		if rad_to_deg(f0.angle_to(sim.fwd)) < 100.0:
			var room := _room(sim)
			n["no room to turn"] += int(room < 2.0 * SkaterSim.STAND_NOSE)
			n["turn stops"] += int(room >= 2.0 * SkaterSim.STAND_NOSE)
			info["where there is no room (%s)" % w] = "%.2f m" % room
		s = _then(sim, 2.0, [[0.0, "y", 1.0]], 60)
		n.goes += int(s.far > 0.6)
		if s.far <= 0.6:
			odd.append("%s: W: %.2f m in 2 s, %s" % [w, s.far, s.ev])
	info["of them"] = n
	check(n.stands >= 60 and n["turn stops"] <= 0 and n.pushed <= 1, "%s" % n)
	check(odd.is_empty(), "%d odd: %s" % [odd.size(), "; ".join(odd.slice(0, 12))])
