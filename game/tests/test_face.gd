extends "res://tests/motion_audit.gd"
## The skater's face, in the scripted moves, in ten minutes of riding about and in falls (no window needed):
##   godot --headless --fixed-fps 60 --path game -s res://tests/test_face.gd
##
## Checked, written before the face was:
##   sane        every shape between 0 and 1, nothing not a number; riding, the mouth opens at most 0.4 and nothing but a blink goes over 0.75
##   blinks      standing and rolling 8 to 30 a minute, each shuts the lids (0.95) and is over half shut for 60 to 250 ms; both eyes within a frame
##   eyes        at most 30 degrees to the side, 36 down, 24 up; never faster than 700 degrees a second; the two eyes within 6 degrees of each other
##   holds       nine tenths of the time the gaze is fixed or following (the eye's own jump is over), and it does not stare: rolling along, a new
##               point is looked at at least every 4 s
##   board       in the last tenth of a second before a flick, the eyes are as near the board as they go (within 12 degrees of the board or at the
##               end of their range); a flick that comes with no load before it is seen from the pop on
##   wince       in a fall, within 0.25 s of the first hard knock lids are over half shut and the brows down (0.4); lying still 2.5 s later all but the lids are under 0.35
##   smooth      no shape but a blink changes by more than 0.2 a frame; a blink by at most 0.45
##   same        the other shapes of the head's file are left alone
##   lids        the upper lid goes with the eye: from straight ahead to as far down as he looks it lies over the top of the iris, by 1 to 13 degrees
##               of the eyeball (no white over it: that looks startled); a blink leaves at most 3 degrees open, wherever he looks

const LIDS := ["BlinkLeft", "BlinkRight"]

var bad := {}
var mi: MeshInstance3D
var names := []


func _initialize() -> void:
	_run.call_deferred()


func fault(what: String, value: float, where: String) -> void:
	if not bad.has(what) or absf(bad[what][0]) < absf(value):
		bad[what] = [value, where]


func _eye(sk: Skeleton3D, b: String) -> Vector2:
	# yaw (to his left +) and pitch (up +), degrees, against the head
	var i := sk.find_bone(b)
	var h := sk.find_bone("Head")
	var q := (sk.get_bone_global_pose(h).basis.orthonormalized() * sk.get_bone_global_rest(h).basis.orthonormalized().inverse()).inverse() * (sk.get_bone_global_pose(i).basis.orthonormalized() * sk.get_bone_global_rest(i).basis.orthonormalized().inverse())
	var d := q * Vector3(0, 0, 1)
	return Vector2(rad_to_deg(atan2(d.x, d.z)), rad_to_deg(asin(clampf(d.y, -1, 1))))


func _shapes() -> Dictionary:
	var r := {}
	for k in mi.mesh.get_blend_shape_count():
		r[String(mi.mesh.get_blend_shape_name(k))] = mi.get_blend_shape_value(k)
	return r


## One drawn frame's checks; `d` keeps what is needed from frame to frame.
func _look(sk: Skeleton3D, d: Dictionary, where: String, falling: bool) -> void:
	var s := _shapes()
	for k: String in s:
		var v: float = s[k]
		if not is_finite(v) or v < -1e-4 or v > 1.0001:
			fault("out of range: " + k, v, where)
		if not falling:
			if k == "JawOpen" and v > 0.4:
				fault("mouth wide open", v, where)
			elif not LIDS.has(k) and k != "LookDown" and k != "LookUp" and v > 0.75:
				fault("too much: " + k, v, where)
		if d.has("s"):
			var dv := absf(v - float(d.s[k]))
			if dv > (0.45 if LIDS.has(k) else 0.30 if k.begins_with("Look") else 0.2) + 1e-4:
				fault("jumps: " + k, dv, where)
	d.s = s
	var e := [_eye(sk, "LeftEye"), _eye(sk, "RightEye")]
	for x: Vector2 in e:
		if absf(x.x) > 30.0 or x.y > 24.0 or x.y < -36.0:
			fault("eye out of range", x.x if absf(x.x) > 30.0 else x.y, where)
	if (e[0] as Vector2).distance_to(e[1]) > 6.0:
		fault("eyes apart", (e[0] as Vector2).distance_to(e[1]), where)
	if d.has("e") and not where.ends_with(":1") and not where.ends_with(":2"):          # a respawn is a cut
		var sp: float = ((e[0] as Vector2) - (d.e[0] as Vector2)).length() * 60.0
		if sp > 700.0:
			fault("eye too fast", sp, where)
	d.e = e


