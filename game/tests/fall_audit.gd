extends SceneTree
## Falls as they are drawn, on the real level: no bone through a wall or a step, nobody floating, nobody hovering while he gets up,
## no jump from one picture to the next.
##   godot --headless --fixed-fps 60 --path game -s res://tests/fall_audit.gd -- [--json ABS.json] [--tapes A,B,...] [--secs 25] [--seeds 1] [--only N] [--show]
## Written before anything of it was mended (the first critic saw heads in stairs, bodies folded into walls, hanging, hovering).
## The falls are those of the tapes given, or those of a clumsy rider from every start.

const SEG := [
	["back", RiderRig.HIPS, RiderRig.UCHEST], ["neck", RiderRig.UCHEST, RiderRig.HEAD],
	["upper arm", RiderRig.LUA, RiderRig.LLA], ["upper arm", RiderRig.RUA, RiderRig.RLA],
	["forearm", RiderRig.LLA, RiderRig.LH], ["forearm", RiderRig.RLA, RiderRig.RH],
	["thigh", RiderRig.LUL, RiderRig.LLL], ["thigh", RiderRig.RUL, RiderRig.RLL],
	["shin", RiderRig.LLL, RiderRig.LF], ["shin", RiderRig.RLL, RiderRig.RF],
]
const CROWN := Vector3(0, 0.16, 0.02)    # from the head bone to the top of the head, at rest
const THROUGH := 0.04                    # metres of a bone on the wrong side that can be seen
const FLOAT := 0.07                      # the trunk this far off anything, at rest
const HOVER := 0.06                      # the lowest of him this far off the ground while he gets up
const SUNK := 0.06

var session: Session
var rng := RandomNumberGenerator.new()
var plan := {}
var falls: Array = []
var cur := {}


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


## Somebody who rides at things.
func _bot(inp: SimInput, dt: float) -> void:
	var sim := session.sim
	plan.t = float(plan.get("t", 0.0)) - dt
	if plan.t <= 0.0:
		plan = {"t": rng.randf_range(0.4, 1.6), "age": 0.0, "steer": rng.randf_range(-1.0, 1.0) if rng.randf() < 0.55 else 0.0, "pop": rng.randf() < 0.5, "hold": rng.randf_range(0.05, 0.35),
			"flip": rng.randf() < 0.4, "late": rng.randf_range(0.02, 0.5), "lock": rng.randf() < 0.4, "turn": rng.randi_range(-1, 1), "grab": rng.randf() < 0.2}
	plan.age = float(plan.age) + dt
	inp.clear()
	inp.y = 1.0
	if sim.state == SkaterSim.S.BAIL:
		return
	inp.x = plan.steer
	if sim.state == SkaterSim.S.RIDE:
		inp.pop = plan.pop and plan.age < plan.hold
	elif sim.state == SkaterSim.S.AIR:
		inp.flip = plan.flip and sim.air_t > 0.03 and sim.air_t < float(plan.late)
		inp.grab = plan.grab and sim.air_t > 0.05
		inp.lock = plan.lock
		inp.left = plan.turn < 0
		inp.right = plan.turn > 0
	elif sim.state == SkaterSim.S.GRIND:
		inp.lock = true
		inp.x = plan.steer


func _joint(i: int) -> Vector3:
	return session.anim.global_transform * (session.anim.rig.g[i] as Transform3D).origin


func _crown() -> Vector3:
	var g: Transform3D = session.anim.rig.g[RiderRig.HEAD]
	var r: Transform3D = session.anim.rig.rest_g[RiderRig.HEAD]
	return session.anim.global_transform * (g * (r.basis.inverse() * CROWN))


## Free room round a point, up to r.
func _room(p: Vector3, r: float) -> float:
	var wq := session.sim.wq
	if not wq.touch(p, r):
		return r
	return p.distance_to(wq.hit_pos)


func _worse(k: String, v: float, f: int) -> void:
	if not cur.worst.has(k):
		cur.worst[k] = [0, 0.0, f]
	cur.worst[k][0] += 1
	if v > cur.worst[k][1]:
		cur.worst[k][1] = v
		cur.worst[k][2] = f


