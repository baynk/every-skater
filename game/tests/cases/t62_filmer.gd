extends TestCase
## What a player saw through the filmer's lens (rounds/02/rehearsal/verdict.md, worst thing 7), each kind of it in a small place of its own: his head
## out of the picture and a lurch at the mouth of a pipe; filmed from the front after he has turned back; a post between; columns sweeping through
## the picture; a ledge over his feet; the edge he rolled off over his legs; steep from above. Every picture is looked at by tests/cam_judge.gd, the same
## that looks at the bots' and the players' runs on the real level (cam_see.gd). Written before the filmer was changed for it.

const Judge := preload("res://tests/cam_judge.gd")
const Rules := preload("res://tests/cam_rules.gd")
const F := Vector3(0, 0, -1)
const DT := 1.0 / 60.0

var judge: RefCounted
var rules: RefCounted                # the critic's of round 2 (cam_rules.gd)
var tube := AABB()
var tube_way := Vector3.ZERO


## His points when nobody draws him: about where they are when he rides with his knees bent.
func _pts(sim: SkaterSim) -> PackedVector3Array:
	var p: Vector3 = sim.pos + sim.snap_off
	var u := sim.up
	var body := (u + Vector3.UP * 0.35).normalized() if u.y > 0.2 else u
	var f := sim.fwd
	var r := f.cross(u).normalized()
	return PackedVector3Array([p + body * 1.36 + f * 0.05, p + body * 1.08, p + body * 0.72, p + body * 0.95 + f * 0.42, p + body * 0.95 - f * 0.38, p + body * 0.48 + f * 0.2 + r * 0.1,
		p + body * 0.48 - f * 0.2 + r * 0.1, p + u * 0.14 + f * 0.2, p + u * 0.14 - f * 0.2, p + u * 0.1 + f * 0.38, p + u * 0.1 - f * 0.38, p, u, sim.body_vel()])


## (T62SET="swing_in=0,look_side=0.13" tries other values)
func _new() -> FilmerCam:
	var cam := FilmerCam.new()
	for kv in OS.get_environment("T62SET").split(",", false):
		cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	return cam


func _film(sim: SkaterSim, name: String, secs: float, keys: Callable, rolled := 0.5) -> FilmerCam:
	var cam := _new()
	cam.sim = sim
	holder.add_child(cam)
	cam.snap()
	judge.play(name)
	judge.every = 1
	var inp := SimInput.new()
	var t := 0.0
	for i in int(secs / DT):
		inp.clear()
		keys.call(inp, t, sim)
		for k in 2:
			sim.tick(inp, DT * 0.5)
			sim.events.clear()
		var pts := _pts(sim)
		cam.tube = tube_way if tube.has_point(sim.pos) else Vector3.ZERO
		if "tube_of" in cam:
			cam.set("tube_of", func(p: Vector3) -> Vector3: return tube_way if tube.has_point(p) else Vector3.ZERO)
		if sim.state == SkaterSim.S.BAIL:
			break
		cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
		t += DT
		# (the first pictures are the filmer taking his place)
		if t > rolled:
			judge.frame(sim, cam.global_transform, cam.fov, pts, false)
			rules.frame(judge.f, sim, cam.global_transform, cam.fov, pts, false, tube.has_point(sim.pos))
		else:
			judge.f += 1
		# (T62="part of a name:FROM-TO" tells what the filmer thinks in those pictures)
		var tr := OS.get_environment("T62")
		if tr != "" and name.contains(tr.get_slice(":", 0)) and i >= int(tr.get_slice(":", 1).get_slice("-", 0)) and i <= int(tr.get_slice("-", tr.get_slice_count("-") - 1)):
			print("%d %s pos %s v %s up.y %.2f | eye %s off %.2f yaw %.0f bias %.0f lift %.2f reach %.2f d %.2f ref %.2f fov %.0f best %d" % [i, SkaterSim.S.keys()[sim.state], sim.pos.snappedf(0.01), sim.vel.snappedf(0.1), sim.up.y, cam.eye.snappedf(0.01), cam.eye.distance_to(pts[1]),
				rad_to_deg(cam.yaw), rad_to_deg(cam.bias), cam.lift, cam.reach, cam.d_now, cam.ref_y, cam.fov, cam._best] + " land %s at %s lip %s head %s pitch %.0f" % [sim.land_pos.snappedf(0.1), judge._ndc(cam.global_transform, cam.fov, sim.land_pos).snappedf(0.01), judge._ndc(cam.global_transform, cam.fov, sim.takeoff_pos).snappedf(0.01), judge._ndc(cam.global_transform, cam.fov, pts[0]).snappedf(0.01), rad_to_deg(asin(-cam.global_transform.basis.z.y))] + (" goal %.0f rides %.2f most %.2f follow %.3f view %.0f stick %.1f blind %.2f orbit %d on_wall %.2f pan %.0f" % [rad_to_deg(cam.goal_yaw), cam.rides, cam.most_v, cam.follow, rad_to_deg(cam.view), cam.stick, cam.blind, cam.orbit, cam.on_wall, rad_to_deg(cam.pan)] if "rides" in cam else ""))
	judge.cut()
	rules.cut()
	return cam


func _begin(sim: SkaterSim) -> void:
	judge = Judge.new()
	judge.setup(sim.wq, {})
	rules = Rules.new()
	rules.setup(sim.wq, sim.edges, judge)


## Nothing of these kinds was seen.
func _none(kinds: Array, what: String) -> void:
	var k := 0
	for x: Dictionary in judge.faults:
		if x.kind in kinds:
			k += 1
			if k <= 12:
				check(false, "%s: %s, pictures %d-%d: %s" % [what, x.kind + " (" + x.play + ")", x.from, x.to, x.words])
	if k > 12:
		check(false, "%s: and %d more" % [what, k - 12])
	info[what] = "%d of %d pictures covered at all, %d faults" % [judge.n.get("covered_some", 0), judge.n.get("pictures", 0), k]


## He rolls by a column, on either side, near and not so near, straight and round it: it neither stands between them nor sweeps through the picture.
func _columns() -> Array:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -80, 400, 60)
	var rows: Array = []
	for off: float in [-1.5, -1.0, -0.7, 0.7, 1.0, 1.5, -1.3, -0.8, 0.8, 1.3]:
		for wide: float in [0.16, 0.7]:
			var x := rows.size() * 14.0 - 60.0
			k.box("concrete", Vector3(x + off - wide * 0.5, 0, -4.0 - wide * 0.5), Vector3(x + off + wide * 0.5, 4.0, -4.0 + wide * 0.5), false)
			rows.append([x, off, wide])
	return [await make_sim(k), rows]


func test_by_a_column() -> void:
	var c := await _columns()
	_begin(c[0])
	judge.passing = true          # (rounds/04/camera_way: cam_judge.gd)
	for r: Array in c[1]:
		for v: float in [3.0, 6.0]:
			c[0].reset(Vector3(r[0], 0, 5.0 + v * 0.6), F, v)
			_film(c[0], "column %.2f wide at %.1f, %.0f m/s" % [r[2], r[1], v], 1.0 + 12.0 / v, func(_inp: SimInput, _t: float, s: SkaterSim): s.push_rest = 9.0)
	# ("in front", a column that fills a quarter of the middle of the picture and hides nothing of him, was asked for until Dec 1: the lens stepped aside for it, 20 degrees. It stays straight behind
	# him: Ryan, Dec 1, 22:0x and 22:1x, "always behind the skater", "a little bit more locked behind the skater")
	_none(["covered", "lurch", "step", "jolt", "whip", "head out", "lens in"], "columns")


## (the judges of rounds/04/camera_way see the column he carves round between him and where he turns to, as the old measure does: it stands, and is red. No lens that stays behind him can
## meet it: while a column 0.7 m wide is nearer than four fifths of his distance (2.2 m of 2.7) it fills more than 16 % of the middle of the picture unless it is 1.8 m and more beside the
## lens's way; a lens that goes round him instead turned the picture against the stick (Ryan, Nov 29). Tried on the drawn rides, 7 of the worst: nearer, past the column: 11 faults -> 9 to 11,
## larger ones (0.38 -> 0.61); a step of 0.6 to 1.4 m to the outer side: 11 -> 7 to 10, 46 pictures -> 28, none gone)
func test_round_a_column() -> void:
	var c := await _columns()
	_begin(c[0])
	for r: Array in c[1]:
		for q: Vector2 in [Vector2(3.0, 1.0), Vector2(5.5, 1.0), Vector2(6.0, 1.0), Vector2(3.0, -1.0), Vector2(6.0, -1.0)]:
			# (he turns behind it when he has passed it, or away from it)
			var v := q.x
			var turn := q.y * signf(float(r[1]))
			c[0].reset(Vector3(r[0], 0, 2.0 + v * 0.6), F, v)
			_film(c[0], "round a column %.2f wide at %.1f, %.1f m/s%s" % [r[2], r[1], v, ", away from it" if q.y < 0.0 else ""], 1.0 + 9.0 / v, func(inp: SimInput, _t: float, s: SkaterSim):
				s.push_rest = 9.0
				# (what the game makes of a stick: no more than turns him 88 degrees a second, aim_help.gd, since Dec 1)
				inp.x = turn * 0.8 * AimHelp.most(9.0, s.vel.length()) if s.pos.z < -4.4 and s.pos.z > -14.0 else 0.0)
	_none(["covered", "in front", "lurch", "step", "jolt", "whip", "head out", "lens in"], "round columns")


## A row of columns to either side of him, as under the terrace.
func test_between_columns() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 60)
	for z in 12:
		for x: float in [-2.0, 2.0]:
			k.box("concrete", Vector3(x - 0.35, 0, 4.0 - z * 5.0 - 0.35), Vector3(x + 0.35, 3.0, 4.0 - z * 5.0 + 0.35), false)
	var sim := await make_sim(k)
	_begin(sim)
	judge.passing = true          # (rounds/04/camera_way: cam_judge.gd)
	for x: float in [-1.0, 0.0, 1.0]:
		for v: float in [3.5, 6.5]:
			sim.reset(Vector3(x, 0, 16.0), F, v)
			_film(sim, "between columns at %.0f, %.1f m/s" % [x, v], 22.0 / v, func(_inp: SimInput, _t: float, s: SkaterSim): s.push_rest = 9.0)
			sim.reset(Vector3(x, 0, 16.0), F, v)
			_film(sim, "slalom from %.0f, %.1f m/s" % [x, v], 22.0 / v, func(inp: SimInput, t: float, s: SkaterSim):
				s.push_rest = 9.0
				inp.x = 0.7 * sin(t * 2.0))
	_none(["covered", "in front", "lurch", "step", "jolt", "whip", "head out", "lens in"], "between columns")


## Up a bank and down again, backwards as it is, or turned: he is not filmed from the front for longer than it takes to come round.
func test_back_down_a_bank() -> void:
	var out := {}
	for deg: float in [14.0, 20.0, 27.0, 34.0, 45.0]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -40, -40, 40, 60)
		k.bank("concrete", Vector3(0, 0, -4), F, 30.0, 3.4, deg, 3.0)
		var sim := await make_sim(k)
		_begin(sim)
		for v: float in [3.4, 4.6]:
			for slant: float in [0.0, 0.5]:
				sim.reset(Vector3(-6.0 * slant, 0, 2.0), F.rotated(Vector3.UP, -slant), v)
				var blind := [0.0, 0.0]
				var cam := _new()
				cam.sim = sim
				holder.add_child(cam)
				cam.snap()
				judge.play("bank %.0f deg, %.1f m/s, slant %.1f" % [deg, v, slant])
				var inp := SimInput.new()
				for i in int(5.0 / DT):
					inp.clear()
					sim.push_rest = 9.0
					for q in 2:
						sim.tick(inp, DT * 0.5)
						sim.events.clear()
					if sim.state == SkaterSim.S.BAIL:
						break
					var pts := _pts(sim)
					cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
					if i > 20:
						judge.frame(sim, cam.global_transform, cam.fov, pts, false)
					var fl := Vector3(sim.vel.x, 0, sim.vel.z)
					var fw := -cam.global_transform.basis.z
					if fl.length() > 1.6 and i > 20:
						var a := rad_to_deg(fl.angle_to(Vector3(fw.x, 0, fw.z)))
						blind[0] += DT if a > 100.0 else 0.0
						blind[1] += DT if a > 55.0 else 0.0
					if OS.get_environment("T62") != "" and String(judge.name).begins_with(OS.get_environment("T62")) and i % 3 == 0:
						print("%d %s y %.2f v %.1f (%.1f) up.y %.2f | yaw %.0f v %.1f bias %.0f orbit %d dropping %s blind %.2f soon %.1f off %.0f" % [i, SkaterSim.S.keys()[sim.state], sim.pos.y, sim.vel.length(), sim.vel.y, sim.up.y, rad_to_deg(cam.yaw), cam.yaw_v, rad_to_deg(cam.bias), cam.orbit, cam.dropping,
							cam.get("blind") if "blind" in cam else -1.0, (cam.get("soon_v") as Vector3).y if "soon_v" in cam else 0.0, rad_to_deg(fl.angle_to(Vector3(fw.x, 0, fw.z)))] + " best %d short %.2f ah %.2f up %.2f reach %.2f lift %.2f" % [cam._best, cam._short[cam._best], cam._short[6], cam._short[20], cam.reach, cam.lift])
				judge.cut()
				cam.queue_free()
				out["%.0f deg, %.1f m/s%s" % [deg, v, ", slant" if slant > 0.0 else ""]] = [snappedf(blind[0], 0.01), snappedf(blind[1], 0.01)]
				# (0.25 and 0.80 s until Dec 1: it came round at 160 degrees a second and more. Ryan, Dec 1, 21:2x: "it's like almost nauseating how fast the camera angles move around": no quicker than
				# 126 where nobody steers)
				check(blind[0] <= 0.65, "bank %.0f deg, %.1f m/s, slant %.1f: from the front for %.2f s (0.65)" % [deg, v, slant, blind[0]])
				check(blind[1] <= 1.00, "bank %.0f deg, %.1f m/s, slant %.1f: not from behind for %.2f s (1.00)" % [deg, v, slant, blind[1]])
		_none(["from the front", "covered", "lurch", "step", "jolt", "whip", "head out", "feet out"], "bank %.0f" % deg)
	info["from the front, not from behind (s)"] = out


## Turned right round on the flat, by a slide or a tight turn: the same.
func test_turned_round() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	_begin(sim)
	for v: float in [3.0, 5.0, 7.0]:
		for side: float in [-1.0, 1.0]:
			sim.reset(Vector3(0, 0, 0), F, v)
			_film(sim, "a tight turn, %.0f m/s" % v, 4.0, func(inp: SimInput, t: float, _s: SkaterSim):
				inp.x = side if t > 0.8 and t < 2.6 else 0.0)
	_none(["from the front", "step", "jolt", "whip", "head out", "feet out", "lurch"], "turned round")


## A pipe with its mouth in a wall, ridden into straight and slanting, along the axis and from the side of the mouth.
func test_into_a_pipe() -> void:
	var k := TestKit.new(holder)
	var R := 1.7
	k.plane("concrete", -20, -0.4, 20, 30)
	var n := 32
	for i in n:
		var a0 := TAU * i / n - PI * 0.5
		var a1 := TAU * (i + 1) / n - PI * 0.5
		# (its bottom a hand under the floor before it: no lip to stop him)
		var p0 := Vector3(cos(a0) * R, R - 0.10 + sin(a0) * R, 0)
		var p1 := Vector3(cos(a1) * R, R - 0.10 + sin(a1) * R, 0)
		k.quad("metal", p0, p1, p1 + F * 8.0, p0 + F * 8.0)
		# the wall round its mouth
		var big := 12.0
		var o0 := Vector3(clampf(cos(a0) * big, -8, 8), clampf(R + sin(a0) * big, 0, 6), 0)
		var o1 := Vector3(clampf(cos(a1) * big, -8, 8), clampf(R + sin(a1) * big, 0, 6), 0)
		k.quad("concrete", p0, p1, o1, o0)
	k.plane("concrete", -20, -40, 20, -8)
	var sim := await make_sim(k)
	_begin(sim)
	tube = AABB(Vector3(-R, -0.4, -8.0), Vector3(2.0 * R, 2.0 * R + 0.4, 8.0))
	tube_way = Vector3(0, 0, 1)
	for v: float in [3.5, 5.5]:
		for slant: float in [-50.0, -30.0, 0.0, 30.0, 50.0]:
			for x: float in [-0.5, 0.0, 0.5]:
				var d := F.rotated(Vector3.UP, deg_to_rad(slant))
				var at := Vector3(x, 0, 0.0) - d * (0.6 + 0.9 * v)
				sim.reset(Vector3(at.x, 0, maxf(at.z, 0.6)), d, v)
				_film(sim, "into a pipe at %.1f, %.0f deg, %.1f m/s" % [x, slant, v], 3.2, func(_inp: SimInput, _t: float, s: SkaterSim): s.push_rest = 9.0)
	tube = AABB()
	_none(["head out", "lurch", "step", "jolt", "whip", "covered", "lens in", "near"], "into a pipe")


