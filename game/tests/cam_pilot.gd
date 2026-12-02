extends SceneTree
## The screen pilot: somebody who steers by the picture and by nothing else. He has a place to go to, sees where it is in the picture, and presses A or D by which side of the
## middle it is on, W to go on, S where he is about to pass it; he is late by a tenth to a quarter of a second, as people are. How often does he get there, how long does he
## steer the wrong way, how often does the picture turn the other way than he steers? (Ryan, Nov 29, on m48: "when you're trying to turn right, sometimes the camera turns the
## opposite direction ... I'm not able to do it".)
##   godot --headless --path game -s res://tests/cam_pilot.gd -- [--cams "NAME=ABS.gd+VAR=VALUE,..."] [--shard 0/3] [--json ABS.json] [--secs 140] [--show 12] [--trace TRIAL:FROM-TO] [--law "0.5:0.35:1:0"] [--pad] [--hands 1 (other hands)] [--reads 0.5 (he sees which way he himself goes, too, not only what the picture looks at)]
## (a law after a camera's name: NAME=ABS.gd+law=0.5:0.35:1:0. --feel LAW,LAW: how long it takes to turn 60 degrees at 6 m/s and to turn round at 4, on a plane)
## Every trial is a place (the 18 starts and ten places each on foot of plaza, steps, basin, spillway, yard and hall) and a place to go to, 12 to 30 m off over ground that can be
## ridden straight, one before him, one to a side, one behind him. How long it takes is measured by a pilot who knows the true direction, with the same hands (a trial he does not
## end is none). No body: where it would be is what t62 takes.

const DT := 1.0 / 60.0
const ASPECT := 16.0 / 9.0
const DEAD := 0.12                # halves of the picture's width: that near the middle is straight on
const THERE := 1.6                # m: he is there
const TURNS := 20.0               # degrees a second: the picture turns
const ZONES := {"plaza": "plaza", "doubleset": "steps", "basin": "basin", "spillway": "spillway", "forecourt": "yard", "hall": "hall"}

var stage: LevelStage
var reads := 0.0
var sim: SkaterSim
var cams: Array = []              # [name, script, {var: value}]
var rows := {}                    # cam name -> {counts}
var worst := {}                   # cam name -> Array
var trials: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	await process_frame
	if _arg("--feel", "") != "":
		await _feel()
		quit(0)
		return
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	sim = SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), stage.edges)
	sim.water = stage.meta.get("water", [])
	var named: Dictionary = stage.meta.get("groups", {})
	for k: String in named:
		sim.kinds[int(k)] = String(named[k].get("kind", ""))
	for c in _arg("--cams", "now").split(",", false):
		var vals := {}
		var p := c.split("+")
		var law := _arg("--law", "")
		reads = float(_arg("--reads", "0"))
		for kv in p.slice(1):
			if kv.begins_with("law="):
				law = kv.get_slice("=", 1)
			else:
				vals[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
		var nm := p[0].get_slice("=", 0)
		var file := p[0].get_slice("=", 1) if p[0].contains("=") else ""
		var s: GDScript = load("res://src/cam/filmer_cam.gd")
		if file != "":
			s = GDScript.new()
			s.source_code = FileAccess.get_file_as_string(file).replace("class_name FilmerCam\n", "")
			s.reload()
		cams.append([nm, s, vals, law])
		rows[nm] = {}
		worst[nm] = []
	if _arg("--route", "") != "":
		for r in _arg("--route", "").split(",", false):
			for k in 16:
				if _route(r, k):
					break
		quit(0)
		return
	_make_trials()
	var sh := _arg("--shard", "0/1").split("/")
	var secs := float(_arg("--secs", "140"))
	var done := 0
	var left := 0
	for i in trials.size():
		if _arg("--only", "") != "" and not str(i) in _arg("--only", "").split(","):
			continue
		if i % int(sh[1]) != int(sh[0]):
			continue
		if (Time.get_ticks_msec() - t0) * 0.001 > secs:
			left += 1
			continue
		_trial(i)
		done += 1
	print("%d trials%s, %.0f s" % [done, " (%d not done: no time)" % left if left > 0 else "", (Time.get_ticks_msec() - t0) * 0.001])
	report()
	if _arg("--json", "") != "":
		var f := FileAccess.open(_arg("--json", ""), FileAccess.WRITE)
		f.store_string(JSON.stringify(rows, " "))
		f.close()
	quit(0)


## How long it takes him to turn, with a law and without.
func _feel() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -200, 200, 200)
	k.commit()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	es.build()
	sim = SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), es)
	print("%-30s %26s %26s %26s %26s %26s" % ["law", "60 deg at 6 m/s", "60 deg at 3 m/s", "round at 4 m/s", "round at 2 m/s", "a tap of 0.1 s at 4 m/s"])
	var base := {}
	for law: String in PackedStringArray(["-"]) + _arg("--feel", "").split(",", false):
		var row: Array = []
		for c: Array in [[60.0, 6.0, 9.0], [60.0, 3.0, 9.0], [179.0, 4.0, 9.0], [179.0, 2.0, 9.0], [999.0, 4.0, 0.1]]:
			sim.reset(Vector3(0, 0, 0), Vector3(0, 0, -1), c[1])
			var l := Law.read("" if law == "-" else law)
			var inp := SimInput.new()
			var was := sim.fwd
			var turned := 0.0
			var t := 0.0
			for f in 600:
				inp.clear()
				var x := 1.0 if t < float(c[2]) - 0.001 else 0.0
				inp.x = x if l == null else l.of(x, sim.vel.length(), true, DT)
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				t += DT
				turned += rad_to_deg(_right(was, sim.fwd))
				was = sim.fwd
				if turned >= float(c[0]) or t > 6.0:
					break
			row.append(turned if float(c[0]) > 500.0 else t)
		if law == "-":
			base = {"r": row}
		print("%-30s %26s %26s %26s %26s %26s" % [law, "%.2f s (%.2f)" % [row[0], row[0] / base.r[0]], "%.2f s (%.2f)" % [row[1], row[1] / base.r[1]], "%.2f s (%.2f)" % [row[2], row[2] / base.r[2]], "%.2f s (%.2f)" % [row[3], row[3] / base.r[3]], "%.0f deg (%.2f)" % [row[4], row[4] / base.r[4]]])


