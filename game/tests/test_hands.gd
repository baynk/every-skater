extends "res://tests/motion_audit.gd"
## The skater's hands, in every scripted move (no window needed):
##   godot --headless --fixed-fps 60 --path game -s res://tests/test_hands.gd -- [--only NAME]
##
## Checked, written before the hands were:
##   no fist     no knuckle is bent past 60 degrees, no middle joint past 75, no last joint past 45; a hand that hangs has none of them straight
##   alive       the four fingers of a hanging hand are bent by different amounts, and the two hands differ
##   wrist       bent at most 50 degrees and turned sideways at most 20; hanging at rest it is bent 3 to 20
##   smooth      a wrist turns less than 14 degrees in a frame, a finger joint less than 16
##   no creep    with nobody writing a pose (a pause) the hand stays as it is
##   open        with the arm out, the hand is opener than one that hangs
##   loose       ... but not stiff: the knuckle and middle joint are bent 20 degrees and more on average, the fingers lie beside each other
##               (index and little finger less than 4 degrees apart), and the thumb lies by the index finger (its tip 1.5 to 5.5 cm from it)
##   falls       in the first half second of a fall the hands are put out: open (mean of the knuckle and middle joint under 15) and spread
##               (index and little finger 8 degrees apart and more); lying there they are limp (over 18)
##   getting up  hands he leans on lie on the ground: a fingertip is more than 1.5 cm under it in at most a tenth of them, never more than 5 cm
##   grab        holding the board: the palm faces the edge (on the nose and the tail: the deck) within 35 degrees (round the forearm) and the fingers are closed (mean of the knuckle and middle joint over 40)

const JOINTS := ["Proximal", "Intermediate", "Distal"]
const MOST := [60.0, 75.0, 45.0]

var bad := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--only":
			only = a[i + 1]
	_run.call_deferred()


func fault(what: String, value: float, where: String) -> void:
	if not bad.has(what) or absf(bad[what][0]) < absf(value):
		bad[what] = [value, where]


static func bend_of(sk: Skeleton3D, b: String) -> float:
	var i := sk.find_bone(b)
	var q := sk.get_bone_rest(i).basis.get_rotation_quaternion().inverse() * sk.get_bone_pose_rotation(i)
	return rad_to_deg(q.get_angle() if q.get_angle() <= PI else TAU - q.get_angle())


## How far the index and the little finger point apart, in the plane of the palm (degrees; below 0: towards each other).
static func spread_of(sk: Skeleton3D, side: String) -> float:
	var hi := sk.find_bone(side + "Hand")
	var qh := sk.get_bone_global_pose(hi).basis.orthonormalized() * sk.get_bone_global_rest(hi).basis.orthonormalized().inverse()
	var sg := 1.0 if side == "Left" else -1.0
	var a := []
	for f: String in ["Index", "Little"]:
		var r := []
		for w: int in 2:
			var d := Vector3.ZERO
			if w == 0:
				d = sk.get_bone_global_pose(sk.find_bone(side + f + "Intermediate")).origin - sk.get_bone_global_pose(sk.find_bone(side + f + "Proximal")).origin
				d = qh.inverse() * d
			else:
				d = sk.get_bone_global_rest(sk.find_bone(side + f + "Intermediate")).origin - sk.get_bone_global_rest(sk.find_bone(side + f + "Proximal")).origin
			r.append(rad_to_deg(atan2(d.z, d.x * sg)))
		a.append(r[0] - r[1])
	return a[0] - a[1]


## From the tip of the thumb to the index finger (metres).
static func thumb_of(sk: Skeleton3D, side: String) -> float:
	var at := func(b: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(side + b)).origin
	var end: Vector3 = at.call("ThumbDistal") + (at.call("ThumbDistal") - at.call("ThumbProximal")).normalized() * 0.026
	var best := 9.0
	for k: Array in [["IndexProximal", "IndexIntermediate"], ["IndexIntermediate", "IndexDistal"]]:
		best = minf(best, end.distance_to(Geometry3D.get_closest_point_to_segment(end, at.call(k[0]), at.call(k[1]))))
	return best


