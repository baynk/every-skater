extends TestCase
## What was skated is seen again: exactly as it was drawn, from the first trick on, at any speed and in any order, falls too; and
## the run goes on afterwards as if nobody had looked. Nobody films from behind a tree.
## Written before the film. (Run it with --fixed-fps 59 too: at 60 the pictures and the ticks are always in step, as on no real screen.)

const F := Vector3(0, 0, -1)
var n := 0
var late := 0                    # ticks before the bot does anything


## Stands where the art would, and counts what is stirred up.
class Stirred:
	extends RefCounted
	var dust := 0.0               # seconds of grinding and sliding that threw some
	var splashes := 0

	func grinding(_p: Vector3, _v: Vector3, dt: float, _s := "", _at: Variant = null) -> void:
		dust += dt

	func scraped(_p: Vector3, _v: Vector3, dt: float, _h := 0.6, _s := "") -> void:
		dust += dt

	func landed(_p: Vector3, _n: Vector3, _v: Vector3, _hard: float, _s := "", _f := Vector3.ZERO) -> void:
		pass

	func fell(_p: Vector3, _h: float, _s := "") -> void:
		pass

	func splash(_p: Vector3, _v: Vector3, _h: float) -> void:
		splashes += 1


class ArtStub:
	extends Node3D
	var fx := Stirred.new()
	var moved := 0                # pictures in which the leaves were told of somebody moving

	func rider(_p: Vector3, v: Vector3) -> void:
		moved += int(absf(v.x) + absf(v.z) >= 0.3)

	func shape(_t: Array, _b: PackedVector4Array, _d: Array) -> void:
		pass


func finish() -> void:
	Engine.physics_ticks_per_second = 120
	super.finish()


var who: Session
var twice := false                 # the bot presses Space twice when he is down