# --- where from, where to ------------------------------------------------------------------------------------------------------------------------------

func _ground(p: Vector3, from_up: float, down: float) -> Variant:
	if sim.wq.ray(p + Vector3.UP * from_up, p + Vector3.DOWN * down):
		return [sim.wq.hit_pos, sim.wq.hit_n]
	return null


func _wet(p: Vector3) -> bool:
	for w: Dictionary in sim.water:
		if p.x > w.min[0] and p.x < w.max[0] and p.z > w.min[1] and p.z < w.max[1] and p.y < float(w.level) + 0.05:
			return true
	return false


func _room(p: Vector3) -> bool:
	for k in 8:
		var d := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0)
		if sim.wq.ray(p + Vector3.UP * 0.6, p + Vector3.UP * 0.6 + d * 0.9):
			return false
	return not sim.wq.ray(p + Vector3.UP * 0.3, p + Vector3.UP * 2.1)


## Can it be ridden straight from a to b?
func _straight(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 0.4)
	var was := a
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		p.y = was.y
		var g: Variant = _ground(p, 0.6, 0.6)
		if g == null or (g[1] as Vector3).y < 0.80 or absf((g[0] as Vector3).y - was.y) > 0.30 or _wet(g[0]):
			return false
		for h: float in [0.35, 0.9]:
			if sim.wq.ray(was + Vector3.UP * h, (g[0] as Vector3) + Vector3.UP * h):
				return false
		was = g[0]
	return absf(was.y - b.y) < 0.35


## ... and with a metre and a half to either side of it, so that it is his hands that count and not what stands there?
func _open(a: Vector3, b: Vector3) -> bool:
	var r := (b - a).cross(Vector3.UP).normalized()
	for side: float in [-1.5, -0.8, 0.8, 1.5]:
		var g: Variant = _ground(a + r * side, 0.6, 0.6)
		var h: Variant = _ground(b + r * side, 0.6, 0.6)
		if g == null or h == null or not _straight(g[0], h[0]):
			return false
	return true


