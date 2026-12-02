extends SceneTree
## The best line of a run skated again on the result page: the same line to the centimetre, seen from where it can be seen,
## and nothing of it counts.
##   godot --headless --fixed-fps 60 --path game -s res://tests/replay_test.gd -- [--stage lot] [--run ABS.json] [--json ABS.json]
## Written before the replay. Any engine or script error on the way fails it.
## (It counted in ticks while the replay worked the run out a second time. The replay is a film of what was drawn now, so it counts
## in seconds: the same centimetre, and of chest and board too; and what stands before the lens.)

class Ears:
	extends Logger
	var errors: Array[String] = []
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		errors.append("%s:%d %s %s" % [file, line, code, rationale])
	func _log_message(message: String, error: bool) -> void:
		pass

var main: Node
var drive: Node
var ears := Ears.new()
var fails: Array[String] = []
var info := {}
var n := 0


func _initialize() -> void:
	OS.add_logger(ears)
	_run.call_deferred()


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func check(c: bool, msg: String) -> void:
	print(("ok    " if c else "FAIL  ") + msg)
	if not c:
		fails.append(msg)


func frames(k: int) -> void:
	for i in k:
		await process_frame


func tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await frames(hold)
	drive.send_key(k, false)
	await frames(2)


func until(mode: String, limit: int) -> bool:
	for i in limit:
		if main.drive_state().mode == mode:
			return true
		await process_frame
	return false


## Tricks for whoever has no tape: pops, flips and locks, a little different each time.
func _bot(inp: SimInput, _dt: float) -> void:
	var t := n / 120.0
	var k := fmod(t, 3.1)
	inp.clear()
	inp.pop = k > 0.4 and k < 0.8
	# (who lies presses twice, since Nov 27, to be put back on his board: with one press he got up by himself, four seconds later, and the run of 24
	# seconds had no line that was not lost)
	if main.session.sim.state == SkaterSim.S.BAIL:
		inp.pop = k > 0.4 and k < 0.5 or k > 0.55 and k < 0.65
	inp.flip = k > 0.86 and k < 1.0 and int(t / 3.1) % 2 == 0
	inp.lock = k > 1.0 and k < 1.9
	inp.x = 0.55 * sin(t * 0.8)
	inp.right = int(t / 3.1) % 3 == 1 and k > 0.9 and k < 1.1