func _session(at := {"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, secs := 120.0) -> Session:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	n = 0
	who = s
	twice = false
	s.ext = _bot
	s.begin(at, secs)
	return s


## Pops, flips and locks, a little different each time.
func _bot(inp: SimInput, _dt: float) -> void:
	n += 1
	var t := (n - late) / 120.0
	var k := fmod(t, 3.1)
	inp.clear()
	if t < 0.0:
		return
	inp.pop = k > 0.4 and k < 0.8
	inp.flip = k > 0.86 and k < 1.0 and int(t / 3.1) % 2 == 0
	inp.lock = k > 1.0 and k < 1.9
	inp.x = 0.55 * sin(t * 0.8)
	inp.right = int(t / 3.1) % 3 == 1 and k > 0.9 and k < 1.1
	if twice and who.sim.state == SkaterSim.S.BAIL:
		# (Space twice and he is back on his board)
		inp.clear()
		inp.pop = int(who.sim.bail_t * 4.0) % 2 == 1


func _chest(s: Session) -> Vector3:
	return s.anim.global_transform * s.anim.skel.get_bone_global_pose(s.anim.rig.idx[RiderRig.CHEST]).origin


func _hand(s: Session) -> Vector3:
	return s.anim.global_transform * s.anim.skel.get_bone_global_pose(s.anim.skel.find_bone("RightIndexDistal")).origin


func _go(s: Session, secs: float, each := Callable()) -> void:
	for i in int(secs * 60.0):
		await tree.process_frame
		if each.is_valid():
			each.call()


func test_what_is_shown_is_what_was_drawn() -> void:
	var s := await _session()
	var was: Array = []
	await _go(s, 7.0, func(): was.append([s.film.last_t(), _chest(s), _hand(s), s.anim.board.global_transform, s.cam.global_transform, s.sim.pos, s.anim.board.spin]))
	check(s.film.size() > 300, "every picture is kept: %d" % s.film.size())
	var live := _chest(s)
	check(s.replay.start(s.replay.last_clip(6.0)), "there is something to see again")
	var worst := [0.0, 0.0, 0.0, 0.0, 0.0]
	var order: Array = range(90, was.size() - 4, 7)
	order.reverse()                                  # backwards, which no simulation could
	for i: int in order:
		var w: Array = was[i]
		s.film.show(w[0])
		worst[0] = maxf(worst[0], _chest(s).distance_to(w[1]))
		worst[1] = maxf(worst[1], _hand(s).distance_to(w[2]))
		worst[2] = maxf(worst[2], s.anim.board.global_position.distance_to((w[3] as Transform3D).origin))
		worst[3] = maxf(worst[3], (s.anim.board.global_transform.basis.x).distance_to((w[3] as Transform3D).basis.x))
		worst[4] = maxf(worst[4], s.film.camera.origin.distance_to((w[4] as Transform3D).origin))
	info["worst_m"] = worst.map(func(x): return snappedf(x, 0.00001))
	check(worst.max() < 0.002, "chest, fingers, board, its turn and the camera are where they were: %s" % str(info.worst_m))
	# between two pictures: between the two
	var a: Array = was[200]
	var b: Array = was[201]
	s.film.show((a[0] + b[0]) * 0.5)
	var mid: Vector3 = ((a[1] as Vector3) + (b[1] as Vector3)) * 0.5
	check(_chest(s).distance_to(mid) < 0.01, "and half way between two pictures it is half way (%.4f m off)" % _chest(s).distance_to(mid))
	s.replay.stop()
	await tree.process_frame
	check(_chest(s).distance_to(live) < 0.35, "afterwards he is where he was (%.3f m)" % _chest(s).distance_to(live))


func test_it_begins_before_the_first_trick_and_can_be_worked() -> void:
	late = 260
	var s := await _session()
	twice = true
	s.score.time_left = 11.0
	await _go(s, 14.0)
	check(not s.score.best.is_empty(), "the bot has a line")
	if s.score.best.is_empty():
		return
	var rp := s.replay
	check(rp.start(rp.best_clip()), "it can be watched")
	var first: float = s.score.best.items[0].at
	var off := _takeoff(s, first)
	check(off > 2.2, "(he rolls for a while before it)")
	info["t0"] = snappedf(rp.t0, 0.01)
	info["first"] = [snappedf(off, 0.01), snappedf(first, 0.01)]
	near(rp.now, rp.t0, 0.001, "it starts at its beginning")
	check(rp.t0 <= off - 0.4, "before the first trick is begun: %.2f s, the trick from %.2f to %.2f" % [rp.t0, off, first])
	check(rp.t0 >= off - 3.5, "and not long before it: %.2f s" % (off - rp.t0))
	check(rp.t1 > float(s.score.best.items[-1].at) + 0.5, "to after the last one")
	check(rp.items.size() == s.score.best.items.size() and rp.done().is_empty(), "all tricks named, none of them done yet")
	# it runs as soon as it is known where its first shot is filmed from; what is seen of it meanwhile is the dark, and its clock stands
	var waited := 0
	while rp.now <= rp.t0 + 0.0001 and waited < 60:
		await tree.process_frame
		waited += 1
	info["dark_pictures"] = waited
	check(waited <= 25, "it runs after %d pictures" % waited)
	# at full speed
	var t := rp.now
	await _go(s, 1.0)
	near(rp.now - t, 1.0, 0.05, "a second is a second")
	# stopped
	rp.toggle()
	t = rp.now
	await _go(s, 0.5)
	check(rp.paused and rp.now == t, "stopped is stopped")
	rp.step(1)
	near(rp.now - t, 1.0 / 60.0, 0.0005, "one picture on")
	rp.step(-1)
	rp.step(-1)
	near(rp.now - t, -1.0 / 60.0, 0.0005, "and back")
	rp.toggle()
	# slow
	for k in [[1, 0.5], [2, 0.25], [0, 1.0]]:
		rp.set_speed(k[0])
		t = rp.now
		await _go(s, 0.5)
		near(rp.now - t, 0.5 * k[1], 0.03, "at %s of the speed" % str(k[1]))
	# through it by hand
	rp.seek(rp.t1 + 50.0)
	near(rp.now, rp.t1, 0.001, "no further than the end")
	rp.seek(-50.0)
	near(rp.now, rp.t0, 0.001, "nor before the beginning")
	rp.seek(rp.t0 + 2.0)
	rp.scrub(-1.0, 0.5)
	check(rp.now < rp.t0 + 2.0, "back, as long as it is held")
	rp.restart()
	check(rp.now == rp.t0 and not rp.paused, "and from the top")
	# it goes round
	rp.seek(rp.t1 - 0.1)
	await _go(s, 2.6)
	check(rp.on and rp.now < rp.t1 - 0.2, "at the end it begins again")
	# cameras
	var seen := {}
	for i in rp.CAMERAS.size():
		await _go(s, 0.1)
		var c := tree.root.get_camera_3d()
		seen[rp.camera_name()] = c.global_position
		rp.next_camera()
	check(seen.size() >= 3, "there are %d ways to see it: %s" % [seen.size(), str(seen.keys())])
	rp.seek(rp.t0 + 1.0)
	rp.camera = rp.CAMERAS.find("As skated")
	await tree.process_frame
	s.film.show(rp.now)
	check(tree.root.get_camera_3d().global_position.distance_to(s.film.camera.origin) < 0.05, "as skated is what was seen")
	var total := s.score.total
	rp.stop()
	check(tree.root.get_camera_3d() == s.cam, "the filmer's camera is back")
	check(s.score.total == total, "nothing of it counts")


## When the trick that came down at `at` left the ground.
func _takeoff(s: Session, at: float) -> float:
	var t := at - 0.02
	while t > 0.0 and s.film.state_at(t) != SkaterSim.S.RIDE:
		t -= 1.0 / 60.0
	return t


func test_a_lost_line_is_seen_to_the_bottom_of_its_fall() -> void:
	var s := await _session()
	twice = true
	await _go(s, 5.2)
	# in the thick of a line he goes down
	for i in 600:
		if s.score.open and s.score.items.size() >= 1:
			break
		await tree.process_frame
	check(s.score.open, "a line is open")
	var items := s.score.items.size()
	var val := s.score.value()
	s.ext = Callable()
	s.listening = false
	# (whatever the one at the controls has lost by himself before this one)
	s.run_log.lines.clear()
	s.sim._bail("Hit the wall")
	var was: Array = []
	await _go(s, 1.6, func(): was.append([s.film.last_t(), _chest(s), s.anim.board.global_position]))
	await _go(s, 2.0)
	# (how long he lies there is his own affair)
	for i in 480:
		if not s.fall.active:
			break
		await tree.process_frame
	var l := s.run_log.best_lost()
	check(not l.is_empty() and l.items.size() == items, "the lost line is kept, trick by trick: %d of %d" % [l.get("items", []).size(), items])
	check(int(l.get("value", -1)) >= val, "with what it was worth: %d, %d" % [int(l.get("value", -1)), val])
	check(l.get("why", "") == "Hit the wall", "and what ended it: '%s'" % l.get("why", ""))
	var rp := s.replay
	check(rp.start(rp.lost_clip()), "it can be watched")
	var worst := 0.0
	var down := 0
	for w: Array in was:
		if w[0] < rp.t0 or w[0] > rp.t1:
			continue
		s.film.show(w[0])
		down += 1
		worst = maxf(worst, maxf(_chest(s).distance_to(w[1]), s.anim.board.global_position.distance_to(w[2])))
	info["fall_pictures"] = down
	info["worst_m"] = snappedf(worst, 0.0001)
	check(down > 60, "the fall is in it: %d pictures" % down)
	check(worst < 0.005, "body and board fall as they fell: %.4f m off" % worst)
	check(rp.t1 > float(l.end) + 1.0, "to the bottom of it")
	check(s.film.state_at(rp.t0) == SkaterSim.S.RIDE, "and from where he still rolled")
	rp.stop()
	await _go(s, 0.2)
	check(s.sim.state == SkaterSim.S.RIDE and not s.fall.active, "he is up, as he was")
	# and no bone is left where the fall had it
	var off := 0.0
	for i in RiderRig.CORE.size():
		if i in [RiderRig.HIPS, RiderRig.LUL, RiderRig.RUL, RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF]:
			continue
		var b: int = s.anim.rig.idx[i]
		off = maxf(off, s.anim.skel.get_bone_pose_position(b).distance_to(s.anim.skel.get_bone_rest(b).origin))
	check(off < 0.0005, "in one piece: %.4f m" % off)


func test_the_last_seconds_from_the_pause_leave_the_run_alone() -> void:
	var s := await _session()
	await _go(s, 6.1)
	s.hold(true)
	var state := str(s.sim.save())
	var sc := [s.score.total, s.score.base, s.score.mult, s.score.patience, s.score.time_left, s.score.items.size(), s.score.open, s.ticks, s.tape.size()]
	var cam := s.cam.global_transform
	var chest := _chest(s)
	var face: Dictionary = s.anim.rig.dress.face.now.duplicate() if s.anim.rig.dress.face != null else {}
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "the last seconds can be seen")
	near(rp.t1, s.ticks / 120.0, 0.03, "up to now")
	near(rp.t0, 0.0, 0.05, "from the start, if that is less")
	rp.set_speed(1)
	await _go(s, 1.0)
	rp.next_camera()
	await _go(s, 0.5)
	rp.stop()
	check(str(s.sim.save()) == state, "the simulation has not been touched")
	check(s.sim == s.replay.session.sim and s.sound.sim == s.sim and s.score.sim == s.sim, "and is the one everybody reads")
	check(sc == [s.score.total, s.score.base, s.score.mult, s.score.patience, s.score.time_left, s.score.items.size(), s.score.open, s.ticks, s.tape.size()], "nor the score, the clock or the tape")
	check(s.cam.global_transform.is_equal_approx(cam), "the camera is where it was")
	check(_chest(s).distance_to(chest) < 0.002, "and so is he: %.4f m" % _chest(s).distance_to(chest))
	if s.anim.rig.dress.face != null:
		var worst := 0.0
		for k in face:
			worst = maxf(worst, absf(float(face[k]) - float(s.anim.rig.dress.face.now[k])))
		check(worst < 0.0001, "with the same face")
	s.hold(false)
	var before := s.ticks
	await _go(s, 1.0)
	check(s.ticks > before + 90, "and on it goes")


func test_a_pause_in_a_fall_holds_the_fall() -> void:
	var s := await _session()
	await _go(s, 2.0)
	s.sim._bail("Test")
	await _go(s, 0.35)
	check(s.fall.active, "he falls")
	s.hold(true)
	await tree.physics_frame
	await tree.physics_frame
	var a := s.fall.part_pos(0)
	var t := s.fall.t
	for i in 60:
		await tree.process_frame
	check(s.fall.part_pos(0).distance_to(a) < 0.0001 and s.fall.t == t, "and hangs there: %.4f m" % s.fall.part_pos(0).distance_to(a))
	s.hold(false)
	for i in 12:
		await tree.process_frame
	check(s.fall.t > t, "until it goes on")


func test_practice_keeps_only_the_last_while() -> void:
	var s := await _session({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 1.0e9)
	s.film.keep = 4.0
	await _go(s, 9.0)
	var span := s.film.last_t() - s.film.first_t()
	check(span >= 4.0 and span < 8.0, "practice has no end, the film of it has: %.1f s" % span)
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "what there is can be seen")
	check(rp.t0 >= s.film.first_t() - 0.001, "not more")
	rp.stop()


func test_the_log_keeps_every_line() -> void:
	var s := await _session()
	s.ext = Callable()
	s.listening = false
	await _go(s, 0.5)
	for g in [3, 1]:
		s.score.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": s.sim.pos, "t": 0.0})
		s.score.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": g})
		await tree.physics_frame
	s.score.bank()
	await _go(s, 0.1)
	s.score.on_event({"e": "lock", "type": "nose", "fs": true, "group": 2, "pos": s.sim.pos, "t": 0.0})
	s.score.on_event({"e": "grind_end", "why": "pop", "type": "nose", "len": 4.0, "dur": 0.6, "group": 2})
	await _go(s, 0.1)
	s.score.on_event({"e": "bail", "why": "Slipped out"})
	await _go(s, 0.1)
	var L: Array = s.run_log.lines
	check(L.size() == 2, "two lines: %d" % L.size())
	if L.size() < 2:
		return
	check(not L[0].lost and L[0].spots == [3, 1] and L[0].items.size() == 2 and int(round(float(L[0].base) * int(L[0].mult))) == int(L[0].value), "the first is banked: its places in their order, the first one too: %s" % str(L[0]))
	check(L[1].lost and L[1].why == "Slipped out" and L[1].items.size() == 1 and L[1].spots == [2], "the second is lost: %s" % str(L[1]))
	check(float(L[0].end) < float(L[1].begin) and float(L[1].end) >= float(L[1].begin), "and when: %.2f..%.2f, %.2f..%.2f" % [L[0].begin, L[0].end, L[1].begin, L[1].end])
	check(int(L[0].value) > int(L[1].value) and s.run_log.best() == L[0] and s.run_log.best_lost() == L[1], "the best banked and the best lost are two: %d, %d" % [L[0].value, L[1].value])
	# a third that would have been the best of all, if he had not fallen
	for g in [1, 2, 3]:
		s.score.on_event({"e": "lock", "type": "smith", "fs": false, "group": g, "pos": s.sim.pos, "t": 0.0})
		s.score.on_event({"e": "grind_end", "why": "pop", "type": "smith", "len": 6.0, "dur": 1.0, "group": g})
		await tree.physics_frame
	s.score.on_event({"e": "bail", "why": "Slipped out"})
	await _go(s, 0.1)
	check(L.size() == 3 and int(L[2].value) > int(L[0].value) and s.run_log.best() == L[0] and s.run_log.best_lost() == L[2], "and stay two: %s" % str(L.map(func(l): return [l.value, l.lost])))


# ---- where nobody films from ------------------------------------------------------------------

func _views() -> Replay:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	# a lamp post, a trunk, a wall
	k.box("steel", Vector3(-0.06, 0, -4.06), Vector3(0.06, 4.0, -3.94), false)
	k.box("wood", Vector3(19.8, 0, -0.2), Vector3(20.2, 5.0, 0.2), false)
	k.box("brick", Vector3(-30, 0, -10), Vector3(-20, 3, 10), false)
	# a small sign that hangs
	k.box("steel", Vector3(9.0, 1.5, -2.1), Vector3(9.2, 1.75, -1.9), false)
	k.commit()
	await tree.physics_frame
	await tree.physics_frame
	var rp := Replay.new()
	holder.add_child(rp)
	rp.look_round(holder.get_world_3d())
	return rp


func test_nothing_stands_before_the_lens() -> void:
	var rp := await _views()
	var him := PackedVector3Array()
	for i in 12:
		him.append(Vector3(-4.0 + i * 0.7, 0, -8))
	var open := rp.view(Vector3(0, 1.2, 4), him, 40.0)
	# the post stands between, 4 m in front of him, the whole way across the picture
	var post := rp.view(Vector3(0, 1.2, -3.0), him, 40.0)
	check(post.why != "", "a post a metre from the lens: not from here (%s)" % str(post))
	var far := rp.view(Vector3(12, 1.2, -8), PackedVector3Array([Vector3(2, 0, -8), Vector3(0, 0, -8), Vector3(-3, 0, -8)]), 40.0)
	check(far.why == "", "clear of it: from here (%s)" % str(far))
	var trunk := rp.view(Vector3(20, 1.0, 1.1), PackedVector3Array([Vector3(16, 0, 8), Vector3(18, 0, 8), Vector3(23, 0, 8)]), 50.0)
	check(trunk.why == "", "a trunk behind the camera does not matter (%s)" % str(trunk))
	var beside := rp.view(Vector3(19.0, 1.0, -0.4), PackedVector3Array([Vector3(16, 0, 8), Vector3(18, 0, 8), Vector3(23, 0, 8)]), 60.0)
	check(beside.why != "", "a trunk at its edge, a metre away, does (%s)" % str(beside))
	# (a thin one, at the edge of the picture, that hides nothing of him: 1.2 m away, and nearly four)
	var edge := rp.view(Vector3(1.0, 1.2, -3.3), him, 40.0)
	check(edge.why != "", "a post at its edge, 1.2 m from the lens (%s)" % str(edge))
	var off := rp.view(Vector3(3.2, 1.2, -1.9), him, 40.0)
	check(off.why == "", "the same, 3.8 m away, does not matter (%s)" % str(off))
	# (and what fills little of the picture, but is so near that it is a blot in it)
	var his := PackedVector3Array([Vector3(5.5, 0, -9), Vector3(7, 0, -9), Vector3(9, 0, -9), Vector3(12, 0, -9)])
	var sign_ := rp.view(Vector3(9.9, 1.2, -1.2), his, 50.0)
	check(sign_.why == "something stands before the lens", "a sign 1.2 m from the lens, in a corner of the picture (%s)" % str(sign_))
	var away := rp.view(Vector3(11.5, 1.2, 0.5), his, 50.0)
	check(away.why == "", "3.5 m from it, it does not matter (%s)" % str(away))
	var wall := rp.view(Vector3(-18, 1.0, 0), PackedVector3Array([Vector3(-32, 0, 0)]), 40.0)
	check(wall.why != "", "nor through a wall (%s)" % str(wall))
	var low := rp.view(Vector3(6, 0.4, 10), PackedVector3Array([Vector3(2, 0, 4), Vector3(4, 0, 4), Vector3(8, 0, 4)]), 45.0)
	check(low.why == "", "the ground before a low camera is only the ground (%s)" % str(low))
	info["open"] = str(open)


func _plan_all(rp: Replay) -> void:
	for i in 400:
		if rp.plan(50000):
			return
		await tree.process_frame


## Nobody films out of the water: no lens under it or so near that it washes over, no tripod on the bed of it.
func test_no_lens_in_the_water() -> void:
	var rp := await _views()
	rp.water = [{"name": "Pond", "level": 0.8, "min": [5.0, -20.0], "max": [20.0, 20.0]}]
	var him := PackedVector3Array([Vector3(2, 0, -8), Vector3(0, 0, -8), Vector3(-3, 0, -8)])
	var low := rp.view(Vector3(12, 1.2, -8), him, 40.0)
	check(low.why == "in the water", "0.4 m over it (%s)" % str(low))
	var over := rp.view(Vector3(12, 1.3, -8), him, 40.0)
	check(over.why == "", "half a metre over it (%s)" % str(over))
	rp.water[0].min[0] = 13.0
	low = rp.view(Vector3(12, 1.2, -8), him, 40.0)
	check(low.why == "", "beside it (%s)" % str(low))
	var along := rp.view(PackedVector3Array([Vector3(12, 1.2, -8), Vector3(12.5, 1.2, -8), Vector3(13.5, 1.2, -8)]), him, 40.0)
	check(along.why == "in the water", "rolling into it (%s)" % str(along))


func test_nobody_stands_in_the_water() -> void:
	var s := await _session()
	await _go(s, 9.0)
	s.hold(true)
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "it begins")
	await _plan_all(rp)
	var stood: Array = rp.shots.filter(func(x): return x.kind == "tripod")
	check(not stood.is_empty(), "somebody stands somewhere: %s" % str(rp.shots.map(func(x): return x.kind)))
	if stood.is_empty():
		return
	# a pond where one of them stood, the ground there its bed; the lens would be over it
	var p: Vector3 = stood[0].pos
	var key: float = stood[0].key
	rp.stop()
	rp.clear()
	rp.water = [{"name": "Pond", "level": p.y - 0.46, "min": [p.x - 2.0, p.z - 2.0], "max": [p.x + 2.0, p.z + 2.0]}]
	check(rp.start(rp.last_clip(20.0)), "again")
	await _plan_all(rp)
	for x: Dictionary in rp.shots:
		if x.kind == "tripod":
			check(absf(x.pos.x - p.x) > 2.0 or absf(x.pos.z - p.z) > 2.0, "not in the pond: %s, it is at %s" % [x.pos, p])
	var now_: Array = rp.shots.filter(func(x): return x.get("key", -1.0) == key)
	check(now_.size() == 1 and now_[0].kind != "skated", "but somewhere else: %s" % str(now_.map(func(x): return x.kind)))
	# the whole lot a hand under water: nobody stands, who rolls along keeps the lens out of it
	rp.stop()
	rp.clear()
	rp.water = [{"name": "Flood", "level": 0.4, "min": [-200.0, -200.0], "max": [200.0, 200.0]}]
	check(rp.start(rp.last_clip(20.0)), "a third time")
	await _plan_all(rp)
	check(rp.shots.all(func(x): return x.kind != "tripod"), "nobody stands in it: %s" % str(rp.shots.map(func(x): return x.kind)))
	for x: Dictionary in rp.shots:
		if x.kind == "dolly":
			var t: float = x.from
			while t < float(x.to):
				check((rp._on(rp._roll, t) + (x.off as Vector3)).y >= 0.84, "over it: %.2f" % (rp._on(rp._roll, t) + (x.off as Vector3)).y)
				t += 0.1
	# and deeper than anybody is tall
	rp.stop()
	rp.clear()
	rp.water = [{"name": "Flood", "level": 1.9, "min": [-200.0, -200.0], "max": [200.0, 200.0]}]
	check(rp.start(rp.last_clip(20.0)), "a fourth time")
	await _plan_all(rp)
	check(rp.shots.all(func(x): return x.kind == "skated"), "nobody: %s" % str(rp.shots.map(func(x): return x.kind)))
	# round him, who is in it, from over it
	rp.camera = 2
	for k in 6:
		rp.orbit = TAU * k / 6.0
		rp.seek(rp.t0 + 1.0 + k * 0.5)
		for i in 10:
			await tree.process_frame
			check(rp.tripod.global_position.y >= 2.34, "round him: %.2f" % rp.tripod.global_position.y)
	rp.stop()