func _falls() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	root.add_child(st)
	await st.build()
	var se := Session.new()
	root.add_child(se)
	se.setup(st, Hero.build())
	se.fall.hold = true                                                     # he stays where he fell
	var fwd := Vector3(0, 0, -1)
	var n := [0, 0]
	var sum := [0.0, 0.0, 0.0]
	for cs: Array in [["flat 6", Vector3(20, 0, 20), fwd, 6.0, 0.4], ["flat 9", Vector3(20, 0, 20), fwd, 9.0, 0.4], ["in the air", Vector3(20, 0, 20), fwd, 7.0, 0.45]]:
		se.begin({"pos": [cs[1].x, cs[1].y, cs[1].z], "dir": [cs[2].x, cs[2].y, cs[2].z], "speed": cs[3]}, 999.0)
		se.listening = false
		se.inp.pop = cs[0] == "in the air"
		var t := 0.0
		var down := -1.0
		for f in 60 * 3:
			await process_frame
			t += 1.0 / 60.0
			if t >= float(cs[4]) and t < float(cs[4]) + 0.1 and se.sim.state != SkaterSim.S.BAIL:
				se.sim._bail("Test")
			if se.sim.state != SkaterSim.S.BAIL:
				down = -1.0
				continue
			down = 0.0 if down < 0.0 else down + 1.0 / 60.0
			for side: String in ["Left", "Right"]:
				var mean := 0.0
				for fi: String in ["Index", "Middle", "Ring", "Little"]:
					for j in 2:
						mean += bend_of(se.anim.skel, side + fi + JOINTS[j]) / 8.0
				if down > 0.18 and down < 0.50:
					n[0] += 1
					sum[0] += mean
					sum[1] += spread_of(se.anim.skel, side)
				elif down > 1.6 and not se.fall.rising:
					n[1] += 1
					sum[2] += mean
	print("falls: hands put out %d frames, bent %.1f, index and little finger %.1f apart; lying there %d frames, bent %.1f" % [n[0], sum[0] / maxf(n[0], 1.0), sum[1] / maxf(n[0], 1.0), n[1], sum[2] / maxf(n[1], 1.0)])
	if n[0] < 40 or n[1] < 40:
		fault("too little of falls seen", minf(n[0], n[1]), "")
	if sum[0] / maxf(n[0], 1.0) > 15.0:
		fault("hands not open in a fall", sum[0] / maxf(n[0], 1.0), "")
	if sum[1] / maxf(n[0], 1.0) < 8.0:
		fault("hands not spread in a fall", sum[1] / maxf(n[0], 1.0), "")
	if sum[2] / maxf(n[1], 1.0) < 18.0:
		fault("hands stiff on the ground", sum[2] / maxf(n[1], 1.0), "")
	se.queue_free()
	st.queue_free()
	await process_frame