## Over the roof of a pipe: the box that tells of it reaches over the roof (the penstocks', x 15 to 19, from the basin to the hall). He is not in it: the picture looks his way.
func test_over_a_pipe() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	_begin(sim)
	var box := AABB(Vector3(-2.0, -3.4, -7.0), Vector3(4.0, 4.0, 14.0))
	var along := Vector3(0, 0, 1)
	var worst := {}
	for v: float in [3.0, 5.5]:
		for deg: float in [90.0, 60.0, 120.0]:
			for x: float in [0.0, 1.0]:
				var d := Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg)))
				sim.reset(-d * (v * 1.2 + 2.0), d, v)
				var cam := _new()
				cam.sim = sim
				holder.add_child(cam)
				cam.snap()
				cam.tube_of = func(p: Vector3) -> Vector3: return along if box.has_point(p) else Vector3.ZERO
				var inp := SimInput.new()
				var most := 0.0
				var over := 0
				for i in int(3.0 / DT):
					inp.clear()
					# (what the game makes of a key, aim_help.gd)
					inp.x = AimHelp.steer(x, minf(0.6, i * DT), sim.vel.length()) if box.has_point(sim.pos) and x != 0.0 else 0.0
					for q in 2:
						sim.tick(inp, DT * 0.5)
						sim.events.clear()
					var pts := _pts(sim)
					cam.tube = along if box.has_point(sim.pos) else Vector3.ZERO
					cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
					var f := -cam.global_transform.basis.z
					over += int(box.has_point(sim.pos))
					if i * DT > 0.5:
						most = maxf(most, absf(rad_to_deg(wrapf(atan2(f.x, f.z) - atan2(sim.vel.x, sim.vel.z), -PI, PI))))
				cam.queue_free()
				var nm := "%.1f m/s, %.0f degrees to it, stick %.0f" % [v, deg, x]
				worst[nm] = [over, snappedf(most, 1.0)]
				check(over > 20, "(%s: over it in %d pictures)" % [nm, over])
				# (who steers: 35 as well until Dec 1. The picture follows in 0.3 s now, not in 0.1, with at most 89 degrees a second: Ryan, Dec 1, 21:2x)
				check(most < (35.0 if x == 0.0 else 60.0), "%s: over a pipe the picture looks %.0f degrees off his way" % [nm, most])
	info["over it, furthest off his way"] = worst


## A ledge or a low wall beside him: with the lens on its other side it would lie over his feet.
func test_along_a_ledge() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 300, 60)
	var i := 0
	var rows: Array = []
	for h: float in [0.35, 0.6, 1.0, 1.6]:
		var x := i * 24.0
		k.box("granite", Vector3(x, 0, -60), Vector3(x + 0.6, h, 4.0), false)
		rows.append([x, h])
		i += 1
	var sim := await make_sim(k)
	_begin(sim)
	judge.passing = true          # (rounds/04/camera_way: cam_judge.gd)
	for r: Array in rows:
		for v: float in [3.0, 6.0]:
			for came: float in [-1.0, 1.0]:
				# along it, at 0.45 m; and round its end to its far side
				sim.reset(Vector3(r[0] + 0.3 + came * 0.95, 0, 14.0), F, v)
				_film(sim, "along a %.2f m ledge, %.0f m/s" % [r[1], v], 24.0 / v, func(_inp: SimInput, _t: float, s: SkaterSim): s.push_rest = 9.0)
				sim.reset(Vector3(r[0] + 0.3 + came * 2.2, 0, 12.0), F, v)
				_film(sim, "round the end of a %.2f m ledge, %.0f m/s" % [r[1], v], 22.0 / v, func(inp: SimInput, _t: float, s: SkaterSim):
					s.push_rest = 9.0
					# crosses the line of the ledge in front of its end, then goes along it on the far side
					var want: float = (r[0] + 0.3 - came * 1.1) if s.pos.z < 9.5 else (r[0] + 0.3 + came * 2.2)
					var off: float = want - s.pos.x
					inp.x = clampf(off * 0.9 - s.vel.x * 0.55, -1.0, 1.0))
	_none(["covered", "in front", "lurch", "step", "jolt", "whip", "head out", "feet out", "lens in"], "ledges")


## Off the edge of something a man's knee to a man's height high: the edge is not over his legs for longer than a moment.
func test_off_an_edge() -> void:
	var out := {}
	for high: float in [0.45, 0.9, 1.4]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		k.box("concrete", Vector3(-12, 0, 0), Vector3(12, high, 24), false)
		var sim := await make_sim(k)
		_begin(sim)
		for v: float in [2.0, 3.5, 5.0, 7.0]:
			for hop: bool in [false, true]:
				sim.reset(Vector3(0.3, high, 1.2 + v * 0.9), F, v)
				var cov := [0, 0]
				var cam := _new()
				cam.sim = sim
				holder.add_child(cam)
				cam.snap()
				judge.play("off %.2f m at %.1f m/s%s" % [high, v, ", popped" if hop else ""])
				var inp := SimInput.new()
				for i in int(2.6 / DT):
					inp.clear()
					sim.push_rest = 9.0
					inp.pop = hop and sim.pos.z < 0.9 and sim.pos.z > 0.12 and sim.state == SkaterSim.S.RIDE
					for q in 2:
						sim.tick(inp, DT * 0.5)
						sim.events.clear()
					if sim.state == SkaterSim.S.BAIL:
						break
					var pts := _pts(sim)
					cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
					if i > 20:
						judge.frame(sim, cam.global_transform, cam.fov, pts, false)
						var h: float = judge.hidden(cam.global_position, pts)[0]
						cov[0] = cov[0] + 1 if h > 0.30 else 0
						cov[1] = maxi(cov[1], cov[0])
				judge.cut()
				cam.queue_free()
				out["%.2f m, %.1f m/s%s" % [high, v, ", popped" if hop else ""]] = cov[1]
				check(cov[1] <= 9, "off %.2f m at %.1f m/s%s: a third of him behind the edge for %d pictures (9)" % [high, v, ", popped" if hop else "", cov[1]])
		# (steep: 24 degrees for a third of a second until Dec 1. The lens is 1.9 m over the edge he has rolled off, at 2 m/s it is two seconds before it is over it: Ryan, Dec 1, 21:2x, "the camera angle is still very low")
		judge.faults = judge.faults.filter(func(x: Dictionary) -> bool: return x.kind != "steep" or x.n > 45 or x.worst > 28.0)
		_none(["lurch", "step", "jolt", "whip", "head out", "feet out", "steep", "lens in"], "off %.2f m" % high)
	info["pictures with a third of him hidden"] = out


## Out of a lane with a wall close behind him into the open: the lens goes back as a man walks, it does not jump.
func test_out_into_the_open() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 60)
	# a niche: walls at both sides and behind
	k.box("brick", Vector3(-1.4, 0, 1.0), Vector3(-1.0, 3.0, 6.0), false)
	k.box("brick", Vector3(1.0, 0, 1.0), Vector3(1.4, 3.0, 6.0), false)
	k.box("brick", Vector3(-1.4, 0, 6.0), Vector3(1.4, 3.0, 6.4), false)
	var sim := await make_sim(k)
	_begin(sim)
	for v: float in [1.5, 4.0, 5.5, 7.0]:
		for slant: float in [0.0, 0.25]:
			sim.reset(Vector3(0, 0, 5.0), F.rotated(Vector3.UP, slant), v)
			_film(sim, "out of a niche, %.1f m/s" % v, 2.5, func(_inp: SimInput, _t: float, s: SkaterSim): s.push_rest = 9.0, 0.1)
	# (3.0 m/s until Dec 1: the lens is 4.2 m behind him, not 3.1, the same turn is a third more of a way: Ryan, Dec 1, 21:2x)
	judge.faults = judge.faults.filter(func(x: Dictionary) -> bool: return x.kind != "jolt" or x.worst > 4.2)
	_none(["lurch", "step", "jolt", "whip", "covered", "lens in"], "out of a niche")


## He falls, slides over a step and lies below it: the lens comes over the edge, he is not filmed behind it.
func test_a_fall_over_an_edge() -> void:
	var out := {}
	for high: float in [0.3, 0.5, 0.8, 1.6]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		k.box("concrete", Vector3(-12, 0, 0), Vector3(12, high, 24), false)
		var sim := await make_sim(k)
		_begin(sim)
		for v: float in [1.8, 2.7, 4.5]:
			for slant: float in [0.0, 0.6]:
				var d := F.rotated(Vector3.UP, slant)
				var at := Vector3(0, high, 0) - d * (0.14 * v)
				sim.reset(at - d * v * 0.7, d, v)
				sim.push_rest = 9.0
				var cam := _new()
				cam.sim = sim
				holder.add_child(cam)
				cam.snap()
				var inp := SimInput.new()
				for i in 42:
					for q in 2:
						sim.tick(inp, DT * 0.5)
						sim.events.clear()
					var pts := _pts(sim)
					cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
				# his hips from here on: they drop, slide over the edge, fall, slide on and lie
				var p := at + Vector3.UP * 0.35
				var vel := d * v
				sim.state = SkaterSim.S.BAIL
				var unseen := 0
				var most := 0
				var late := 0
				for i in int(2.5 / DT):
					vel.y -= 9.81 * DT
					p += vel * DT
					var ground := high if p.z > 0.0 else 0.0
					if p.y < ground + 0.16:
						p.y = ground + 0.16
						vel.y = maxf(vel.y, 0.0)
						vel = vel.move_toward(Vector3.ZERO, 5.0 * DT)
					sim.vel = vel
					sim.pos = p
					cam.update_fall(DT, p)
					# (of five places of a body that lies: most of them must be seen)
					var seen_n := 0
					for o: Vector3 in [Vector3.ZERO, d * 0.35, d * -0.35, d * 0.75, d.cross(Vector3.UP) * 0.3]:
						var part := p + o + Vector3.DOWN * 0.06
						if not sim.wq.ray(cam.global_position, part):
							seen_n += 1
					if OS.get_environment("T62") == "fall" and i % 10 == 0:
						print("%d high %.1f v %.1f p %s lens %s seen %d" % [i, high, v, p.snappedf(0.01), cam.global_position.snappedf(0.01), seen_n])
					unseen = 0 if seen_n >= 3 else unseen + 1
					most = maxi(most, unseen)
					if i > 100 and seen_n < 3:
						late += 1
				cam.queue_free()
				out["%.1f m, %.1f m/s, %.1f" % [high, v, slant]] = [most, late]
				check(most <= 14, "over %.1f m at %.1f m/s, slant %.1f: he is behind the edge for %d pictures (14)" % [high, v, slant, most])
				check(late == 0, "over %.1f m at %.1f m/s, slant %.1f: he lies behind the edge (%d pictures)" % [high, v, slant, late])
	info["pictures behind the edge, lying behind it"] = out


## Put somewhere in the open: the first picture is a picture like the others, from where he is filmed all the time.
func test_the_first_picture() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60, 5.0)
	var sim := await make_sim(k)
	for v: float in [0.0, 4.6]:
		sim.reset(Vector3(3, 5, 4), F.rotated(Vector3.UP, 0.8), v)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var at: Array = []
		for i in 60:
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			sim.push_rest = 9.0
			cam.update(DT, sim.pos + sim.snap_off, sim.up)
			if i == 0 or i == 59:
				var e := cam.eye - sim.pos
				at.append([e.y, Vector2(e.x, e.z).length(), rad_to_deg(asin(-cam.global_transform.basis.z.y))])
		cam.queue_free()
		info["%.1f m/s: up, back, looks down; first, a second later" % v] = at
		near(at[0][0], at[1][0], 0.15, "%.1f m/s: how high" % v)
		near(at[0][1], at[1][1], 0.30, "%.1f m/s: how far" % v)
		near(at[0][2], at[1][2], 3.0, "%.1f m/s: how steep" % v)


## A run begins with a wall behind him, or beside him too: from the first picture on it looks his way, and the lens is not in his back.
func test_a_start_with_a_wall_behind() -> void:
	var out := {}
	for place: String in ["nothing", "a wall 0.5 m behind", "a wall 0.8 m behind", "a wall 1.2 m behind", "a wall behind aslant", "a corner"]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		var off: float = {"nothing": 99.0, "a wall 0.5 m behind": 0.5, "a wall 0.8 m behind": 0.8, "a wall 1.2 m behind": 1.2, "a wall behind aslant": 0.8, "a corner": 0.8}[place]
		if place == "a wall behind aslant":
			k.quad("concrete", Vector3(-8, 0, off + 4.0), Vector3(8, 0, off - 4.0), Vector3(8, 4, off - 4.0), Vector3(-8, 4, off + 4.0))
			k.quad("concrete", Vector3(8, 0, off - 4.0), Vector3(-8, 0, off + 4.0), Vector3(-8, 4, off + 4.0), Vector3(8, 4, off - 4.0))
		elif off < 50.0:
			k.box("concrete", Vector3(-9, 0, off), Vector3(9, 4, off + 0.4), false)
		if place == "a corner":
			k.box("concrete", Vector3(0.9, 0, -9), Vector3(1.3, 4, off), false)
		var sim := await make_sim(k)
		for v: float in [2.4, 4.6]:
			sim.reset(Vector3.ZERO, F, v)
			var cam := _new()
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			var off_by := 0.0
			var near_by := 99.0
			var late := 0.0
			var outside := 0
			var wide := 0.0
			for i in 90:
				sim.push_rest = 9.0
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
				var f := -cam.global_transform.basis.z
				off_by = maxf(off_by, absf(rad_to_deg(wrapf(atan2(f.x, f.z) - atan2(sim.vel.x, sim.vel.z), -PI, PI))))
				if i == 30:
					late = absf(rad_to_deg(wrapf(atan2(f.x, f.z) - atan2(sim.vel.x, sim.vel.z), -PI, PI)))
				if OS.has_environment("T62START") and i % 4 == 0:
					print("%s %.1f %d: looks %.0f off, yaw %.0f goal %.0f view %.0f best %d begun %.2f begin_t %.2f reach %.2f soon %.2f d %.2f" % [place, v, i, rad_to_deg(wrapf(atan2(f.x, f.z) - atan2(sim.vel.x, sim.vel.z), -PI, PI)), rad_to_deg(cam.yaw), rad_to_deg(cam.goal_yaw), rad_to_deg(cam.view), cam._best, cam.begun, cam.begin_t, cam.reach, cam._soon_was, cam.d_now])
				near_by = minf(near_by, cam.global_position.distance_to(pts[1]))
				var mid: Vector3 = cam.global_transform.affine_inverse() * ((pts[0] + pts[1]) * 0.5)
				outside += int(mid.z > -0.2 or absf(mid.x / -mid.z) > 0.92 * 16.0 / 9.0 * tan(deg_to_rad(cam.fov) * 0.5))
				wide = maxf(wide, cam.fov)
			cam.queue_free()
			var nm := "%s, %.1f m/s" % [place, v]
			out[nm] = [snappedf(off_by, 1.0), snappedf(near_by, 0.01), outside, snappedf(wide, 1.0)]
			# (a wall at half a metre leaves room for a lens only beside him: for a fifth of a second)
			# (40 and 12 degrees until Dec 1. It stands 4.2 m behind him, not 3.1, there is room for that only further round, and it comes behind him with 120 degrees a second: Ryan, Dec 1, 21:2x)
			check(off_by < 55.0, "%s: it looks %.0f degrees off his way" % [nm, off_by])
			check(late < 28.0, "%s: half a second later %.0f" % [nm, late])
			check(near_by > 1.25, "%s: the lens is %.2f m from his chest" % [nm, near_by])
			check(outside == 0, "%s: in %d pictures he is not in it" % [nm, outside])
	info["furthest off his way, nearest to his chest, not in it, widest"] = out


## Thirty pictures a second or a hundred and twenty, or a picture that comes late: he is as large and as well placed, and the lens does not twitch.
func test_at_any_rate_of_pictures() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -200, 200, 200)
	var sim := await make_sim(k)
	var out := {}
	var usual := []
	for how: String in ["60", "30", "120", "late"]:
		sim.reset(Vector3(0, 0, 60), F, 6.5)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var t := 0.0
		var far := PackedFloat32Array()
		var n := 0
		while t < 5.0:
			var ticks := 2
			match how:
				"30":
					ticks = 4
				"120":
					ticks = 1
				"late":
					ticks = 5 if n % 17 == 16 else 2
			n += 1
			inp.clear()
			inp.x = 0.8 if t > 1.5 and t < 2.6 else 0.0
			inp.pop = t > 3.2 and t < 3.5
			sim.push_rest = 99.0
			for i in ticks:
				sim.tick(inp, 1.0 / 120.0)
				sim.events.clear()
			t += ticks / 120.0
			cam.update(ticks / 120.0, sim.pos + sim.snap_off, sim.up)
			if t > 0.8:
				far.append(cam.eye.distance_to(sim.pos + Vector3.UP - Vector3.UP * cam.legs_y))
		cam.queue_free()
		var jerk := 0.0
		for i in range(2, far.size()):
			jerk = maxf(jerk, absf(far[i] - far[i - 1]))
		var sorted := far.duplicate()
		sorted.sort()
		var mid := sorted[sorted.size() / 2]
		out[how] = [snappedf(mid, 0.001), snappedf(sorted[0], 0.01), snappedf(sorted[sorted.size() - 1], 0.01), snappedf(jerk, 0.001)]
		if how == "60":
			usual = [mid, sorted[0], sorted[sorted.size() - 1]]
		else:
			near(mid, usual[0], 0.08, "%s pictures a second: how far he is in the middle" % how)
			near(sorted[0], usual[1], 0.20, "%s pictures a second: at the nearest" % how)
			near(sorted[sorted.size() - 1], usual[2], 0.20, "%s pictures a second: at the furthest" % how)
		check(jerk < (0.06 if how != "late" else 0.12), "%s: %.3f m nearer or further in one picture" % [how, jerk])
	info["how far (middle, least, most, most in a picture)"] = out