## A place that is found for a shot while it is on the screen is for the next time it comes: there is no jump in the middle of it.
func test_what_is_found_while_it_is_seen_is_for_the_next_time() -> void:
	var s := await _session()
	await _go(s, 16.0)
	s.hold(true)
	var rp := s.replay
	var c := rp.last_clip(15.0)
	rp.looks = 60000
	check(rp.start(c), "it begins")
	for i in 200:
		await tree.process_frame
		if rp.now > rp.t0 + 0.2:
			break
	check(rp.shots.size() >= 2, "(more than one shot: %d)" % rp.shots.size())
	var k := rp.shot
	var x: Dictionary = rp.shots[k]
	var was := [x.kind, x.get("pos", Vector3.ZERO), x.get("off", Vector3.ZERO)]
	rp.paused = true
	var eye := rp.tripod.global_position
	# as if the search came to its end now, with another place
	x.got = {"kind": "tripod", "pos": Vector3(3.5, 1.25, 4.5), "seen": 1.0, "fov": 40.0}
	x.erase("try")
	rp._done_with(x)
	for i in 6:
		await tree.process_frame
	check([x.kind, x.get("pos", Vector3.ZERO), x.get("off", Vector3.ZERO)] == was, "it stays as it is: %s" % str([x.kind, was[0]]))
	near(rp.tripod.global_position.distance_to(eye), 0.0, 0.25, "and so does the picture (he rolls on by a picture at the most)")
	# another shot, and it again
	var o := (k + 1) % rp.shots.size()
	rp.seek(float(rp.shots[o].from) + 0.1)
	for i in 3:
		await tree.process_frame
	check(rp.shot == o, "(the other: %d)" % rp.shot)
	rp.seek(float(x.from) + 0.1)
	for i in 3:
		await tree.process_frame
	check(rp.shot == k and x.kind == "tripod" and x.get("pos", Vector3.ZERO) == Vector3(3.5, 1.25, 4.5), "then it has it: %s at %s" % [x.kind, str(x.get("pos", Vector3.ZERO))])
	check(rp.tripod.global_position.is_equal_approx(Vector3(3.5, 1.25, 4.5)), "and is filmed from there: %s" % str(rp.tripod.global_position))
	# what is found for one that is not on the screen it has at once
	var y: Dictionary = rp.shots[o]
	y.got = {"kind": "tripod", "pos": Vector3(-3.5, 1.5, 2.0), "seen": 1.0, "fov": 40.0}
	y.erase("try")
	rp._done_with(y)
	check(y.kind == "tripod" and y.get("pos", Vector3.ZERO) == Vector3(-3.5, 1.5, 2.0), "another has it at once")
	rp.stop()