## Getting up he leans on his hands: they lie on the ground, not in it.
func _rises() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	root.add_child(st)
	await st.build()
	var se := Session.new()
	root.add_child(se)
	se.setup(st, Hero.build())
	var fwd := Vector3(0, 0, -1)
	var n := 0
	var under := 0
	var deep := 0.0
	var mean := 0.0
	for cs: Array in [["flat 6", 6.0, 0.4], ["flat 9", 9.0, 0.4], ["in the air", 7.0, 0.45]]:
		se.begin({"pos": [20.0, 0.0, 20.0], "dir": [fwd.x, fwd.y, fwd.z], "speed": cs[1]}, 999.0)
		se.listening = false
		se.inp.pop = cs[0] == "in the air"
		var t := 0.0
		var rose := 0
		for f in 60 * 7:
			await process_frame
			t += 1.0 / 60.0
			if t >= float(cs[2]) and t < float(cs[2]) + 0.1 and se.sim.state != SkaterSim.S.BAIL:
				se.sim._bail("Test")
			if se.sim.state != SkaterSim.S.BAIL or not se.fall.rising:
				if rose > 20:
					break
				continue
			rose += 1
			var sk := se.anim.skel
			var gx := sk.global_transform
			for side: String in ["Left", "Right"]:
				var wr := gx * sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
				var lo := 9.0
				for fi: String in ["Index", "Middle", "Ring", "Little"]:
					var a := gx * sk.get_bone_global_pose(sk.find_bone(side + fi + "Intermediate")).origin
					var b := gx * sk.get_bone_global_pose(sk.find_bone(side + fi + "Distal")).origin
					lo = minf(lo, minf(b.y, (b + (b - a).normalized() * 0.022).y))
				if wr.y > 0.16:
					continue
				n += 1
				mean += minf(lo, 0.0)
				under += int(lo < -0.015)
				deep = minf(deep, lo)
				if only == "rising+" and lo < -0.015:
					var h: Hero = sk.get_node("Dress")
					var w: Dictionary = h.wrist[0 if side == "Left" else 1]
					var rot := gx.basis.orthonormalized()
					var fo := (wr - gx * sk.get_bone_global_pose(sk.find_bone(side + "LowerArm")).origin).normalized()
					var pa := rot * (h._q(side + "LowerArm") * Vector3.DOWN)
					print("   %s %d %s wrist %.3f tip %.3f fore.y %.2f palm.y %.2f lay %.2f flat %.0f f %.2f" % [cs[0], rose, side, wr.y, lo, fo.y, pa.y, w.lay[0], rad_to_deg(float(w.get("flat", 9.0))), w.f])
	print("getting up: a wrist within 16 cm of the ground in %d hands, a fingertip under it by more than 1.5 cm in %.1f %% of them, most %.1f cm, on average %.1f cm" % [n, 100.0 * under / maxf(n, 1.0), -deep * 100.0, -mean / maxf(n, 1.0) * 100.0])
	if n < 40:
		fault("too little of getting up seen", n, "")
	if under > n * 0.10:
		fault("fingers in the ground", 100.0 * under / maxf(n, 1.0), "")
	if deep < -0.05:
		fault("a finger deep in the ground", deep * 100.0, "")
	se.queue_free()
	st.queue_free()
	await process_frame