## Up a quarter and out over its lip, small and big: his head, the lip and the place he comes down on are in one picture, his head inside the
## judges' crop (0.83 of the height), and the bigger the air, the more of it is seen under him.
func test_an_air_over_a_lip() -> void:
	var out := {}
	for r: float in [1.8, 2.6]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -40, -40, 40, 60)
		k.quarter("concrete", Vector3(0, 0, -2), F, 26, r, 88.0, 4.0)
		var sim := await make_sim(k)
		_begin(sim)
		for v: float in [6.5, 8.0, 9.5]:
			for slant: float in [0.0, 0.35]:
				sim.reset(Vector3(-6.0 * slant, 0, 5.0), F.rotated(Vector3.UP, -slant), v)
				judge.n.clear()
				rules.n.clear()
				var top := [-9.0, 0.0]
				_film(sim, "quarter %.1f m, %.1f m/s, slant %.1f" % [r, v, slant], 3.2, func(inp: SimInput, _t: float, s: SkaterSim):
					s.push_rest = 9.0
					inp.pop = s.state == SkaterSim.S.RIDE and s.up.y < 0.5 and s.vel.y > 0.5
					if s.state == SkaterSim.S.AIR and s.vert_air:
						top[1] = maxf(top[1], s.air_t)
						top[0] = maxf(top[0], s.pos.y - s.takeoff_pos.y))
				# (an air of 0.9 s and more is filmed from below now, as three judges of nine unnamed pairs want it: test_an_air_from_below. Three limits of
				# the picture before it pull against their words and are held by the shorter airs only, and printed for the others: a third of the height
				# (the lip and he, as far over it as he is, go into one picture: he is the smaller for it), the landing under the lip (the lip is the lower
				# edge), his cap inside the crop of the pairs (he rises to the upper sixth).)
				var below: bool = top[1] >= 0.85
				var of: int = judge.n.get("vert_of", 0)
				var rn: Dictionary = rules.n
				out["%.1f m, %.1f m/s, %.1f" % [r, v, slant]] = [of, snappedf(top[0], 0.1), judge.n.get("vert_all", 0), rn.get("vert of", 0), rn.get("vert small", 0), rn.get("vert both", 0), snappedf(top[1], 0.01), judge.n.get("crop_head_air", 0)]
				# three judges: "keep him at least a third of the picture high"; in an air of more than 0.8 s he is not under 30 %, head and lip in it, a
				# horizon in it at the top (nearly three metres over it both do not go into one picture). Going up at a slant he leaves the wall with his cap
				# towards the lens, which stands behind him and pans (no swing on a wall): three tenths of a second of that.
				# (0.10 of the pictures until Dec 1: the lens is 4.2 m behind him at the wall, not 3.1: Ryan, Dec 1, 21:2x; the games' airs off a wall are 0.21 to 0.25 of the height)
				if rn.get("vert of", 0) > 12 and top[0] < 2.6:
					check(below or rn.get("vert small", 0) <= maxf(0.30 * rn["vert of"], 18.0 if slant > 0.0 else 0.0), "quarter %.1f m, %.1f m/s, slant %.1f: under 30 %% of the height in %d of %d pictures" % [r, v, slant, rn.get("vert small", 0), rn["vert of"]])
					check(rn.get("vert both", 0) >= 0.88 * rn["vert of"], "quarter %.1f m, %.1f m/s, slant %.1f: head and lip in %d of %d" % [r, v, slant, rn.get("vert both", 0), rn["vert of"]])
					check(rn.get("vert horizon", 0) >= 0.95 * rn.get("vert top", 0), "quarter %.1f m, %.1f m/s, slant %.1f: a horizon in %d of %d at the top" % [r, v, slant, rn.get("vert horizon", 0), rn.get("vert top", 0)])
				if rn.get("wall", 0) > 20:
					check(rn.get("wall fast", 0) <= 0.04 * rn["wall"], "quarter %.1f m, %.1f m/s, slant %.1f: turned faster than 90 deg/s on the wall in %d of %d pictures" % [r, v, slant, rn.get("wall fast", 0), rn["wall"]])
				# (he fills a third of the height now, at the least 30 %: his cap under the crop's edge, his board and the lip go together into one picture up to
				# about 1.7 m over it, with the landing under the lip not so far up. What goes first is the landing, then the lip, not his size: the judges' order.
				# Before: to 2.4 m, 0.80 and 0.65; in a tenth of such pictures he filled less than 22 to 28 % on the plays of the critic.)
				var most: bool = top[0] > 1.7
				if of > 12:
					check(judge.n.get("vert_lip", 0) >= (0.70 if most else 0.85) * of, "quarter %.1f m, %.1f m/s, slant %.1f (%.1f m over it): head and lip in %d of %d pictures" % [r, v, slant, top[0], judge.n.get("vert_lip", 0), of])
					check(below or judge.n.get("vert_all", 0) >= (0.35 if most else 0.80) * of, "quarter %.1f m, %.1f m/s, slant %.1f: head, lip and landing in %d of %d pictures" % [r, v, slant, judge.n.get("vert_all", 0), of])
					check(below or judge.n.get("crop_head_air", 0) <= (0.20 if most else 0.12) * of, "quarter %.1f m, %.1f m/s, slant %.1f: head out of the crop in %d of %d pictures" % [r, v, slant, judge.n.get("crop_head_air", 0), of])
	check(out.values().any(func(x: Array) -> bool: return x[1] > 0.8), "(some of them were big)")
	info["pictures over the lip, how high, head + lip + landing in, of 0.8 s, under 30 % of the height, head and lip in, seconds, cap out of the crop"] = out


## An air off a wall as three judges want it filmed (rounds/02/air_camera_judges/verdicts.md): the lens stays low and looks up at him, he rises through the picture, the
## lip he left stays in it, nothing turns before the peak, he is not the smallest just then, and it is low again when he meets the wall. Written before the filmer
## did any of it (0 of 12). The old measures (head and lip, 30 % of the height) are printed beside it.
func test_an_air_from_below() -> void:
	var out := {}
	var big := 0
	for r: float in [1.8, 2.6]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -40, -40, 40, 60)
		k.quarter("concrete", Vector3(0, 0, -2), F, 26, r, 88.0, 4.0)
		var sim := await make_sim(k)
		_begin(sim)
		for v: float in [7.2, 8.0, 8.8]:
			for slant: float in [0.0, 0.3]:
				sim.reset(Vector3(-6.0 * slant, 0, 6.5), F.rotated(Vector3.UP, -slant), v)
				judge.n.clear()
				rules.n.clear()
				rules.airs.clear()
				var name := "quarter %.1f m, %.1f m/s, slant %.1f" % [r, v, slant]
				_film(sim, name, 3.4, func(inp: SimInput, _t: float, s: SkaterSim):
					s.push_rest = 9.0
					inp.pop = s.state == SkaterSim.S.RIDE and s.up.y < 0.5 and s.vel.y > 0.5)
				if rules.airs.is_empty():
					continue
				var a: Dictionary = rules.airs[0]
				out[name] = "%.2f s, %.1f m: lens %.2f over the lip, cap %.0f %% from the top, risen %.0f %%, lip %.0f %%, turned %.0f, size %.2f after %.2f, over his hips %.2f, under the lip %.0f %%, a line %.2f, landing %.2f, turned %.0f in the fall, after it %.0f (at most %.0f deg/s); top: %.1f m off through %.0f degrees, whole %.2f, head %.0f, board %.0f, lip %.0f and later %.0f, lens up %.2f, tips %.1f, landing %.2f, roll %.1f, after it tips %.0f, up %.2f | old: under 30 %% of the height %d of %d, head and lip %d" % [a.T, a.high, a.low, 50.0 - 50.0 * a.at,
					100.0 * a.rise, 100.0 * a.lip, a.pan, a.size, a.size0, a.down, a.base, a.line, a.face, a.fall, a.after, a.swing, a.d, a.fov, a.whole, a.head, a.board, 100.0 - a.base, 100.0 - a.base2, a.most_up, a.tip, a.land, a.roll, a.tip2, a.up2, rules.n.get("vert small", 0), rules.n.get("vert of", 0), rules.n.get("vert both", 0)]
				if a.high >= 1.2:
					# (low, as it was before it climbed: 39 of 42 said bigger and better filmed; changed as the same three asked for it: rounds/02/air_camera_judges_3)
					big += 1
					check(a.up_low <= 0.4, "%s: in the first third of the rise the lens is %.2f m over the lip (0.4)" % [name, a.up_low])
					check(a.most_up <= 0.85, "%s: the lens comes %.2f m over the lip (0.85: a third of his height over where it stood)" % [name, a.most_up])
					check(a.rose >= 0.15, "%s: he has risen by %.0f %% of the height (15)" % [name, 100.0 * a.rose])
					check(a.head >= 17.0 and a.head <= 30.0, "%s: his cap is %.0f %% of the height from the top at the peak (17 to 30)" % [name, a.head])
					check(a.board <= 52.0, "%s: his board is %.0f %% from the top at the peak (52)" % [name, a.board])
					check(a.base >= 9.0 and a.base <= 27.0, "%s: %.0f %% of the picture under the lip at the peak (9 to 27)" % [name, a.base])
					# (the rider of this test has no arms to hold out and hardly any legs in the air: 1.0 m from cap to board. Filmed so he is 0.22 to 0.30 in the game)
					check(a.whole >= 0.17, "%s: %.2f of the height at the top (0.17)" % [name, a.whole])
					check(a.cap >= 15.0 and a.hand <= 0.90, "%s: his cap comes to %.0f %% of the height from the upper edge (15), his hand to %.0f" % [name, a.cap, 50.0 - 50.0 * a.hand])
					# (all the way down, too: what the pairs leave of the picture begins 16.25 % from its upper edge; rounds/03/critic: "at the top he leaves the picture, only legs".
					# 7.5 % was asked of the last 0.7 s since n207, for the tilt)
					check(a.cap_late >= 16.25, "%s: in the last seven tenths of a second his cap comes to %.1f %% from the upper edge (16.25)" % [name, a.cap_late])
					check(a.line >= 0.9, "%s: the lip has a tenth of the picture under it in %.0f %% of the pictures till he is well on his way down (90)" % [name, 100.0 * a.line])
					check(a.land >= 0.95, "%s: from two fifths of the fall on where he comes down is in %.0f %% of them (95)" % [name, 100.0 * a.land])
					check(a.base2 >= a.base + 4.0, "%s: %.0f %% under the lip at the peak, %.0f at two fifths of the fall (4 more)" % [name, a.base, a.base2])
					check(absf(a.roll) <= 5.0, "%s: rolls %.1f degrees (5)" % [name, a.roll])
					check(a.pan <= 20.0, "%s: the picture turns %.0f degrees before the peak (20)" % [name, a.pan])
					check(a.down <= 0.35, "%s: the lens is %.2f m over his hips when he meets the wall (0.35)" % [name, a.down])
				else:
					check(a.low <= 0.4, "%s: the lens is %.2f m over the lip before the peak (0.4)" % [name, a.low])
					check(a.at >= 0.2, "%s: his cap is %.0f %% of the height from the top at the peak (40)" % [name, 50.0 - 50.0 * a.at])
					check(a.rise >= 0.18, "%s: he has risen by %.0f %% of the height (18)" % [name, 100.0 * a.rise])
					check(a.lip >= 0.95, "%s: the lip is in %.0f %% of it (95)" % [name, 100.0 * a.lip])
					check(a.pan <= 20.0, "%s: the picture turns %.0f degrees before the peak (20)" % [name, a.pan])
					check(a.size >= 0.8 * a.size0, "%s: %.2f of the height at the peak, %.2f at the lip (a fifth less at the most)" % [name, a.size, a.size0])
					check(a.down <= 0.02, "%s: the lens is %.2f m over his hips when he meets the wall" % [name, a.down])
					check(a.line >= 0.9, "%s: the lip is a base line with a tenth of the picture under it and more in %.0f %% of the pictures till he is well on his way down (90), %.0f %% under it at the peak" % [name, 100.0 * a.line, a.base])
					check(a.face >= 0.95, "%s: from half of the fall on lip and landing are both in %.0f %% of the pictures (95)" % [name, 100.0 * a.face])
					check(a.at <= 0.68 and a.hand <= 0.90, "%s: his cap %.0f %%, his hand %.0f %% of the height from the top" % [name, 50.0 - 50.0 * a.at, 50.0 - 50.0 * a.hand])
				check(a.fastest <= 95.0, "%s: turns %.0f degrees a second in the fall (95)" % [name, a.fastest])
				check(a.quick <= 1, "%s: in the half second after it %d pictures turn quicker than 150 degrees a second (the quickest %.0f)" % [name, a.quick, a.swing])
				if rules.n.get("wall", 0) > 20:
					check(rules.n.get("wall fast", 0) <= 0.04 * rules.n["wall"], "%s: turned faster than 90 deg/s on the wall in %d of %d pictures" % [name, rules.n.get("wall fast", 0), rules.n["wall"]])
	check(out.size() >= 6 and big >= 4, "(%d airs over 0.9 s, %d of them over 1.2 m)" % [out.size(), big])
	info["airs"] = out


## A big air off a wall in the turbine hall: from below he "shrinks to a speck under the roof" (rounds/05/briefs/judges_on_our_movement_2.md, r01, 3:0 for theirs: "the camera leaves the lip with
## him, rolls over and looks down at the coping, so the air, the turn and the way back in are all one arc"). So the lens goes up with him, over him, and looks down a little on him, on the lip and on
## the wall he comes back to. Level, at no more than the speeds a picture may tilt and turn with, never nearer than 2.2 m, no cut. Two panels (rounds/06/cam_air_judges, cam_air2_judges): under the
## roof 12 of 12 and "clearly" for this one; in the open, where he has the sky behind him, the other one (test_an_air_from_below, as round 2's judges made it) is as good or better.
func test_over_the_lip() -> void:
	var out := {}
	var big := 0
	var past := 0
	for place: String in ["quarter 1.8", "quarter 2.6", "between two", "under a roof", "past its end"]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -40, -40, 40, 60)
		var r := 1.8 if place != "quarter 2.6" else 2.6
		var wide := 26.0 if place != "past its end" else 4.0
		k.quarter("concrete", Vector3(0, 0, -2), F, wide, r, 88.0, 4.0)
		if place == "between two":
			k.quarter("concrete", Vector3(0, 0, 8.0), -F, 26, r, 88.0, 4.0)
		if place == "under a roof":
			k.box("concrete", Vector3(-20, r + 4.2, -12), Vector3(20, r + 4.6, 12), false)
		var sim := await make_sim(k)
		for v: float in [7.2, 8.0, 8.8, 9.5]:
			for slant: float in [0.0, 0.3]:
				var name := "%s, %.1f m/s, slant %.1f" % [place, v, slant]
				sim.reset(Vector3(-6.0 * slant, 0, 6.5), F.rotated(Vector3.UP, -slant), v)
				var cam := _new()
				cam.sim = sim
				cam.room_of = func(_p: Vector3) -> String: return "hall"
				holder.add_child(cam)
				cam.snap()
				var inp := SimInput.new()
				var pic: Array = []
				var after: Array = []
				var fw0 := Vector3.ZERO
				var high := 0.0
				for i in int(3.6 / DT):
					inp.clear()
					sim.push_rest = 9.0
					inp.pop = sim.state == SkaterSim.S.RIDE and sim.up.y < 0.5 and sim.vel.y > 0.5
					for q in 2:
						sim.tick(inp, DT * 0.5)
						sim.events.clear()
					if sim.state == SkaterSim.S.BAIL:
						break
					var pts := _pts(sim)
					cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
					var fw := -cam.global_transform.basis.z
					var t := tan(deg_to_rad(cam.fov) * 0.5)
					var y := func(p: Vector3) -> float:
						var l: Vector3 = cam.global_transform.affine_inverse() * p
						return 9.0 * signf(l.y) if l.z > -0.05 else l.y / (-l.z * t)
					var x_of := func(p: Vector3) -> float:
						var l: Vector3 = cam.global_transform.affine_inverse() * p
						return 9.0 if l.z > -0.05 else l.x / (-l.z * t * 16.0 / 9.0)
					# (the lip under him, or where it ends)
					var edge: Vector3 = cam._lip(sim.pos)
					edge.x = clampf(edge.x, -0.5 * wide, 0.5 * wide)
					var flies: bool = sim.state == SkaterSim.S.AIR and sim.vert_air
					var row := {"pitch": asin(fw.y), "pv": rad_to_deg(absf(asin(fw.y) - asin(fw0.y))) / DT if i > 0 else 0.0, "yv": rad_to_deg(absf(wrapf(atan2(fw.x, fw.z) - atan2(fw0.x, fw0.z), -PI, PI))) / DT if i > 0 else 0.0, "turn": rad_to_deg(fw.angle_to(fw0)) if i > 0 else 0.0,
						"near": cam.global_position.distance_to(pts[1]), "over": cam.global_position.y - pts[2].y, "cap": y.call(pts[0] + sim.up * 0.16), "lip": y.call(edge), "lip_x": x_of.call(edge), "past": absf(sim.pos.x) > 0.5 * wide, "land": y.call(sim.land_pos) if sim.land_known else -9.0, "vy": sim.vel.y, "roll": absf(rad_to_deg(asin(cam.global_transform.basis.x.y))),
						"size": 0.5 * ([pts[0] + sim.up * 0.16, pts[9], pts[10]].map(y).max() - [pts[0] + sim.up * 0.16, pts[9], pts[10], pts[11]].map(y).min()), "hid": int(sim.wq.ray(cam.global_position, pts[0])) + int(sim.wq.ray(cam.global_position, pts[1])) + int(sim.wq.ray(cam.global_position, pts[2])), "high": sim.pos.y - sim.takeoff_pos.y, "eye_y": cam.global_position.y}
					fw0 = fw
					if flies and after.is_empty():
						pic.append(row)
						high = maxf(high, row.high)
					elif not pic.is_empty():
						after.append(row)
						if after.size() > 40:
							break
				var cuts: int = cam.cuts
				cam.queue_free()
				if high < 1.2 or pic.size() < 30:
					continue
				big += 1
				var mx := func(l: Array, key: String) -> float: return l.map(func(x: Dictionary) -> float: return x[key]).max()
				var share := func(l: Array, f: Callable) -> float: return float(l.filter(f).size()) / maxf(l.size(), 1.0)
				var top: Dictionary = pic[0]
				for x: Dictionary in pic:
					if x.high > top.high:
						top = x
				var fall: Array = pic.filter(func(x: Dictionary) -> bool: return x.vy < 0.0)
				var mid: Array = pic.slice(pic.size() / 2 - 5, pic.size() / 2 + 6).map(func(x: Dictionary) -> float: return x.size)
				var size: float = mid.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / mid.size()
				var near: float = pic.map(func(x: Dictionary) -> float: return x.near).min()
				var lip: float = share.call(pic, func(x: Dictionary) -> bool: return x.lip > -0.98)
				var land: float = share.call(fall, func(x: Dictionary) -> bool: return x.land > -0.98)
				out[name] = "%.1f m, %.2f s: size %.2f in the middle, at the peak cap %.2f lip %.2f, lens %.2f over his hips, looks %.0f down, nearest %.2f; lip in %.0f %%, landing in %.0f %% of the fall; tilts %.0f and after it %.0f deg/s, turns %.0f and %.0f" % [high, pic.size() * DT, size, top.cap, top.lip, top.over, -rad_to_deg(top.pitch), near, 100.0 * lip, 100.0 * land, mx.call(pic, "pv"), mx.call(after, "pv"), mx.call(pic, "yv"), mx.call(after, "yv")]
				check(cuts == 0, "%s: a cut" % name)
				check(size >= 0.17, "%s: he is %.2f of the height in the middle of it (0.17, as before; the rider of this test has no arms to hold out: 1.0 m from cap to board)" % [name, size])
				check(near >= 2.2, "%s: the lens comes to %.2f m (2.2)" % [name, near])
				# (the panel of round 6, rounds/06/cam_air_judges: "if it looked down a little less at the top of the jump it would keep reading and gain height": 10 to 50 degrees before it, 0.4 to 1.6 m)
				check(top.over >= (-0.15 if place not in ["under a roof", "past its end"] else -0.9) and top.over <= 1.0, "%s: the lens is %.2f m over his hips at the peak (-0.15 to 1.0)" % [name, top.over])
				check(top.pitch < deg_to_rad(-4.0 if place not in ["under a roof", "past its end"] else 6.0) and top.pitch > deg_to_rad(-26.0), "%s: looks %.0f degrees down at the peak (4 to 26)" % [name, -rad_to_deg(top.pitch)])
				# ("dives steeply over him on the way down": no steeper than where they said so, 37)
				var dive: float = -rad_to_deg(minf(fall.map(func(x: Dictionary) -> float: return x.pitch).min(), after.slice(0, 12).map(func(x: Dictionary) -> float: return x.pitch).min() if after.size() > 12 else 0.0))
				check(dive <= 33.0, "%s: looks %.0f degrees down as he comes down (33)" % [name, dive])
				check(lip >= 0.90, "%s: the lip is in %.0f %% of it (90)" % [name, 100.0 * lip])
				# ("the lip, or the edge he goes back to, always in the picture in the last two thirds of the air, also where he goes off to the side")
				var late: float = share.call(pic.slice(pic.size() / 3), func(x: Dictionary) -> bool: return x.lip > -0.99 and x.lip < 0.99 and absf(x.lip_x) < 0.99)
				check(late >= 0.97, "%s: the lip, or where it ends, is in %.0f %% of the last two thirds of it (97)" % [name, 100.0 * late])
				# ("from looking up to looking down within about three pictures" of twelve a second: in no quarter of a second more than 16 degrees, so that 28 take 0.35 s and more)
				var quick := 0.0
				for i in range(0, pic.size() - 15):
					quick = maxf(quick, rad_to_deg(pic[i].pitch - pic[i + 15].pitch))
				check(quick <= 16.0, "%s: tilts %.0f degrees in a quarter of a second (16)" % [name, quick])
				# ("the rise at 6-9 is too quick on every jump, the lip sits on or off the bottom edge for about three pictures", "drops back fairly fast": the lip sinks through no more than three tenths of the
				# height in a quarter of a second, and the lens comes down at no more than 7.5 m a second; he falls at 8 and more)
				var rush := 0.0
				for i in range(0, pic.size() / 2 - 15):
					rush = maxf(rush, 0.5 * (pic[i].lip - pic[i + 15].lip))
				# (0.30 until Dec 1; with the height of that afternoon, raised = 2, still 0.30: Ryan, Dec 1, 21:2x, "the camera angle is still very low", the lens comes to the wall higher and further back)
				check(rush <= 0.33, "%s: the lip sinks through %.2f of the height in a quarter of a second (0.33)" % [name, rush])
				var all: Array = pic + after
				var sink := 0.0
				for i in range(pic.size() / 2, all.size() - 1):
					sink = maxf(sink, (all[i].eye_y - all[i + 1].eye_y) / DT)
				check(sink <= 7.5, "%s: the lens comes down at %.1f m a second (7.5)" % [name, sink])
				if pic.any(func(x: Dictionary) -> bool: return x.past):
					past += 1
				check(land >= (0.80 if place != "under a roof" else 0.60), "%s: where he comes down is in %.0f %% of the fall (80, under a roof 60)" % [name, 100.0 * land])
				check(mx.call(pic, "cap") <= 0.75, "%s: his cap comes to %.0f %% of the height from the upper edge (12)" % [name, 50.0 - 50.0 * mx.call(pic, "cap")])
				check(mx.call(pic, "hid") == 0, "%s: something between" % name)
				check(mx.call(pic, "pv") <= 70.0 and (after.is_empty() or mx.call(after, "pv") <= 70.0), "%s: tilts %.0f degrees a second, after it %.0f (70)" % [name, mx.call(pic, "pv"), mx.call(after, "pv")])
				check(mx.call(pic, "yv") <= 95.0, "%s: turns %.0f degrees a second (95)" % [name, mx.call(pic, "yv")])
				check(mx.call(pic, "turn") <= 5.0 and (after.is_empty() or mx.call(after, "turn") <= 5.0), "%s: a quick turn" % name)
				check(mx.call(pic, "roll") <= 5.0, "%s: rolls %.1f degrees (5)" % [name, mx.call(pic, "roll")])
	check(big >= 16, "(%d of them over 1.2 m)" % big)
	check(past >= 2, "(%d of them out past the end of it)" % past)
	info["airs"] = out