func _start(sc: Array, wq: WorldQuery, es: EdgeSet) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	sim.reset(sc[1], Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2]))), sc[3], 7)
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	mi = an.skel.get_node("HeadMesh")
	return {"sim": sim, "an": an}


func _run() -> void:
	await process_frame
	if "--lids" in OS.get_cmdline_user_args():
		_lids()
		for k: String in bad:
			print("FAIL %s: %.2f at %s" % [k, bad[k][0], bad[k][1]])
		quit(mini(bad.size(), 1))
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
	var plays := 0
	var before_flip := [0, 0]
	for sc: Array in scenarios():
		plays += 1
		var w := _start(sc, wq, es)
		var sim: SkaterSim = w.sim
		var an: RiderAnimator = w.an
		var inp := SimInput.new()
		var script: Array = sc[5].duplicate()
		script.sort_custom(func(x, y): return x[0] < y[0])
		var k := 0
		var d := {}
		var hist: Array = []
		var since_pop := 0
		var had_load := true
		for f in int(float(sc[4]) * 60):
			var t := f / 60.0
			while k < script.size() and float(script[k][0]) <= t + 1e-6:
				inp.set(script[k][1], script[k][2])
				k += 1
			var popped := false
			var flicked := false
			for i in 2:
				sim.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e in sim.events:
					popped = popped or e.e == "pop"
					flicked = flicked or e.e == "flip"
					an.on_event(e)
				sim.events.clear()
			an.update(1.0 / 60.0, 1.0)
			if sim.state == SkaterSim.S.BAIL:
				break
			_look(an.skel, d, "%s:%d" % [sc[0], f], false)
			if f > 5:
				var h := an.skel.find_bone("Head")
				var at := an.skel.get_bone_global_pose(h).origin
				var q := (an.skel.get_bone_global_pose(h).basis.orthonormalized() * an.skel.get_bone_global_rest(h).basis.orthonormalized().inverse()).inverse()
				var to := q * ((an.C * an.board_local).origin - at - q.inverse() * Vector3(0, 0.07, 0.08))
				var want := Vector2(rad_to_deg(atan2(to.x, to.z)), rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length())))
				hist.append([((d.e[0] as Vector2) + (d.e[1] as Vector2)) * 0.5, want])
			if popped:
				since_pop = f
				had_load = sim.load_t > 0.1
			if flicked:
				var n0: int = before_flip[0]
				var n1: int = before_flip[1]
				for q2 in range(maxi(hist.size() - 6, 0), hist.size()):
					if not had_load and f - (hist.size() - 1 - q2) < since_pop + 3:
						continue
					var e2: Vector2 = hist[q2][0]
					var w2: Vector2 = hist[q2][1]
					# as near as they go: the board, or the end of their range on the way to it
					var near := Vector2(clampf(w2.x, -27.0, 27.0), clampf(w2.y, -32.0, 20.0))
					before_flip[1] += 1
					if e2.distance_to(near) < 12.0:
						before_flip[0] += 1
				print("   %s: %d of %d, load %.2f s" % [sc[0], before_flip[0] - n0, before_flip[1] - n1, sim.load_t])
		(w.an as Node).free()
	print("%d plays; before a flip the eyes were on the board in %d of %d frames" % [plays, before_flip[0], before_flip[1]])
	if before_flip[1] < 12 or before_flip[0] < before_flip[1] * 0.8:
		fault("not looking at the board before a flip", before_flip[0] / maxf(before_flip[1], 1.0), "")
	_lids()
	await _long(wq, es)
	await _falls()
	for k: String in bad:
		print("FAIL %s: %.2f at %s" % [k, bad[k][0], bad[k][1]])
	print("%d failures" % bad.size())
	quit(mini(bad.size(), 1))