func _make_trials() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var from: Array = []
	for s: Dictionary in stage.meta.spawns:
		from.append([String(s.id), Vector3(s.pos[0], s.pos[1], s.pos[2]), Vector3(s.dir[0], s.dir[1], s.dir[2]).normalized(), 4.6])
	for z: Dictionary in stage.meta.zones:
		if not ZONES.has(z.name):
			continue
		var poly := PackedVector2Array()
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for a in z.area:
			var q := Vector2(a[0], a[1])
			poly.append(q)
			lo = lo.min(q)
			hi = hi.max(q)
		var got := 0
		for tries in 4000:
			if got >= 10:
				break
			var q := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
			if not Geometry2D.is_point_in_polygon(q, poly):
				continue
			var g: Variant = _ground(Vector3(q.x, 9.0, q.y), 0.0, 13.0)
			if g == null or (g[1] as Vector3).y < 0.98 or _wet(g[0]) or not _room(g[0]):
				continue
			var d := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
			if sim.wq.ray((g[0] as Vector3) + Vector3.UP * 0.5, (g[0] as Vector3) + Vector3.UP * 0.5 + d * 4.0):
				continue
			from.append(["%s %d" % [ZONES[z.name], got], g[0], d, 3.0])
			got += 1
	for s: Array in from:
		for k in 3:
			var a0: float = [0.15, 0.9, 2.0][k]
			var a1: float = [0.9, 2.0, 3.1][k]
			for tries in 60:
				var a := rng.randf_range(a0, a1) * (1.0 if rng.randf() < 0.5 else -1.0)
				var far := rng.randf_range(12.0, 30.0)
				var p: Vector3 = s[1] + (s[2] as Vector3).rotated(Vector3.UP, a) * far
				var g: Variant = _ground(Vector3(p.x, (s[1] as Vector3).y, p.z), 3.0, 3.5)
				if g == null or (g[1] as Vector3).y < 0.95 or _wet(g[0]) or not _room(g[0]) or not _straight(s[1], g[0]):
					continue
				var hands := RandomNumberGenerator.new()
				hands.seed = hash("%s %d %s" % [s[0], k, _arg("--hands", "0")])
				trials.append({"name": "%s %s" % [s[0], ["ahead", "aside", "behind"][k]], "pos": s[1], "dir": s[2], "speed": s[3], "to": g[0], "late": hands.randf_range(0.12, 0.25), "taps": hands.randf() < 0.5, "kind": ["ahead", "aside", "behind"][k], "open": _open(s[1], g[0])})
				break


# --- his hands -----------------------------------------------------------------------------------------------------------------------------------------

## What a key pressed for so long is worth of the stick: "A0:T1:A1:T2[:CAP:HELD[:CAP2]]": from A0 to A1 in T1 seconds, to 1 in T2 more; and no more than turns him CAP degrees a second,
## until it has been held for HELD seconds (0.4 s later: all of it, or CAP2 degrees a second).
class Law:
	var a0 := 0.5
	var t1 := 0.35
	var a1 := 1.0
	var t2 := 0.0
	var cap := 0.0
	var held := 9.0
	var cap2 := 999.0
	var t := 0.0
	var was := 0.0

	static func read(of: String) -> Law:
		if of == "":
			return null
		var l := Law.new()
		var p := of.split(":")
		l.a0 = float(p[0])
		l.t1 = float(p[1])
		l.a1 = float(p[2])
		l.t2 = float(p[3])
		if p.size() > 4:
			l.cap = float(p[4])
			l.held = float(p[5])
		if p.size() > 6:
			l.cap2 = float(p[6])
		return l

	func of(x: float, v: float, rides: bool, dt: float) -> float:
		if x == 0.0 or not rides:
			was = x
			t = 0.0
			return x
		t = t + dt if x == was else 0.0
		was = x
		var a := lerpf(a0, a1, t / maxf(t1, 0.01)) if t < t1 else lerpf(a1, 1.0, clampf((t - t1) / maxf(t2, 0.01), 0.0, 1.0))
		if cap > 0.0:
			var rate := minf(165.0, rad_to_deg(SkaterSim.GRIP / maxf(v, 0.1)))
			a = minf(a, lerpf(minf(cap / rate, 1.0), minf(cap2 / rate, 1.0), clampf((t - held) / 0.4, 0.0, 1.0)))
		return x * a