## ... and only there: in the open and in a bowl outside nothing of it is there on the wall, in the air or after it.
func test_outside_it_stays_below() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -40, 40, 60)
	k.quarter("concrete", Vector3(0, 0, -2), F, 26, 2.6, 88.0, 4.0)
	var sim := await make_sim(k)
	for room: String in ["", "bowl", "open", "channel", "yard", "hall"]:
		sim.reset(Vector3(0, 0, 6.5), F, 9.0)
		var cam := _new()
		cam.sim = sim
		if room != "":
			cam.room_of = func(_p: Vector3) -> String: return room
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var most := 0.0
		var flew := 0
		for i in int(3.2 / DT):
			inp.clear()
			sim.push_rest = 9.0
			inp.pop = sim.state == SkaterSim.S.RIDE and sim.up.y < 0.5 and sim.vel.y > 0.5
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			flew += int(sim.state == SkaterSim.S.AIR and sim.vert_air)
			most = maxf(most, maxf(cam.crest_in, cam.crest_late))
		cam.queue_free()
		info[room if room != "" else "nobody tells"] = [flew, snappedf(most, 0.01)]
		check(flew > 60, "%s: he flies for %d pictures" % [room, flew])
		check(most == 0.0 if room != "hall" else most > 0.9, "%s: so much of it: %.2f" % [room, most])


## In the turbine hall he is dark before a dark roof or a green girder: the filmer goes a few degrees to the side for a window or the skylight behind him. What is behind
## him there is told by the hall's plan (tools/level/zones/hall.py), for none of it has a body.
func test_behind_him_in_the_hall() -> void:
	var C := FilmerCam
	# (a point over the rim of Pit One and one over Pit Two, the lens four to five metres off at the lip)
	for c: Array in [
			["a window of the south wall", Vector3(14.5, 0.5, -6.0), Vector3(13.3, 2.6, -2.0), 1.0, 1.0],
			["the brick beside it", Vector3(17.5, 0.5, -6.0), Vector3(16.0, 2.6, -2.0), 0.4, 0.4],
			["the portal", Vector3(17.2, 0.5, -8.0), Vector3(17.9, 2.4, -3.0), 1.0, 1.0],
			["the girders of the crane", Vector3(17.0, 0.5, -9.0), Vector3(21.2, 5.9, -9.0), -0.4, -0.4],
			["the skylight, along the hall", Vector3(22.0, 0.5, -9.0), Vector3(17.5, 3.6, -8.9), 1.0, 1.0],
			["the timber of the roof", Vector3(17.0, 0.5, -13.0), Vector3(17.6, 4.8, -9.0), 0.0, 0.0]]:
		var is_it: float = C._lit(c[1], c[2])
		info[c[0]] = is_it
		check(is_it >= minf(c[3], c[4]) - 0.01 and is_it <= maxf(c[3], c[4]) + 0.01, "%s: %.1f" % [c[0], is_it])


## He jumps to a wall and rides along it (the director's run along the balcony on m66: a cut at 44.27 s, the lens behind the wall, 15 pictures without him). Where he comes to it upright
## and quick (3.8 m/s there) he is drawn up to 5 cm in the wall for six pictures, his board 2.4 cm: what the lens looks at him from lay in the wall, so that from there everything on the
## near side was "behind a wall" and everything on the other side was free. The wall begins just before the place he comes to it, so that there is room on its other side; on his left and on
## his right; with windows in it; as he is drawn, and drawn upright as far in the wall as on that run.
func test_on_a_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -120, 400, 60)
	var rows: Array = []
	for c: Array in [["toes", 14.0, 7.5, 0.2], ["fast", 12.0, 9.0, 0.0], ["slow", 18.0, 6.0, 0.4], ["flat", 8.0, 8.0, 0.9]]:
		for side: float in [1.0, -1.0]:
			for what: String in ["begins", "whole", "windows"]:
				var x := rows.size() * 14.0 - 330.0
				# (where he is 1.05 s after he has begun, 0.30 s after the pop)
				var a: float = deg_to_rad(c[1])
				var from := Vector3(x - side * (float(c[2]) * 1.05 * sin(a) + 0.1 - float(c[3]) * 0.1), 0, 4.0)
				var touch := 4.0 - float(c[2]) * 1.05 * cos(a)
				var at := touch + 0.9
				while at > touch - 14.0:
					var long := 14.0 if what == "begins" else 2.2
					if what == "whole":
						at = touch + 30.0
						long = 60.0
					k.box("concrete", Vector3(minf(x, x + side * 0.4), 0, at - long), Vector3(maxf(x, x + side * 0.4), 5.0, at), false)
					at -= long + (1.0 if what == "windows" else 99.0)
				for drawn: String in ["", "in it"]:
					rows.append(["%s %s %s %s" % [c[0], "right" if side > 0.0 else "left", what, drawn], from, Vector3(side * sin(a), 0, -cos(a)), float(c[2]), drawn, Vector3(side, 0, 0)])
	var sim := await make_sim(k)
	var on_walls := 0
	for r: Array in rows:
		sim.reset(r[1], r[2], r[3], 7)
		var an := RiderAnimator.new()
		holder.add_child(an)
		an.setup(sim, Hero.build())
		an.teleport()
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var hid := 0
		var hid_most := 0
		var in_it := 0
		var on := 0
		var near := INF
		var was := 0.0
		for i in 150:
			inp.clear()
			sim.push_rest = 99.0
			inp.pop = i >= 24 and i < 45
			inp.lock = i >= 48 and i < 114
			for q in 2:
				sim.tick(inp, DT * 0.5)
				an.record_tick()
				for e: Dictionary in sim.events:
					an.on_event(e)
				sim.events.clear()
			if sim.state == SkaterSim.S.BAIL:
				break
			an.update(DT, 1.0)
			var gx := an.global_transform
			var deck := an.frame_pos
			var pts: Array[Vector3] = [gx * an.rig.bone_global(RiderRig.HEAD).origin, gx * an.rig.bone_global(RiderRig.CHEST).origin, gx * an.rig.bone_global(RiderRig.HIPS).origin]
			on += 1 if sim.state == SkaterSim.S.WALL else 0
			if r[4] != "" and (sim.state == SkaterSim.S.AIR and on == 0 or sim.state == SkaterSim.S.WALL and on <= 6):
				if on > 0:
					deck += (r[5] as Vector3) * ((sim.pos - deck).dot(r[5]) + 0.024 - 0.003 * (on - 1))
				for q in 3:
					pts[q] = deck + Vector3.UP * [1.42, 1.10, 0.68][q] + (r[5] as Vector3) * (0.0 if on == 0 else [0.03, 0.03, 0.0][q])
			cam.update(DT, deck, sim.up, pts[0], pts[1])
			if sim.state == SkaterSim.S.WALL:
				if (cam.way_p[0] - sim.pos).dot(sim.wall_n) < 0.05:
					in_it += 1
				near = minf(near, cam.reach)
			elif on == 0:
				was = cam.reach
			if on > 6 or r[4] == "" and on > 0:
				var seen := 0
				for p: Vector3 in pts + ([deck + sim.up * 0.18] as Array[Vector3]):
					if not sim.wq.ray(cam.eye, p + (cam.eye - p).normalized() * 0.12):
						seen += 1
				hid = hid + 1 if seen <= 1 else 0
				hid_most = maxi(hid_most, hid)
		if on > 8:
			on_walls += 1
		info[r[0]] = "%d on it, looked from in it %d, lens %.2f, then %.2f m, hidden %d, cuts %d" % [on, in_it, was, near, hid_most, cam.cuts]
		check(in_it == 0 and hid_most <= 2 and cam.cuts == 0 and (on <= 8 or near > was * 0.85), "%s: %s" % [r[0], info[r[0]]])
		cam.queue_free()
		an.queue_free()
	check(on_walls >= 36, "%d wallrides of %d" % [on_walls, rows.size()])


## He rolls back (the critic of round 4, picture 078: he came back down off a ledge, and the lens went right round him the long way, over a parapet behind which he was seen from the chest up for
## 36 pictures): the short way round is the one to behind him, whatever the lens would do at first about a wall that stands there. A wall across his way behind where he turns back, whole or
## on one side of him, high and low; back 35 and 45 degrees off the way he came, so that one way round is 70 and 90 degrees shorter.
func test_the_short_way_round() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -1800, -60, 1900, 60)
	var rows: Array = []
	for v: float in [1.3, 1.8]:
		for high: float in [0.9, 2.4]:
			for across: float in [0.0, 1.0, -1.0]:
				for behind: float in [1.0, 1.7]:
					for off: float in [35.0, -35.0, 45.0, -45.0]:
						var x := rows.size() * 8.0 - 800.0
						var z := 4.0 - v * 70.0 / 60.0 - behind
						k.box("concrete", Vector3(x - (3.2 if across <= 0.0 else -0.2), 0, z - 0.3), Vector3(x + (3.2 if across >= 0.0 else -0.2), high, z), false)
						for to: float in [1.0, -1.0]:
							rows.append([x, "wall %.1f m high, %.1f m behind, %s, back %.0f degrees off, %.1f m/s, %.0f" % [high, behind, "whole" if across == 0.0 else ("right" if across > 0.0 else "left"), off, v, to], off, v, to])
	var sim := await make_sim(k)
	var long_ways := 0
	var turns: Array = []
	for r: Array in rows:
		sim.reset(Vector3(r[0], 0, 4.0), F, r[3], 7)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var turned := 0.0
		var at_first := 0.0
		for i in 190:
			inp.clear()
			sim.push_rest = 99.0
			if i == 70:
				sim.reset(sim.pos, -F.rotated(Vector3.UP, deg_to_rad(r[2])), r[3], 7)
				# (what it has in mind at that moment is to go 63 degrees past behind him, because of what stood there a moment ago: as on that run)
				for q in cam._short.size():
					cam._short[q] = 0.9
				cam._best = cam.AHEAD_I + (3 if r[2] < 0.0 else -3) * int(r[4])
				cam._short[cam._best] = 0.0
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			var was: float = cam.yaw
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			if i == 70:
				at_first = wrapf(cam.goal_yaw - cam.yaw, -PI, PI)
			if i > 70:
				turned += wrapf(cam.yaw - was, -PI, PI)
				if absf(wrapf(cam.goal_yaw - cam.yaw, -PI, PI)) < 0.5:
					break
		# (to 190 degrees: it goes out beside him for the wall, by the shorter way to there, and on round from there: some of these ways do)
		if absf(at_first) < 2.7 and absf(at_first) > 1.5 and turned * at_first < 0.0 and absf(turned) > 3.32:
			turns.append("%.0f/%.0f" % [rad_to_deg(at_first), rad_to_deg(turned)])
			long_ways += 1
			if long_ways <= 8:
				check(false, "%s: %.0f degrees to behind him, and it turned by %.0f" % [r[1], rad_to_deg(at_first), rad_to_deg(turned)])
		cam.queue_free()
	check(long_ways == 0, "%d long ways round" % long_ways)
	info["the long way round"] = "%d of %d: %s" % [long_ways, rows.size(), turns]