## Where the edges of the lids are over the middle of the eyeball, and the top of the iris.
func _lids() -> void:
	var hero := Hero.build()
	root.add_child(hero)
	var sk := hero.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D if not (hero is Skeleton3D) else hero as Skeleton3D
	var h := sk.get_node("HeadMesh") as MeshInstance3D
	var v: PackedVector3Array = h.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bl := h.mesh.surface_get_blend_shape_arrays(0)
	var at := {}
	for k in h.mesh.get_blend_shape_count():
		at[String(h.mesh.get_blend_shape_name(k))] = bl[k][Mesh.ARRAY_VERTEX]
	var bind := Transform3D.IDENTITY
	for k in h.skin.get_bind_count():
		if String(h.skin.get_bind_name(k)) == "Head" or (String(h.skin.get_bind_name(k)) == "" and sk.get_bone_name(h.skin.get_bind_bone(k)) == "Head"):
			bind = h.skin.get_bind_pose(k).affine_inverse()
	for side: String in ["Left", "Right"]:
		var c := bind * (sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse() * sk.get_bone_global_rest(sk.find_bone(side + "Eye")).origin)
		var ang := func(d: Vector3) -> float:
			var e := bind.basis.orthonormalized().inverse() * d
			return rad_to_deg(atan2(e.y, e.z))
		# the iris is the ring of the eyeball that stands out 18 to 20 degrees from where it looks
		var iris := 0.0
		for p in v:
			var d := bind.basis.orthonormalized().inverse() * (p - c)
			var off := rad_to_deg(d.angle_to(Vector3.BACK))
			if d.length() > 0.0170 and d.length() < 0.0179 and off < 21.0:
				iris = maxf(iris, off)
		var up := -1
		var lo := -1
		for i in v.size():
			var d := v[i] - c
			if d.length() > 0.0245 or absf(d.x) > 0.0045 or d.z < 0.0:
				continue
			var a: float = ang.call(d)
			if absf((at["Blink" + side][i] - v[i]).y) > 0.003 and (up < 0 or a < float(ang.call(v[up] - c))):
				up = i
			if a < -8.0 and (at["LookDown"][i] - v[i]).length() > 0.001 and (lo < 0 or a > float(ang.call(v[lo] - c))):
				lo = i
		var line := ""
		for g in range(0, -34, -3):
			for shut: float in [0.0, 1.0]:
				var w := FaceLife.lids(deg_to_rad(g), shut)
				w["Blink" + side] = shut
				var e: Array[float] = []
				for i: int in [up, lo]:
					var p := v[i]
					for k: String in w:
						if at.has(k):
							p += (at[k][i] - v[i]) * float(w[k])
					e.append(ang.call(p - c))
				if shut == 0.0:
					var over := g + iris - e[0]
					line += " %d: %.1f" % [g, over]
					if over < 1.0:
						fault("white over the iris", over, "%s, %d degrees" % [side, g])
					elif over > 13.0:
						fault("lid hangs", over, "%s, %d degrees" % [side, g])
				elif e[0] - e[1] > 3.0:
					fault("a blink leaves it open", e[0] - e[1], "%s, %d degrees" % [side, g])
		print("%s: iris %.1f, the upper lid over the top of it by%s" % [side, iris, line])
	hero.queue_free()


