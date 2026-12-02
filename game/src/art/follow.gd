extends Node
## Ties the place to whoever rides in it: leaves stir, dust comes off landings, slides and falls, water goes up where he falls in, and the
## ground under the rider gets less sky light. Made by ArtDirector.follow(session); reads the session, never writes to it.

var art: Node3D
var session: Node
var _bone := {}
var _pos := Vector3.INF

# what of him keeps light off the ground: from, to, radius, how far past the end
const TUBES := [["Hips", "Head", 0.155, 0.16], ["LeftUpperLeg", "LeftLowerLeg", 0.080, 0.0], ["RightUpperLeg", "RightLowerLeg", 0.080, 0.0],
	["LeftLowerLeg", "LeftFoot", 0.064, 0.0], ["RightLowerLeg", "RightFoot", 0.064, 0.0], ["LeftLowerArm", "LeftHand", 0.042, 0.0],
	["RightLowerArm", "RightHand", 0.042, 0.0], ["LeftFoot", "LeftToes", 0.048, 0.08], ["RightFoot", "RightToes", 0.048, 0.08]]
const HANDS := [["LeftHand", "LeftMiddleProximal"], ["RightHand", "RightMiddleProximal"]]
const DECK := [0.30, 0.085, 0.082]               # half as long as it is, radius, height over the board's own ground


func _ready() -> void:
	process_priority = 12                                        # when he has been put where he is (main.gd: 10): what lies under him lies there in the same picture
	session.happened.connect(_on_event)
	if session.has_signal("scored"):
		session.scored.connect(func(f: Dictionary) -> void:
			if f.get("k", "") == "bank" and is_instance_valid(art) and art.get("people") != null:
				art.people.saw(int(f.get("value", 0)), session.sim.pos))
	if session.fall != null:
		session.fall.thud.connect(func(s: float, at: Vector3, _part: int) -> void:
			if s > 0.45 and _water_at(at, 0.25).is_empty():
				art.fx.fell(at, s, session.sim.surf))


## The water that `p` is in, or less than `over` above.
func _water_at(p: Vector3, over := 0.0) -> Dictionary:
	for w: Dictionary in session.sim.water:
		if p.y < float(w.level) + over and p.x > w.min[0] and p.x < w.max[0] and p.z > w.min[1] and p.z < w.max[1]:
			return w
	return {}


# what throws water up when it goes in, and how hard a man from five metres does it with that part
const WETS := {"Hips": 1.0, "UpperChest": 0.75, "Head": 0.4, "LeftFoot": 0.38, "RightFoot": 0.38, "board": 0.45}
var _wet := {}                         # part -> {was, under}


func _splashes(dt: float) -> void:
	if session.sim.water.is_empty() or session.anim == null:
		return
	var k: Skeleton3D = session.anim.skel
	if k == null or not k.is_inside_tree():
		return
	for part: String in WETS:
		var p := Vector3.INF
		if part == "board":
			if is_instance_valid(session.anim.board):
				p = session.anim.board.global_position
		else:
			p = _at(k, part)
		if not p.is_finite():
			continue
		var m: Dictionary = _wet.get(part, {"was": p, "under": not _water_at(p).is_empty()})
		var w := _water_at(p)
		var was: Vector3 = m.was
		if not m.under and not w.is_empty():
			m.under = true
			# not when he is only put somewhere else
			if was.distance_to(p) < 1.5 and was.y >= float(w.level):
				var v := (p - was) / maxf(dt, 0.001)
				var f := clampf((was.y - float(w.level)) / maxf(was.y - p.y, 0.001), 0.0, 1.0)
				var at := was.lerp(p, f)
				at.y = w.level
				var hard: float = WETS[part] * clampf(-v.y / 9.0, 0.15, 1.2)
				art.fx.splash(at, v, hard)
		elif m.under and _water_at(p, 0.25).is_empty():
			m.under = false
		m.was = p
		_wet[part] = m


func _at(k: Skeleton3D, b: String) -> Vector3:
	if not _bone.has(b):
		_bone[b] = k.find_bone(b)
	var i: int = _bone[b]
	return k.global_transform * k.get_bone_global_pose(i).origin if i >= 0 else Vector3.INF


## Where he and the board are, as tubes and balls.
func _shape() -> void:
	var tubes := []
	var balls := PackedVector4Array()
	var k: Skeleton3D = session.anim.skel if session.anim != null else null
	if k != null and k.is_inside_tree() and k.is_visible_in_tree():
		for t: Array in TUBES:
			var a := _at(k, t[0])
			var b := _at(k, t[1])
			if a.is_finite() and b.is_finite():
				tubes.append([a, b + (b - a).normalized() * t[3], t[2]])
		for q: Array in [["Hips", "", 0.15], [HANDS[0][0], HANDS[0][1], 0.062], [HANDS[1][0], HANDS[1][1], 0.062]]:
			var p := _at(k, q[0])
			if q[1] != "" and _at(k, q[1]).is_finite():
				p = _at(k, q[1])
			if p.is_finite():
				balls.append(Vector4(p.x, p.y, p.z, q[2]))
	var deck := []
	if session.anim != null and is_instance_valid(session.anim.board) and session.anim.board.is_visible_in_tree():
		var b: Transform3D = session.anim.board.global_transform.orthonormalized()
		var m := b.origin + b.basis.y * DECK[2]
		deck = [m - b.basis.z * DECK[0], m + b.basis.z * DECK[0], DECK[1]]
	art.shape(tubes, balls, deck)