func _look(f: int) -> void:
	var fall := session.fall
	var sim := session.sim
	var wq := sim.wq
	if cur.is_empty():
		cur = {"why": fall.why, "at": [snappedf(sim.pos.x, 0.01), snappedf(sim.pos.y, 0.01), snappedf(sim.pos.z, 0.01)], "v": snappedf(sim.bail_vel.length(), 0.1), "from": f, "worst": {}, "rose": false, "last": Vector3.INF, "lv": Vector3.ZERO, "still": 0.0}
	cur.frames = f - int(cur.from)
	cur.stays = fall.stays if not cur.rose else ""
	if fall.slow > 0.06 and fall.t > 0.6 and not cur.has("rest"):
		cur.rest = snappedf(fall.t, 0.01)
	if fall.slow <= 0.0:
		cur.erase("rest")
	cur.lies = [snappedf(fall.part_pos(0).x, 0.01), snappedf(fall.part_pos(0).y, 0.01), snappedf(fall.part_pos(0).z, 0.01)]
	# bones on both sides of a surface
	for s: Array in SEG:
		var a := _joint(s[1])
		var b := _joint(s[2]) if s[0] != "neck" else _crown()
		if wq.ray(a, b):
			var d := minf(a.distance_to(wq.hit_pos), b.distance_to(wq.hit_pos))
			if d > THROUGH:
				if "--trace" in OS.get_cmdline_user_args():
					print("   f%d %s d %.2f rise_t %.2f n (%.2f %.2f %.2f) at (%.2f %.2f %.2f) a (%.2f %.2f %.2f) b (%.2f %.2f %.2f) pelvis v %.2f" % [f, s[0], d, fall.rise_t if fall.rising else -1.0, wq.hit_n.x, wq.hit_n.y, wq.hit_n.z, wq.hit_pos.x, wq.hit_pos.y, wq.hit_pos.z, a.x, a.y, a.z, b.x, b.y, b.z, fall.bodies[0].linear_velocity.length()])
				_worse(s[0] + (" rising" if fall.rising else ""), d, f)
	var hips := _joint(RiderRig.HIPS)
	# a wall between where the hips were and where they are
	if cur.last != Vector3.INF:
		var m: Vector3 = hips - cur.last
		if m.length() > 0.004 and wq.ray(cur.last, hips):
			_worse("hips through", m.length(), f)
		var jump: float = (m - (cur.lv as Vector3)).length()
		if f - int(cur.from) > 2 and jump > 0.05 + 0.06:
			_worse("jump", jump, f)
		cur.lv = m
	cur.last = hips
	if fall.rising:
		cur.rose = true
		if fall.rise_t > Fall.RISE_IN:
			var low := 9.0
			var deep := 0.0
			for i: int in [RiderRig.LF, RiderRig.RF, RiderRig.LT, RiderRig.RT, RiderRig.LLL, RiderRig.RLL, RiderRig.LH, RiderRig.RH, RiderRig.HIPS]:
				var p := _joint(i)
				var r: float = {RiderRig.LF: 0.075, RiderRig.RF: 0.075, RiderRig.LT: 0.02, RiderRig.RT: 0.02, RiderRig.HIPS: 0.105}.get(i, 0.045)
				if wq.ray(p + Vector3.UP * 0.35, p - Vector3.UP * 1.5):
					low = minf(low, p.y - r - wq.hit_pos.y)
					deep = maxf(deep, wq.hit_pos.y - p.y + r if i in [RiderRig.LF, RiderRig.RF, RiderRig.LLL, RiderRig.RLL, RiderRig.HIPS] else 0.0)
			if low > HOVER:
				_worse("hovers", low, f)
			if deep > SUNK:
				_worse("sunk", deep, f)
	else:
		var v := maxf(fall.bodies[0].linear_velocity.length(), fall.bodies[1].linear_velocity.length())
		cur.still = float(cur.still) + 1.0 / 60.0 if v < 0.35 else 0.0
		if cur.still > 0.25:
			var g := minf(_room(hips, 0.6) - 0.115, _room(_joint(RiderRig.UCHEST), 0.6) - 0.125)
			if g > FLOAT:
				_worse("floats", g, f)


func _over(f: int) -> void:
	if cur.is_empty():
		return
	cur.erase("last")
	cur.erase("lv")
	cur.erase("still")
	cur.to = f
	falls.append(cur)
	if not cur.rose and "--show" in OS.get_cmdline_user_args():
		print("   stays down (%s): %s lies %s  f%d-%d  at rest from %s" % [cur.stays, cur.why, cur.lies, cur.from, f, cur.get("rest", "never")])
	if cur.worst.size() > 0 and "--show" in OS.get_cmdline_user_args():
		print("%-24s at %s v %.1f  f%d-%d rose %s  %s" % [cur.why, cur.at, cur.v, cur.from, f, cur.rose, cur.worst])
	cur = {}


func _run() -> void:
	await process_frame
	var stage := LevelStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	var plays: Array = []
	if _arg("--tapes", "") != "":
		for p in _arg("--tapes", "").split(","):
			plays.append([p.get_file(), p])
	else:
		for s in int(_arg("--seeds", "1")):
			for sp in stage.meta.spawns:
				plays.append(["%s %d" % [sp.id, s], sp, s])
	var one := int(_arg("--only", "-1"))
	for k in plays.size():
		if one >= 0 and k != one:
			continue
		var pl: Array = plays[k]
		var n := int(float(_arg("--secs", "25")) * 60.0)
		if pl[1] is String:
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pl[1]))
			session.begin(d.at, float(d.seconds))
			session.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
			n = session.playing.size() / 6
		else:
			rng.seed = hash(pl[1].id) + int(pl[2]) * 977 + 13
			session.begin(pl[1], 9999.0)
			session.listening = false
			session.ext = _bot
		var was := falls.size()
		for f in n:
			await process_frame
			if session.fall.active and session.sim.state == SkaterSim.S.BAIL:
				_look(f)
			else:
				_over(f)
		_over(n)
		for i in range(was, falls.size()):
			falls[i].play = pl[0]
	var sum := {}
	var bad := 0
	var rose := 0
	var down := {}
	for q: Dictionary in falls:
		if q.worst.size() > 0:
			bad += 1
		rose += int(q.rose)
		if not q.rose:
			down[q.stays] = int(down.get(q.stays, 0)) + 1
		for w: String in q.worst:
			if not sum.has(w):
				sum[w] = [0, 0, 0.0, ""]
			sum[w][0] += 1
			sum[w][1] += q.worst[w][0]
			if q.worst[w][1] > sum[w][2]:
				sum[w][2] = snappedf(q.worst[w][1], 0.001)
				sum[w][3] = "%s f%d %s %s" % [q.play, q.worst[w][2], q.why, q.at]
	print("\n%d falls, %d with something wrong; he got up by himself in %d; stayed down for %s" % [falls.size(), bad, rose, down])
	var ks := sum.keys()
	ks.sort_custom(func(a, b): return sum[a][0] > sum[b][0])
	for w: String in ks:
		print("  %-18s %3d falls %5d frames  worst %.2f m  %s" % [w, sum[w][0], sum[w][1], sum[w][2], sum[w][3]])
	var js := _arg("--json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"falls": falls, "sum": sum, "bad": bad}, " "))
		fa.close()
	quit(0)