## A film chosen on a page holds nothing up: where to film it from is found out bit by bit, the first of it while it is still dark; and
## nothing is done to a shot while it is on the screen.
func test_it_begins_without_holding_anything_up() -> void:
	var s := await _session()
	await _go(s, 16.0)
	s.hold(true)
	var rp := s.replay
	var c := rp.last_clip(15.0)
	rp.rated = 0
	check(rp.start(c), "it begins")
	check(rp.rated == 0, "nowhere was looked for a place while the page waited: %d" % rp.rated)
	var waited := 0
	var most := 0
	while rp.now <= rp.t0 + 0.0001 and waited < 120:
		check(rp.dark == 1.0, "dark until it goes on: %.2f after %d" % [rp.dark, waited])
		var had := rp.rated
		await tree.process_frame
		most = maxi(most, rp.rated - had)
		waited += 1
	info["pictures"] = waited
	check(waited >= 2 and waited <= 32, "and it goes on, after %d pictures" % waited)
	check(rp.shots.size() >= 2 and not rp.shots[0].has("try"), "the first shot has been looked for: %d shots" % rp.shots.size())
	var t := rp.now
	var dark: Array = []
	for i in 14:
		dark.append(rp.dark)
		await tree.process_frame
	check(dark[0] > 0.5 and dark[-1] == 0.0, "it comes out of the dark: %s" % str(dark))
	near(rp.now - t, 14.0 / 60.0, 0.03, "at its speed")
	# nobody waits a second time
	rp.restart()
	await tree.process_frame
	await tree.process_frame
	check(rp.now > rp.t0 + 0.02, "from its beginning again: at once")
	rp.stop()
	# the places come so slowly that every shot is on the screen before it has one
	rp.clear()
	rp.looks = 1
	check(rp.start(c), "again")
	for i in 60:
		await tree.process_frame
	check(rp.now > rp.t0 + 0.2, "half a second is enough to wait: %.2f" % (rp.now - rp.t0))
	var shown := {}
	var bad: Array = []
	var changed := 0
	for i in int(60.0 * (c.t1 - c.t0) * 1.6):
		await tree.process_frame
		var x: Dictionary = rp.shots[rp.shot]
		var is_ := [x.kind, x.get("pos", Vector3.ZERO), x.get("off", Vector3.ZERO)]
		if shown.get("shot", -1) == rp.shot and shown.get("now", -1.0) <= rp.now:
			if shown.is_ != is_:
				bad.append([rp.shot, snappedf(rp.now, 0.01), shown.is_, is_])
		elif shown.has("shot"):
			changed += 1
		shown = {"shot": rp.shot, "now": rp.now, "is_": is_}
		if i == 200:
			rp.looks = 60
	check(changed >= 3, "(it went through them: %d cuts)" % changed)
	check(bad.is_empty(), "nothing changes on the screen: %s" % str(bad.slice(0, 4)))
	# but then they have them
	rp.looks = 60000
	for i in 200:
		await tree.process_frame
	rp.restart()
	var kinds: Array = []
	for x: Dictionary in rp.shots:
		rp.seek(float(x.from) + 0.1)
		await tree.process_frame
		kinds.append(x.kind)
	check(kinds.any(func(k: String) -> bool: return k != "skated"), "and the next time it is filmed: %s" % str(kinds))
	rp.stop()
	# somebody who cannot wait
	rp.clear()
	rp.looks = 1
	rp.start(c)
	await tree.process_frame
	rp.step(1)
	await tree.process_frame
	await tree.process_frame
	check(rp.dark == 0.0 and rp.now > rp.t0, "a key, and it is there: %.2f" % rp.dark)
	rp.stop()


