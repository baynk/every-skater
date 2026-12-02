class_name FaceLife
extends RefCounted
## What a face does by itself: blinks, eyes that hold a point in the world and jump to the next one, lids that go with them,
## a mouth that presses shut or lets go, brows, a wince in a fall. Hero calls step() in every drawn frame, after the pose.
## Nothing here is meant to be noticed; a face in which it is missing is.

const EYE_SIDE := 0.48           # how far an eye turns (rad): to the side, up, down
const EYE_UP := 0.36
const EYE_DOWN := 0.58
const JUMP := 9.5                # rad/s of an eye that jumps to a new point, and of one that follows
const FOLLOW := 2.0
const LIDS := ["BlinkLeft", "BlinkRight"]
const LID_WAY := 0.97            # how far the upper lid goes with an eye that looks all the way down, as a part of a blink
const LID_MOST := 0.7            # and how much of its shape that is

var skel: Skeleton3D
var meshes: Array = []           # [MeshInstance3D, {shape: index}]
var now := {}                    # every shape's value
var set_to := {}                 # and the value last handed to the engine
var rng := RandomNumberGenerator.new()

var head := -1
var eye: Array[int] = [-1, -1]
var _eye_q: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]      # an eye's rest, against the head's own axes at rest
var _head_q := Quaternion.IDENTITY
var _eye_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]                   # where the eyes are in the head, in rest axes

var gaze := Vector2.ZERO         # yaw (his left +), pitch, against the head (rad)
var look_at := Vector3.ZERO      # the point looked at: in the world, or (if tied) against the board
var tied := ""
var jumping := true
var hold := 0.0                  # how long until he looks somewhere else
var mode := ""
var blink := -1.0                # seconds into a blink, or not blinking
var blink_in := 1.5
var again := false
var knock := 9.0                 # seconds since he hit something
var hurt := 0.0
var press := 0.0
var _v := Vector3.ZERO
var _p := Vector3.ZERO
var _fresh := 3
var _land_seen := 9.0
var _breath := 0.0
var _turned := 0.0
var _head_was := Quaternion.IDENTITY


static func make(s: Skeleton3D) -> RefCounted:
	var f = new()
	f.skel = s
	f.head = s.find_bone("Head")
	for n: String in ["HeadMesh", "LashMesh"]:
		var mi := s.get_node_or_null(n) as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh.get_blend_shape_count() == 0:
			continue
		_lid_shape(mi)
		var d := {}
		for k in mi.mesh.get_blend_shape_count():
			d[String(mi.mesh.get_blend_shape_name(k))] = k
			f.now[String(mi.mesh.get_blend_shape_name(k))] = 0.0
		f.meshes.append([mi, d])
	if f.head < 0 or f.meshes.is_empty():
		return null
	f._head_q = s.get_bone_global_rest(f.head).basis.get_rotation_quaternion()
	for k in 2:
		f.eye[k] = s.find_bone(["LeftEye", "RightEye"][k])
		if f.eye[k] >= 0:
			f._eye_q[k] = s.get_bone_global_rest(f.eye[k]).basis.get_rotation_quaternion()
			f._eye_at[k] = s.get_bone_global_rest(f.eye[k]).origin - s.get_bone_global_rest(f.head).origin
	f.rng.seed = 20261125
	return f


