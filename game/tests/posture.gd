extends "res://tests/motion_audit.gd"
## How our rider stands, move by move, in the same measures as the tracked skaters (tools/track/export.py::angles), so the
## two can be laid side by side (tools/anim/posture.py).
##   godot --headless --path game -s res://tests/posture.gd -- --json ABS.json [--only name]
## hip_height: hip joints above the deck over the same standing straight. Yaws are against the board, + = chest opened
## towards the nose. hand_*: wrist above the hips (m). Front = left for this regular rider.

var out_moves: Array = []


func _run() -> void:
	await process_frame
	var kit := build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in kit.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	for sc: Array in scenarios():
		if only != "" and not String(sc[0]).contains(only):
			continue
		out_moves.append(_posture(sc, wq, es))
		var m: Dictionary = out_moves[-1]
		if only != "":
			for f: Dictionary in m.frames:
				print(JSON.stringify(f))
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"moves": out_moves}))
		fa.close()
	print("%d moves" % out_moves.size())
	quit(0)


func _posture(sc: Array, wq: WorldQuery, es: EdgeSet) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	var dir := Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2])))
	sim.reset(sc[1], dir, sc[3], 7)
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var script: Array = sc[5].duplicate()
	script.sort_custom(func(a, b): return a[0] < b[0])
	var k := 0
	var m := {"name": sc[0], "frames": [], "events": []}
	for f in int(float(sc[4]) * FPS):
		var t := f / float(FPS)
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				m.events.append([e.e, snappedf(t, 0.001)])
			sim.events.clear()
		an.update(1.0 / FPS, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		m.frames.append(_measure(an, sim, t))
	an.queue_free()
	return m


func _measure(an: RiderAnimator, sim: SkaterSim, t: float) -> Dictionary:
	var rig: RiderRig = an.rig
	var G: Array = rig.g
	var up := Vector3.UP
	# board: the middle of the deck and where its nose points, in rider space
	var bx := an.board.transform
	var deck: Vector3 = bx * Vector3(0, RiderAnimator.DECK, 0)
	var nose: Vector3 = -bx.basis.z
	if sim.board_rev:
		nose = -nose
	var flat := Vector3(nose.x, 0, nose.z)
	if flat.length() < 0.2:
		flat = Vector3(0, 0, -1)
	flat = flat.normalized()
	var P := {}
	for b in [["hip_l", RiderRig.LUL], ["hip_r", RiderRig.RUL], ["knee_l", RiderRig.LLL], ["knee_r", RiderRig.RLL], ["ank_l", RiderRig.LF], ["ank_r", RiderRig.RF],
			["sho_l", RiderRig.LUA], ["sho_r", RiderRig.RUA], ["elb_l", RiderRig.LLA], ["elb_r", RiderRig.RLA], ["wri_l", RiderRig.LH], ["wri_r", RiderRig.RH], ["neck", RiderRig.NECK], ["head", RiderRig.HEAD], ["toe_l", RiderRig.LT], ["toe_r", RiderRig.RT]]:
		P[b[0]] = (G[b[1]] as Transform3D).origin
	var pel: Vector3 = (P.hip_l + P.hip_r) * 0.5
	var stand: float = float(rig.len_ul[0]) + float(rig.len_ll[0]) + rig.ankle_h
	var tr: Vector3 = P.neck - pel
	var sh: Vector3 = P.sho_l - P.sho_r
	var hp: Vector3 = P.hip_l - P.hip_r
	var travel := Vector3(0, 0, -1)
	var o := {"t": snappedf(t, 0.001), "state": sim.state, "manual": sim.manual, "grind": sim.grind_type if sim.state == SkaterSim.S.GRIND else "", "grab": sim.grab_id, "flip": sim.flip_id,
		"hip_height": (pel - deck).dot(up) / stand,
		"knee_l": _ang(P.hip_l, P.knee_l, P.ank_l), "knee_r": _ang(P.hip_r, P.knee_r, P.ank_r),
		"hipflex_l": _ang(P.neck, P.hip_l, P.knee_l), "hipflex_r": _ang(P.neck, P.hip_r, P.knee_r),
		"trunk_lean": rad_to_deg(atan2(Vector2(tr.x, tr.z).length(), tr.y)), "trunk_fwd": rad_to_deg(atan2(tr.x, tr.y)), "trunk_along": rad_to_deg(atan2(-tr.z, tr.y)),
		"shoulder_yaw": _yaw(sh, flat), "hip_yaw": _yaw(hp, flat), "shoulder_yaw_travel": _yaw(sh, travel), "board_yaw": _yaw(flat, travel),
		"board_pitch": rad_to_deg(asin(clampf(nose.y, -1.0, 1.0))),
		"elbow_l": _ang(P.sho_l, P.elb_l, P.wri_l), "elbow_r": _ang(P.sho_r, P.elb_r, P.wri_r),
		"hand_l_hip": P.wri_l.y - pel.y, "hand_r_hip": P.wri_r.y - pel.y,
		"foot_l_x": ((P.toe_l + P.ank_l) * 0.5 - deck).dot(flat), "foot_r_x": ((P.toe_r + P.ank_r) * 0.5 - deck).dot(flat),
		"hip_x": (pel - deck).dot(flat), "hip_side": (pel - deck).dot(up.cross(flat)) * -1.0,
		"head_height": P.head.y - deck.y,
		"ua_l_up": _up(P.sho_l, P.elb_l), "la_l_up": _up(P.elb_l, P.wri_l), "ua_r_up": _up(P.sho_r, P.elb_r), "la_r_up": _up(P.elb_r, P.wri_r)}
	for q: String in o:
		if o[q] is float:
			o[q] = snappedf(o[q], 0.001)
	return o


## How far above level a bone points (degrees).
func _up(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(asin(clampf((b - a).normalized().y, -1.0, 1.0)))


func _ang(a: Vector3, b: Vector3, c: Vector3) -> float:
	return rad_to_deg((a - b).angle_to(c - b))


## Signed angle about +Y from ref to v, anticlockwise from above (the rider's X along travel is -z here, his right is +x).
func _yaw(v: Vector3, ref: Vector3) -> float:
	# export.py works with X along travel, Y up, Z to the right: (x, y, z) = (-z, y, x)
	var a := Vector2(-v.z, v.x)
	var b := Vector2(-ref.z, ref.x)
	return rad_to_deg(atan2(a.x * b.y - a.y * b.x, a.x * b.x + a.y * b.y))