## What he presses, seen so late: `seen` is where the place was in the picture then (halves of its width, right is +; nothing seen of it: 2 or more).
class Hands:
	var late := 0.18
	var law: Law = null      # what a key is worth (none: the whole stick, at once)
	var pad_t := 0.0
	var pad_x := 0.0
	var steps := 0.0         # (--pad: a stick, not keys: so finely it is pushed)
	var rides := true
	var taps := false
	var q: Array = []
	var x := 0.0
	var t := 0.0
	var until := 0.0
	var rest := 0.0

	func press(inp: SimInput, seen: float, off: float, sp: float, dt: float) -> void:
		t += dt
		q.append([t, seen, off])
		while q.size() > 1 and float(q[1][0]) <= t - late:
			q.pop_front()
		var s: float = q[0][1]
		var d: float = q[0][2]
		var want := signf(s) if absf(s) > DEAD else 0.0
		if not taps:
			x = want
		elif t >= until:
			if x != 0.0 and absf(s) < 0.8:
				x = 0.0
				until = t + 0.13
			else:
				x = want
				until = t + (0.11 if want != 0.0 else 0.0)
		inp.clear()
		inp.x = x
		if steps > 0.0:
			# (pushed as far as it is off: no thumb is all or nothing)
			inp.x = signf(x) * clampf(ceilf(clampf(absf(s) * 1.3, 0.0, 1.0) / steps) * steps, 0.5, 0.8) if x != 0.0 else 0.0
			# (--law: what the game makes of a stick)
			pad_t = pad_t + dt if x != 0.0 and x == pad_x else 0.0
			pad_x = x
			if law != null and rides:
				inp.x *= AimHelp.most(pad_t, sp)
		elif law != null:
			inp.x = law.of(x, sp, rides, dt)
		# (he passes it: slower; it is not before him: no harder)
		if d < 6.0 and absf(s) > 0.7 and sp > 1.6 or absf(s) > 1.6 and sp > 2.5:
			inp.y = -1.0
		elif absf(s) < 0.9 or sp < 1.5:
			inp.y = 1.0


## How far b is to the right of a (rad, seen from above).
static func _right(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))


func _pts() -> PackedVector3Array:
	var p: Vector3 = sim.pos + sim.snap_off
	var u := sim.up
	var body := (u + Vector3.UP * 0.35).normalized() if u.y > 0.2 else u
	var f := sim.fwd
	return PackedVector3Array([p + body * 1.36 + f * 0.05, p + body * 1.08])


func _reset(tr: Dictionary) -> void:
	sim.reset(tr.pos, tr.dir, tr.speed)
	sim.events.clear()


## How long the one who knows the true direction needs (s, INF: he does not get there).
func _true_time(tr: Dictionary) -> float:
	_reset(tr)
	var h := Hands.new()
	h.late = tr.late
	h.steps = 0.1 if "--pad" in OS.get_cmdline_user_args() else 0.0
	h.taps = tr.taps
	var inp := SimInput.new()
	var far: float = (tr.to as Vector3).distance_to(tr.pos)
	for i in int((far / 2.0 + 7.0) / DT):
		var to: Vector3 = tr.to - sim.pos
		to.y = 0.0
		if to.length() < THERE and absf(sim.pos.y - tr.to.y) < 1.0:
			return i * DT
		var v := Vector3(sim.vel.x, 0, sim.vel.z)
		if v.length() < 0.4:
			v = Vector3(sim.fwd.x, 0, sim.fwd.z)
		h.press(inp, _right(v, to) / 0.8, to.length(), sim.vel.length(), DT)
		for k in 2:
			sim.tick(inp, DT * 0.5)
			sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			return INF
	return INF


func _put(r: Dictionary, k: String, v: float) -> void:
	if not r.has(k):
		r[k] = []
	(r[k] as Array).append(snappedf(v, 0.01))


func _cnt(r: Dictionary, k: String, v := 1.0) -> void:
	r[k] = float(r.get(k, 0.0)) + v