## He grinds round the corner of a block that a pillar stands on (the critic of round 4, picture 099, Viaduct Pier Three): for a quarter of a second the pillar was between him and the lens. Round
## it to the left and to the right, the pillar 0.9 and 1.3 m in from the edge, at three speeds: the lens goes out on the open side in time.
func test_a_grind_round_a_pier() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -60, 600, 60)
	var rows: Array = []
	for pieces: bool in [false, true]:
		for side: float in [1.0, -1.0]:
			for c_v: Array in [[0.9, 3.5], [0.9, 4.6], [0.9, 6.0], [1.3, 3.5], [1.3, 4.6], [1.3, 6.0]]:
				var inner: float = c_v[0]
				var v: float = c_v[1]
				var x := rows.size() * 30.0 - 360.0
				# along it and round (a corner of 90 degrees in six), then along the other side: one edge, or three that meet, as at the pier
				var round_it := PackedVector3Array()
				var c := Vector3(x + side * 1.0, 1.4, -2.0)
				for i in 7:
					round_it.append(c + Vector3(-side * cos(i * PI / 12.0), 0, -sin(i * PI / 12.0)))
				var before := PackedVector3Array([Vector3(x, 1.4, 4.0), round_it[0]])
				var after := PackedVector3Array([round_it[6], Vector3(x + side * 7.0, 1.4, -3.0)])
				if pieces:
					for pts: PackedVector3Array in [before, round_it, after]:
						k.rail("steel", pts, 0.03, false)
				else:
					k.rail("steel", PackedVector3Array([before[0]]) + round_it + PackedVector3Array([after[1]]), 0.03, false)
				k.box("concrete", Vector3(minf(x + side * inner, x + side * (inner + 1.2)), 0, -3.0 + inner), Vector3(maxf(x + side * inner, x + side * (inner + 1.2)), 6.0, -1.8 + inner), false)
				rows.append([x, "pillar on the %s, %.1f m in, %.1f m/s%s" % ["right" if side > 0.0 else "left", inner, v, ", three edges" if pieces else ""], v])
	var sim := await make_sim(k)
	var most := 0
	var on_rails := 0
	for r: Array in rows:
		sim.reset(Vector3(r[0], 1.4 + 0.12, 3.6), F, r[2], 7)
		sim.state = SkaterSim.S.AIR
		sim.air_t = 0.3
		sim.takeoff_kind = "pop"
		sim.takeoff_pos = Vector3(r[0], 1.0, 5.0)
		sim.vel = F * float(r[2]) - Vector3.UP * 0.8
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var hid := 0
		var on := 0
		var turned := false
		for i in 240:
			inp.clear()
			inp.lock = true
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			if sim.state == SkaterSim.S.GRIND:
				sim.bal = 0.0
				sim.bal_v = 0.0
				on += 1
			elif on > 10:
				break
			if absf(sim.fwd.x) > 0.95:
				turned = true
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			if i > 30:
				var n := 0
				for q: int in [0, 1, 2, 5, 6, 7, 8]:
					n += int(sim.wq.ray(cam.eye, pts[q] + (cam.eye - pts[q]).normalized() * 0.14))
				hid += int(n >= 2)
		on_rails += int(turned)
		most = maxi(most, hid)
		# (3 until Dec 1: it comes round the corner as late as theirs does: Ryan, Dec 1, 21:2x and 22:0x, behind him along the edge)
		check(hid <= 12, "%s: two of seven places of him and more behind the pillar in %d pictures" % [r[1], hid])
		info[r[1]] = "%d pictures on it%s, %d with the pillar between" % [on, ", round the corner" if turned else "", hid]
		cam.queue_free()
	check(on_rails >= 20, "%d of %d came round the corner" % [on_rails, rows.size()])


## Speed is felt in what streams by: at seven metres a second the ground comes out under the picture nearly as fast as in the games at more than twice
## that (3.2 heights of the picture a second there: tools/check/cam_flow.py; 1.04, 1.72, 2.09 here before this test). He stands in the picture as large as he did,
## inside the judges' crop, and the ground he comes to in a second is seen past him.
func test_the_ground_streams() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	var sim := await make_sim(k)
	_begin(sim)
	var out := {}
	for v: float in [4.5, 7.0, 8.6]:
		sim.reset(Vector3(0, 0, 60), F, v)
		judge.lists.clear()
		judge.n.clear()
		var cam := _film(sim, "%.1f m/s" % v, 2.5, func(_inp: SimInput, _t: float, s: SkaterSim): s.push_rest = 9.0, 1.2)
		judge.shows(cam.global_transform, cam.fov, _pts(sim), sim.pos + sim.vel, "1.0")
		var flow: float = judge.q("flow_" + ("4" if v < 6.0 else ("6" if v < 8.0 else "8")), 0.5)
		out["%.1f m/s" % v] = {"streams": snappedf(flow, 0.01), "fills": snappedf(judge.q("size", 0.5), 0.01), "head": snappedf(judge.q("head_row", 0.5), 0.01), "feet": snappedf(judge.q("feet_row", 0.5), 0.01), "up": snappedf(judge.q("high_" + ("4" if v < 6.0 else ("6" if v < 8.0 else "8")), 0.5), 0.01), "lens": snappedf(cam.fov, 0.1)}
		# (what the lens at 1.4 m gives, less a twentieth: Ryan, Dec 1, "they're a little bit higher than ours", "take the middle height", goes before PROMPT's "close and low". With the lens at 0.82 m
		# it was 1.30, 2.25, 2.8; with round 7's speed mode, which is off, 1.30, 2.8 and 3.7)
		# (and what the lens at 1.9 m gives, less a twentieth: Ryan, Dec 1, 21:2x, "it also feels like the camera angle is still very low"; theirs is 1.97 and 1.88 m up)
		check(flow >= {4.5: 0.74, 7.0: 1.17, 8.6: 1.46}[v], "%.1f m/s: the ground streams by at %.2f heights of the picture a second" % [v, flow])
		# (0.34 until Dec 1: from 4.2 m, theirs 4.38 and 4.08)
		check(judge.q("size", 0.5) >= 0.33 and judge.q("size", 0.5) <= 0.44, "%.1f m/s: he fills %.2f" % [v, judge.q("size", 0.5)])
		check(judge.q("feet_row", 0.9) <= 0.80 and judge.q("feet_row", 0.5) >= 0.70 and judge.q("head_row", 0.1) >= 0.17, "%.1f m/s: from %.2f to %.2f of the height of the picture" % [v, judge.q("head_row", 0.1), judge.q("feet_row", 0.9)])
		# (until Dec 1 it was seen past him as well: he was off the middle. He is in the middle of the picture as theirs is: Ryan, Dec 1, 22:0x, "always behind the skater")
		check(judge.n.get("next_out_1.0", 0) + judge.n.get("next_hidden_1.0", 0) == 0, "%.1f m/s: where he will be in a second is not seen" % v)
		cam.queue_free()
	info["speeds"] = out


## He brakes to a standstill, stands, turns once round on the spot and pushes off (Ryan's wish): it comes round with him, his way and no other, not quicker than it can
## be watched, and ends as far off behind him as before; where he stands it comes a little nearer and lower over two seconds.
func test_he_stands_and_turns() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	var sim := await make_sim(k)
	if not "stands" in sim:
		info["standing"] = "not in this simulation"
		check(true, "(he does not stand here)")
		return
	var out := {}
	for side: float in [1.0, -1.0]:
		sim.reset(Vector3(0, 0, 20), F, 3.5)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var since := -1.0
		var was := INF
		var far0 := 0.0
		var high0 := 0.0
		var far1 := 0.0
		var high1 := 0.0
		var off0 := 0.0
		var off1 := 0.0
		var off2 := 0.0
		var back := 0.0
		var most := 0.0
		var turned := 0.0
		var fwd_was := 0.0
		for i in int(14.0 / DT):
			inp.clear()
			if since < 0.0:
				inp.y = -1.0
			elif since > 2.4 and since <= 2.4 + 360.0 / 140.0:
				inp.x = side
			elif since > 6.6 and since <= 8.4:
				inp.y = 1.0
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			if since < 0.0:
				if bool(sim.get("stands")):
					since = 0.0
					far0 = Vector2(cam.global_position.x - sim.pos.x, cam.global_position.z - sim.pos.z).length()
					high0 = cam.global_position.y - sim.pos.y
				continue
			since += DT
			var f := -cam.global_transform.basis.z
			var h := atan2(f.x, f.z)
			var off := wrapf(h - atan2(sim.fwd.x, sim.fwd.z), -PI, PI)
			var fw := atan2(sim.fwd.x, sim.fwd.z)
			if since > 2.4 and since <= 6.6:
				if was < INF:
					var d := wrapf(h - was, -PI, PI)
					var his := wrapf(fw - fwd_was, -PI, PI)
					turned += his
					if signf(d) != signf(turned) and absf(turned) > 0.02:
						back += absf(d)
					most = maxf(most, absf(d) / DT)
				was = h
				fwd_was = fw
			if absf(since - 2.35) < DT * 0.6:
				off0 = off
				far1 = Vector2(cam.global_position.x - sim.pos.x, cam.global_position.z - sim.pos.z).length()
				high1 = cam.global_position.y - sim.pos.y
			if absf(since - 6.5) < DT * 0.6:
				off1 = off
			if absf(since - 8.3) < DT * 0.6:
				off2 = off
		cam.queue_free()
		out["to the right" if side > 0.0 else "to the left"] = [snappedf(rad_to_deg(turned), 1.0), snappedf(rad_to_deg(back), 0.1), snappedf(rad_to_deg(most), 1.0), snappedf(rad_to_deg(off0), 1.0), snappedf(rad_to_deg(off1), 1.0), snappedf(rad_to_deg(off2), 1.0), snappedf(far0 - far1, 0.01), snappedf(high0 - high1, 0.01)]
		check(since > 8.4, "(he stands, turns and pushes off)")
		check(absf(rad_to_deg(turned)) > 300.0, "(he turns %.0f degrees)" % rad_to_deg(turned))
		check(rad_to_deg(back) < 4.0, "the picture turns %.1f degrees against him as he turns (4)" % rad_to_deg(back))
		check(rad_to_deg(most) <= 150.0, "... and %.0f degrees a second at the most (150)" % rad_to_deg(most))
		check(absf(rad_to_deg(wrapf(off1 - off0, -PI, PI))) < 12.0, "... and looks %.0f degrees off where he faces after it, %.0f before" % [rad_to_deg(off1), rad_to_deg(off0)])
		check(absf(rad_to_deg(wrapf(off2 - off0, -PI, PI))) < 20.0, "... and %.0f as he has pushed off" % rad_to_deg(off2))
		check(far0 - far1 >= 0.2 and far0 - far1 <= 0.7, "it comes %.2f m nearer where he stands (0.2 to 0.7)" % (far0 - far1))
		check(high0 - high1 >= 0.05 and high0 - high1 <= 0.35, "... and %.2f m lower (0.05 to 0.35)" % (high0 - high1))
	info["turned, against him, quickest, off where he faces before, after, pushed off, nearer, lower"] = out


## Whoever steers sees where he goes (Ryan on m48, Nov 29: "when you're trying to turn right, sometimes the camera turns the opposite direction"; tests/cam_pilot.gd on the whole
## level). On open ground, beside a wall, along ledges, among posts and over a bank, with the keys pressed long and short: the picture never turns against a key that is held
## (but slowly back to him, where it is far off his way), it looks no more than 35 degrees off his way from two metres a second on, it turns no quicker than he does, and
## where nobody steers it stands still.
func test_it_never_turns_against_the_stick() -> void:
	var out := {}
	for place: String in ["open ground", "beside a wall", "along ledges", "among posts", "over a bank"]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -200, -200, 200, 200)
		if place == "beside a wall":
			k.box("concrete", Vector3(1.6, 0, -120), Vector3(2.2, 3.5, 30), false)
		elif place == "along ledges":
			for i in 10:
				k.box("concrete", Vector3(0.9 if i % 2 == 0 else -2.0, 0, 8.0 - i * 7.0), Vector3(2.0 if i % 2 == 0 else -0.9, 0.4, 12.0 - i * 7.0))
		elif place == "among posts":
			for i in 14:
				var x: float = [-2.2, 1.9, -3.4, 3.1][i % 4]
				k.box("concrete", Vector3(x - 0.2, 0, 6.0 - i * 3.0), Vector3(x + 0.2, 4.0, 6.4 - i * 3.0), false)
		elif place == "over a bank":
			k.bank("concrete", Vector3(0, 0, 2), F, 60, 1.1, 20.0)
		var sim := await make_sim(k)
		_begin(sim)
		var against := 0
		var outside := 0
		var held := 0
		var off_by := 0
		var fast := 0
		var quick := 0
		var still := 0
		var shakes := 0
		var most := 0.0
		var most_off := 0.0
		var late_n := 0
		for v: float in [2.6, 4.5, 6.5]:
			for first: float in [1.0, -1.0]:
				sim.reset(Vector3(0, 0, 14), F, v)
				var cam := _new()
				cam.sim = sim
				holder.add_child(cam)
				cam.snap()
				var inp := SimInput.new()
				var was := INF
				var h_was := INF
				var since := 9.0
				var straight := 0.0
				var down := 0.0
				var key_was := 0.0
				for i in int(7.0 / DT):
					var t := i * DT
					inp.clear()
					inp.y = 1.0
					# (long, short, the other way; nothing; taps)
					for seg: Array in [[0.8, 1.1, 1.0], [1.4, 1.8, -1.0], [1.95, 2.05, 1.0], [2.2, 2.3, 1.0], [2.5, 2.9, 1.0], [3.0, 3.6, -1.0], [3.6, 3.75, 1.0], [5.2, 5.3, -1.0], [5.5, 6.1, 1.0]]:
						if t >= float(seg[0]) and t < float(seg[1]):
							inp.x = float(seg[2]) * first
					since = 0.0 if inp.x != 0.0 else since + DT
					# (what the game makes of a key, aim_help.gd)
					down = down + DT if inp.x != 0.0 and inp.x == key_was else 0.0
					key_was = inp.x
					if inp.x != 0.0:
						inp.x = AimHelp.steer(inp.x, down, sim.vel.length())
					for q in 2:
						sim.tick(inp, DT * 0.5)
						sim.events.clear()
					if sim.state == SkaterSim.S.BAIL:
						break
					var pts := _pts(sim)
					cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
					var f := -cam.global_transform.basis.z
					var h := atan2(f.x, f.z)
					var mid: Vector3 = cam.global_transform.affine_inverse() * ((pts[0] + pts[1]) * 0.5)
					outside += int(mid.z > -0.2 or absf(mid.x / -mid.z) > 0.92 * 16.0 / 9.0 * tan(deg_to_rad(cam.fov) * 0.5))
					var his := Vector2(sim.vel.x, sim.vel.z)
					var w := atan2(his.x, his.y)
					if was < INF and t > 0.5 and sim.state == SkaterSim.S.RIDE and sim.up.y > 0.64:
						# (right is less)
						var rate := rad_to_deg(wrapf(was - h, -PI, PI)) / DT
						var off := absf(rad_to_deg(wrapf(h - w, -PI, PI)))
						most = maxf(most, absf(rate))
						quick += int(absf(rate) > 130.0)
						if inp.x != 0.0:
							held += 1
							# (until Dec 1 every such picture counted. It is late by a third of a second now, as theirs is: the end of the turn before it, still going on towards
							# his way, is no turn against the key, nor is the quarter of a second in which it stops; one away from his way is. Ryan, Dec 1, 21:2x, goes before Nov 29 there)
							var left_of := wrapf(h - w, -PI, PI)
							late_n += int(rate * inp.x < -5.0)
							if rate * inp.x < -5.0 and left_of * rate < 0.0 and absf(left_of) > deg_to_rad(3.0) and down > 0.25:
								against += 1
						if his.length() > 2.0:
							fast += 1
							off_by += int(off > 35.0)
							most_off = maxf(most_off, off)
						straight = straight + DT if absf(rad_to_deg(wrapf(w - h_was, -PI, PI))) < 0.1 else 0.0
						# (0.8 and 0.6 s until Dec 1: what a turn leaves is made up for in a second, not in a tenth of one)
						if since > 1.3 and straight > 1.1:
							still += 1
							shakes += int(absf(rate) > 15.0)
							if absf(rate) > 15.0 and OS.has_environment("T62STEER"):
								print("%s v %.1f first %.0f t %.2f at %s up %.2f: %.0f deg/s | yaw %.1f goal %.1f view %.1f rides %.2f aside %.2f side %.2f tie %.2f best %d blind %.2f" % [place, v, first, t, sim.pos.snappedf(0.1), sim.up.y, rate, rad_to_deg(cam.yaw), rad_to_deg(cam.goal_yaw), rad_to_deg(cam.view), cam.rides, cam.aside, cam.side_now, cam.tie, cam._best, cam.blind])
					was = h
					h_was = w
				cam.queue_free()
		out[place] = [held, against, snappedf(most_off, 1.0), off_by, fast, snappedf(most, 1.0), still, shakes, late_n]
		check(held > 300, "(%s: he steers in %d pictures)" % [place, held])
		check(outside == 0, "%s: in %d pictures he is not in it" % [place, outside])
		var hits: bool = place == "beside a wall" or place == "among posts" or place == "along ledges"
		# (none at all until Dec 1; a hundredth of them: on a bank his way bends by itself, among posts he runs into them)
		check(against <= (0.03 if hits else 0.01) * held, "%s: in %d of %d pictures the picture turns against the key that is held" % [place, against, held])
		# (a wall or a post that he runs along turns him at once)
		# (0.025, and none at all on open ground, until Dec 1: the picture follows in a third of a second. Ryan, Dec 1, 21:2x)
		check(off_by <= (0.10 if hits else 0.03) * fast, "%s: in %d of %d pictures it looks more than 35 degrees off his way, at most %.0f" % [place, off_by, fast, most_off])
		check(quick <= (0.02 * fast if hits else 0.0), "%s: %d pictures of %d turn quicker than 130 degrees a second, at most %.0f" % [place, quick, fast, most])
		# (aside for a post or a wall that comes, as slowly as 40 degrees a second)
		check(shakes <= (0.05 if hits else 0.02) * still, "%s: where he goes straight on it turns in %d of %d pictures" % [place, shakes, still])
	info["steered, against it, furthest off his way, over 35 degrees of so many, quickest, straight on, turned"] = out