func step(dt: float) -> void:
	if dt <= 0.0:
		return
	var an := skel.get_parent() as RiderAnimator
	var hx := skel.get_bone_global_pose(head)
	var q := skel.global_transform.basis.get_rotation_quaternion() * hx.basis.get_rotation_quaternion() * _head_q.inverse()       # the head's turn in the world
	var mid := skel.global_transform * hx.origin + q * (_eye_at[0] + _eye_at[1]) * 0.5
	var fell := an != null and an.sim != null and an.sim.state == SkaterSim.S.BAIL
	_knocks(mid, dt, fell)
	_turned += q.angle_to(_head_was) if _fresh <= 0 else 0.0
	_turned *= exp(-dt / 0.25)
	_head_was = q
	_look(an, mid, q, dt, fell)
	_blinks(dt, fell)
	var want := _want(an, dt, fell)
	for k: String in now:
		if LIDS.has(k):
			continue
		var w := clampf(float(want.get(k, 0.0)), 0.0, 1.0)
		if k.begins_with("Look"):
			now[k] = move_toward(now[k], w, 16.0 * dt)
		else:
			var tau := 0.06 if w > float(now[k]) else 0.20
			now[k] = move_toward(now[k], lerpf(now[k], w, 1.0 - exp(-dt / tau)), 11.0 * dt)
	var shut := _lid(blink)
	var lid := clampf(maxf(shut, float(want.get("Lid", 0.0))), 0.0, 1.0)
	for k: String in LIDS:
		if now.has(k):
			now[k] = move_toward(now[k], lid, 26.0 * dt)
	for e: Array in meshes:
		for k: String in e[1]:
			if absf(float(now[k]) - float(set_to.get(k + str(e[1].size()), -1.0))) > 0.0015:
				(e[0] as MeshInstance3D).set_blend_shape_value(e[1][k], now[k])
				set_to[k + str(e[1].size())] = now[k]
	_fresh -= 1


## Something has hit him: the head's own speed has changed by more in a frame than a neck does.
func _knocks(at: Vector3, dt: float, fell: bool) -> void:
	var v := (at - _p) / dt
	if _fresh <= 0 and fell:
		var hit := (v - _v).length()
		if hit > 1.6 and knock > 0.25:
			knock = 0.0
			hurt = clampf(hurt + hit * 0.22, 0.6, 1.0)
	elif not fell:
		hurt = 0.0
		knock = 9.0
	_v = v
	_p = at
	knock += dt
	hurt = move_toward(hurt, 0.0, dt * (0.1 if knock < 0.45 else 0.75))


func _angles(p: Vector3, mid: Vector3, q: Quaternion) -> Vector2:
	var d := q.inverse() * (p - mid)
	return Vector2(atan2(d.x, d.z), atan2(d.y, Vector2(d.x, d.z).length()))


func _board(an: RiderAnimator, z: float) -> Vector3:
	return skel.global_transform * (an.C * an.board_local * Vector3(0, 0.03, z))