func _trial(i: int) -> void:
	var tr: Dictionary = trials[i]
	var best := _true_time(tr)
	if best == INF or best < 1.0:
		for c: Array in cams:
			_cnt(rows[c[0]], "no trial")
		return
	var trace := _arg("--trace", "")
	for c: Array in cams:
		var r: Dictionary = rows[c[0]]
		var cam: Camera3D = (c[1] as GDScript).new()
		for k: String in c[2]:
			cam.set(k, c[2][k])
		cam.set("sim", sim)
		cam.set("tube_of", stage.tube_at)
		if "room_of" in cam:
			cam.set("room_of", stage.room_at)
		root.add_child(cam)
		_reset(tr)
		cam.call("snap")
		var h := Hands.new()
		h.late = tr.late
		h.law = Law.read(c[3])
		h.steps = 0.1 if "--pad" in OS.get_cmdline_user_args() else 0.0
		h.taps = tr.taps
		var inp := SimInput.new()
		var there := -1.0
		var p0 := Vector3.ZERO
		var had := false
		var pressed_for := 0.0
		var press := 0.0
		var against := 0.0
		var own := 0.0
		var ways: Array = []          # which way he went in the last six tenths of a second
		var t := 0.0
		for f in int(minf(best * 2.0, 24.0) / DT):
			var pts := _pts()
			cam.set("tube", stage.tube_at(sim.pos))
			cam.call("update", DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			var fw := -cam.global_transform.basis.z
			fw.y = 0.0
			fw = fw.normalized()
			var rate := rad_to_deg(_right(p0, fw)) / DT if had else 0.0
			had = true
			p0 = fw
			var to: Vector3 = tr.to - sim.pos
			to.y = 0.0
			if to.length() < THERE and absf(sim.pos.y - tr.to.y) < 1.0:
				there = t
				break
			var at: Vector3 = cam.global_transform.affine_inverse() * ((tr.to as Vector3) + Vector3.UP * 0.3)
			var seen := 2.5 * (signf(at.x) if absf(at.x) > 0.01 else 1.0)
			if at.z < -0.2:
				seen = clampf(at.x / -at.z / (tan(deg_to_rad(cam.fov) * 0.5) * ASPECT), -2.5, 2.5)
			# (--reads 0.5: who sees which way he goes, and not only the picture, steers by that so far)
			if reads > 0.0 and Vector2(sim.vel.x, sim.vel.z).length() > 0.5:
				seen = lerpf(seen, clampf(_right(Vector3(sim.vel.x, 0, sim.vel.z), to) / 0.8, -2.5, 2.5), reads)
			h.rides = sim.state == SkaterSim.S.RIDE and not sim.stands and sim.manual == 0
			h.press(inp, seen, to.length(), sim.vel.length(), DT)
			# --- what came of it
			var rides: bool = sim.state == SkaterSim.S.RIDE
			var v := Vector3(sim.vel.x, 0, sim.vel.z)
			var sp := v.length()
			_cnt(r, "s")
			var mid: Vector3 = cam.global_transform.affine_inverse() * ((pts[0] + pts[1]) * 0.5)
			_cnt(r, "outside", float(mid.z > -0.2 or absf(mid.x / -mid.z) > 0.92 * ASPECT * tan(deg_to_rad(cam.fov) * 0.5)))
			if rides and t > 0.4:
				_cnt(r, "ride")
				_put(r, "rate", absf(rate))
				if absf(rate) > 160.0:
					_note(c[0], "quick", i, f, tr, cam, rate, inp.x, 0.0)
				ways.append(v if sp > 0.5 else Vector3(sim.fwd.x, 0, sim.fwd.z))
				if ways.size() > 36:
					ways.pop_front()
				if sp > 1.0:
					var off := absf(rad_to_deg(_right(v, fw)))
					if sp > 2.0:
						_put(r, "off", off)
					if inp.x != 0.0:
						_cnt(r, "steers")
						_cnt(r, "elsewhere", float(off > 60.0))
						if off > 60.0:
							_note(c[0], "elsewhere", i, f, tr, cam, rate, inp.x, off)
					var a := _right(v, to)
					if inp.x != 0.0 and absf(a) > 0.17:
						_cnt(r, "wrong of")
						_cnt(r, "wrong", float(a * inp.x < 0.0))
				# (the picture against the stick, in the six tenths of a second after a press and as long as it is held)
				if inp.x != 0.0 and press == 0.0:
					_cnt(r, "presses")
					pressed_for = 0.0
					against = 0.0
					own = 0.0
				if inp.x != 0.0:
					press = inp.x
					pressed_for = minf(pressed_for, 0.6) if signf(press) == signf(inp.x) else 0.0
				if press != 0.0:
					pressed_for += DT
					if inp.x * press < 0.0 or pressed_for > 0.6 and inp.x == 0.0:
						press = 0.0
					elif pressed_for > DT * 1.5 and rate * press < -TURNS:
						# (the picture of the press itself was turned before it)
						if against == 0.0:
							_cnt(r, "against presses")
						against += DT
						_cnt(r, "against")
						# (it follows a turn of his that is just over, or it turns of its own accord)
						var turned := 0.0
						for k in range(1, ways.size()):
							turned += _right(ways[k - 1], ways[k])
						if turned * rate < 0.0 or absf(turned) < 0.09:
							if own == 0.0:
								_cnt(r, "own presses")
							own += DT
							_cnt(r, "own")
							_note(c[0], "against", i, f, tr, cam, rate, press, rad_to_deg(turned))
			else:
				press = 0.0
				ways.clear()
			if trace != "" and i == int(trace.get_slice(":", 0)) and f % 6 == 0 and f >= int(trace.get_slice(":", 1).get_slice("-", 0)) and f <= int(trace.get_slice("-", 1)):
				print("%s %3d %s pos %s v %.1f up %.2f x %.0f y %.0f seen %.2f to %.0f deg %.1f m | pan %+.0f deg/s, off his way %.0f | yaw %.0f goal %.0f bias %.0f side %.2f (for %.2f) edge %.2f chest %.2f orbit %d blind %.2f d %.2f lift %.2f best %d" % [c[0], f, SkaterSim.S.keys()[sim.state], sim.pos.snappedf(0.1), sp, sim.up.y, inp.x, inp.y, seen, rad_to_deg(_right(v, to)), to.length(), rate, rad_to_deg(_right(v, fw)),
					rad_to_deg(cam.get("yaw")), rad_to_deg(cam.get("goal_yaw")), rad_to_deg(cam.get("bias")), cam.get("side_now") if "side_now" in cam else 0.0, cam.get("side_for") if "side_for" in cam else 0.0, cam.get("edge_w"), cam.get("chest"), cam.get("orbit"), cam.get("blind"), cam.get("d_now"), cam.get("lift"), cam.get("_best")])
			for k in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			t += DT
			if sim.state == SkaterSim.S.BAIL:
				_cnt(r, "fell")
				break
		_cnt(r, "trials")
		_cnt(r, "trials " + tr.kind)
		var ok := there >= 0.0 and there <= best * 1.5
		_cnt(r, "there", float(ok))
		_cnt(r, "there " + tr.kind, float(ok))
		if tr.open:
			_cnt(r, "trials open")
			_cnt(r, "there open", float(ok))
		_cnt(r, "ever", float(there >= 0.0))
		if there >= 0.0:
			_put(r, "slower", there / best)
		if not ok:
			worst[c[0]].append(["late", 900.0 if there < 0.0 else 100.0 * there / best, "%s%d %s: %s (the true one %.1f s), %.0f m, late hands %.2f s%s" % ["open " if tr.open else "", i, tr.name, "not there" if there < 0.0 else "%.1f s" % there, best, (tr.to as Vector3).distance_to(tr.pos), tr.late, ", taps" if tr.taps else ""]])
		cam.queue_free()


var _last := {}                  # what was noted last, by camera and kind


func _note(nm: String, kind: String, i: int, f: int, tr: Dictionary, cam: Camera3D, rate: float, x: float, off: float) -> void:
	var key := nm + kind
	var l: Dictionary = _last.get(key, {})
	if not l.is_empty() and l.i == i and f - int(l.f) <= 6:
		l.f = f
		l.n += 1
		l.turned += absf(rate) * DT
		if absf(rate) > l.most:
			l.most = absf(rate)
		return
	l = {"i": i, "f0": f, "f": f, "n": 1, "turned": absf(rate) * DT, "most": absf(rate), "nm": nm, "kind": kind, "x": x, "name": tr.name, "pos": sim.pos.snappedf(0.1), "up": sim.up.y, "v": sim.vel.length(), "zone": stage.level.place_at(sim.pos).get("zone", "?"),
		"bias": rad_to_deg(cam.get("bias")), "orbit": cam.get("orbit"), "edge": cam.get("edge_w"), "side": cam.get("side_now") if "side_now" in cam else 0.0, "for": cam.get("side_for") if "side_for" in cam else 0.0, "blind": cam.get("blind"), "off": off}
	_last[key] = l
	worst[nm].append([kind, l])


# --- a ride to look at: from a start to one place after another (--route "SPAWN:SECONDS:ABS.json,..." and one camera): a tape for cam_shots.gd --tape

func _route(of: String, try: int) -> bool:
	var p := of.split(":")
	var sp: Dictionary = {}
	for s: Dictionary in stage.meta.spawns:
		if s.id == p[0] or s.get("name", "") == p[0]:
			sp = s
	var tr := {"pos": Vector3(sp.pos[0], sp.pos[1], sp.pos[2]), "dir": Vector3(sp.dir[0], sp.dir[1], sp.dir[2]).normalized(), "speed": 4.6}
	var c: Array = cams[0]
	var cam: Camera3D = (c[1] as GDScript).new()
	for k: String in c[2]:
		cam.set(k, c[2][k])
	cam.set("sim", sim)
	cam.set("tube_of", stage.tube_at)
	cam.set("room_of", stage.room_at)
	root.add_child(cam)
	_reset(tr)
	cam.call("snap")
	var h := Hands.new()
	h.late = 0.18
	h.law = Law.read(c[3])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p[0]) + 101 * try + int(_arg("--hands", "0"))
	var inp := SimInput.new()
	var tape := PackedByteArray()
	var to: Variant = null
	var since := 0.0
	var got := 0
	for f in int(float(p[1]) / DT):
		var pts := _pts()
		cam.set("tube", stage.tube_at(sim.pos))
		cam.call("update", DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
		since += DT
		var flat := Vector3(sim.vel.x, 0, sim.vel.z)
		if to != null and (Vector3((to as Vector3).x - sim.pos.x, 0, (to as Vector3).z - sim.pos.z).length() < THERE or since > 7.0):
			got += int(since <= 7.0)
			to = null
		if to == null and sim.state == SkaterSim.S.RIDE and sim.up.y > 0.95:
			var d := flat.normalized() if flat.length() > 0.5 else Vector3(sim.fwd.x, 0, sim.fwd.z).normalized()
			for tries in 80:
				var q: Vector3 = sim.pos + d.rotated(Vector3.UP, rng.randf_range(-1.9, 1.9)) * rng.randf_range(9.0, 20.0)
				var g: Variant = _ground(Vector3(q.x, sim.pos.y, q.z), 2.0, 2.5)
				if g != null and (g[1] as Vector3).y > 0.95 and not _wet(g[0]) and _room(g[0]) and _straight(sim.pos, g[0]):
					to = g[0]
					since = 0.0
					break
		if to != null:
			var at: Vector3 = cam.global_transform.affine_inverse() * ((to as Vector3) + Vector3.UP * 0.3)
			var seen := 2.5 * (signf(at.x) if absf(at.x) > 0.01 else 1.0)
			if at.z < -0.2:
				seen = clampf(at.x / -at.z / (tan(deg_to_rad(cam.fov) * 0.5) * ASPECT), -2.5, 2.5)
			h.rides = sim.state == SkaterSim.S.RIDE and not sim.stands and sim.manual == 0
			h.press(inp, seen, Vector3((to as Vector3).x - sim.pos.x, 0, (to as Vector3).z - sim.pos.z).length(), sim.vel.length(), DT)
		else:
			inp.clear()
			inp.y = 1.0
		var one := PackedByteArray()
		Session.pack(inp, one)
		Session.unpack(one, 0, inp)
		for k in 2:
			tape.append_array(one)
			sim.tick(inp, DT * 0.5)
			sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			break
	cam.queue_free()
	if tape.size() < 360.0 * float(p[1]) * 0.98 or got < 3:
		return false
	var out := {"at": {"pos": sp.pos, "dir": sp.dir, "speed": 4.6, "id": sp.id}, "seconds": 120.0, "tape": Marshalls.raw_to_base64(tape), "places": got}
	var fa := FileAccess.open(p[2], FileAccess.WRITE)
	fa.store_string(JSON.stringify(out))
	fa.close()
	print("%s: %d places in %.1f s -> %s" % [p[0], got, tape.size() / 360.0, p[2]])
	return true


# --- the table -----------------------------------------------------------------------------------------------------------------------------------------

static func quant(a: Array, p: float) -> float:
	if a.is_empty():
		return NAN
	var b := a.duplicate()
	b.sort()
	return b[clampi(int(p * (b.size() - 1)), 0, b.size() - 1)]


static func table(r: Dictionary) -> Dictionary:
	var sh := func(a: String, b: String) -> float: return 100.0 * float(r.get(a, 0.0)) / maxf(float(r.get(b, 0.0)), 1.0)
	return {"trials": "%d" % r.get("trials", 0), "there in 1.5 of the true time %": "%.0f" % sh.call("there", "trials"), "  ahead %": "%.0f" % sh.call("there ahead", "trials ahead"), "  aside %": "%.0f" % sh.call("there aside", "trials aside"), "  behind %": "%.0f" % sh.call("there behind", "trials behind"),
		"  on open ground %": "%.0f" % sh.call("there open", "trials open"), "  (so many)": "%d" % r.get("trials open", 0), "there in 2 of it %": "%.0f" % sh.call("ever", "trials"), "slower p50": "%.2f" % quant(r.get("slower", []), 0.5), "fell": "%d" % r.get("fell", 0), "steers the wrong way %": "%.1f" % sh.call("wrong", "wrong of"), "  s a trial": "%.2f" % (float(r.get("wrong", 0.0)) * DT / maxf(float(r.get("trials", 0.0)), 1.0)),
		"presses": "%d" % r.get("presses", 0), "picture against the press %": "%.1f" % sh.call("against presses", "presses"), "  s a minute of riding": "%.2f" % (60.0 * float(r.get("against", 0.0)) / maxf(float(r.get("ride", 0.0)), 1.0)), "  of its own accord %": "%.1f" % sh.call("own presses", "presses"), "  of its own, s a minute": "%.2f" % (60.0 * float(r.get("own", 0.0)) / maxf(float(r.get("ride", 0.0)), 1.0)), "steers, picture > 60 deg off %": "%.1f" % sh.call("elsewhere", "steers"),
		"he is out of it, s a minute": "%.2f" % (60.0 * float(r.get("outside", 0.0)) / maxf(float(r.get("s", 0.0)), 1.0)), "off his way p50": "%.0f" % quant(r.get("off", []), 0.5), "off his way p95": "%.0f" % quant(r.get("off", []), 0.95), "  over 35 deg %": "%.1f" % (100.0 * (r.get("off", []) as Array).filter(func(x: float) -> bool: return x > 35.0).size() / maxf((r.get("off", []) as Array).size(), 1.0)),
		"pan p50": "%.0f" % quant(r.get("rate", []), 0.5), "pan p95": "%.0f" % quant(r.get("rate", []), 0.95), "pan p99": "%.0f" % quant(r.get("rate", []), 0.99)}


func report() -> void:
	var names := cams.map(func(c: Array) -> String: return c[0])
	print("%-34s" % "" + "".join(names.map(func(n: String) -> String: return "%10s" % n)))
	var t := {}
	for n: String in names:
		t[n] = table(rows[n])
	for k: String in t[names[0]]:
		print("%-34s" % k + "".join(names.map(func(n: String) -> String: return "%10s" % t[n][k])))
	var show := int(_arg("--show", "12"))
	for n: String in names:
		for kind: String in ["against", "elsewhere", "quick"]:
			var l: Array = worst[n].filter(func(w: Array) -> bool: return w[0] == kind).map(func(w: Array) -> Dictionary: return w[1])
			l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.n > b.n) if kind == "elsewhere" else (a.turned > b.turned))
			var by := {}
			for d: Dictionary in l:
				by[d.zone] = int(by.get(d.zone, 0)) + 1
			print("%s: %s %d times, by place %s" % [n, kind, l.size(), by])
			for d: Dictionary in l.slice(0, show):
				print("   %s %-9s trial %d %s, picture %d: %d pictures, turned %.0f deg, at most %.0f deg/s, stick %+.0f at %s (%s) up %.2f, %.1f m/s | bias %.0f orbit %d edge %.2f side %.2f for %.2f blind %.2f off %.0f" % [n, d.kind, d.i, d.name, d.f0, d.n, d.turned, d.most, d.x, d.pos, d.zone, d.up, d.v, d.bias, d.orbit, d.edge, d.side, d["for"], d.blind, d.off])
		var late: Array = worst[n].filter(func(w: Array) -> bool: return w[0] == "late")
		late.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
		for w: Array in late.slice(0, show):
			print("   %s late: %s" % [n, w[2]])