## Every look at the world takes thirty times as long.
class Slow extends WorldQuery:
	func _init(w: World3D) -> void:
		super(w)

	func ray(a: Vector3, b: Vector3) -> bool:
		OS.delay_usec(25)
		return super(a, b)

	func sweep(center: Vector3, motion: Vector3, r: float) -> float:
		OS.delay_usec(25)
		return super(center, motion, r)

	func touch(center: Vector3, r: float) -> bool:
		OS.delay_usec(25)
		return super(center, r)


## On a slow Mac, and on a busy one, the same is seen as on a fast one, picture for picture: how long it is dark, where each shot is filmed
## from and when it changes.
func test_a_slow_machine_shows_the_same() -> void:
	var s := await _session()
	await _go(s, 16.0)
	s.hold(true)
	var rp := s.replay
	var c := rp.last_clip(15.0)
	var seen: Array = []
	for slow: bool in [false, true]:
		rp.clear()
		if slow:
			rp._wq = Slow.new(holder.get_world_3d())
		check(rp.start(c), "it begins")
		var l: Array = []
		for i in 420:
			await tree.process_frame
			var x: Dictionary = rp.shots[rp.shot]
			l.append([snappedf(rp.now - rp.t0, 0.001), snappedf(rp.dark, 0.01), rp.shot, x.kind, x.get("pos", Vector3.ZERO), x.get("off", Vector3.ZERO)])
		seen.append(l)
		rp.stop()
	rp.look_round(holder.get_world_3d())
	var other := -1
	for i in seen[0].size():
		if seen[0][i] != seen[1][i]:
			other = i
			break
	info["shots_seen"] = [seen[0][-1][2], seen[0].map(func(x): return x[3]).count("skated")]
	check(other < 0, "picture %d: %s, slow: %s" % [other, str(seen[0][maxi(other, 0)]), str(seen[1][maxi(other, 0)])])
	check(seen[0].any(func(x): return x[3] != "skated"), "(and some of it is filmed)")


## Round him, where there is a wall an arm's length away: never in it or behind it, and not in his face.
func test_round_him_beside_a_wall() -> void:
	var s := await _session({"pos": [30.55, 0.0, 10.0], "dir": [0, 0, -1], "speed": 4.0})
	s.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _go(s, 4.0)
	s.hold(true)
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "it begins")
	rp.camera = 2
	var wq := WorldQuery.new(holder.get_world_3d())
	var bad: Array = []
	var near := 99.0
	for k in 24:
		rp.orbit = TAU * k / 24.0
		rp.seek(rp.t0 + 0.6 + k * 0.08)
		for i in 24:
			await tree.process_frame
			var p := rp.tripod.global_position
			var body := s.film.body_at(rp.now)
			near = minf(near, p.distance_to(body))
			if p.x > 30.97 or wq.ray(body, p) or p.y < 0.1:
				bad.append([k, i, p.snapped(Vector3.ONE * 0.01)])
	check(s.film.body_at(rp.t0 + 1.0).x > 30.3, "he is beside it: %.2f" % s.film.body_at(rp.t0 + 1.0).x)
	check(bad.is_empty(), "never in the wall: %s" % str(bad.slice(0, 6)))
	check(near > 0.75, "nor in his face: %.2f m" % near)
	# in the open it is where it was
	rp.orbit = -PI * 0.5
	rp.seek(rp.t0 + 1.0)
	for i in 60:
		await tree.process_frame
	var d := rp.tripod.global_position - s.film.body_at(rp.now)
	check(d.length() > 2.6 and d.length() < 3.4 and d.y < 1.3 and d.x < -2.0, "in the open: %s" % d)
	rp.stop()