## Up a bank, to a standstill on it and down again backwards: the new "behind him" is there within a second, it turns once, the way that is steered if one is.
func test_it_comes_round_when_he_rolls_back() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.bank("concrete", Vector3(0, 0, 0), F, 30, 3.0, 24.0)
	var sim := await make_sim(k)
	_begin(sim)
	var out := {}
	for x: float in [0.0, 1.0, -1.0]:
		sim.reset(Vector3(0, 0, 6), F, 4.0)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var since := -1.0
		var there := -1.0
		var wrong := 0
		var was := INF
		for i in int(6.0 / DT):
			inp.clear()
			# (held as he comes to a standstill and begins to roll back)
			inp.x = x if since >= 0.0 and since < 0.25 or since < 0.0 and sim.vel.z < 0.0 and sim.vel.length() < 1.0 else 0.0
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			var f := -cam.global_transform.basis.z
			var h := atan2(f.x, f.z)
			if since < 0.0 and sim.vel.z > 0.3:
				since = 0.0
			elif since >= 0.0:
				since += DT
				var w := atan2(sim.vel.x, sim.vel.z)
				if x != 0.0 and since < 0.25 and was < INF and wrapf(was - h, -PI, PI) * x < -deg_to_rad(20.0) * DT:
					wrong += 1
				if there < 0.0 and absf(wrapf(h - w, -PI, PI)) < deg_to_rad(25.0):
					there = since
			was = h
		cam.queue_free()
		out["stick %+.0f" % x] = [snappedf(there, 0.01), wrong]
		check(since > 1.0, "(he rolls back)")
		# (within a second until Dec 1: half a turn in that is 180 degrees a second and more. Ryan, Dec 1, 21:2x: no quicker than 126 where nobody steers, 89 where somebody does)
		check(there >= 0.0 and there <= 2.0, "stick %+.0f: behind him again after %.2f s (2.0)" % [x, there])
		check(wrong == 0, "stick %+.0f: in %d pictures it turns against it" % [x, wrong])
	info["behind him again after, against the stick"] = out


## A filmer has weight: he is a step behind when he is pushed away from and comes up again, his knees give when the two of them land. The lens moves
## for that, and does not turn: no shake.
func test_it_has_weight() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	var sim := await make_sim(k)
	var runs := {}
	for w: float in [0.0, 1.0]:
		sim.reset(Vector3(0, 0, 60), F, 4.6)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		cam.weight = w * cam.weight
		var inp := SimInput.new()
		var rows: Array = []
		var landed := -1
		for i in int(2.6 / DT):
			inp.clear()
			inp.pop = i > 50 and i < 70
			sim.push_rest = 9.0
			var air: bool = sim.state == SkaterSim.S.AIR
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			if air and sim.state == SkaterSim.S.RIDE:
				landed = i
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			rows.append([cam.global_position, -cam.global_transform.basis.z])
		runs[w] = rows
		runs["landed"] = landed
		cam.queue_free()
	var at: int = runs.landed
	check(at > 0, "(he came down)")
	var deep := 0.0
	var turns := 0.0
	for i in range(at, mini(at + 30, runs[0.0].size())):
		deep = maxf(deep, runs[0.0][i][0].y - runs[1.0][i][0].y)
		turns = maxf(turns, rad_to_deg((runs[0.0][i][1] as Vector3).angle_to(runs[1.0][i][1])))
	var left := absf(runs[0.0][mini(at + 54, runs[0.0].size() - 1)][0].y - runs[1.0][mini(at + 54, runs[0.0].size() - 1)][0].y)
	info["a landing: so deep, turned by so much, left after 0.9 s"] = [snappedf(deep, 0.001), snappedf(turns, 0.01), snappedf(left, 0.001)]
	check(deep > 0.03 and deep < 0.13, "his knees give by %.3f m" % deep)
	check(turns < 0.5, "... and the picture turns by %.2f degrees for it" % turns)
	check(left < 0.01, "... and 0.9 s later he is %.3f m lower" % left)
	# a push
	var fars := {}
	for w: float in [0.0, 1.0]:
		sim.reset(Vector3(0, 0, 60), F, 2.2)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		cam.surge *= w
		var inp := SimInput.new()
		var far := PackedFloat32Array()
		for i in int(3.6 / DT):
			inp.clear()
			inp.push = i > 60 and i < 100
			sim.push_rest = 0.0 if i == 61 else (9.0 if i < 61 or i > 75 else sim.push_rest)
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			far.append(Vector2(cam.global_position.x - sim.pos.x, cam.global_position.z - sim.pos.z).length())
		fars[w] = far
		cam.queue_free()
	var most := 0.0
	for i in range(60, 160):
		most = maxf(most, fars[1.0][i] - fars[0.0][i])
	var end: int = fars[0.0].size() - 1
	info["a push: so much further away for it, left after, his speed"] = [snappedf(most, 0.01), snappedf(fars[1.0][end] - fars[0.0][end], 0.01), snappedf(sim.vel.length(), 0.1)]
	check(most > 0.08 and most < 0.35, "he is pushed away from by %.2f m" % most)
	check(absf(fars[1.0][end] - fars[0.0][end]) < 0.03, "... and it comes up again: %.2f m" % (fars[1.0][end] - fars[0.0][end]))


## A jump that would end in the river, over the parapet or on to it: nobody comes down there, so the picture does not plunge after the place (a player
## saw the horizon fall by fifteen degrees in a fifth of a second and come back when the trucks caught the parapet: rehearsal run_07, picture 4125).
func test_a_jump_beside_the_water() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 2.2, 60)
	k.box("concrete", Vector3(1.6, 0, -60), Vector3(2.2, 0.6, 60), false)
	k.plane("concrete", 2.2, -60, 80, 60, -6.0)
	var sim := await make_sim(k)
	sim.water = [{"name": "River", "level": -2.5, "min": [2.2, -60.0], "max": [80.0, 60.0]}]
	_begin(sim)
	for slant: float in [0.10, 0.35, 0.50, 0.65]:
		sim.reset(Vector3(0.7 - 5.0 * sin(slant) * 1.03, 0, 8.0), F.rotated(Vector3.UP, -slant), 5.0)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var was := 0.0
		var most := 0.0
		var wet := 0
		for i in 120:
			inp.clear()
			sim.push_rest = 9.0
			inp.pop = i > 30 and i < 62
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			if sim.state == SkaterSim.S.BAIL or sim.pos.y < -0.3:
				break
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			if sim.state == SkaterSim.S.AIR and sim.land_known and sim.land_pos.y < -2.5:
				wet += 1
			var tilt := rad_to_deg(asin(clampf(-cam.global_transform.basis.z.y, -1.0, 1.0)))
			if i > 30 and sim.state == SkaterSim.S.AIR and sim.air_t < 0.45:
				most = maxf(most, (was - tilt) / DT)
			was = tilt
		info["slant %.2f: pictures in which he would come down in the water, quickest tilt down" % slant] = [wet, snappedf(most, 0.1)]
		check(most < 60.0, "slant %.2f: the picture is tilted down at %.0f degrees a second" % [slant, most])
		cam.queue_free()
	sim.water = []


## He turns round on the board at every trick: the filmer stays on the side he is on, and comes over to the other when that has become his. (It went
## from one side to the other in a second and a quarter every time, and he swam across the picture: 65 times a minute, in the games 46 to 51.)
func test_he_turns_on_the_board() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0, 60), F, 5.0)
	var cam := _new()
	cam.sim = sim
	holder.add_child(cam)
	cam.snap()
	var inp := SimInput.new()
	var was := 0.0
	var most := 0.0
	var all := 0.0
	for i in 480:
		inp.clear()
		sim.push_rest = 9.0
		if i > 60 and i % 75 == 0:
			sim.switched = not sim.switched
		for q in 2:
			sim.tick(inp, DT * 0.5)
			sim.events.clear()
		var pts := _pts(sim)
		cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
		var f := -cam.global_transform.basis.z
		var y := rad_to_deg(atan2(f.x, f.z))
		if i > 62:
			most = maxf(most, absf(wrapf(y - was, -180.0, 180.0)) / DT)
			all += absf(wrapf(y - was, -180.0, 180.0))
		was = y
	info["switch, regular, switch: quickest pan, deg a second in the middle"] = [snappedf(most, 0.1), snappedf(all / (418 * DT), 0.1)]
	check(most < 14.0, "it pans at %.0f degrees a second because he turned round on the board" % most)
	check(all / (418 * DT) < 5.0, "... %.1f degrees a second in the middle" % (all / (418 * DT)))
	cam.queue_free()


## Over the coping at a walk he drops in: the filmer on the deck sees him go down the wall, is not at his back and not on top of him, and follows.
## (A player had the lens half a metre behind him.)
func test_drop_in() -> void:
	var out := {}
	for wall: Array in [[1.5, 72.0, 0.0], [1.8, 84.0, 0.0], [2.2, 86.0, 0.15], [2.4, 78.0, 0.0]]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		var h := k.quarter("smooth", Vector3(0, 0, -8), F, 24.0, wall[0], wall[1], 8.0, wall[2])
		var sim := await make_sim(k)
		_begin(sim)
		for v: float in [1.0, 2.0, 3.2, 4.0]:
			for deg: float in [0.0, 20.0, -35.0]:
				var d := (-F).rotated(Vector3.UP, deg_to_rad(deg))
				sim.reset(Vector3(0, h + 0.01, -8.0 - float(wall[0]) * sin(deg_to_rad(wall[1])) - 0.4 - v * 0.9), d, v)
				judge.n.clear()
				var near_by := [99.0, 0, 0.0]
				var name := "wall %.1f m, %.1f m/s, %.0f deg" % [wall[0], v, deg]
				var cam := _film(sim, name, 3.4, func(_inp: SimInput, _t: float, s: SkaterSim):
					s.push_rest = 9.0
					if s.drop_t >= 0.0:
						near_by[1] = 1
					near_by[2] += 1.0, 0.4)
				out[name] = [near_by[1], judge.n.get("covered", 0), judge.n.get("near", 0), judge.n.get("from the front", 0)]
				check(near_by[1] == 1, "(%s: he drops in)" % name)
				cam.queue_free()
		# (as he tips in, the coping is before his feet and the board for a moment, whoever stands on the deck: a seventh of a second, nothing more of him)
		# (... and from up there he is seen from above until he is out on the flat: whoever stands on the edge of a bowl looks down into it so, for half a second)
		# (45 degrees until Dec 1: from 1.9 m over the deck, as it is in rolling, it looks more steeply: Ryan, Dec 1, 21:2x, "the camera angle is still very low")
		judge.faults = judge.faults.filter(func(x: Dictionary) -> bool: return (x.kind != "covered" or x.n > 9 or x.worst > 0.33) and (x.kind != "steep" or x.n > 30 or x.worst > 53.0))
		_none(["near", "in his back", "covered", "head out", "feet out", "lurch", "step", "jolt", "whip", "from the front", "lens in", "steep"], "dropping in, %.1f m" % wall[0])
	info["dropped in, pictures covered, near, from the front"] = out


## Set down on a coping he stands there, with the wall under him, and rolls back in: filmed from beside, not from inside the wall, not from on top, and
## from behind again when he is down.
func test_a_stall() -> void:
	var out := {}
	for wall: Array in [[1.5, 72.0, 0.0], [1.8, 84.0, 0.0], [2.4, 78.0, 0.0]]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		k.quarter("smooth", Vector3(0, 0, -8), F, 24.0, wall[0], wall[1], 4.0, wall[2])
		var sim := await make_sim(k)
		_begin(sim)
		for v: float in [5.4, 5.8, 6.2, 6.6, 7.0]:
			for deg: float in [0.0, 8.0]:
				var d := F.rotated(Vector3.UP, deg_to_rad(deg))
				sim.reset(Vector3(0, 0, -8) - d * 3.0, d, v)
				var stalled := [0, -1.0]
				var name := "wall %.1f m, %.1f m/s, %.0f deg" % [wall[0], v, deg]
				judge.n.clear()
				var cam := _film(sim, name, 4.0, func(inp: SimInput, t: float, s: SkaterSim):
					s.push_rest = 9.0
					if s.state == SkaterSim.S.GRIND and s.stall:
						stalled[0] += 1
						if stalled[1] < 0.0:
							stalled[1] = t
					inp.lock = stalled[1] < 0.0 or t - stalled[1] < 0.9, 0.3)
				out[name] = [stalled[0], judge.n.get("covered", 0), judge.n.get("near", 0), judge.n.get("from the front", 0)]
				cam.queue_free()
		_none(["near", "in his back", "covered", "head out", "feet out", "lurch", "step", "jolt", "whip", "lens in"], "stalls, %.1f m" % wall[0])
	check(out.values().any(func(x: Array) -> bool: return x[0] > 30), "(somewhere he stood)")
	info["pictures he stood, covered, near, from the front"] = out


## Down a double set of steps: what stands behind his legs for a moment at the landing is no reason to swing to the side and back (a still of the
## rehearsal's run_02: from behind, a sixth of a second later from the side, half a second later from behind).
func test_down_the_steps() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -60, 40, 12.0, -1.5)
	k.box("concrete", Vector3(-12, -0.75, -3.3), Vector3(12, 0, 30), false)
	k.box("concrete", Vector3(-12, -1.5, -8.8), Vector3(12, -0.75, -4.62), false)
	k.stairs("concrete", Vector3(0, 0, -3.3), F, 8.0, 5, 0.15, 0.33)
	k.stairs("concrete", Vector3(0, -0.75, -8.8), F, 8.0, 5, 0.15, 0.33)
	var sim := await make_sim(k)
	_begin(sim)
	for v: float in [4.2, 5.3, 6.4]:
		for pop: bool in [false, true]:
			sim.reset(Vector3(0.4, 0, 4.0), F, v)
			var cam := _new()
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			var off := PackedFloat32Array()
			var was := 0.0
			var quick := 0.0
			for i in int(2.6 / DT):
				inp.clear()
				sim.push_rest = 9.0
				inp.pop = pop and (sim.pos.z < -1.9 and sim.pos.z > -3.1 or sim.pos.z < -7.3 and sim.pos.z > -8.6) and sim.state == SkaterSim.S.RIDE
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				if sim.state == SkaterSim.S.BAIL:
					break
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
				var f := -cam.global_transform.basis.z
				var y := rad_to_deg(atan2(f.x, f.z))
				if i > 24:
					off.append(absf(wrapf(y - rad_to_deg(atan2(sim.vel.x, sim.vel.z)), -180.0, 180.0)))
					quick = maxf(quick, absf(wrapf(y - was, -180.0, 180.0)) / DT)
				was = y
			var most := 0.0
			for x: float in off:
				most = maxf(most, x)
			info["%.1f m/s%s: furthest off his way, quickest pan" % [v, ", popped" if pop else ""]] = [snappedf(most, 0.1), snappedf(quick, 1.0)]
			check(most < 16.0, "%.1f m/s%s: %.0f degrees off his way on the steps" % [v, ", popped" if pop else "", most])
			check(quick < 60.0, "%.1f m/s%s: pans at %.0f degrees a second on the steps" % [v, ", popped" if pop else "", quick])
			cam.queue_free()


## The next edge is seen past him: a ledge to the right of his way, one to the left, a rail ahead. The lens goes to that side (the critic of round 2: "he
## stands exactly where the next ledge is").
func test_the_next_edge_is_seen() -> void:
	var out := {}
	for lat: float in [-1.3, -0.7, -0.3, 0.3, 0.7, 1.3]:
		for first: float in [6.0, 12.0]:
			for c in holder.get_children():
				c.free()
			var k := TestKit.new(holder)
			k.plane("concrete", -60, -120, 60, 60)
			k.box("granite", Vector3(minf(lat, lat + signf(lat) * 0.5), 0, -first - 9.0), Vector3(maxf(lat, lat + signf(lat) * 0.5), 0.42, -first))
			k.rail("steel", PackedVector3Array([Vector3(lat * -1.0, 0.45, -first - 16.0), Vector3(lat * -1.0, 0.45, -first - 22.0)]))
			var sim := await make_sim(k)
			_begin(sim)
			for goofy: bool in [false, true]:
				sim.goofy = goofy
				sim.reset(Vector3(0, 0, 0), F, 5.0)
				_film(sim, "edge at %.1f, %.0f m ahead" % [lat, first], (first + 22.0) / 5.2, func(_inp: SimInput, _t: float, s: SkaterSim):
					s.push_rest = 9.0
					s.vel = s.vel.normalized() * 5.0 if s.state == SkaterSim.S.RIDE and s.vel.length() > 1.0 else s.vel, 0.7)
			out["%.1f m to the right, %.0f m ahead" % [lat, first]] = "%.0f %% of %d" % [rules.share("edge seen", "edge of"), rules.n.get("edge of", 0)]
			check(rules.n.get("edge of", 0) > 20, "(there is one)")
			# (off the middle and further round he is as large as he was: a third of the height)
			check(judge.q("size", 0.5) > 0.33, "edge %.1f m to the right, %.0f m ahead: he fills %.2f" % [lat, first, judge.q("size", 0.5)])
			# (80 for those a hand's width beside his way, too, until Dec 1: half of one he covers himself, in the middle of the picture as theirs is: Ryan, Dec 1, 22:0x)
			check(rules.share("edge seen", "edge of") >= (80.0 if absf(lat) > 0.5 else 45.0), "edge %.1f m to the right, %.0f m ahead: seen in %.0f %% of the pictures (80: it steps to the side now and looks the way he goes; 90 until m48, from up to 33 degrees to the side, and that turned the picture against who steers)" % [lat, first, rules.share("edge seen", "edge of")])
	info["seen"] = out


## A slow hop with the board the other way round (he comes down and rolls on as he did): the picture does not go right round him and back (camera_test on the new
## simulation, at the foot of the haul road: 250 degrees in a second).
func test_a_slow_hop_is_no_reason_to_turn() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	var out := {}
	for v: float in [0.6, 1.0]:
		sim.reset(Vector3(0, 0, 4.0), F, v)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var from := 0.0
		var most := 0.0
		var flew := 0
		for i in 130:
			inp.clear()
			sim.push_rest = 9.0
			inp.pop = i > 20 and i < 34
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			if sim.state == SkaterSim.S.AIR:
				flew += 1
				sim.fwd = -F
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			var y := atan2(-cam.global_basis.z.x, -cam.global_basis.z.z)
			if i == 20:
				from = y
			elif i > 20 and sim.state == SkaterSim.S.AIR:
				most = maxf(most, rad_to_deg(absf(wrapf(y - from, -PI, PI))))
		out["%.1f m/s" % v] = [flew, snappedf(most, 0.1)]
		check(flew > 15, "(%.1f m/s: he hops)" % v)
		check(most < 25.0, "%.1f m/s: it turns by %.0f degrees in a hop" % [v, most])
		cam.queue_free()
	info["pictures in the air, turned"] = out