func _look(an: RiderAnimator, mid: Vector3, q: Quaternion, dt: float, fell: bool) -> void:
	var m := "head"
	var sim: SkaterSim = null if an == null else an.sim
	if sim != null and not fell:
		if sim.state == SkaterSim.S.AIR:
			m = "board" if (sim.flip_id != "" and sim.flip_caught_t > 8.0) or sim.air_t < 0.12 else ("landing" if sim.land_known and sim.land_t < 0.45 else "board")
		elif sim.loading or an.w_load > 0.35:
			m = "load"
		elif sim.state == SkaterSim.S.GRIND:
			m = "edge"
		elif sim.vel.length() > 0.8:
			m = "ride"
		else:
			m = "stand"
	hold -= dt
	if m != mode or hold <= 0.0:
		var same := m == mode
		mode = m
		match m:
			"ride":
				# mostly the way ahead; now and then the nose, or something to the side
				var r := rng.randf()
				if r < 0.70 or not same:
					var v := sim.vel
					look_at = an.board_xf.origin + v.normalized() * clampf(v.length() * rng.randf_range(0.7, 1.3), 2.5, 9.0) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, 0.8), rng.randf_range(-0.6, 0.6))
					tied = "world"
					hold = rng.randf_range(0.5, 1.5) * clampf(5.0 / maxf(v.length(), 2.0), 0.5, 1.6)
				elif r < 0.82:
					look_at = Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(0.1, 0.45) * (-1.0 if sim.vel.dot(an.board_xf.basis.z) < 0.0 else 1.0))
					tied = "board"
					hold = rng.randf_range(0.25, 0.5)
				else:
					look_at = mid + q * (Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.25, 0.12), 1.0) * 6.0)
					tied = "world"
					hold = rng.randf_range(0.35, 0.9)
			"stand", "head":
				look_at = mid + q * (Vector3(rng.randf_range(-0.40, 0.40), rng.randf_range(-0.30, 0.10), 1.0) * 5.0)
				tied = "world"
				hold = rng.randf_range(0.5, 2.4)
			"load", "board":
				look_at = Vector3(0, 0, 0)
				tied = "board"
				hold = 0.8
			"landing":
				look_at = sim.land_pos
				tied = "world"
				hold = 0.6
			"edge":
				look_at = an.board_xf.origin + sim.vel.normalized() * rng.randf_range(1.0, 2.2)
				tied = "world"
				hold = rng.randf_range(0.18, 0.35)
	var p := look_at
	if tied == "board" and an != null:
		p = _board(an, look_at.z) + an.board_xf.basis.x * look_at.x
	var want := _angles(p, mid, q)
	# what is out of reach of the eyes is left to the head: they go as far as is easy
	if absf(want.x) > EYE_SIDE + 0.35 and tied == "world" and mode != "landing":
		want = Vector2(signf(want.x) * EYE_SIDE * 0.45, -0.06)
	want = Vector2(clampf(want.x, -EYE_SIDE, EYE_SIDE), clampf(want.y, -EYE_DOWN, EYE_UP))
	if absf(want.x) > EYE_SIDE * 0.98 and mode != "landing" and mode != "load" and mode != "board":
		hold = minf(hold, 0.15)                                   # at the end of the reach: something else, soon
	if fell:
		want *= 0.35
	var err := want - gaze
	if err.length() > 0.12 and not jumping:
		jumping = true
		if err.length() > 0.35 and blink < 0.0 and rng.randf() < 0.2:
			blink = 0.0                                            # a long jump is a good moment for it
	elif err.length() < 0.02:
		jumping = false
	if _fresh > 0:
		gaze = want
	gaze += err.limit_length((JUMP if jumping else FOLLOW) * dt) if _fresh <= 0 else Vector2.ZERO
	for k in 2:
		if eye[k] < 0:
			continue
		var d := p - (skel.global_transform * skel.get_bone_global_pose(head).origin + q * _eye_at[k])
		# the two eyes meet at what is looked at
		var near := atan2(0.031, maxf(d.length(), 1.0)) * (-1.0 if k == 0 else 1.0) * (0.0 if fell else 1.0)
		var turn := Quaternion(Vector3.UP, clampf(gaze.x + near, -EYE_SIDE, EYE_SIDE)) * Quaternion(Vector3.RIGHT, -gaze.y)
		# the turn is told in the head's rest axes
		skel.set_bone_pose_rotation(eye[k], _head_q.inverse() * turn * _eye_q[k])


func _blinks(dt: float, fell: bool) -> void:
	if blink >= 0.0:
		blink += dt
		if blink > 0.29:
			blink = -1.0
			blink_in = (0.12 if again else maxf(0.8, -log(1.0 - rng.randf() * 0.98) * 4.4))
			again = not again and rng.randf() < 0.12
	else:
		blink_in -= dt * (0.45 if mode == "load" or mode == "board" or mode == "landing" else 1.0)      # not now
		if blink_in <= 0.0 and not (fell and knock < 1.0):
			blink = 0.0


## What the lids do for an eye that looks so far up (rad), so far shut. The upper lid goes down with the eye (or there would be white over the
## iris, and he would look startled); a blink then only has the rest of the way to go, and goes on to where the lower lid has sunk.
static func lids(pitch: float, shut: float) -> Dictionary:
	var down := clampf(-pitch / EYE_DOWN, 0.0, 1.0)
	return {"LookDown": down, "LookUp": clampf(pitch / EYE_UP, 0.0, 1.0) * 0.8, "LookLid": LID_MOST * down * lerpf(1.0, 0.30, shut)}