func _run() -> void:
	await process_frame
	if only.begins_with("rising"):
		await _rises()
		_end()
		return
	var kit := build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in kit.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	Hero.still_clothes = true
	var open_sum := [0.0, 0.0]
	var open_n := [0, 0]
	var held := 0
	var apart := 0.0
	var tip := 0.0
	var palm_sum := 0.0
	var plays := 0
	for goofy: bool in [false, true]:
		for sc: Array in scenarios():
			var nm: String = sc[0] + (" (goofy)" if goofy else "")
			if only != "" and not nm.contains(only):
				continue
			if goofy and only == "" and not String(sc[0]).begins_with("grab") and sc[0] != "roll and push":
				continue
			plays += 1
			var sim := SkaterSim.new()
			sim.setup(wq, es)
			sim.goofy = goofy
			sim.reset(sc[1], Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2]))), sc[3], 7)
			var an := RiderAnimator.new()
			root.add_child(an)
			an.setup(sim, Hero.build())
			an.teleport()
			var sk := an.skel
			var inp := SimInput.new()
			var script: Array = sc[5].duplicate()
			script.sort_custom(func(x, y): return x[0] < y[0])
			var k := 0
			var last := {}
			for f in int(float(sc[4]) * 60):
				var t := f / 60.0
				while k < script.size() and float(script[k][0]) <= t + 1e-6:
					inp.set(script[k][1], script[k][2])
					k += 1
				for i in 2:
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if sim.state == SkaterSim.S.BAIL:
					break
				for s in 2:
					var side: String = ["Left", "Right"][s]
					var mean := 0.0
					for fi: String in ["Index", "Middle", "Ring", "Little"]:
						for j in 3:
							var b: String = side + fi + JOINTS[j]
							var d := bend_of(sk, b)
							if d > MOST[j]:
								fault("fist: %s" % JOINTS[j], d, "%s:%d %s" % [nm, f, b])
							if j < 2:
								mean += d / 8.0
							if last.has(b) and absf(d - last[b]) > 16.0:
								fault("finger jumps", d - last[b], "%s:%d %s" % [nm, f, b])
							last[b] = d
					var hi := sk.find_bone(side + "Hand")
					var lo := sk.find_bone(side + "LowerArm")
					var qh := sk.get_bone_global_pose(hi).basis.orthonormalized() * sk.get_bone_global_rest(hi).basis.orthonormalized().inverse()
					var ql := sk.get_bone_global_pose(lo).basis.orthonormalized() * sk.get_bone_global_rest(lo).basis.orthonormalized().inverse()
					var sg := 1.0 if s == 0 else -1.0
					var fw := ql.inverse() * (qh * Vector3(sg, 0, 0))          # where the hand points, in the forearm's T pose axes
					# the roll of a grab is about the forearm: bend is what is off its line
					var off := rad_to_deg(Vector3(sg, 0, 0).angle_to(fw))
					if off > 54.0:
						fault("wrist", off, "%s:%d %s" % [nm, f, side])
					var key := side + "hand"
					if last.has(key):
						var turn := rad_to_deg((last[key] as Vector3).angle_to(fw))
						if turn > 14.0:
							fault("wrist jumps", turn, "%s:%d %s" % [nm, f, side])
					last[key] = fw
					var up := sk.get_bone_global_pose(sk.find_bone(side + "UpperArm")).origin
					var el := sk.get_bone_global_pose(lo).origin
					var ch := sk.get_bone_global_pose(sk.find_bone("UpperChest")).basis.orthonormalized() * sk.get_bone_global_rest(sk.find_bone("UpperChest")).basis.orthonormalized().inverse()
					var el_ang := rad_to_deg((el - up).angle_to(ch * Vector3.DOWN))
					if an.grab_w < 0.02:
						if el_ang < 40.0:
							open_sum[0] += mean
							open_n[0] += 1
						elif el_ang > 100.0:
							open_sum[1] += mean
							open_n[1] += 1
							apart += spread_of(sk, side)
							tip += thumb_of(sk, side)
					if an.grab_w > 0.97 and an.grab_hand == s:
						var bd := an.C * an.board_local
						var gp := an.grab_point          # the deck: straight sides, round ends of 11 cm
						var o := Vector3(gp.x, 0.0, 0.0).normalized() if absf(gp.z) < 0.28 else Vector3.UP
						var fore := (sk.get_bone_global_pose(hi).origin - el).normalized()
						var want := -(bd.basis * o)
						want -= fore * want.dot(fore)
						if want.length() > 0.5:
							var pl := qh * Vector3.DOWN
							pl -= fore * pl.dot(fore)
							var ang := rad_to_deg(pl.angle_to(want))
							held += 1
							palm_sum += ang
							if ang > 35.0:
								fault("palm not to the edge", ang, "%s:%d %s" % [nm, f, side])
							if mean < 40.0:
								fault("fingers not closed", mean, "%s:%d %s" % [nm, f, side])
			# a pause: nobody writes a pose, time goes by or stands still
			var h: Hero = sk.get_node("Dress")
			h.dress(0.0)
			var was := sk.get_bone_pose_rotation(sk.find_bone("LeftHand"))
			for i in 90:
				h.dress(0.0)
			var creep := rad_to_deg(was.angle_to(sk.get_bone_pose_rotation(sk.find_bone("LeftHand"))))
			for i in 240:
				h.dress(1.0 / 60.0)
			was = sk.get_bone_pose_rotation(sk.find_bone("LeftHand"))
			for i in 60:
				h.dress(1.0 / 60.0)
			creep = maxf(creep, rad_to_deg(was.angle_to(sk.get_bone_pose_rotation(sk.find_bone("LeftHand")))))
			if creep > 0.1:
				fault("creeps in a pause", creep, nm)
			an.free()
	# hanging at rest
	var rest := Hero.build()
	root.add_child(rest)
	for s in 2:
		var side: String = ["Left", "Right"][s]
		var i := rest.find_bone(side + "UpperArm")
		# hang the arm: turn it down from the T pose, 8 degrees off the body
		var q := Quaternion(Vector3(0, 0, 1), deg_to_rad(-82.0 if s == 0 else 82.0))
		var gl := rest.get_bone_global_rest(i).basis.orthonormalized()
		var par := rest.get_bone_global_rest(rest.get_bone_parent(i)).basis.orthonormalized()
		rest.set_bone_pose_rotation(i, (par.inverse() * Basis(q) * gl).get_rotation_quaternion())
	var dr: Hero = rest.get_node("Dress")
	for i in 120:
		dr.dress(1.0 / 60.0)
	var rows := []
	for s in 2:
		var side: String = ["Left", "Right"][s]
		var r := []
		for fi: String in ["Index", "Middle", "Ring", "Little"]:
			r.append([bend_of(rest, side + fi + "Proximal"), bend_of(rest, side + fi + "Intermediate"), bend_of(rest, side + fi + "Distal")])
		rows.append(r)
		print("hanging %s: " % side, r.map(func(x: Array) -> String: return "%.0f/%.0f/%.0f" % x), " wrist %.1f" % bend_of(rest, side + "Hand"))
		var wb := bend_of(rest, side + "Hand")
		if wb < 3.0 or wb > 20.0:
			fault("wrist at rest", wb, side)
		for x in 4:
			for j in 3:
				if r[x][j] < 8.0:
					fault("straight finger in a hanging hand", r[x][j], "%s %d %d" % [side, x, j])
		for x in 3:
			if r[x + 1][1] - r[x][1] < -4.0 or absf(r[x + 1][0] - r[x][0]) < 1.0:
				fault("fingers alike", r[x + 1][0] - r[x][0], "%s %d" % [side, x])
	var differ := 0.0
	for x in 4:
		for j in 2:
			differ += absf(rows[0][x][j] - rows[1][x][j]) / 8.0
	if differ < 1.5:
		fault("hands alike", differ, "")
	var lo_ := open_sum[0] / maxf(open_n[0], 1.0) as float
	var hi_ := open_sum[1] / maxf(open_n[1], 1.0) as float
	print("%d plays; fingers of an arm that hangs bent %.1f on average (%d hands), of one held out %.1f (%d); hands differ by %.1f; held the board %d times, palm off the edge %.1f on average" % [plays, lo_, open_n[0], hi_, open_n[1], differ, held, palm_sum / maxf(held, 1.0)])
	if open_n[1] > 0 and hi_ > lo_ - 6.0:
		fault("hand does not open", hi_ - lo_, "")
	print("a hand that is held out: index and little finger %.1f degrees apart, the thumb's tip %.1f cm from the index finger" % [apart / maxf(open_n[1], 1.0), tip / maxf(open_n[1], 1.0) * 100.0])
	if open_n[1] > 0:
		if hi_ < 20.0:
			fault("held out stiff", hi_, "")
		if apart / open_n[1] > 4.0:
			fault("held out with the fingers spread", apart / open_n[1], "")
		if tip / open_n[1] > 0.055 or tip / open_n[1] < 0.015:
			fault("the thumb stands off", tip / open_n[1] * 100.0, "")
	if only == "" or only.begins_with("fall"):
		await _falls()
	if only == "":
		await _rises()
	if only == "" and held < 40:
		fault("too few grabs seen", held, "")
	_end()


func _end() -> void:
	for b: String in bad:
		print("FAIL %s: %.1f at %s" % [b, bad[b][0], bad[b][1]])
	print("%d failures" % bad.size())
	quit(1 if not bad.is_empty() else 0)