## Who lies is filmed from beside, from over him: not over his feet, not level with the ground, not from straight above.
func test_who_lies_is_seen() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	var out := {}
	for v: float in [2.0, 5.0]:
		for turn: float in [0.0, PI, 1.0, -2.2]:
			sim.reset(Vector3.ZERO, F, v)
			sim.push_rest = 9.0
			var cam := _new()
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			for i in 45:
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			var p := sim.pos + Vector3.UP * 0.5
			var vel := sim.vel
			sim.state = SkaterSim.S.BAIL
			var axis := F.rotated(Vector3.UP, turn) * 1.5
			var away := 0.0
			var up := 0.0
			var quick := 0.0
			var was := 0.0
			for i in int(2.4 / DT):
				p.y = maxf(p.y - 2.0 * DT, 0.16)
				vel = vel.move_toward(Vector3.ZERO, 5.0 * DT)
				p += vel * DT
				sim.vel = vel
				sim.pos = p
				cam.fall_axis = axis
				cam.update_fall(DT, p)
				var to := cam.global_position - p
				var y := atan2(to.x, to.z)
				if i > 2:
					quick = maxf(quick, absf(wrapf(y - was, -PI, PI)) / DT)
				was = y
				away = rad_to_deg(absf(Vector2(axis.x, axis.z).angle_to(Vector2(to.x, to.z))))
				up = rad_to_deg(asin(to.y / to.length()))
			out["%.0f m/s, lies %.1f" % [v, turn]] = [snappedf(away, 1.0), snappedf(up, 1.0), snappedf(rad_to_deg(quick), 1.0)]
			check(away < 140.0, "%.0f m/s, lies %.1f: %.0f degrees from his head's end (180 is over his feet)" % [v, turn, away])
			check(up > 14.0 and up < 48.0, "%.0f m/s, lies %.1f: %.0f degrees over him" % [v, turn, up])
			check(rad_to_deg(quick) < 130.0, "%.0f m/s, lies %.1f: it runs round him, %.0f degrees a second" % [v, turn, rad_to_deg(quick)])
			cam.queue_free()
	info["degrees from his head's end, over him, quickest round him"] = out


## He lies (or sits) behind two drums by a wall, and the lens is on the other side of them (the last critic of round 5, picture 323: "the skater is wholly hidden behind two drums ... wanted: the camera to
## come round"): within a third of a second it knows a place from which he is seen, the nearest to where it is; and it looks for none while it sees him.
func test_behind_drums_it_looks_for_a_place() -> void:
	var out := {}
	for side: float in [1.0, -1.0]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		k.box("concrete", Vector3(minf(0.55 * side, 1.0 * side), 0, -4), Vector3(maxf(0.55 * side, 1.0 * side), 4, 12), false)
		k.box("concrete", Vector3(-8, 0, -1.5), Vector3(8, 4, -1.0), false)
		for z: float in [-0.35, 0.30]:
			k.box("steel", Vector3(-0.72 * side - 0.31, 0, z - 0.31), Vector3(-0.72 * side + 0.31, 0.95, z + 0.31), false)
		var sim := await make_sim(k)
		sim.reset(Vector3(0, 0, 7.0), F, 1.0)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		for how: String in ["along the wall", "sits"]:
			var p := Vector3(0, 0.25, 0)
			var pts: Array = [p + Vector3.UP * 0.1, p + F * 0.4, p + F * 0.65, p - F * 0.35, p - F * 0.6] if how != "sits" else [p + Vector3.UP * 0.45, p + Vector3.UP * 0.25, p + Vector3.UP * 0.1, p, p - Vector3.UP * 0.1]
			for seen: bool in [false, true]:
				cam.seek_on = 0.0
				cam.seek_wait = 0.0
				cam.lost_t = 0.0
				cam.yaw = atan2(side, 0.0) if not seen else PI
				cam.eye = Vector3(-2.2 * side, 0.9, 0.0) if not seen else Vector3(0, 0.9, 2.4)
				for i in 20:
					cam._seek(DT, pts, true)
				var name := "%s, the wall on his %s, %s" % [how, "right" if side > 0.0 else "left", "seen" if seen else "behind them"]
				if seen:
					check(cam.seek_on <= 0.0, "%s: it looks for a place" % name)
					continue
				var lens := p + Vector3.UP * 0.1 + Vector3(-sin(cam.seek_yaw) * cam.seek_d, 0.75 + cam.seek_up, -cos(cam.seek_yaw) * cam.seek_d)
				var n := 0
				for q: Vector3 in pts:
					n += int(not sim.wq.ray(lens, q + (lens - q).normalized() * 0.12))
				out[name] = "%.0f degrees round, %.1f higher, %.1f m off: %d of 5 seen" % [rad_to_deg(absf(wrapf(cam.seek_yaw - cam.yaw, -PI, PI))), cam.seek_up, cam.seek_d, n]
				check(cam.seek_on > 0.0 and n >= 4, "%s: %s" % [name, out[name] if cam.seek_on > 0.0 else "no place"])
		cam.queue_free()
	info["behind drums"] = out


## Into a fall and up again without a cut (he lies, gets up, hops on): the picture goes on, it does not jump.
func test_no_jump_into_a_fall_and_out_of_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.bank("concrete", Vector3(0, 0, -9), F, 20, 1.2, 30.0, 4.0)
	var sim := await make_sim(k)
	var out := {}
	for v: float in [3.0, 6.0]:
		for how: float in [0.0, 0.8]:           # out of the air, with the picture tilted, or rolling in a carve
			sim.reset(Vector3(0, 0, 3.0), F, v)
			var cam := _new()
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			for i in 75:
				inp.clear()
				sim.push_rest = 9.0
				inp.x = how
				inp.pop = how == 0.0 and i > 42 and i < 62
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			var p := sim.pos + sim.up * 0.8
			var vel := sim.vel
			var turn := 0.0
			var step := 0.0
			var turn_up := 0.0
			var step_up := 0.0
			var bz := -cam.global_transform.basis.z
			var at := cam.global_position
			sim.state = SkaterSim.S.BAIL
			for i in 260:
				if i < 150:
					vel.y = maxf(vel.y - 9.81 * DT, -4.0)
					p += vel * DT
					var ground := 0.0 if p.z > -9.0 else minf((-9.0 - p.z) * tan(deg_to_rad(30.0)), 1.2)
					if p.y < ground + 0.16:
						p.y = ground + 0.16
						vel = vel.move_toward(Vector3.ZERO, 7.0 * DT)
					cam.fall_axis = F.rotated(Vector3.UP, 0.5) * 1.5
					cam.update_fall(DT, p)
				else:
					# up again, a metre from there, and he pushes off
					if i == 150:
						sim.reset(Vector3(p.x + 0.4, p.y - 0.16, p.z + 0.3), F.rotated(Vector3.UP, 0.6), 0.0)
					inp.clear()
					inp.push = true
					for q in 2:
						sim.tick(inp, DT * 0.5)
						sim.events.clear()
					var pts := _pts(sim)
					cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
				var z := -cam.global_transform.basis.z
				var a := rad_to_deg(z.angle_to(bz))
				var d := cam.global_position.distance_to(at)
				bz = z
				at = cam.global_position
				if i < 150:
					turn = maxf(turn, a)
					step = maxf(step, d - v * DT)
				else:
					turn_up = maxf(turn_up, a)
					step_up = maxf(step_up, d)
			out["%.0f m/s, %.1f" % [v, how]] = [snappedf(turn, 0.1), snappedf(step, 0.01), snappedf(turn_up, 0.1), snappedf(step_up, 0.01)]
			check(turn < 5.0, "%.0f m/s: into the fall it turns by %.1f degrees in one picture" % [v, turn])
			check(step < 0.20, "%.0f m/s: into the fall the lens jumps by %.2f m" % [v, step])
			check(turn_up < 3.5, "%.0f m/s: up again it turns by %.1f degrees in one picture" % [v, turn_up])
			check(step_up < 0.14, "%.0f m/s: up again the lens jumps by %.2f m" % [v, step_up])
			cam.queue_free()
	info["turned in a picture and moved in one, into the fall and up again"] = out


## The same in the game: he falls, gets up, walks to his board, hops on and rolls from there. Nothing is cut and nothing jumps (session.gd snaps only where he is
## put somewhere else).
func test_he_hops_on_and_the_picture_goes_on() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	var out := {}
	var hops := 0
	for at: Array in [[0.6, 12.0, 0.0, 1.6, "Looped out of the manual"], [0.6, 12.0, 0.0, 2.5, "Went over the nose"], [0.6, 12.0, 0.0, 2.5, "Looped out of the manual"], [0.6, 12.0, 10.0, 3.2, "Landed sideways"],
			[-12.0, 14.0, 25.0, 2.5, "Landed sideways"], [-12.0, 14.0, 25.0, 3.5, "Board still turning"], [0.6, 12.0, 0.0, 5.5, "Slipped out"]]:
		s.begin({"pos": [at[0], 0.0, at[1]], "dir": [-sin(deg_to_rad(at[2])), 0, -cos(deg_to_rad(at[2]))], "speed": at[3]}, 120.0)
		s.listening = false
		for i in 40:
			await tree.process_frame
		s.sim._bail(at[4])
		var bz := Vector3.ZERO
		var eye := Vector3.ZERO
		var turn := [0.0, 0.0]          # down and on foot; from the hop on
		var step := [0.0, 0.0]
		var up := -1
		for i in 60 * 14:
			await tree.process_frame
			var cam := s.cam
			var z := -cam.global_basis.z
			if bz != Vector3.ZERO and (up < 0 or not s.since_cut < 0.1):
				var k := 0 if up < 0 else 1
				turn[k] = maxf(turn[k], rad_to_deg(z.angle_to(bz)))
				step[k] = maxf(step[k], cam.global_position.distance_to(eye))
			bz = z
			eye = cam.global_position
			if up < 0 and s.sim.state != SkaterSim.S.BAIL:
				up = i
				if s.since_cut > 0.5:
					hops += 1
				else:
					break
			if up >= 0 and i > up + 90:
				break
		var name := "%s from %s, %.1f m/s" % [at[4], str(at.slice(0, 2)), at[3]]
		out[name] = [up, s.since_cut > 0.5, snappedf(turn[0], 0.1), snappedf(step[0], 0.01), snappedf(turn[1], 0.1), snappedf(step[1], 0.01)]
		check(up > 30, "%s: he gets up" % name)
		check(turn[0] < 6.0 and step[0] < 0.24, "%s: down and on foot: %.1f degrees, %.2f m in a picture" % [name, turn[0], step[0]])
		# (0.14 m until Dec 1: from 4.2 m, not 3.1, the same turn is a third more of a way: Ryan, Dec 1, 21:2x)
		check(turn[1] < 3.5 and step[1] < 0.20, "%s: on his board again: %.1f degrees, %.2f m in a picture" % [name, turn[1], step[1]])
	check(hops > 0, "(one of them hops on)")
	info["up after so many pictures, no cut, turned and moved in a picture down, and on again"] = out


## What it asks of the place in a picture is counted, so that no picture is dear (at the hip of the basin it was 25 ms: tools/check/cam_cost.sh measures the time, in the template):
## no more than so many questions, and no ball is swept or laid, which costs a thousand rays where a bowl is fourteen thousand triangles.
func test_it_asks_so_much_and_no_more() -> void:
	var src := FileAccess.get_file_as_string("res://src/cam/filmer_cam.gd")
	check(not src.contains("wq.sweep") and not src.contains("wq.touch"), "it asks with rays alone")
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 60)
	for z in 24:
		for x: float in [-1.6, 1.6]:
			k.box("concrete", Vector3(x - 0.4, 0, 8.0 - z * 2.4 - 0.4), Vector3(x + 0.4, 3.0, 8.0 - z * 2.4 + 0.4), false)
	k.box("concrete", Vector3(-12, -1.6, -70), Vector3(12, -0.8, -52), false)
	var sim := await make_sim(k)
	var most := 0
	var first := 0
	for v: float in [3.0, 7.0]:
		sim.reset(Vector3(0.2, 0, 14.0), F, v)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		var inp := SimInput.new()
		for i in int(16.0 / v / DT * 1.5):
			if i % 90 == 0:
				cam.snap()
			inp.clear()
			sim.push_rest = 9.0
			inp.x = 0.8 * sin(i * DT * 2.4)
			inp.pop = i % 70 > 50
			for q in 2:
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			if sim.state == SkaterSim.S.BAIL:
				break
			var pts := _pts(sim)
			var q0 := sim.wq.queries
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			var n := sim.wq.queries - q0
			if i % 90 == 0:
				first = maxi(first, n)
			else:
				most = maxi(most, n)
		cam.queue_free()
	info["questions, the most in a picture, at a cut"] = [most, first]
	check(most <= 520 and first <= 760, "%d questions in a picture (520), %d at a cut (760)" % [most, first])


## Beside a block at nine metres a second the lens, behind him and to a side, comes over it: not at a hand's height ("the camera goes over or through block 2", the last critic of round 6; 0.19 m over it there).
func test_over_a_block_beside_him() -> void:
	var out := {}
	var over := 0
	for side: float in [-1.0, 1.0]:
		for c in holder.get_children():
			c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -40, -120, 40, 60)
		k.box("granite", Vector3(0.22 * side - (1.3 if side < 0.0 else 0.0), 0, -14.0), Vector3(0.22 * side + (1.3 if side > 0.0 else 0.0), 0.50, -12.2), true)
		var sim := await make_sim(k)
		for v: float in [6.0, 9.0]:
			sim.reset(Vector3(0, 0, 10), F, v)
			var cam := _new()
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			var least := 9.0
			for i in int(4.5 / DT):
				inp.clear()
				sim.push_rest = 9.0
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
				var e := cam.global_position
				if absf(e.z + 13.1) < 0.9 and e.x * side > 0.10 and e.x * side < 1.6:
					least = minf(least, e.y - 0.50)
			cam.queue_free()
			out["on his %s, %.0f m/s" % ["left" if side < 0.0 else "right", v]] = snappedf(least, 0.01)
			if least < 9.0:
				over += 1
				check(least >= 0.28, "on his %s, %.0f m/s: the lens is %.2f m over it (0.28)" % ["left" if side < 0.0 else "right", v, least])
	info["how high over it, where it comes over it"] = out
	# (at least once until Dec 1; he is in the middle and the lens behind him, it comes over what is beside him no more)
	info["it comes over it"] = over


## Popped off a drop of two metres and more it goes round something to see him come down: that way, and not there and back (rounds/07/pre7_vs_6, r04, 0:3: "the camera swings right with the spin,
## and back left after the landing"; its view of the landing was liked). Beside a low wall, a high one, and nothing.
func test_off_a_drop_one_way() -> void:
	var out := {}
	var round := 0
	for side: float in [-1.0, 1.0]:
		for tall: float in [1.2, 2.0]:
			for near: float in [0.35, 0.8]:
				for c in holder.get_children():
					c.free()
				var k := TestKit.new(holder)
				k.plane("concrete", -40, -120, 40, 60)
				k.box("granite", Vector3(-8, 0, -2.0), Vector3(8, 2.4, 24.0), true)
				k.box("granite", Vector3(near * side - (1.2 if side < 0.0 else 0.0), 0, -9.0), Vector3(near * side + (1.2 if side > 0.0 else 0.0), tall, -2.0), true)
				var sim := await make_sim(k)
				sim.reset(Vector3(0, 2.4, 8.0), F, 6.5)
				var cam := _new()
				cam.sim = sim
				holder.add_child(cam)
				cam.snap()
				var inp := SimInput.new()
				var yaws: Array = []
				var air_n := -1
				var down_n := -1
				for i in int(4.0 / DT):
					inp.clear()
					sim.push_rest = 9.0
					inp.pop = sim.state == SkaterSim.S.RIDE and sim.pos.z > -1.5 and sim.pos.z < 1.2 and sim.pos.y > 2.0
					for q in 2:
						sim.tick(inp, DT * 0.5)
						sim.events.clear()
					if sim.state == SkaterSim.S.BAIL:
						break
					var pts := _pts(sim)
					cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
					var fw := -cam.global_transform.basis.z
					if air_n < 0 and sim.state == SkaterSim.S.AIR and sim.pos.z < -1.0:
						air_n = yaws.size()
					elif air_n >= 0 and down_n < 0 and sim.state == SkaterSim.S.RIDE:
						down_n = yaws.size()
					yaws.append(atan2(fw.x, fw.z))
				cam.queue_free()
				var name := "%s, %.1f m high, %.2f m off" % ["left" if side < 0.0 else "right", tall, near]
				if air_n < 0 or down_n < 0 or yaws.size() < down_n + 30:
					out[name] = "he fell"
					continue
				# how far it went round, how much of that it had turned back at the landing and a quarter of a second after it
				var at: float = yaws[air_n]
				var most := 0.0
				var sgn := 1.0
				for i in range(air_n, down_n + 1):
					var d := wrapf(yaws[i] - at, -PI, PI)
					if absf(d) > most:
						most = absf(d)
						sgn = signf(d)
				var here := wrapf(yaws[down_n + 29] - at, -PI, PI) * sgn
				out[name] = [snappedf(rad_to_deg(most), 1.0), snappedf(rad_to_deg(most - here), 1.0)]
				if most > deg_to_rad(12.0):
					round += 1
					check(most - here < deg_to_rad(9.0), "%s: %.0f degrees round, and %.0f of it back half a second after the landing (9)" % [name, rad_to_deg(most), rad_to_deg(most - here)])
	info["degrees round, and back"] = out
	# (at least twice until Dec 1; no quicker than 89 degrees a second it goes round less than 12 in such an air: Ryan, Dec 1, 21:2x)
	info["it went round"] = round