## In a passage that is hardly wider and higher than he is it is as near as that, and in no wall and not over the roof.
func test_round_him_in_a_passage() -> void:
	var k := TestKit.new(holder)
	k.box("brick", Vector3(-21.4, 0, -40), Vector3(-20.8, 2.4, 10), false)
	k.box("brick", Vector3(-19.2, 0, -40), Vector3(-18.6, 2.4, 10), false)
	# (a box of the kit has no underside: its top is the roof)
	k.box("brick", Vector3(-21.4, 1.88, -40), Vector3(-18.6, 1.9, 10), false)
	k.commit()
	var s := await _session({"pos": [-20.0, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
	s.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _go(s, 5.0)
	s.hold(true)
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "it begins")
	rp.camera = 2
	var bad: Array = []
	var inside := 0
	for j in 24:
		rp.orbit = TAU * j / 24.0
		rp.seek(rp.t0 + 2.6 + j * 0.06)
		for i in 24:
			await tree.process_frame
			var p := rp.tripod.global_position
			inside += int(s.film.body_at(rp.now).z < 8.0)
			if p.x < -20.77 or p.x > -19.23 or p.y < 0.1 or p.y > 1.87:
				bad.append([j, i, p.snapped(Vector3.ONE * 0.01)])
	check(inside > 500, "he is in it: %d pictures" % inside)
	check(bad.is_empty(), "never in a wall: %d, %s" % [bad.size(), str(bad.slice(0, 6))])
	rp.stop()


## Round him, past a trunk: it is seen coming, the lens comes nearer in good time. (The critic of round 2: "jumps nearer/farther when it meets one, twice as
## large in 4 frames".)
func test_round_him_past_a_trunk() -> void:
	var k := TestKit.new(holder)
	k.box("bark", Vector3(-18.35, 0, -3.2), Vector3(-17.85, 5.0, -2.7), false)
	k.commit()
	var s := await _session({"pos": [-20.0, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
	s.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _go(s, 6.0)
	s.hold(true)
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "it begins")
	rp.camera = 2
	rp.orbit = PI * 0.5
	rp.restart()
	var was := -1.0
	var quick := 0.0
	var near := 99.0
	var met := 0
	for i in 420:
		await tree.process_frame
		if rp.now <= rp.t0 + 0.1 or rp.now >= rp.t1:
			was = -1.0
			continue
		var d := rp.tripod.global_position.distance_to(s.film.body_at(rp.now))
		met += int(d < 2.6)
		near = minf(near, d)
		if was >= 0.0:
			quick = maxf(quick, (was - d) * 60.0)
		was = d
	info["how near, how quickly"] = [snappedf(near, 0.01), snappedf(quick, 0.1), met]
	check(met > 3, "(it comes by the trunk: %d pictures)" % met)
	check(quick < 4.5, "nearer at %.1f m/s" % quick)
	rp.stop()


## The highest air out of a ramp of a run is kept: one that was landed, and no jump from the flat.
func test_the_highest_air() -> void:
	var s := await _session()
	s.ext = Callable()
	s.listening = false
	await _go(s, 0.3)
	var log_ := s.run_log
	check(log_.air == 0.0, "nothing yet: %.2f" % log_.air)
	var land := func(h: float, vert: bool, g := 4) -> void:
		log_.on_event({"e": "air", "kind": "roll", "vert": vert, "group": g})
		log_.on_event({"e": "land", "quality": 2, "kind": "roll", "vert": vert, "height": h, "drop": 0.0, "group": g})
	land.call(1.2, true)
	check(log_.air == 1.2 and log_.air_on == 4, "one: %.2f, %d" % [log_.air, log_.air_on])
	land.call(3.0, false)
	check(log_.air == 1.2, "a drop is none: %.2f" % log_.air)
	land.call(0.9, true, 7)
	check(log_.air == 1.2 and log_.air_on == 4, "a lower one: %.2f, %d" % [log_.air, log_.air_on])
	land.call(2.1, true, 7)
	check(log_.air == 2.1 and log_.air_on == 7, "a higher one: %.2f, %d" % [log_.air, log_.air_on])
	log_.on_event({"e": "air", "kind": "roll", "vert": true, "group": 4})
	log_.on_event({"e": "bail", "why": "feet"})
	check(log_.air == 2.1, "one that was not landed")
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	check(log_.air == 0.0 and log_.air_on == 0, "a new run: %.2f" % log_.air)


# ---- what is heard and stirred up in it -------------------------------------------------------------

## Onto the long ledge and along it: a jump with LOCK kept down, its clock begun anew with every run-up.
func _ledge_bot(inp: SimInput, _dt: float) -> void:
	n += 1
	var t := n / 120.0
	inp.clear()
	# (0.15 s later than it was: a jump that takes 0.60 s came down short of the ledge)
	inp.pop = t > 0.60 and t < 0.95
	inp.lock = t > 0.85 and t < 2.2
	# (leaning to it: it is on his right)
	inp.x = 1.0 if t > 0.90 and t < 1.15 else 0.0


## The same ledge so often, from a place each that is out of step with the pictures in its own way.
func _grinds(s: Session, k: int) -> void:
	s.ext = _ledge_bot
	for i in k:
		n = 0
		s.place_at({"pos": [0.62, 0.0, 0.0], "dir": [0, 0, -1], "speed": 6.0 + 0.05 * i})
		await _go(s, 2.9)
	s.hold(true)


## A slide across the flat, again and again.
func _slide_bot(inp: SimInput, _dt: float) -> void:
	n += 1
	inp.clear()
	inp.right = fmod(n / 120.0, 2.3) > 0.7 and fmod(n / 120.0, 2.3) < 1.5


## How loud the grind that is heard is.
func _grinding(s: Session) -> float:
	var m := -80.0
	for g: Dictionary in s.sound._grind:
		if g.player.playing:
			m = maxf(m, g.player.volume_db)
	return m


func _times(s: Session, what: String) -> Array:
	return s.film.events.filter(func(e): return e[1] == "e" and e[2].e == what).map(func(e): return float(e[0]))


## A piece of it by its times.
func _piece(a: float, b: float) -> Dictionary:
	return {"kind": "last", "title": "A piece", "line": {}, "t0": a, "t1": b, "items": []}


func test_grinds_are_heard_again() -> void:
	# out of step with the pictures
	Engine.physics_ticks_per_second = 122
	var s := await _session()
	await _grinds(s, 10)
	var locks := _times(s, "lock")
	check(locks.size() >= 9, "he grinds: %d times" % locks.size())
	var rp := s.replay
	check(rp.start(rp.last_clip(60.0)), "it can be seen")
	var was := false
	var most := -80.0
	var seen := 0
	var silent: Array = []
	while rp.now < rp.t1 - 0.03:
		await tree.process_frame
		var g: bool = s.film.ghost.state == SkaterSim.S.GRIND
		if g and not was:
			most = -80.0
			seen += 1
		if g:
			most = maxf(most, _grinding(s))
		if was and not g and most < -16.0:
			silent.append([snappedf(rp.now, 0.01), snappedf(most, 0.1)])
		was = g
	info["grinds"] = [seen, silent.size()]
	check(seen >= 9 and silent.is_empty(), "every one is heard: %d, silent %s" % [seen, str(silent)])
	if locks.size() < 4:
		return
	# in the middle of one
	var t: float = locks[3] + 0.45
	var loud := func() -> float:
		var m := -80.0
		for i in 8:
			await tree.process_frame
			if s.film.ghost.state == SkaterSim.S.GRIND:
				m = maxf(m, _grinding(s))
		return m
	rp.seek(locks[3] - 0.25)
	await _go(s, 0.6)
	check(s.film.ghost.state == SkaterSim.S.GRIND and _grinding(s) > -16.0, "(it is heard)")
	rp.toggle()
	await _go(s, 0.3)
	check(_grinding(s) < -60.0, "stopped it is not")
	rp.toggle()
	await _go(s, 0.1)
	var a: float = await loud.call()
	check(a > -16.0, "stopped in it, and on again: %.1f dB" % a)
	rp.seek(t)
	rp.set_speed(1)
	await _go(s, 0.3)
	check(_grinding(s) < -60.0, "slowed down it is not")
	rp.set_speed(0)
	await _go(s, 0.1)
	a = await loud.call()
	check(a > -16.0, "slow, and at speed again: %.1f dB" % a)
	rp.seek(rp.t0)
	await _go(s, 0.1)
	rp.seek(t)
	await _go(s, 0.1)
	a = await loud.call()
	check(a > -16.0, "sought: %.1f dB" % a)
	rp.start(_piece(t, t + 1.5))
	await _go(s, 0.1)
	a = await loud.call()
	check(a > -16.0, "a piece that begins in one: %.1f dB" % a)
	# and one that is over is over
	rp.start(_piece(locks[2] + 1.7, locks[2] + 2.8))
	await _go(s, 0.25)
	check(s.film.ghost.state != SkaterSim.S.GRIND and _grinding(s) < -60.0, "nothing is heard where he only rolls: %.1f dB" % _grinding(s))
	rp.stop()


func test_slides_are_heard_again() -> void:
	Engine.physics_ticks_per_second = 122
	var s := await _session({"pos": [10.0, 0.0, 34.0], "dir": [0, 0, -1], "speed": 6.0})
	s.ext = _slide_bot
	var slid: Array = []
	for i in 8:
		n = 11 * i
		s.place_at({"pos": [10.0, 0.0, 34.0], "dir": [0, 0, -1], "speed": 6.0 + 0.05 * i})
		await _go(s, 2.2)
	s.hold(true)
	slid = _times(s, "slide")
	check(slid.size() >= 6, "he slides: %d times" % slid.size())
	var rp := s.replay
	check(rp.start(rp.last_clip(60.0)), "it can be seen")
	var was := false
	var most := -80.0
	var seen := 0
	var long := 0
	var silent: Array = []
	while rp.now < rp.t1 - 0.03:
		await tree.process_frame
		var g: bool = s.film.ghost.state == SkaterSim.S.RIDE and s.film.ghost.slide_dir != 0
		if g and not was:
			most = -80.0
			long = 0
		if g:
			long += 1
			most = maxf(most, s.sound._slide.volume_db if s.sound._slide.playing else -80.0)
		if was and not g and long > 10:
			seen += 1
			if most < -24.0:
				silent.append([snappedf(rp.now, 0.01), snappedf(most, 0.1)])
		was = g
	info["slides"] = [seen, silent.size()]
	check(seen >= 6 and silent.is_empty(), "every one is heard: %d, silent %s" % [seen, str(silent)])
	if slid.size() < 3:
		return
	rp.seek(slid[2] - 0.2)
	await _go(s, 0.45)
	check(s.film.ghost.slide_dir != 0, "(in the middle of one)")
	rp.toggle()
	await _go(s, 0.2)
	check(not s.sound._slide.playing, "stopped it is not heard")
	rp.toggle()
	await _go(s, 0.12)
	check(s.film.ghost.slide_dir != 0 and s.sound._slide.playing and s.sound._slide.volume_db > -24.0, "stopped in it, and on again: %s %.1f dB" % [str(s.sound._slide.playing), s.sound._slide.volume_db])
	rp.stop()


## What comes of one event at the place of another comes once, whatever is done to the time.
func test_nothing_happens_twice() -> void:
	var s := await _session()
	await _grinds(s, 2)
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "it can be seen")
	rp.seek(_times(s, "lock")[0] - 0.3)
	s.sound.played.clear()
	await _go(s, 0.8)
	var once: int = s.sound.played.filter(func(p): return String(p.cat).begins_with("lock")).size()
	check(once == 1, "the board comes down on the ledge once: %d" % once)
	rp.toggle()
	rp.toggle()
	rp.set_speed(2)
	rp.set_speed(0)
	await _go(s, 0.1)
	check(s.sound.played.filter(func(p): return String(p.cat).begins_with("lock")).size() == 1, "and not again because it was stopped in the middle")
	rp.stop()


func _follow(s: Session) -> ArtStub:
	var art := ArtStub.new()
	holder.add_child(art)
	var f: Node = (load("res://src/art/follow.gd") as GDScript).new()
	f.art = art
	f.session = s
	f.name = "Follow"
	art.add_child(f)
	return art


func test_what_stands_still_stirs_nothing_up() -> void:
	var s := await _session()
	await _grinds(s, 2)
	var art := _follow(s)
	var lock: float = _times(s, "lock")[0]
	var rp := s.replay
	check(rp.start(_piece(lock - 0.8, lock + 2.0)), "it can be seen")
	var dust: Array = []
	for k in 3:
		rp.restart()
		rp.set_speed(k)
		art.fx.dust = 0.0
		for i in 900:
			await tree.process_frame
			if rp.now >= rp.t1 - 0.02:
				break
		dust.append(snappedf(art.fx.dust, 0.001))
	info["dust_s"] = dust
	check(dust[0] > 0.6, "a grind throws dust: %s" % str(dust))
	check(absf(dust[1] - dust[0]) < 0.12 and absf(dust[2] - dust[0]) < 0.12, "as much of it at any speed: %s" % str(dust))
	# stopped in the middle of it
	rp.restart()
	rp.set_speed(0)
	rp.seek(lock + 0.4)
	await _go(s, 0.1)
	rp.toggle()
	await _go(s, 0.1)
	art.fx.dust = 0.0
	await _go(s, 1.0)
	check(s.film.ghost.state == SkaterSim.S.GRIND and art.fx.dust == 0.0, "stopped, none: %.3f s" % art.fx.dust)
	# gone through by hand it has no pace of its own
	for i in 20:
		rp.scrub(-1.0, 0.1)
		await tree.process_frame
	check(art.fx.dust == 0.0, "nor while somebody turns it by hand: %.3f s" % art.fx.dust)
	rp.stop()


## The last picture stands for a moment: nothing of it is heard, and it is dark before it begins again, all the way.
func test_the_last_picture_is_quiet_and_the_dark_has_no_hole() -> void:
	var s := await _session()
	await _go(s, 5.0)
	s.hold(true)
	var rp := s.replay
	check(rp.start(rp.last_clip(1.6)), "it can be seen")
	var loud := 0
	var stood := 0
	var rolled := -80.0
	var hole: Array = []
	var rounds := 0
	var was := rp.now
	for i in 60 * 6:
		await tree.process_frame
		if rp.now < was - 0.2:
			rounds += 1
		was = rp.now
		if rp.now >= rp.t1:
			stood += 1
			if stood > 12 and s.sound.roll_db() > -60.0:
				loud += 1
		else:
			stood = 0
			rolled = maxf(rolled, s.sound.roll_db())
		if rp.now - rp.t0 < 0.04 and rp.dark < 0.6:
			hole.append([i, snappedf(rp.now - rp.t0, 0.001), snappedf(rp.dark, 0.01)])
	check(rounds >= 1, "it has gone round: %d" % rounds)
	check(rolled > -30.0, "(the wheels are heard while he rolls: %.1f dB)" % rolled)
	check(loud == 0, "under the last picture no wheel rolls on: %d pictures" % loud)
	check(hole.is_empty(), "no picture of it stands in the middle of the dark: %s" % str(hole))
	# gone back to its beginning by hand it is there to be seen
	rp.seek(rp.t0)
	rp.by_hand = true
	await tree.process_frame
	check(rp.dark == 0.0, "by hand it is never dark: %.2f" % rp.dark)
	rp.by_hand = false
	rp.stop()


## A run that ends while he lies there, or a pause in a fall: the fall waits too, and in the picture he is who he was.
func test_a_fall_waits_behind_it() -> void:
	var s := await _session()
	await _go(s, 4.0)
	s.ext = Callable()
	s.listening = false
	s.sim._bail("Test")
	await _go(s, 0.4)
	check(s.fall.active, "he falls")
	var art := _follow(s)
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "it can be seen")
	var t := s.fall.t
	var rolled := 0
	for i in 120:
		await tree.process_frame
		var g := s.film.ghost
		rolled += int(g.state == SkaterSim.S.RIDE and g.grounded and g.vel.length() > 1.0)
	check(s.fall.active and s.fall.t == t, "the fall waits: %.3f s, %.3f s" % [t, s.fall.t])
	check(rolled > 20 and art.moved > rolled * 0.8, "he is seen rolling in %d pictures, and the leaves know it: %d" % [rolled, art.moved])
	# lying down he stirs nothing
	rp.seek(rp.t1 - 0.1)
	await _go(s, 0.05)
	art.moved = 0
	rp.set_speed(2)
	await _go(s, 0.2)
	check(s.film.down and art.moved == 0, "where he lies in it he does not roll: %d" % art.moved)
	rp.stop()
	check(s.running, "it goes on")
	await _go(s, 0.2)
	check(s.fall.t > t, "from where it was: %.3f s" % s.fall.t)
	# and from a pause in the middle of it
	s.hold(true)
	t = s.fall.t
	check(rp.start(rp.last_clip(20.0)), "from the pause")
	await _go(s, 0.5)
	rp.stop()
	await _go(s, 0.2)
	check(not s.running and s.fall.t == t, "back to the pause: %.3f s, %.3f s" % [t, s.fall.t])
	s.hold(false)
	await _go(s, 0.2)
	check(s.fall.t > t, "until it goes on")


func test_water_is_water_again() -> void:
	var s := await _session()
	check(is_same(s.film.ghost.water, s.sim.water), "the same water is there in it")
	await _go(s, 5.0)
	s.hold(true)
	var art := _follow(s)
	# a sheet of it at the height of his hips: he comes down into it from every jump
	s.film.ghost.water = [{"name": "Test", "level": 0.95, "min": [-90.0, -90.0], "max": [90.0, 90.0]}]
	var rp := s.replay
	check(rp.start(rp.last_clip(20.0)), "it can be seen")
	await _go(s, 4.5)
	check(art.fx.splashes > 0, "what falls into it goes in: %d" % art.fx.splashes)
	rp.stop()


# ---- the log ------------------------------------------------------------------------------------------

## A trick that comes down after the time is up opens a line, banks it and ends the run at once: it began when it did.
func test_a_line_that_is_open_for_no_time_at_all() -> void:
	late = 300
	# (out on the open: since a jump takes 0.60 s the bot's LOCK comes down on the long ledge, and nobody balances it there)
	var s := await _session({"pos": [-7.0, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0})
	s.score.on_event({"e": "lock", "type": "5050", "fs": false, "group": 3, "pos": s.sim.pos, "t": 0.0})
	s.score.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": 3})
	await _go(s, 0.1)
	s.score.bank()
	await _go(s, 0.1)
	check(s.run_log.lines.size() == 1, "a line at the beginning")
	for i in 400:
		await tree.process_frame
		if s.sim.state == SkaterSim.S.AIR and s.sim.air_t > 0.12:
			break
	s.score.time_left = 0.02
	await _go(s, 1.6)
	var L: Array = s.run_log.lines
	check(s.score.over and L.size() == 2, "the trick that was in the air is a line, and the run is over: %s" % str(L.map(func(l): return [l.value, l.begin, l.end])))
	if L.size() < 2:
		return
	check(not (L[1].items as Array).is_empty() and float(L[1].begin) > float(L[1].items[0].at) - 1.5, "it began with it: begun %.2f, trick %.2f, ended %.2f" % [L[1].begin, L[1].items[0].at if not (L[1].items as Array).is_empty() else -1.0, L[1].end])
	check(float(L[1].begin) > 2.0, "not with the one before: %.2f" % float(L[1].begin))
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	check(s.run_log._begin == 0.0 and s.run_log.lines.is_empty(), "and none of it is left for the next run: %.2f" % s.run_log._begin)


## Worth nothing is nothing to look at; and what was skated is kept as it was as long as the page with the results is there.
func test_what_is_not_worth_it() -> void:
	var s := await _session()
	s.run_log.lines.append({"items": [], "spots": [], "value": 0, "base": 0, "mult": 1, "lost": false, "why": "", "cause": "", "begin": 0.0, "end": 0.1, "number": 0})
	s.run_log.lines.append({"items": [], "spots": [], "value": 0, "base": 0, "mult": 1, "lost": true, "why": "", "cause": "", "begin": 0.0, "end": 0.1, "number": -1})
	check(s.run_log.best().is_empty() and s.run_log.best_lost().is_empty(), "a line worth nothing is no best line")
	await _go(s, 1.0)
	var k := s.film.size()
	check(k > 30, "what is drawn is kept")
	s.film.closed = true
	await _go(s, 0.5)
	check(s.film.size() == k, "until it is closed: %d, %d" % [k, s.film.size()])
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	await _go(s, 0.5)
	check(not s.film.closed and s.film.size() > 10, "a new run is a new film")