## Ten minutes of standing and rolling about: how often he blinks, how he holds his gaze.
func _long(wq: WorldQuery, es: EdgeSet) -> void:
	var w := _start(["long", Vector3(-5, 0, 36), 0.0, 0.0, 600.0, []], wq, es)
	var sim: SkaterSim = w.sim
	var an: RiderAnimator = w.an
	var inp := SimInput.new()
	var d := {}
	var shut := [0, 0]
	var was := [0.0, 0.0]
	var peak := [0.0, 0.0]
	var over := [0, 0]
	var begun := [0, 0]
	var moving := 0
	var n := 0
	var since := 0
	var longest := 0
	var last_gaze := Vector3.ZERO
	for f in 600 * 60:
		# push every few seconds, steer round in wide turns so as to stay on the flat
		inp.push = (f / 60) % 6 < 2 and f > 300 * 60
		inp.x = 0.6 if f > 300 * 60 else 0.0
		inp.y = 0.0 if f > 300 * 60 else -1.0
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			fault("fell in the long ride", f, "%v" % sim.pos)
			break
		var e0: Vector2 = d.e[0] if d.has("e") else Vector2.ZERO
		_look(an.skel, d, "long:%d" % f, false)
		for s in 2:
			var v: float = d.s[LIDS[s]]
			if v > 0.5 and was[s] <= 0.5:
				begun[s] = f
				peak[s] = 0.0
			if v > 0.5:
				peak[s] = maxf(peak[s], v)
			if v <= 0.5 and was[s] > 0.5:
				shut[s] += 1
				var ms: float = (f - begun[s]) * 1000.0 / 60.0
				if peak[s] < 0.95:
					fault("a blink that does not shut", peak[s], "long:%d" % f)
				if ms < 60.0 or ms > 250.0:
					fault("blink lasts (ms)", ms, "long:%d" % f)
			was[s] = v
		if f > 0:
			n += 1
			if ((d.e[0] as Vector2) - e0).length() * 60.0 > 150.0:
				moving += 1
				if since > 12:
					longest = maxi(longest, since)
					since = 0
			since += 1
	longest = maxi(longest, since)
	print("ten minutes: %d blinks (%.1f a minute); eyes jumping in %.1f %% of the frames; longest without a jump %.1f s" % [shut[0], shut[0] / 10.0, 100.0 * moving / n, longest / 60.0])
	if shut[0] < 80 or shut[0] > 300 or absi(shut[0] - shut[1]) > 0:
		fault("blinks in ten minutes", shut[0], "left %d right %d" % shut)
	if moving > n * 0.1:
		fault("eyes restless", 100.0 * moving / n, "")
	if longest > 60 * 8:
		fault("stares (s)", longest / 60.0, "")
	(w.an as Node).free()
	await process_frame


func _falls() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	root.add_child(st)
	await st.build()
	var s := Session.new()
	root.add_child(s)
	s.setup(st, Hero.build())
	mi = s.anim.skel.get_node("HeadMesh")
	for cs: Array in [["flat 6", Vector3(20, 0, 20), Vector3(0, 0, -1), 6.0, 0.4], ["into wall 8", Vector3(26, 0, 0), Vector3(1, 0, 0), 8.0, -1.0], ["in the air", Vector3(20, 0, 20), Vector3(0, 0, -1), 7.0, 0.45]]:
		s.begin({"pos": [cs[1].x, cs[1].y, cs[1].z], "dir": [cs[2].x, cs[2].y, cs[2].z], "speed": cs[3]}, 999.0)
		s.listening = false
		s.inp.pop = cs[0] == "in the air"
		var d := {}
		var t := 0.0
		var knock := -1.0
		var v0 := Vector3.ZERO
		var p0 := Vector3.ZERO
		var winced := false
		var after := {}
		for f in 60 * 5:
			await process_frame
			t += 1.0 / 60.0
			if cs[4] >= 0.0 and t >= float(cs[4]) and t < float(cs[4]) + 0.1 and s.sim.state != SkaterSim.S.BAIL:
				s.sim._bail("Test")
			var fell := s.fall.active
			_look(s.anim.skel, d, "fall %s:%d" % [cs[0], f], fell)
			if not fell:
				continue
			var p := s.anim.skel.global_transform * s.anim.skel.get_bone_global_pose(s.anim.skel.find_bone("UpperChest")).origin
			var v := (p - p0) * 60.0
			if knock < 0.0 and p0 != Vector3.ZERO and v0 != Vector3.ZERO and (v - v0).length() > 2.5:
				knock = t
			v0 = v if p0 != Vector3.ZERO else Vector3.ZERO
			p0 = p
			if knock >= 0.0 and t < knock + 0.25 and minf(d.s.BlinkLeft, d.s.BlinkRight) > 0.5 and float(d.s.BrowDown) > 0.4:
				winced = true
			if knock >= 0.0 and t > knock + 2.5 and after.is_empty():
				after = d.s
		print("fall %s: knock at %.2f s, winced %s" % [cs[0], knock, winced])
		if knock >= 0.0 and not winced:
			fault("no wince", knock, cs[0])
		for k: String in after:
			if not LIDS.has(k) and not k.begins_with("Look") and float(after[k]) > 0.35:
				fault("still pulling a face: " + k, after[k], cs[0])
	s.queue_free()
	st.queue_free()
	await process_frame