# what of the board can lie on an edge: how far along it, how high over its wheels
const TOUCH := [[-0.36, 0.092], [-0.19, 0.045], [0.0, 0.085], [0.19, 0.045], [0.36, 0.092]]


## Where the board touches the edge it is on: whatever of it is nearest to the line he goes along.
func _touching(s) -> PackedVector3Array:
	var out := PackedVector3Array()
	if session.anim == null or not is_instance_valid(session.anim.board) or s.vel.length() < 0.1:
		return out
	var b: Transform3D = session.anim.board.global_transform.orthonormalized()
	var f: Vector3 = s.vel.normalized()
	# the edge is as high over the wheels as what slides on it: a hanger, or, with the board across, the deck
	var o: Vector3 = s.pos + s.snap_off + s.up * (SkaterSim.DECK_UNDER if absf(b.basis.z.dot(f)) < 0.6 else SkaterSim.HANGER)
	var best := INF
	var pts := []
	for t: Array in TOUCH:
		var p: Vector3 = b.origin + b.basis.z * float(t[0]) + b.basis.y * float(t[1])
		var q := o + f * (p - o).dot(f)
		var d := p.distance_to(q)
		best = minf(best, d)
		pts.append([d, q])
	for e: Array in pts:
		if e[0] < best + 0.03:
			out.append(e[1])
	return out


var _asked := 0
var _ray := PhysicsRayQueryParameters3D.new()


## Is he in the sun? Asked of the place's own solids twenty times a second, where he is and where he will be in a third of a second.
func _physics_process(_dt: float) -> void:
	_asked += 1
	if _asked % 6 != 0 or not is_instance_valid(session) or not is_instance_valid(art) or not "shade" in art or not is_inside_tree():
		return
	var s = session.sim
	var p: Vector3 = s.pos + Vector3.UP * 0.9
	var lit := 0.0
	var space := get_viewport().world_3d.direct_space_state
	for q: Vector3 in [p, p + s.vel * 0.33]:
		# what is solid, and what the sun sees (roofs and trees are not solid)
		var seen: float = art.sunlit(q) if art.has_method("sunlit") else 1.0
		_ray.from = q
		_ray.to = q + art.sun_dir() * 140.0
		lit += 0.5 * (seen if seen >= 0.0 else 1.0) if space.intersect_ray(_ray).is_empty() else 0.0
	art.shade = 1.0 - lit


var _marked := -1


## What is his lies in a layer of its own too, for the light that is for him alone.
func _mark() -> void:
	if session.anim == null or not "him" in art:
		return
	var n: int = session.anim.get_child_count()
	if n != _marked or _asked % 240 == 0:
		_marked = n
		for g: GeometryInstance3D in session.anim.find_children("*", "GeometryInstance3D", true, false):
			g.layers |= 1 << (art.HIS_LAYER - 1)
	var k: Skeleton3D = session.anim.skel
	var h := _at(k, "Hips") if k != null and k.is_inside_tree() else Vector3.INF
	art.him = h


func _process(dt: float) -> void:
	if not is_instance_valid(session) or not is_instance_valid(art):
		queue_free()
		return
	var s = session.sim
	if _pos.is_finite() and s.pos.distance_to(_pos) > 3.0 and art.has_method("anew"):
		art.anew()
	_pos = s.pos
	_shape()
	_mark()
	# seen again, it goes as fast as the film does, and where that stands nothing is stirred up
	var rp = session.get("replay")
	var again: bool = rp != null and rp.on
	if again:
		dt = rp.went
		if dt <= 0.0:
			return
	_splashes(dt)
	var on: bool = s.grounded and not (session.film.down if again else session.fall.active)
	art.rider(s.pos + s.snap_off + s.up * 0.10, s.vel if on else Vector3.ZERO)
	if not session.running:
		return
	if not _water_at(s.pos, 0.1).is_empty():
		return
	if on and s.slide_dir != 0 and s.vel.length() > 1.2:
		art.fx.scraped(s.pos - s.fwd * 0.18, s.vel, dt, clampf(s.vel.length() / 7.0, 0.2, 1.0), s.surf)
	elif s.state == 2 and s.vel.length() > 0.8:
		art.fx.grinding(s.pos, s.vel, dt, s.surf, _touching(s))


func _on_event(e: Dictionary) -> void:
	match e.get("e", ""):
		"land":
			var v: float = clampf((float(e.get("air", 0.3)) - 0.25) / 1.1, 0.0, 1.0)
			if v > 0.03:
				art.fx.landed(e.pos, session.sim.up, session.sim.vel, v, str(e.get("surf", "")), session.sim.fwd)