## The shape that goes with it, made from the two blinks: the file's own LookDown moves the lower lids only.
static func _lid_shape(mi: MeshInstance3D) -> void:
	var was := mi.mesh as ArrayMesh
	if was == null:
		return
	var m := ArrayMesh.new()
	m.blend_shape_mode = was.blend_shape_mode
	var l := -1
	var r := -1
	for k in was.get_blend_shape_count():
		var nm := String(was.get_blend_shape_name(k))
		m.add_blend_shape(nm)
		if nm == "BlinkLeft":
			l = k
		elif nm == "BlinkRight":
			r = k
	if l < 0 or r < 0:
		return
	m.add_blend_shape("LookLid")
	for s in was.get_surface_count():
		var a := was.surface_get_arrays(s)
		var bl := was.surface_get_blend_shape_arrays(s)
		var made := (bl[l] as Array).duplicate(true)
		for t: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
			if a[t] == null or bl[l][t] == null:
				continue
			var o: PackedVector3Array = (a[t] as PackedVector3Array).duplicate()
			var base: PackedVector3Array = a[t]
			var p: PackedVector3Array = bl[l][t]
			var q: PackedVector3Array = bl[r][t]
			for i in o.size():
				o[i] = base[i] + (p[i] - base[i] + q[i] - base[i]) * (LID_WAY / LID_MOST)
			made[t] = o
		bl.append(made)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, bl, {}, was.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		m.surface_set_material(s, was.surface_get_material(s))
	mi.mesh = m


static func _lid(t: float) -> float:
	if t < 0.0:
		return 0.0
	if t < 0.07:
		return smoothstep(0.0, 0.07, t)
	if t < 0.115:
		return 1.0
	return 1.0 - smoothstep(0.115, 0.29, t) if t < 0.29 else 0.0


func _want(an: RiderAnimator, dt: float, fell: bool) -> Dictionary:
	var w := lids(gaze.y, _lid(blink))
	if an == null or an.sim == null:
		return w
	var sim := an.sim
	if fell:
		if knock > 8.0:
			# he sees it coming
			w.merge({"Wide": 0.65, "BrowUp": 0.60, "JawOpen": 0.42, "Stretch": 0.25}, true)
		else:
			var h := hurt
			w.merge({"Lid": 0.92 * smoothstep(0.15, 0.6, h), "Squint": 0.9 * h, "BrowDown": 0.85 * h, "Sneer": 0.7 * h, "Stretch": 0.6 * h, "JawOpen": 0.10 + 0.14 * h}, true)
			if h < 0.1:
				w.merge({"Lid": 0.22, "BrowDown": 0.18, "JawOpen": 0.10}, true)
		return w
	var sp := sim.vel.length()
	var down := clampf(absf(an.comp) / 0.25, 0.0, 1.0)
	if sim.since_land < _land_seen and sim.since_land < 0.2:
		if blink < 0.0 and down > 0.25 and rng.randf() < 0.5:
			blink = 0.0                                            # a hard landing makes him blink
		press = rng.randf()
	_land_seen = sim.since_land
	_breath += dt * (2.2 + 2.4 * clampf(an.push_k, 0.0, 1.0) + 0.12 * sp)
	var out := maxf(sin(_breath), 0.0)
	w["JawOpen"] = 0.015 + 0.03 * out + 0.05 * clampf(an.push_k, 0.0, 1.0) + 0.22 * down * (1.0 - smoothstep(0.25, 0.6, sim.since_land))
	w["Squint"] = 0.10 * smoothstep(3.0, 9.0, sp) + 0.22 * an.w_load + 0.25 * down
	w["BrowDown"] = 0.06 + 0.30 * an.w_load + (0.22 if sim.state == SkaterSim.S.GRIND or mode == "board" else 0.0) + 0.2 * down
	w["BrowUp"] = 0.40 * clampf(an.wob, 0.0, 1.0)
	w["Wide"] = 0.35 * clampf(an.wob, 0.0, 1.0)
	if press < 0.55:
		w["Press"] = 0.45 * an.w_load + (0.25 if sim.state == SkaterSim.S.AIR else 0.0)
	else:
		w["JawOpen"] = float(w["JawOpen"]) + 0.10 * an.w_load + (0.06 if sim.state == SkaterSim.S.AIR else 0.0)
	w["Stretch"] = 0.30 * down
	return w