## The height (Ryan, Dec 1, 21:2x: "it also feels like the camera angle is still very low. I thought we raised it up higher"; theirs 1.97 and 1.88 m up, 4.38 and 4.08 behind, 9 degrees down):
## rolling at any pace 1.9 m over the ground, 4.2 m behind, 9 degrees down; the middle height of the same day (1.4, 3.1, 5) and the other steps beside it; and the ground ahead of him is seen so far (where it is a twentieth of the height of the picture under the horizon).
func test_the_middle_height() -> void:
	var out := {}
	for c in holder.get_children():
		c.free()
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	var sim := await make_sim(k)
	for step: Array in [[2.0, 1.4, 3.1, -5.0], [1.0, 1.1, 2.7, -3.0], [3.0, 1.8, 3.6, -8.0], [4.0, 1.9, 4.2, -9.0], [-1.0, 1.9, 4.2, -9.0]]:
		for v: float in [3.5, 5.0, 7.0]:
			sim.reset(Vector3(0, 0, 60), F, v)
			var cam := _new()
			if step[0] >= 0.0:
				cam.raised = step[0]
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			for i in int(2.5 / DT):
				inp.clear()
				sim.push_rest = 9.0
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			var e := cam.global_position
			var high := e.y - sim.pos.y
			var far := Vector2(e.x - sim.pos.x, e.z - sim.pos.z).length()
			var pitch := rad_to_deg(asin(-cam.global_transform.basis.z.y))
			out["%s, %.1f m/s" % ["as it is" if step[0] < 0.0 else "step %.0f" % step[0], v]] = [snappedf(high, 0.01), snappedf(far, 0.01), snappedf(pitch, 0.1), snappedf(cam.fov, 0.1)]
			check(absf(high - step[1]) <= 0.10, "step %.0f, %.1f m/s: %.2f m over the ground (%.1f)" % [step[0], v, high, step[1]])
			check(absf(far - step[2]) <= 0.20, "step %.0f, %.1f m/s: %.2f m behind (%.1f)" % [step[0], v, far, step[2]])
			check(absf(pitch - step[3]) <= 1.2, "step %.0f, %.1f m/s: looks %.1f degrees (%.0f)" % [step[0], v, pitch, step[3]])
			cam.queue_free()
	info["high, far, steep, lens"] = out


## A hop on the flat (Ryan, Dec 1: "the camera moves all around super fast and weird"): he goes up and down in the picture, the picture does not nod after him, the lens does not dip.
func test_a_hop_is_no_nod() -> void:
	var out := {}
	for c in holder.get_children():
		c.free()
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	var sim := await make_sim(k)
	for v: float in [3.5, 5.0, 7.0]:
		for hold: int in [6, 20]:
			sim.reset(Vector3(0, 0, 60), F, v)
			var cam := _new()
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			var lo := 99.0
			var hi := -99.0
			var y0 := 99.0
			var y1 := -99.0
			var d0 := 99.0
			var d1 := -99.0
			var flew := 0.0
			var out_of := 0
			for i in int(3.6 / DT):
				inp.clear()
				sim.push_rest = 9.0
				inp.pop = i > 110 - hold and i <= 110
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
				flew = maxf(flew, sim.pos.y)
				if i * DT > 1.4 and sim.state != SkaterSim.S.BAIL:
					var p := rad_to_deg(asin(-cam.global_transform.basis.z.y))
					lo = minf(lo, p)
					hi = maxf(hi, p)
					y0 = minf(y0, cam.global_position.y)
					y1 = maxf(y1, cam.global_position.y)
					var d := Vector2(cam.global_position.x - sim.pos.x, cam.global_position.z - sim.pos.z).length()
					d0 = minf(d0, d)
					d1 = maxf(d1, d)
					var l: Vector3 = cam.global_transform.affine_inverse() * (pts[0] + Vector3.UP * 0.14)
					out_of += int(absf(l.y / (-l.z * tan(deg_to_rad(cam.fov) * 0.5))) > 0.92)
			var nm := "%.1f m/s, held %d" % [v, hold]
			out[nm] = {"hop m": snappedf(flew, 0.01), "pitch": [snappedf(lo, 0.1), snappedf(hi, 0.1)], "lens m": [snappedf(y0, 0.01), snappedf(y1, 0.01)], "far m": [snappedf(d0, 0.01), snappedf(d1, 0.01)]}
			check(flew > 0.25, "(%s: he hops %.2f m)" % [nm, flew])
			check(hi - lo <= 3.0, "%s: the picture nods by %.1f degrees (3)" % [nm, hi - lo])
			check(y1 - y0 <= 0.40, "%s: the lens goes up and down by %.2f m (0.40)" % [nm, y1 - y0])
			check(d1 - d0 <= 0.45, "%s: it comes and goes by %.2f m (0.45)" % [nm, d1 - d0])
			check(out_of == 0, "%s: his head is out of it in %d pictures" % [nm, out_of])
			cam.queue_free()
	info["a hop"] = out


## Under a low roof, 2.0 to 3.0 m, and through a passage 2.4 m wide: the lens is in nothing, he is in clear view, and where it has to be lower it comes down as softly as that.
func test_under_a_low_roof() -> void:
	var out := {}
	for roof_y: float in [2.0, 2.4, 3.0]:
		for v: float in [3.5, 6.0]:
			for c in holder.get_children():
				c.free()
			var k := TestKit.new(holder)
			k.plane("concrete", -40, -120, 40, 60)
			k.box("concrete", Vector3(-3.0, roof_y, -26), Vector3(3.0, roof_y + 0.5, 2), false)
			k.box("concrete", Vector3(-3.0, 0, -26), Vector3(-1.2, roof_y, 2), false)
			k.box("concrete", Vector3(1.2, 0, -26), Vector3(3.0, roof_y, 2), false)
			var sim := await make_sim(k)
			sim.reset(Vector3(0, 0, 16), F, v)
			var cam := _new()
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			var hid := 0
			var solid := 0
			var low := 99.0
			var near := 99.0
			var quick := 0.0
			var tilt := 0.0
			var ys: Array[float] = []
			var fw0 := Vector3.ZERO
			var n := 0
			for i in int(46.0 / v / DT):
				inp.clear()
				sim.push_rest = 9.0
				sim.vel = sim.vel.normalized() * v if sim.state == SkaterSim.S.RIDE and sim.vel.length() > 1.0 else sim.vel
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
				var e := cam.global_position
				if i < 40:
					continue
				n += 1
				hid += int(sim.wq.ray(e, pts[0])) + int(sim.wq.ray(e, pts[1]))
				solid += int(cam._lies(e, 0.10))
				low = minf(low, e.y)
				near = minf(near, e.distance_to(pts[1]))
				ys.append(e.y)
				if ys.size() > 15:
					quick = maxf(quick, absf(ys[-1] - ys[-16]))
				var fw := -cam.global_transform.basis.z
				if fw0 != Vector3.ZERO:
					tilt = maxf(tilt, rad_to_deg(fw.angle_to(fw0)) / DT)
				fw0 = fw
			cam.queue_free()
			var nm := "roof at %.1f m, %.1f m/s" % [roof_y, v]
			out[nm] = {"lowest": snappedf(low, 0.01), "nearest": snappedf(near, 0.01), "quickest in a quarter of a second": snappedf(quick, 0.01), "turns, deg/s": snappedf(tilt, 1.0)}
			check(hid == 0, "%s: something between in %d pictures of %d" % [nm, hid, n])
			check(solid == 0, "%s: the lens in something in %d pictures" % [nm, solid])
			check(low > 0.5 and near > 1.2, "%s: as low as %.2f m, as near as %.2f" % [nm, low, near])
			# (0.40 until Dec 1: from 1.9 m, not 1.4, it has half a metre more to sink under it: Ryan, Dec 1, 21:2x)
			check(quick <= 0.47, "%s: it goes up or down by %.2f m in a quarter of a second (0.47)" % [nm, quick])
			check(tilt <= 60.0, "%s: it turns at %.0f degrees a second" % [nm, tilt])
	info["under a roof"] = out


## A lens that was chosen (54 to 78 degrees, 62 as it comes: src/ui/options.gd gives what it is more or less) is given, all of it, rolling on the flat at any pace.
func test_the_lens_that_was_chosen() -> void:
	var out := {}
	for c in holder.get_children():
		c.free()
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	var sim := await make_sim(k)
	for v: float in [3.0, 4.0, 5.0, 7.0]:
		var base := 0.0
		for chosen: float in [62.0, 54.0, 58.0, 66.0, 70.0, 74.0, 78.0]:
			sim.reset(Vector3(0, 0, 60), F, v)
			var cam := _new()
			cam.opt_lens = chosen - FilmerCam.LENS
			cam.sim = sim
			holder.add_child(cam)
			cam.snap()
			var inp := SimInput.new()
			for i in int(3.0 / DT):
				inp.clear()
				sim.push_rest = 9.0
				sim.vel = sim.vel.normalized() * v
				for q in 2:
					sim.tick(inp, DT * 0.5)
					sim.events.clear()
				var pts := _pts(sim)
				cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			if chosen == 62.0:
				base = cam.fov
			out["%.0f m/s, %.0f" % [v, chosen]] = snappedf(cam.fov, 0.1)
			check(absf(cam.fov - base - (chosen - 62.0)) <= 0.8, "%.0f m/s, lens %.0f: %.1f degrees, %.1f with 62" % [v, chosen, cam.fov, base])
			cam.queue_free()
	info["degrees"] = out


## Places where it jumped, in the game itself (the keys that were pressed on the way there: tests/cam_places; found on the tapes of all the critics and players). Nothing is cut: the lens goes no further than
## 0.25 m from one picture to the next, turns no further than 5 degrees, and he is hidden (head, chest, hips, feet: one of them in sight, or none) in no more than two pictures one after another.
func _place(name: String) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/cam_places/%s.json" % name))
	var stage := LevelStage.new()
	holder.add_child(stage)
	await stage.build()
	var session := Session.new()
	holder.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	for kv in OS.get_environment("T62SET").split(",", false):
		session.cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	await holder.get_tree().process_frame
	session.ext = Callable()
	session.begin(d.at, float(d.seconds))
	session.listening = false
	session.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
	var c := session.cam
	var most := {"step": 0.0, "turn": 0.0, "hid": 0, "pictures": 0, "cuts": 0}
	var e0 := Vector3.INF
	var f0 := Vector3.ZERO
	var cuts0 := c.cuts
	var hid := 0
	for f in int(float(d.to) * 60.0):
		await holder.get_tree().process_frame
		var sim := session.sim
		var e := c.global_position
		var fw := -c.global_transform.basis.z
		if sim.state == SkaterSim.S.BAIL or session.since_cut < 0.05:
			e0 = Vector3.INF
			continue
		if f > int(float(d.from) * 60.0):
			most.pictures += 1
			if c.cuts != cuts0:
				most.cuts += 1
			elif e0 != Vector3.INF:
				most.step = maxf(most.step, e.distance_to(e0))
				most.turn = maxf(most.turn, rad_to_deg(fw.angle_to(f0)))
			var vis := 0
			var rt: Transform3D = session.anim.global_transform
			for bone: int in [RiderRig.HEAD, RiderRig.CHEST, RiderRig.HIPS]:
				var at: Vector3 = rt * session.anim.rig.bone_global(bone).origin
				vis += int(not sim.wq.ray(e, at + (e - at).normalized() * 0.12))
			var feet: Vector3 = session.anim.frame_pos + sim.up * 0.18
			vis += int(not sim.wq.ray(e, feet + (e - feet).normalized() * 0.12))
			hid = hid + 1 if vis <= 1 else 0
			most.hid = maxi(most.hid, hid)
		cuts0 = c.cuts
		e0 = e
		f0 = fw
	session.queue_free()
	stage.queue_free()
	await holder.get_tree().process_frame
	return most


func _no_jump(name: String) -> void:
	var m: Dictionary = await _place(name)
	info[name] = m
	check(m.pictures > 40, "(%s: %d pictures)" % [name, m.pictures])
	check(m.cuts == 0, "%s: %d cuts" % [name, m.cuts])
	check(m.step <= 0.25, "%s: the lens goes %.2f m in a picture (0.25)" % [name, m.step])
	check(m.turn <= 5.0, "%s: it turns %.1f degrees in a picture (5)" % [name, m.turn])
	check(m.hid <= 2, "%s: he is hidden for %d pictures (2)" % [name, m.hid])


## Along the bending wall of the basin, and off it: the lens is on the open side, not behind the bend.
func test_along_the_basins_bend() -> void:
	await _no_jump("along_the_basins_bend")


## Put on his board again after he fell in an air off a wall: the picture goes on as it was, not as an air is filmed.
func test_up_again_after_an_air() -> void:
	await _no_jump("up_again_after_an_air")


## He has turned right round and turns on with a key held, beside a wall: it comes round and nearer, there is no cut (05/last_critic run_03 at 33.2 s, with n354h a cut of its own).
func test_turned_round_beside_a_wall() -> void:
	await _no_jump("turned_round_beside_a_wall")


## On to an edge under the terrace, between its columns: not hidden (the director's ten, s_undercroft at 15.7 s, with n354g 8 pictures).
func test_on_to_the_edge_under_the_terrace() -> void:
	await _no_jump("on_to_the_edge_under_the_terrace")


## He holds A or D (Ryan, Dec 1: "it's almost like when I'm turning and stuff, the camera is just like whipping around at an incredible breakneck speed"): the picture turns no quicker than 90 degrees a
## second at any time, in the first tenth of a second not at all, it has half of its rate not before a quarter of a second, and it begins and ends softly; it is never further
## than a leash behind his way, and he stays in the middle of it.
func test_a_key_held() -> void:
	var out := {}
	for c in holder.get_children():
		c.free()
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	var sim := await make_sim(k)
	for v: float in [3.0, 5.0, 7.0]:
		sim.reset(Vector3(0, 0, 0), F, v)
		var cam := _new()
		cam.sim = sim
		holder.add_child(cam)
		cam.snap()
		var inp := SimInput.new()
		var rates: Array[float] = []
		var his: Array[float] = []
		var first := -1.0
		var y0 := INF
		var h0 := INF
		var on := 0
		var key_t := -1.0
		var r_was := 0.0
		var acc_list: Array[float] = []
		var x_most := 0.0
		var lag := 0.0
		var down := 0.0
		var key_was := 0.0
		for i in int(6.6 / DT):
			var t := i * DT
			inp.clear()
			sim.push_rest = 9.0
			# (what the game makes of a key: aim_help.gd)
			var key := 1.0 if t >= 1.5 and t < 3.5 else (-1.0 if t >= 4.5 and t < 6.5 else 0.0)
			down = down + DT if key != 0.0 and key == key_was else 0.0
			key_was = key
			inp.x = AimHelp.steer(key, down, sim.vel.length()) if key != 0.0 else 0.0
			for q in 2:
				sim.vel = sim.vel.normalized() * v if sim.state == SkaterSim.S.RIDE and sim.vel.length() > 0.5 else sim.vel
				sim.tick(inp, DT * 0.5)
				sim.events.clear()
			var pts := _pts(sim)
			cam.update(DT, sim.pos + sim.snap_off, sim.up, pts[0], pts[1])
			var f := -cam.global_transform.basis.z
			var y := atan2(f.x, f.z)
			var h := atan2(sim.vel.x, sim.vel.z)
			var rate := rad_to_deg(wrapf(y - y0, -PI, PI)) / DT if y0 < INF else 0.0
			var his_rate := rad_to_deg(wrapf(h - h0, -PI, PI)) / DT if h0 < INF else 0.0
			y0 = y
			h0 = h
			if t > 1.0:
				acc_list.append(absf(rate - r_was) / DT)
				r_was = rate
				lag = maxf(lag, absf(rad_to_deg(wrapf(h - y, -PI, PI))))
				if inp.x != 0.0:
					if key_t < 0.0:
						key_t = t
					rates.append(absf(rate))
					his.append(absf(his_rate))
					if first < 0.0 and t < 3.5 and absf(rate) > 2.0:
						first = t - 1.5
				var m: Vector3 = cam.global_transform.affine_inverse() * ((pts[0] + pts[1]) * 0.5)
				x_most = maxf(x_most, absf(m.x / (-m.z * tan(deg_to_rad(cam.fov) * 0.5) * 16.0 / 9.0)))
		# (the rate 1.8 s after the key went down, and when half of it was there)
		var at := rates.slice(0, int(2.0 / DT))
		var last: float = at[int(1.8 / DT)]
		var half_t := -1.0
		for i in at.size():
			if at[i] >= 0.5 * last and last > 5.0:
				half_t = i * DT
				break
		rates.sort()
		acc_list.sort()
		his.sort()
		var name := "%.0f m/s" % v
		out[name] = {"he, deg/s": snappedf(his[int(his.size() * 0.5)], 1.0), "picture most": snappedf(rates[-1], 1.0), "middle": snappedf(rates[int(rates.size() * 0.5)], 1.0), "moves after s": snappedf(first, 0.01), "half after s": snappedf(half_t, 0.01),
			"begins and ends, deg/s2, 95 and 99": [snappedf(acc_list[int(acc_list.size() * 0.95)], 1.0), snappedf(acc_list[int(acc_list.size() * 0.99)], 1.0)], "behind his way at most": snappedf(lag, 1.0), "he is off the middle by": snappedf(x_most, 0.01)}
		cam.queue_free()
		check(rates[-1] <= 90.0, "%s: the picture turns at %.0f degrees a second (90)" % [name, rates[-1]])
		check(first >= 0.1, "%s: it moves %.2f s after the key (0.1)" % [name, first])
		check(half_t >= 0.25, "%s: half of its rate after %.2f s (0.25)" % [name, half_t])
		# (Ryan, Dec 1, 22:1x: "it's like a little bit more locked behind the skater than ours is. Ours tends to drift off center quite often"; theirs 25 and 20 degrees behind at most)
		check(lag <= 26.0, "%s: it is %.0f degrees behind his way (26)" % [name, lag])
		check(x_most <= 0.06, "%s: he is off the middle by %.3f of the half width (0.06)" % [name, x_most])
	info["a key held"] = out