func _run() -> void:
	await process_frame
	drive = root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", opt("stage", "lot"))
	main.set("save_scores", false)
	root.add_child(main)
	check(await until("title", 3000), "reaches the title")
	await frames(20)
	var s = main.session
	var rp: Replay = s.replay
	check(rp != null, "there is a replay")
	if rp == null:
		_end()
		return
	# --- a run; of every picture of it: where he was, his chest, his board, as they were drawn
	var tape := opt("run", "")
	if tape != "":
		main.play_tape(tape)
		main.tape_wait = -1.0
	else:
		main.go("run")
		s.ext = _bot
		main.test_clock(float(opt("secs", "24")))
	var film: Film = s.film
	var drawn: Array = []        # [t, chest, board] of every picture
	var places: Array = []       # [t, where the simulation is in the picture of t]
	for i in 60 * 140:
		await process_frame
		if main.mode != "run":
			break
		n = s.ticks
		if s.score.over:
			continue
		# (the picture of this turn is not drawn yet: body and board stand as in the last one, the simulation has gone on)
		if film.size() > 0 and (drawn.is_empty() or film.last_t() > drawn[-1][0]) and s.running:
			var an: RiderAnimator = s.anim
			drawn.append([film.last_t(), (an.skel.global_transform * an.skel.get_bone_global_pose(an.rig.idx[RiderRig.CHEST])).origin, an.board.global_position])
		places.append([(s.ticks - 1 + Engine.get_physics_interpolation_fraction()) / 120.0, s.sim.pos])
	s.ext = Callable()
	check(await until("result", 60 * 10), "the run ends on the result page")
	var best: Dictionary = s.score.best
	info["best"] = int(best.get("value", 0))
	info["tricks"] = best.get("items", []).map(func(i): return "%s @%.2f" % [i.name, i.get("at", -1.0)])
	check(int(best.get("value", 0)) > 0, "there is a best line: %d" % int(best.get("value", 0)))
	await frames(3)
	check(rp.on, "it is shown again")
	if not rp.on:
		_end()
		return
	check(int(rp.clip.line.value) == int(best.value) and rp.items.size() == best.items.size(), "and it is that line, with every trick of it: %d, %d of %d" % [int(rp.clip.line.value), rp.items.size(), best.items.size()])
	check(rp.t0 <= float(rp.items[0].at) - 0.2, "from before its first trick (%.2f s)" % (float(rp.items[0].at) - rp.t0))
	info["from_to"] = [snappedf(rp.t0, 0.01), snappedf(rp.t1, 0.01)]
	var total: int = s.score.total
	var lines: int = s.score.lines.size()
	var feed: int = s.score.feed.size()
	# --- all the way round and into the second showing
	var seen := 0
	var worst := 0.0
	var bails := 0
	var cuts := 0
	var bad_cut := 0
	var shot := -1
	var hidden := 0
	var pics := 0
	var inside := 0
	var before := 0
	var edge := 0.0
	var wq := WorldQuery.new(main.get_world_3d())
	var loops := 0
	var last_at := rp.now
	var di := 0
	for i in int((rp.t1 - rp.t0) * 2.0 * 60.0) + 600:
		await process_frame
		if not rp.on:
			break
		if rp.now < last_at:
			loops += 1
			di = 0
			if loops >= 2:
				break
		last_at = rp.now
		if film.down or s.sim.state == SkaterSim.S.BAIL:
			bails += 1
		# where he was then: between the two pictures of the run
		while di + 1 < places.size() and places[di + 1][0] <= rp.now:
			di += 1
		if di + 1 < places.size() and places[di][0] <= rp.now and places[di + 1][0] - places[di][0] < 0.05:
			var u: float = (rp.now - places[di][0]) / (places[di + 1][0] - places[di][0])
			worst = maxf(worst, (places[di][1] as Vector3).lerp(places[di + 1][1], u).distance_to(s.sim.pos))
			seen += 1
		var c: Camera3D = root.get_camera_3d()
		if c == null:
			continue
		pics += 1
		if rp.shot != shot:
			if shot >= 0 and rp.shot > shot:
				cuts += 1
				if film.state_at(rp.now) != SkaterSim.S.RIDE:
					bad_cut += 1
			shot = rp.shot
			continue
		if wq.touch(c.global_position, 0.10):
			inside += 1
		# nothing but the ground within a metre and a half of a lens that was placed
		if rp.shots[rp.shot].kind != "skated" and i % 10 == 0:
			before += int(_before(wq, c))
		var chest: Vector3 = s.anim.global_transform * s.anim.rig.bone_global(RiderRig.CHEST).origin
		var v := c.global_transform.affine_inverse() * chest
		var half := tan(deg_to_rad(c.fov) * 0.5)
		var out := maxf(absf(v.y / -v.z) / half, absf(v.x / -v.z) / (half * 16.0 / 9.0)) if v.z < -0.1 else 9.0
		edge = maxf(edge, out)
		if out > 0.92 or wq.ray(c.global_position, chest):
			hidden += 1
	info["shots"] = rp.shots.map(func(x): return {"s": snappedf(x.to - x.from, 0.01), "kind": x.kind, "seen": snappedf(x.get("seen", 0.0), 0.01), "fov": snappedf(x.get("fov", 0.0), 0.1)})
	info["worst_m"] = snappedf(worst, 0.0001)
	info["pictures"] = pics
	info["not_seen"] = hidden
	info["cuts"] = cuts
	info["edge"] = snappedf(edge, 0.01)
	info["before_the_lens"] = before
	check(seen > 60 and worst < 0.01, "it is the same line: %.4f m off at worst over %d pictures" % [worst, seen])
	check(bails == 0, "without a fall (%d)" % bails)
	check(loops >= 1, "and again from its beginning (%d)" % loops)
	check(hidden <= pics / 40, "the skater is in the picture and nothing in front: %d of %d not" % [hidden, pics])
	check(inside == 0, "no camera in a wall (%d)" % inside)
	check(before == 0, "nothing stands within a metre and a half of the lens (%d)" % before)
	check(bad_cut == 0, "cut only while he rolls (%d of %d not)" % [bad_cut, cuts])
	check(s.score.total == total and s.score.lines.size() == lines and s.score.feed.size() == feed, "nothing of it counts: %d, %d lines" % [s.score.total, s.score.lines.size()])
	# --- picture by picture: chest and board are where they were drawn
	var worst_b := 0.0
	var n_b := 0
	for d: Array in drawn:
		if d[0] >= rp.t0 and d[0] <= rp.t1:
			rp.seek(d[0])
			rp.paused = true
			film.show(d[0], 0.0)
			var an: RiderAnimator = s.anim
			worst_b = maxf(worst_b, ((an.skel.global_transform * an.skel.get_bone_global_pose(an.rig.idx[RiderRig.CHEST])).origin).distance_to(d[1]))
			worst_b = maxf(worst_b, an.board.global_position.distance_to(d[2]))
			n_b += 1
	info["worst_body_m"] = snappedf(worst_b, 0.0001)
	check(n_b > 60 and worst_b < 0.01, "chest and board as they were drawn: %.4f m off at worst over %d pictures" % [worst_b, n_b])
	rp.restart()
	# --- watch it: the page goes, Esc brings it back
	await tap("s")
	await tap("enter")
	check(await until("watch", 30), "Watch it clears the page")
	await frames(40)
	check(rp.on, "it goes on")
	await tap("esc")
	check(await until("result", 30), "Esc brings the page back")
	var runs: int = main.scores.runs
	await frames(20)
	check(int(main.scores.runs) == runs, "and the run is counted once")
	# --- again, in one press, clean
	while main.screens.sel != 0:
		await tap("w")
	await frames(12)
	await tap("enter")
	check(await until("run", 30), "again, in one press")
	await frames(6)
	check(not rp.on and s.score.total == 0 and s.score.time_left > 119.0, "a clean run: %d points, %.1f s" % [s.score.total, s.score.time_left])
	check(root.get_camera_3d() == s.cam and s.sim != film.ghost and s.sound.sim == s.sim, "the filmer's camera is back, and the skater himself")
	print(info)
	_end()


## Is anything but the ground in the picture within 1.5 m of the lens?
func _before(wq: WorldQuery, c: Camera3D) -> bool:
	var hh := tan(deg_to_rad(c.fov) * 0.5)
	var hw := hh * 16.0 / 9.0
	var x := c.global_transform
	for i in 9:
		for j in 7:
			var d := (-x.basis.z + x.basis.x * ((-0.92 + 1.84 * i / 8.0) * hw) + x.basis.y * ((-0.88 + 1.76 * j / 6.0) * hh)).normalized()
			if wq.ray(x.origin, x.origin + d * 1.45) and not (wq.hit_n.y > 0.6 and wq.hit_pos.y < x.origin.y - 0.1):
				return true
	return false


func _end() -> void:
	for e in ears.errors:
		print("      error: ", e)
	check(ears.errors.is_empty(), "no errors logged (%d)" % ears.errors.size())
	var js := opt("json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"failed": fails, "errors": ears.errors, "info": info}, "  "))
		fa.close()
	print("%d failed" % fails.size())
	Buses.leave(self, 1 if fails.size() > 0 else 0)
