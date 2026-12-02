extends RefCounted
## What the critic of round 2 asked of the camera (rounds/02/critic/verdict.md, 5 and 9.8), as numbers. Used by cam_see.gd, next to cam_judge.gd.
##   edge     on flat ground, rolling: the next edge within 8 m along his way is to be seen beside him or over him in 90 % of the pictures. "Along his way":
##            1 to 8 m ahead as he rolls now, no further to the side than 0.9 m and an eighth of that distance; of two the one that is sooner reached (ahead + 0.8 of what is to the side). "Seen": half of its nearest 2.5 m is in the
##            picture, nothing of the place before it and nothing of him.
##   approach the edge he really rides to (he is on it later): in the 8 m before he leaves the ground for it, rolling, it is to be seen past him in 90 % of the
##            pictures. "Seen": half of the three metres of it round the place where he gets on to it.
##   large    indoors (a roof within 5 m): from his hat to his hips no more than a quarter of the height of the picture.
##   between  something before him (a quarter of him, or of the picture) for more than 10 pictures, whatever he does.
##   wall     on a wall steeper than 50 degrees (wheels on it, or over it in the air): the picture turns no faster than 90 degrees a second.
##   air      a big one (a second, or 0.8 m over a lip): in its middle the ground he comes down on, a horizon and, off a lip, the lip are in the picture.
##   vert     an air of more than 0.8 s off a transition: never under 30 % of the height of the picture (what is drawn of him, hands and board too; who lies
##            across the picture, as off a wall, from his cap to his board), head and the lip under him in it, at the top a horizon too (the judges of eight
##            pairs: "keep him at least a third of the picture high"). "upright": by his height in the picture alone, however he lies.
##   aircam   the same airs, over 0.9 s, as three judges asked of the filmer (rounds/02/air_camera_judges/verdicts.md), each air whole: the lens at most 0.4 m over
##            the lip until the peak ("low"); his cap in the upper 40 % at the peak and 18 % of the height over where it was at the lip ("up"); the lip under him in
##            the picture in 95 % of it ("lip"); the picture turns no more than 20 degrees before the peak ("pan"); at the peak he is no smaller than four fifths
##            of what he was at the lip ("size"); when he meets the wall the lens is no higher than his hips ("down").
##   fall     lying or falling: not from behind his feet, not level behind something, not from straight above, not hidden.

const ASPECT := 16.0 / 9.0
const J := preload("res://tests/cam_judge.gd")
# what of him stands before things: from, to, how thick
const LIMBS := [[J.HEAD, J.HEAD, 0.16], [J.HEAD, J.CHEST, 0.12], [J.CHEST, J.HIPS, 0.19], [J.HIPS, J.LK, 0.11], [J.LK, J.LF, 0.09], [J.HIPS, J.RK, 0.11], [J.RK, J.RF, 0.09], [J.CHEST, J.LH, 0.06], [J.CHEST, J.RH, 0.06], [J.NOSE, J.TAIL, 0.05]]

var wq: WorldQuery
var edges: EdgeSet
var judge: RefCounted
var n := {}
var lists := {}
var worst: Array = []            # [what, how bad, play, picture, words]
var name := ""
var _run := {}                   # what goes on now: name -> [from, n, worst]
var _yaw := [0.0, 0.0, 0.0]
var _since := 0
var _kinds := {}
var room_of := Callable()         # in what kind of a room a point is (under a roof the lens may be higher: the judges' fifth point)
var _air := {}                   # the air that goes on, for "aircam"
var _after := {}                 # ... and the half second after it
var _fell := {}                  # the air he is in: {top, past}
var _down_now := {}              # ... and the second after it
var landings: Array = []
var swells: PackedStringArray = []
var men: PackedStringArray = []
var _man := {}
var _touched := {}
var airs: Array = []             # ... and what was found of each: {name, f, T, high, low, rise, at, lip, pan, size, size0, down}


func setup(q: WorldQuery, e: EdgeSet, j: RefCounted) -> void:
	wq = q
	edges = e
	judge = j


func play(nm: String) -> void:
	cut()
	name = nm


func cut() -> void:
	_air = {}
	_after = {}
	_fell = {}
	_down_now = {}
	_man = {}
	_touched = {}
	for k: String in _run.keys():
		_end(k)
	_since = 0


func _cnt(k: String, by := 1) -> void:
	n[k] = int(n.get(k, 0)) + by


func _put(k: String, v: float) -> void:
	if not lists.has(k):
		lists[k] = PackedFloat32Array()
	lists[k].append(v)


func q(k: String, p: float) -> float:
	if not lists.has(k):
		return 0.0
	var a: PackedFloat32Array = lists[k].duplicate()
	a.sort()
	return a[int((a.size() - 1) * p)]


func share(k: String, of: String) -> float:
	return 100.0 * n.get(k, 0) / maxf(n.get(of, 0), 1)


func _end(k: String) -> void:
	var r: Array = _run[k]
	_run.erase(k)
	if r[1] > (10 if k == "between" or k == "wall fast" else 4):
		_cnt(k + " times")
		worst.append([k, float(r[1]), name, r[0], r[2]])


func _goes_on(k: String, is_so: bool, f: int, words: String) -> void:
	if is_so:
		if not _run.has(k):
			_run[k] = [f, 0, words]
		_run[k][1] += 1
	elif _run.has(k):
		_end(k)


func _px(cam: Transform3D, fov: float, p: Vector3) -> Vector3:
	var l := cam.affine_inverse() * p
	var z := -l.z
	if z < 0.05:
		return Vector3(99, 99, z)
	var t := tan(deg_to_rad(fov) * 0.5)
	return Vector3(l.x / (z * t), l.y / (z * t), z)


## Is this place behind him, as the lens sees it? (x in halves of the height)
func _behind_him(c: Vector3, body: Array, t: float) -> bool:
	var p := Vector2(c.x, c.y)
	for b: Array in body:
		if c.z <= b[2]:
			continue
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, b[0], b[1])) < b[3]:
			return true
	return false


func _body(cam: Transform3D, fov: float, pts: PackedVector3Array) -> Array:
	var t := tan(deg_to_rad(fov) * 0.5)
	var out: Array = []
	for l: Array in LIMBS:
		var a := _px(cam, fov, pts[l[0]])
		var b := _px(cam, fov, pts[l[1]])
		if a.z < 0.1 or b.z < 0.1:
			continue
		var z := minf(a.z, b.z)
		out.append([Vector2(a.x, a.y), Vector2(b.x, b.y), z, float(l[2]) / (z * t)])
	return out


## The next edge along his way: the points of its nearest two and a half metres.
func next_edge(feet: Vector3, h: Vector3) -> PackedVector3Array:
	var side := h.cross(Vector3.UP)
	var a := feet + h * 1.0 - side * 2.0
	var b := feet + h * 8.0 + side * 2.0
	var c := feet + h * 1.0 + side * 2.0
	var d := feet + h * 8.0 - side * 2.0
	var mn := a.min(b).min(c).min(d)
	var mx := a.max(b).max(c).max(d)
	var best := 99.0
	var score := 99.0                # (of two that begin as near, the one nearer to his way)
	var poly := -1
	for id in edges.in_box(mn, mx):
		var P := edges.polys[edges.seg_poly[id]]
		if P.length < 0.8:
			continue
		var s0 := edges.seg_a[id]
		var s1 := edges.seg_b[id]
		var k := maxi(int(s0.distance_to(s1) / 0.15), 1)
		for i in k + 1:
			var p := s0.lerp(s1, float(i) / k)
			var x := (p - feet).dot(h)
			var l := absf((p - feet).dot(side))
			if x < 1.0 or x > 8.0 or x + 0.8 * l >= score:
				continue
			if l > 0.9 + x * 0.125 or p.y - feet.y > 1.3 or p.y - feet.y < -1.2:
				continue
			best = x
			score = x + 0.8 * l
			poly = edges.seg_poly[id]
	var out := PackedVector3Array()
	if poly < 0:
		return out
	var pts := edges.polys[poly].pts
	for i in pts.size() - 1:
		var k := maxi(int(pts[i].distance_to(pts[i + 1]) / 0.25), 1)
		for j in k:
			var p := pts[i].lerp(pts[i + 1], float(j) / k)
			var x := (p - feet).dot(h)
			if x >= best - 0.01 and x <= minf(best + 2.5, 8.0) and absf((p - feet).dot(side)) <= 0.9 + x * 0.125 and absf(p.y - feet.y) < 1.6:
				out.append(p)
	return out


func frame(f: int, sim: SkaterSim, cam: Transform3D, fov: float, pts: PackedVector3Array, down: bool, tube: bool, info := "", rides_to: Array = [], dt := 1.0 / 60.0) -> void:
	var S := SkaterSim.S
	var eye := cam.origin
	var fw := -cam.basis.z
	var feet := pts[J.FEET]
	var yaw := atan2(fw.x, fw.z)
	_since += 1
	_cnt("pictures")
	var vel := Vector3(sim.vel.x, 0, sim.vel.z)
	var sp := vel.length()
	var t := tan(deg_to_rad(fov) * 0.5)

	# --- edge
	if sim.state == S.RIDE and not down and sim.up.y > 0.94 and sp > 2.0 and not tube:
		_cnt("flat")
		if f % 3 == 0:
			var h := vel / sp
			var e := next_edge(feet, h)
			if not e.is_empty():
				_cnt("edge of")
				var body := _body(cam, fov, pts)
				var seen := 0
				var him := 0
				var out := 0
				var hid := 0
				var step := maxi(e.size() / 8, 1)
				var of := 0
				for i in range(0, e.size(), step):
					of += 1
					var p := e[i] + Vector3.UP * 0.03
					var c := _px(cam, fov, p)
					if c.z < 0.1 or absf(c.x) > 0.98 * ASPECT or absf(c.y) > 0.97:
						out += 1
					elif _behind_him(c, body, t):
						him += 1
					elif wq.ray(eye, p + (eye - p).normalized() * 0.12):
						hid += 1
					else:
						seen += 1
				var ok := seen * 2 >= of
				_cnt("edge seen" if ok else "edge not")
				if not ok:
					var why := "behind him" if him >= out and him >= hid else ("out of it" if out >= hid else "hidden")
					_cnt("edge " + why)
				_put("edge share", float(seen) / of)
				# where, and from which side it is filmed
				var rt := h.cross(Vector3.UP)
				var first := e[0]
				for p in e:
					if (p - feet).dot(h) < (first - feet).dot(h):
						first = p
				var lat := (first - feet).dot(rt)
				var ahead := (first - feet).dot(h)
				var lens := (eye - feet).dot(rt)
				var key := "%s m to the side, %s m ahead, lens %s" % ["0-0.25" if absf(lat) < 0.25 else ("0.25-0.6" if absf(lat) < 0.6 else "0.6-2"), "1-2.5" if ahead < 2.5 else ("2.5-4.5" if ahead < 4.5 else "4.5-8"), "in the middle" if absf(lens) < 0.2 else ("its side" if lens * lat > 0.0 else "other side")]
				var kk: Array = _kinds.get(key, [0, 0])
				_kinds[key] = [kk[0] + 1, kk[1] + int(not ok)]
				_goes_on("edge not", not ok, f, "%s: edge %.1f m ahead, %.2f m to the right, lens %.2f m to the right, %d of %d behind him, %d out, %d hidden%s" % [name, ahead, lat, lens, him, of, out, hid, info])

	# --- the edge he rides to
	if not rides_to.is_empty() and sim.state == S.RIDE and not down and sim.up.y > 0.9 and sp > 1.5 and not tube and f % 2 == 0:
		var pl := edges.polys[int(rides_to[0])].pts
		var at: Vector3 = rides_to[1]
		var body := _body(cam, fov, pts)
		var of := 0
		var seen := 0
		var him := 0
		var out := 0
		for i in pl.size() - 1:
			var k := maxi(int(pl[i].distance_to(pl[i + 1]) / 0.25), 1)
			for j in k + 1:
				var p := pl[i].lerp(pl[i + 1], float(j) / k) + Vector3.UP * 0.03
				if p.distance_to(at) > 1.5:
					continue
				of += 1
				var c := _px(cam, fov, p)
				if c.z < 0.1 or absf(c.x) > 0.98 * ASPECT or absf(c.y) > 0.97:
					out += 1
				elif _behind_him(c, body, t):
					him += 1
				elif not wq.ray(eye, p + (eye - p).normalized() * 0.12):
					seen += 1
		if of > 0:
			var far := Vector2(at.x - feet.x, at.z - feet.z).length()
			var ok := seen * 2 >= of
			_cnt("to of")
			_cnt("to seen", int(ok))
			_cnt("to behind", int(not ok and him * 2 >= of - seen))
			_cnt("to out", int(not ok and out * 2 >= of - seen))
			var b := "near" if far < 3.0 else "far"
			_cnt("to of " + b)
			_cnt("to seen " + b, int(ok))
			_goes_on("to not", not ok, f, "%.1f m before he gets on, %d of %d behind him, %d out, %d seen%s" % [far, him, of, out, seen, info])

	# --- large, indoors
	if not down:
		var crown := pts[J.HEAD] + (pts[J.HEAD] - pts[J.HIPS]).normalized() * 0.14
		var a := _px(cam, fov, crown)
		var b := _px(cam, fov, pts[J.HIPS])
		if f % 3 == 0 and a.z > 0.1 and b.z > 0.1:
			var tall := Vector2(a.x, a.y).distance_to(Vector2(b.x, b.y)) * 0.5
			if wq.ray(pts[J.HEAD] + Vector3.UP * 0.2, pts[J.HEAD] + Vector3.UP * 5.2):
				_cnt("indoors")
				_put("large in", tall)
				if tall > 0.25:
					_cnt("large")
				_goes_on("large", tall > 0.25, f, "hat to hips %.2f, lens %.2f m from his chest, %s" % [tall, eye.distance_to(pts[J.CHEST]), S.keys()[sim.state]])
			else:
				_put("large out", tall)

	# --- between
	var hd: Array = judge.hidden(eye, pts)
	var before: bool = hd[0] >= 0.17 or judge._share >= 0.25 or judge._share_mid >= 0.25
	_cnt("between", int(before and not tube))
	_goes_on("between", before and not tube, f, "%.0f %% of him behind %s, %.0f %% of the picture %s" % [100.0 * float(hd[0]), hd[1], 100.0 * judge._share, judge._share_what])

	# --- wall
	if _since > 3:
		var w := rad_to_deg(absf(wrapf(yaw - _yaw[0], -PI, PI))) / (3.0 * dt)
		var on_wall: bool = not down and not tube and (sim.state == S.RIDE and sim.up.y < 0.80 or sim.state == S.AIR and sim.vert_air or sim.state == S.GRIND and sim.stall)
		if on_wall:
			_cnt("wall")
			_put("wall turn", w)
			if w > 90.0:
				_cnt("wall fast")
		_goes_on("wall fast", on_wall and w > 90.0, f, "turns at %.0f degrees a second, %s up.y %.2f" % [w, S.keys()[sim.state], sim.up.y])
	_yaw = [_yaw[1], _yaw[2], yaw] if _since > 2 else [yaw, yaw, yaw]

	# --- air
	if sim.state == S.AIR and not down and sim.land_known:
		var all := sim.air_t + sim.land_t
		var over := feet.y - sim.takeoff_pos.y
		var big: bool = sim.vert_air and (over > 0.8 or all > 0.9) or not sim.vert_air and all > 1.0
		var mid: bool = sim.air_t > 0.3 * all and sim.air_t < 0.75 * all
		if big and mid and not tube:
			_cnt("air of")
			var c := _px(cam, fov, sim.land_pos)
			var ground := c.z > 0.1 and absf(c.x) <= ASPECT and absf(c.y) <= 1.0
			var hy := -tan(asin(clampf(fw.y, -0.99, 0.99))) / t
			var horizon := absf(hy) <= 0.96
			var l := _px(cam, fov, _lip(sim, feet))
			var lip: bool = not sim.vert_air or l.z > 0.1 and absf(l.x) <= ASPECT and absf(l.y) <= 1.0
			_cnt("air ground", int(ground))
			_cnt("air horizon", int(horizon))
			_cnt("air lip", int(lip))
			_cnt("air all", int(ground and horizon and lip))
			_goes_on("air not", not (ground and horizon and lip), f, "ground at %.2f %.2f, horizon %.2f, %.1f m over the take-off, %.1f m away, lens %.1f m over his feet%s" % [c.x / ASPECT, c.y, hy, over, eye.distance_to(pts[J.CHEST]), eye.y - feet.y, ", off a lip" if sim.vert_air else ""])
			var hh := _px(cam, fov, pts[J.HEAD])
			_put("air size", Vector2(hh.x, hh.y).distance_to(Vector2(_px(cam, fov, feet).x, _px(cam, fov, feet).y)) * 0.5)

	# --- an air off a transition
	if sim.state == S.AIR and not down and sim.land_known and sim.vert_air and not tube and sim.air_t + sim.land_t > 0.8:
		var lo := 99.0
		var hi := -99.0
		var crown := pts[J.HEAD] + (pts[J.HEAD] - pts[J.HIPS]).normalized() * 0.14
		for i in [J.HEAD, J.CHEST, J.HIPS, J.LH, J.RH, J.LK, J.RK, J.LF, J.RF, J.NOSE, J.TAIL]:
			var c := _px(cam, fov, pts[i] if i != J.HEAD else crown)
			lo = minf(lo, c.y)
			hi = maxf(hi, c.y)
		var hc := _px(cam, fov, crown)
		_cnt("vert low", int((hi - lo) * 0.5 < 0.30))
		for i in [J.NOSE, J.TAIL, J.LF, J.RF]:
			var c := _px(cam, fov, pts[i])
			hi = maxf(hi, lo + Vector2(c.x - hc.x, c.y - hc.y).length())
		var fills := (hi - lo) * 0.5
		var lc := _px(cam, fov, _lip(sim, feet))
		var both: bool = absf(hc.y) <= 1.0 and absf(hc.x) <= ASPECT and lc.z > 0.1 and absf(lc.y) <= 1.0 and absf(lc.x) <= ASPECT
		var top: bool = absf(sim.vel.y) < 1.6
		var hz := absf(-tan(asin(clampf(fw.y, -0.99, 0.99))) / t) <= 0.96
		# (the photograph of it, 0.45 to 0.66 of the air: is the board seen past him, and the hand that holds it?)
		var part := sim.air_t / maxf(sim.air_t + sim.land_t, 0.1)
		if part > 0.45 and part < 0.66:
			var trunk: Array = []
			for l: Array in [[J.HEAD, J.HEAD, 0.16], [J.HEAD, J.CHEST, 0.12], [J.CHEST, J.HIPS, 0.19]]:
				var a := _px(cam, fov, pts[l[0]])
				var b := _px(cam, fov, pts[l[1]])
				if a.z > 0.1 and b.z > 0.1:
					trunk.append([Vector2(a.x, a.y), Vector2(b.x, b.y), minf(a.z, b.z), float(l[2]) / (minf(a.z, b.z) * t)])
			var shown := 0
			for i in 5:
				var c := _px(cam, fov, pts[J.NOSE].lerp(pts[J.TAIL], i / 4.0))
				shown += int(c.z > 0.1 and absf(c.x) <= ASPECT and absf(c.y) <= 1.0 and not _behind_him(c, trunk, t))
			_cnt("photo of")
			_cnt("photo board", int(shown >= 4))
			# (broadside, or end on: how long it is in the picture beside how long it is)
			var n0 := _px(cam, fov, pts[J.NOSE])
			var n1 := _px(cam, fov, pts[J.TAIL])
			_put("photo long", Vector2(n0.x - n1.x, n0.y - n1.y).length() * 0.5)
			for h in [J.LH, J.RH]:
				var on := Geometry3D.get_closest_point_to_segment(pts[h], pts[J.NOSE], pts[J.TAIL]).distance_to(pts[h])
				if on < 0.24:
					var c := _px(cam, fov, pts[h])
					_cnt("photo hold")
					_cnt("photo hand", int(c.z > 0.1 and absf(c.x) <= ASPECT and absf(c.y) <= 1.0 and not _behind_him(c, trunk, t)))
		_cnt("vert of")
		_put("vert fills", fills)
		_cnt("vert small", int(fills < 0.30))
		_cnt("vert both", int(both))
		if top:
			_cnt("vert top")
			_cnt("vert horizon", int(hz))
		_goes_on("vert small", fills < 0.30, f, "he fills %.2f, %.1f m over the lip, %.2f m away, lens %.0f" % [fills, feet.y - sim.takeoff_pos.y, eye.distance_to(pts[J.CHEST]), fov])
		_goes_on("vert out", not both, f, "cap at %.2f %.2f, lip at %.2f %.2f, %.1f m over it, %.2f m away" % [hc.x / ASPECT, hc.y, lc.x / ASPECT, lc.y, feet.y - sim.takeoff_pos.y, eye.distance_to(pts[J.CHEST])])

	# --- an air as the judges want it filmed
	_whole_air(f, sim, cam, fov, pts, down or tube, t, dt)
	_comes_down(f, sim, cam, fov, pts, down, dt)
	_man_in(f, sim, cam, fov, pts, down, dt)

	# --- fall
	if down:
		_cnt("fall")
		var hips := pts[J.HIPS]
		var to := eye - hips
		var el := rad_to_deg(asin(clampf(to.y / maxf(to.length(), 0.1), -1.0, 1.0)))
		_put("fall up", el)
		_cnt("fall above", int(el > 50.0))
		_goes_on("fall above", el > 50.0, f, "%.0f degrees over him, %.1f m away, he at %s%s" % [el, to.length(), hips.snappedf(0.1), info])
		# (while he is still in the air the lens is where it was; on the ground it is over him)
		var lies: bool = wq.ray(hips + Vector3.UP * 0.1, hips + Vector3.DOWN * 0.7)
		_cnt("fall on the ground", int(lies))
		_cnt("fall level", int(el < 10.0 and lies))
		_cnt("fall hidden", int(float(hd[0]) >= 0.30))
		_goes_on("fall level", el < 10.0 and lies, f, "%.0f degrees over him, %.1f m away, %.0f %% hidden" % [el, to.length(), 100.0 * float(hd[0])])
		var axis := pts[J.HEAD] - (pts[J.LF] + pts[J.RF]) * 0.5
		if Vector2(axis.x, axis.z).length() > 0.9:
			var ang := rad_to_deg(Vector2(axis.x, axis.z).angle_to(Vector2(to.x, to.z)))
			_cnt("fall lies")
			_cnt("fall feet", int(absf(ang) > 145.0))
			_goes_on("fall feet", absf(ang) > 145.0, f, "%.0f degrees from his head's end, %.1f m away, %.0f over him, he at %s%s" % [absf(ang), to.length(), el, hips.snappedf(0.1), info])


func _whole_air(f: int, sim: SkaterSim, cam: Transform3D, fov: float, pts: PackedVector3Array, off: bool, t: float, dt: float) -> void:
	var flies: bool = sim.state == SkaterSim.S.AIR and sim.vert_air and not off
	# (the half second after it: how quickly it swings back to riding)
	var looks := atan2(-cam.basis.z.x, -cam.basis.z.z)
	if not _after.is_empty():
		_after.t += dt
		if off or flies or _after.t > 0.5:
			if _after.air.size2 > 0.0:
				_put("aircam size2", _after.air.size2)
			if _after.t > 0.5:
				_put("aircam tip2", _after.air.tip2)
				_put("aircam up2", _after.air.up2)
				# (it stands up on something: a metre and more over his hips in the half second after)
				_put("aircam high2", _after.air.high2)
				_cnt("aircam down again")
				_cnt("aircam stood up", int(_after.air.high2 > 1.0))
			_after = {}
		else:
			var turn := rad_to_deg(absf(wrapf(looks - _after.h, -PI, PI))) / dt
			_after.tips.append(rad_to_deg(asin(clampf(-cam.basis.z.y, -1.0, 1.0))))
			_after.ups.append(cam.origin.y - pts[J.FEET].y)
			_after.air.high2 = maxf(_after.air.high2, cam.origin.y - pts[J.HIPS].y)
			var b: int = _after.tips.size() - 1 - int(0.25 / dt)
			if b >= 0:
				_after.air.tip2 = maxf(_after.air.tip2, absf(_after.tips[-1] - _after.tips[b]))
				_after.air.up2 = maxf(_after.air.up2, absf(_after.ups[-1] - _after.ups[b]))
			_after.h = looks
			_after.air.swing = maxf(_after.air.swing, turn)
			_after.air.quick += int(turn > 150.0)
			_cnt("aircam after")
			_cnt("aircam quick", int(turn > 150.0))
			_after.air.after += turn * dt
			if _after.t > 0.40:
				_after.air.size2 = _size(cam, fov, pts)
	if not flies:
		if not _air.is_empty():
			var a := _air
			_air = {}
			if sim.state == SkaterSim.S.BAIL or off or a.n * dt < 0.9 or not a.has("peak"):
				return
			var r := {"name": name, "f": a.f, "T": a.n * dt, "high": a.high, "low": a.low, "at": a.peak.y, "rise": (a.peak.y - a.y0) * 0.5, "lip": float(a.lip) / a.n, "pan": a.pan, "size": a.peak.z, "size0": a.s0, "down": a.lens - a.hips, "fov0": a.fov0, "fov": a.fov1, "d0": a.d0, "d": a.d1, "drop": a.drop, "least": a.least, "roof": a.roof, "swing": 0.0, "quick": 0, "after": 0.0, "size2": 0.0, "tip2": 0.0, "up2": 0.0, "high2": -9.0}
			# (what three more judges asked for: the lip a base line with an eighth of the picture under it, all the way; the lip and where he comes down both in
			# it by half of the fall; the turn spread over the fall; room over his head)
			var tp: int = a.peak_n
			var of := [0, 0, 0, 0]
			var fall := 0.0
			var fastest := 0.0
			var small := 9.0
			for i in a.rows.size():
				var w: Array = a.rows[i]
				var q := float(i - tp) / maxf(a.rows.size() - tp, 1.0)
				var up := float(i) / maxf(tp, 1.0)
				if (q <= 0.6 if i >= tp else up >= 0.4):
					of[0] += 1
					of[1] += int(w[0] >= -0.80)
				if q >= 0.5:
					of[2] += 1
					of[3] += int(w[1] and w[2])
				if i >= tp and q <= 0.9:
					small = minf(small, w[4])
				if i > tp:
					var d: float = absf(wrapf(float(w[3]) - float(a.rows[i - 1][3]), -PI, PI))
					fall += rad_to_deg(d)
					fastest = maxf(fastest, rad_to_deg(d) / dt)
			r.base = 50.0 * (1.0 + float(a.rows[tp][0]))
			r.line = float(of[1]) / maxf(of[0], 1)
			r.face = float(of[3]) / maxf(of[2], 1)
			r.hand = a.hand
			r.lit = -1.0 if a.lit.is_empty() else a.lit.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / a.lit.size()
			if not a.lit.is_empty():
				_put("third lit", r.lit)
				_cnt("third lit of", a.lit.size())
				_cnt("third bright", a.lit.filter(func(x: float) -> bool: return x >= 0.9).size())
				_cnt("third dark", a.lit.filter(func(x: float) -> bool: return x < 0.1).size())
			r.fall = fall
			r.fastest = fastest
			r.small = small
			# (what the third three judges asked for, airs of 1.2 m and more: from low, as it was; at the top he lower in the picture, the lip a fifth over its lower
			# edge, none smaller for it, a hand over where it stood and no more, and from there on up and down with him to where he comes down)
			var up_of := 0
			var up_low := -9.0
			var most_up := -9.0
			var rose := -9.0
			var cap_most := -9.0
			# (in the last seven tenths of a second it may be tilted down for the foot of the wall: rounds/02/camera_judges_1; until 8 % from the edge)
			var cap_late := -9.0
			var lip_crop := 0
			var land := [0, 0]
			var roll := 0.0
			for i in a.rows.size():
				var w: Array = a.rows[i]
				if i <= 0.35 * tp:
					up_of += 1
					up_low = maxf(up_low, float(w[9]) - a.lip_y)
				most_up = maxf(most_up, float(w[9]) - a.lip_y)
				if i <= tp:
					rose = maxf(rose, (float(w[5]) - a.y0) * 0.5)
				if a.rows.size() - i > int(0.72 / dt):
					cap_most = maxf(cap_most, w[5])
				else:
					cap_late = maxf(cap_late, w[5])
				lip_crop += int(w[7] >= 2)
				# (the wall under the lip is in it from the peak on; the place itself, up to a metre down it, from two fifths of the fall on)
				if i - tp >= 0.4 * (a.rows.size() - tp):
					land[0] += 1
					land[1] += int(w[2])
				if absf(w[8]) > absf(roll):
					roll = w[8]
			r.up_low = up_low
			r.most_up = most_up
			r.rose = rose
			r.head = 50.0 - 50.0 * float(a.rows[tp][5])
			r.board = 50.0 - 50.0 * float(a.rows[tp][12])
			r.mid = 50.0 - 50.0 * float(a.rows[tp][6])
			r.over = a.rows[tp][10]
			r.whole = a.rows[tp][11]
			r.cap = 50.0 - 50.0 * cap_most
			r.cap_late = 50.0 - 50.0 * cap_late
			r.coping2 = float(lip_crop) / maxf(a.rows.size(), 1)
			r.land = float(land[1]) / maxf(land[0], 1)
			r.roll = roll
			var tq: int = mini(tp + int(0.4 * (a.rows.size() - tp)), a.rows.size() - 1)
			r.tip = float(a.rows[tp][13]) - float(a.rows[tq][13])
			r.base2 = 50.0 * (1.0 + float(a.rows[tq][0]))
			r.third = {"low first": r.up_low <= 0.4, "no climb": r.most_up <= 0.85, "rose": r.rose >= 0.15, "head": r.head >= 17.0 and r.head <= 30.0, "board": r.board <= 52.0, "lip": r.base >= 9.0 and r.base <= 27.0, "whole": r.whole >= 0.22, "room": r.cap >= 15.0 and r.cap_late >= 15.0 and r.hand <= 0.90,
				"line": r.line >= 0.9, "landing": r.land >= 0.95, "no roll": absf(r.roll) <= 5.0, "pan": r.pan <= 20.0, "down": r.down <= 0.35}
			airs.append(r)
			_after = {"t": 0.0, "h": looks, "air": r, "tips": [], "ups": []}
			_cnt("aircam airs")
			var ok := {"low": r.low <= (0.9 if r.roof else 0.4), "up": r.at >= 0.2 and r.rise >= 0.18, "lip": r.lip >= 0.95, "pan": r.pan <= 20.0, "size": r.size >= 0.8 * r.size0, "down": r.down <= 0.02, "line": r.line >= 0.9, "face": r.face >= 0.95, "room": r.at <= 0.68 and r.hand <= 0.90}
			if r.high >= 1.2:
				ok = r.third
				_cnt("aircam big")
			else:
				_cnt("aircam")
			var all := true
			for k: String in ok:
				_cnt(("third " if r.high >= 1.2 else "aircam ") + k + " ok", int(ok[k]))
				all = all and ok[k]
			_cnt("aircam all" if r.high < 1.2 else "aircam all big", int(all))
			for k: String in ["low", "rise", "pan", "size", "size0", "down", "base", "hand", "fall", "fastest", "small", "mid", "over", "cap", "roll", "whole"]:
				_put("aircam " + k, r[k])
			if r.high >= 1.2:
				for k: String in ["head", "board", "base", "base2", "tip", "whole", "most_up", "size"]:
					_put("third " + k, r[k])
			if not all:
				worst.append(["aircam", 100.0 * (r.T), name, a.f, "%.2f s, %.2f m over it: lens %.2f over the lip before the peak, cap at %.0f %% from the top, risen by %.0f %%, lip in %.0f %%, turned %.0f, size %.2f after %.2f, lens %.2f over his hips at the wall" % [r.T, r.high, r.low, 50.0 - 50.0 * r.at, 100.0 * r.rise, 100.0 * r.lip, r.pan, r.size, r.size0, r.down]])
		return
	var crown := pts[J.HEAD] + (pts[J.HEAD] - pts[J.HIPS]).normalized() * 0.14
	var c := _px(cam, fov, crown)
	var size := _size(cam, fov, pts)
	var h := atan2(-cam.basis.z.x, -cam.basis.z.z)
	if _air.is_empty():
		_air = {"f": f, "n": 0, "y0": c.y, "s0": size, "h0": h, "low": -9.0, "lip_y": sim.takeoff_pos.y, "lip": 0, "pan": 0.0, "high": -9.0, "lens": 0.0, "hips": 0.0, "rows": [], "roof": room_of.is_valid() and String(room_of.call(pts[J.HEAD])) == "hall", "hand": -9.0, "lit": [], "peak_n": 0, "least": 9.0, "fov0": fov, "d0": Vector2(cam.origin.x - crown.x, cam.origin.z - crown.z).length(), "drop": 0.0}
	_air.n += 1
	var l := _px(cam, fov, _lip(sim, pts[J.FEET]))
	_air.lip += int(l.z > 0.1 and absf(l.x) <= ASPECT and absf(l.y) <= 1.0)
	_air.high = maxf(_air.high, pts[J.FEET].y - sim.takeoff_pos.y)
	_air.lens = cam.origin.y
	_air.hips = pts[J.HIPS].y
	if not _air.has("peak"):
		_air.least = minf(_air.least, size)
		_air.low = maxf(_air.low, cam.origin.y - sim.takeoff_pos.y)
		_air.pan = maxf(_air.pan, rad_to_deg(absf(wrapf(h - _air.h0, -PI, PI))))
		if sim.vel.y <= 0.0:
			_air.peak = Vector3(c.x, c.y, size)
			_air.fov1 = fov
			_air.peak_n = _air.rows.size()
			_air.d1 = Vector2(cam.origin.x - crown.x, cam.origin.z - crown.z).length()
	var g := _px(cam, fov, sim.land_pos)
	_air.rows.append([l.y, l.z > 0.1 and absf(l.x) <= ASPECT and absf(l.y) <= 1.0, g.z > 0.1 and absf(g.x) <= ASPECT and absf(g.y) <= 1.0 and sim.land_known, h, size, c.y, _mid_y(cam, fov, pts, crown), _coping(sim, cam, fov, pts[J.FEET]), rad_to_deg(asin(clampf(cam.basis.x.y, -1.0, 1.0))), cam.origin.y, cam.origin.y - (crown.y + minf(pts[J.LF].y, pts[J.RF].y)) * 0.5, _whole(cam, fov, pts, crown), _px(cam, fov, (pts[J.NOSE] + pts[J.TAIL]) * 0.5).y, rad_to_deg(asin(clampf(-cam.basis.z.y, -1.0, 1.0)))])
	if _air.roof and absf(sim.vel.y) < 3.0:
		# (in the hall: what is behind his head and his chest up there)
		for p: Vector3 in [crown, pts[J.CHEST]]:
			_air.lit.append(FilmerCam._lit(cam.origin, p))
	if absf(sim.vel.y) < 3.0:
		_air.hand = maxf(_air.hand, maxf(_px(cam, fov, pts[J.LH]).y, _px(cam, fov, pts[J.RH]).y))
	for i in [J.NOSE, J.TAIL, J.LF, J.RF]:
		_air.drop = minf(_air.drop, _px(cam, fov, pts[i]).y)


## All of him and his board, the longest way across, as much of the height of the picture (a tucked man with his arms out is no smaller for the tuck).
func _whole(cam: Transform3D, fov: float, pts: PackedVector3Array, crown: Vector3) -> float:
	var all: Array[Vector2] = []
	for p: Vector3 in [crown, pts[J.LH], pts[J.RH], pts[J.LK], pts[J.RK], pts[J.LF], pts[J.RF], pts[J.NOSE], pts[J.TAIL]]:
		var c := _px(cam, fov, p)
		all.append(Vector2(c.x, c.y))
	var most := 0.0
	for i in all.size():
		for j in i:
			most = maxf(most, all[i].distance_to(all[j]) * 0.5)
	return most


## The middle between his cap and his board, up and down the picture.
func _mid_y(cam: Transform3D, fov: float, pts: PackedVector3Array, crown: Vector3) -> float:
	return _px(cam, fov, (crown + (pts[J.NOSE] + pts[J.TAIL]) * 0.5) * 0.5).y


## Is the coping he left in it: some of it within four metres of him to either side (1), inside what the pairs show (2)?
func _coping(sim: SkaterSim, cam: Transform3D, fov: float, p: Vector3) -> int:
	var k := Vector3(sim.takeoff_up.x, 0, sim.takeoff_up.z)
	var along := k.normalized().cross(Vector3.UP) if k.length() > 0.2 else Vector3.ZERO
	var l := _lip(sim, p)
	var best := 0
	for i in range(-4, 5):
		var c := _px(cam, fov, l + along * float(i))
		if c.z > 0.1 and absf(c.x) <= ASPECT and absf(c.y) <= 1.0:
			best = maxi(best, 1)
			if absf(c.x) <= ASPECT * 0.6 and c.y >= -0.6 and c.y <= 0.66:
				best = 2
	return best


## From his cap to his board, as much of the height of the picture.
func _size(cam: Transform3D, fov: float, pts: PackedVector3Array) -> float:
	var c := _px(cam, fov, pts[J.HEAD] + (pts[J.HEAD] - pts[J.HIPS]).normalized() * 0.14)
	var size := 0.0
	for i in [J.NOSE, J.TAIL, J.LF, J.RF]:
		var b := _px(cam, fov, pts[i])
		size = maxf(size, Vector2(c.x - b.x, c.y - b.y).length() * 0.5)
	return size


## Is the whole man, from his cap to his board, in the picture in an air of half a second and more (rounds/03/critic: "at the top he leaves the picture, only legs": the pairs are cut
## to the rectangle of the other game that is free of score and clock, tools/critic/pairs.py), in the whole of it, in its inner 85 %, in what the pairs leave of it; and over what edge
## he is not; all of the air, and the half second round its height.
const PAIRS := [482.0 / 2560.0, 234.0 / 1440.0, 2078.0 / 2560.0, 1132.0 / 1440.0]      # THPS 3+4: left, top, right, bottom, of the width and of the height


func _man_in(f: int, sim: SkaterSim, cam: Transform3D, fov: float, pts: PackedVector3Array, down: bool, dt: float) -> void:
	# (from 0.15 s before the touch to 0.3 s after it: is the board over the lower edge of what the pairs leave, 1.5 to 1.6 s on the judges' sheets of rounds/04/camera_judges?)
	if not _touched.is_empty():
		_touched.t += dt
		if down or _touched.t > 0.3 or sim.state == SkaterSim.S.AIR and sim.air_t > 0.15:
			if _touched.t > 0.25 and not down:
				var least := 9.0
				for y: float in _touched.lows:
					_cnt("touch of")
					_cnt("touch under", int(y <= 1.0 - 2.0 * PAIRS[3]))
					_cnt("touch near", int(y <= 1.0 - 2.0 * PAIRS[3] + 0.05))
					least = minf(least, y)
				for y: float in _touched.his:
					_cnt("touch over", int(y >= 1.0 - 2.0 * PAIRS[1]))
				_put("touch low", least)
				_cnt("touches")
				_cnt("touches under", int(least <= 1.0 - 2.0 * PAIRS[3]))
			_touched = {}
		elif sim.state != SkaterSim.S.AIR:
			var least := 9.0
			for i in [J.LF, J.RF, J.NOSE, J.TAIL]:
				least = minf(least, _px(cam, fov, pts[i]).y)
			(_touched.lows as Array).append(least)
			(_touched.his as Array).append(_px(cam, fov, pts[J.HEAD] + (pts[J.HEAD] - pts[J.HIPS]).normalized() * 0.14).y)
	if sim.state == SkaterSim.S.AIR and not down:
		if _man.is_empty():
			_man = {"f": f, "rows": [], "vert": false}
		_man.vert = _man.vert or sim.vert_air
		var asp := 16.0 / 9.0
		var lo := Vector2(99, 99)
		var hi := Vector2(-99, -99)
		for p: Vector3 in [pts[J.HEAD] + (pts[J.HEAD] - pts[J.HIPS]).normalized() * 0.14, pts[J.LF], pts[J.RF], pts[J.NOSE], pts[J.TAIL]]:
			var s := _px(cam, fov, p)
			lo = lo.min(Vector2(s.x / asp, s.y))
			hi = hi.max(Vector2(s.x / asp, s.y))
		var crop_t := 1.0 - 2.0 * PAIRS[1]
		var crop_b := 1.0 - 2.0 * PAIRS[3]
		var side := lo.x < 2.0 * PAIRS[0] - 1.0 or hi.x > 2.0 * PAIRS[2] - 1.0
		(_man.rows as Array).append([lo.x > -1.0 and hi.x < 1.0 and lo.y > -1.0 and hi.y < 1.0, maxf(maxf(-lo.x, hi.x), maxf(-lo.y, hi.y)) < 0.85, not side and lo.y > crop_b and hi.y < crop_t,
			hi.y >= crop_t, lo.y <= crop_b, side, absf(sim.vel.y) < 2.45, hi.y, lo.y, hi.y - lo.y, sim.vel.y, _px(cam, fov, sim.land_pos).y if sim.land_known else 9.0, sim.land_t, _scale(cam, fov, pts)])
	elif not _man.is_empty():
		if _man.vert and not down and (_man.rows as Array).size() * dt >= 0.5:
			_touched = {"t": 0.0, "lows": [], "his": []}
			for w: Array in (_man.rows as Array).slice(-9):
				(_touched.lows as Array).append(float(w[8]))
				(_touched.his as Array).append(float(w[7]))
		var rows: Array = _man.rows
		var m := _man
		_man = {}
		if down or rows.size() * dt < 0.5:
			return
		for kind: String in ["man", "man vert" if m.vert else "man flat"]:
			_cnt(kind + " airs")
			var worst := 0
			for w: Array in rows:
				_cnt(kind + " of")
				for i in 6:
					_cnt(kind + [" whole", " 85", " crop", " over", " under", " beside"][i], int(w[i]))
				if w[6]:
					_cnt(kind + " top of")
					for i in 6:
						_cnt(kind + " top" + [" whole", " 85", " crop", " over", " under", " beside"][i], int(w[i]))
				worst = worst + 1 if not w[2] else 0
				m.most = maxi(int(m.get("most", 0)), worst)
			_cnt(kind + " lost", int(int(m.most) * dt > 0.15))
			# (how large he is in the middle of it, eleven pictures, as tools/measure/ours_all.py takes it: cap to board, of the height of the picture; the games 0.34 and 0.33)
			var mid := 0.0
			var c: int = rows.size() / 2
			for i in range(maxi(c - 5, 0), mini(c + 6, rows.size())):
				mid += 0.5 * float(rows[i][9]) / float(mini(c + 6, rows.size()) - maxi(c - 5, 0))
			_put(kind + " mid", mid)
			_cnt(kind + " mid sum", int(1000.0 * mid))
		var row := ""
		for i in range(0, rows.size(), 6):
			var w: Array = rows[i]
			row += " %s%.2f/%.2f%s(%.2f at %.2f s, %.3f)" % ["^" if absf(float(w[10])) < 0.5 else "", w[7], w[8], "" if w[2] else ("O" if w[3] else ("U" if w[4] else "S")), w[11], w[12], w[13]]
		men.append("%s %d %.2f s %s: %s" % [name, m.f, rows.size() * dt, "wall" if m.vert else "flat", row])


## A landing of 0.8 m and more (rounds/02/pairs_5: "it loses him at landings", "the landing is not in the picture", "it swings 90 to 180 degrees after each ramp"):
## is he inside the middle 60 % of the width from 0.4 s before it till a second after, is where he comes down in the picture in the last half second with his head,
## and when does the picture begin to turn, how far, how quickly.
func _comes_down(f: int, sim: SkaterSim, cam: Transform3D, fov: float, pts: PackedVector3Array, down: bool, dt: float) -> void:
	var asp := 16.0 / 9.0
	var mid := _px(cam, fov, (pts[J.CHEST] + pts[J.HIPS]) * 0.5)
	var crown := _px(cam, fov, pts[J.HEAD] + (pts[J.HEAD] - pts[J.HIPS]).normalized() * 0.14)
	var foot := _px(cam, fov, pts[J.FEET])
	var looks := atan2(-cam.basis.z.x, -cam.basis.z.z)
	var v := Vector3(sim.vel.x, 0, sim.vel.z)
	# (his middle, his cap or his board: the pairs are cut there)
	var out60 := mid.z < 0.1 or maxf(absf(mid.x), maxf(absf(crown.x), absf(foot.x))) > 0.6 * asp
	var out := mid.z < 0.1 or maxf(absf(mid.x), maxf(absf(crown.x), absf(foot.x))) > asp or crown.y > 1.0 or foot.y < -1.0 or crown.z < 0.1 or foot.z < 0.1
	if sim.state == SkaterSim.S.RIDE and not down:
		_cnt("ride pics")
		_cnt("ride out60", int(out60))
		_goes_on("ride out60", out60, f, "%.2f of the half width off, %.1f m/s, up %.2f" % [absf(mid.x) / asp, v.length(), sim.up.y])
	if not _down_now.is_empty():
		_down_now.t += dt
		var turn := rad_to_deg(wrapf(looks - float(_down_now.h), -PI, PI)) / dt
		_down_now.h = looks
		_down_now.all += absf(turn) * dt
		_down_now.net += turn * dt
		_down_now.most = maxf(_down_now.most, absf(turn))
		if _down_now.begins < 0.0 and absf(turn) > 40.0:
			_down_now.begins = _down_now.t
		if v.length() > 1.0 and absf(wrapf(looks - atan2(v.x, v.z), -PI, PI)) < 0.61:
			if _down_now.behind < 0.0:
				_down_now.behind = _down_now.t
		elif v.length() > 1.0:
			_down_now.behind = -1.0
		if _down_now.has("grew"):
			if _down_now.t <= 0.4:
				_down_now.least = minf(float(_down_now.least), _scale(cam, fov, pts))
				_down_now.over = maxf(float(_down_now.get("over", 0.0)), _scale(cam, fov, pts))
			elif _down_now.least < 9.0:
				_put("land grew", 100.0 * float(_down_now.grew))
				_put("land back", 100.0 * (1.0 - float(_down_now.least) / maxf(float(_down_now.touch), 0.001)))
				_cnt("land pumps", int(float(_down_now.grew) > 0.08 or float(_down_now.least) < 0.92 * float(_down_now.touch)))
				_down_now.least = 99.0
		if _down_now.has("sizes"):
			if _down_now.t <= 0.8:
				(_down_now.sizes as Array).append(_scale(cam, fov, pts))
			else:
				_swells(_down_now.sizes, int(_down_now.touched), _down_now, dt)
				_down_now.erase("sizes")
		if _down_now.t <= 1.0:
			_down_now.n += 1
			_down_now.out60 += int(out60)
			_down_now.out += int(out)
			_down_now.side += minf(absf(mid.x) / asp, 1.5)
		if down or sim.state == SkaterSim.S.AIR and sim.air_t > 0.15 or _down_now.t > 1.6:
			if _down_now.t > 0.5:
				_put("land out60", 100.0 * _down_now.out60 / maxf(_down_now.n, 1.0))
				_cnt("land of", _down_now.n)
				_cnt("land out60", _down_now.out60)
				_cnt("land out", _down_now.out)
				_cnt("landings")
				_cnt("landings lost", int(_down_now.out60 > 8))
				_cnt("land fall of", _down_now.fall_n)
				_cnt("land fall in", _down_now.fall_in)
				_cnt("land fall head", _down_now.fall_head)
				_cnt("land fall crop", _down_now.fall_crop)
				if _down_now.t > 1.1:
					_put("land turned", _down_now.all)
					_put("land most", _down_now.most)
					_put("land begins", _down_now.begins if _down_now.begins >= 0.0 else 1.6)
					_put("land behind", _down_now.behind if _down_now.behind >= 0.0 else 1.6)
				_put("land side", _down_now.side / maxf(_down_now.n, 1.0))
				landings.append([name, _down_now.f, _down_now.drop, _down_now.n, _down_now.out60, _down_now.out, _down_now.begins, _down_now.behind, _down_now.all, _down_now.most, _down_now.fall_n, _down_now.fall_in, _down_now.fall_head])
			_down_now = {}
	if sim.state == SkaterSim.S.AIR and not down:
		if _fell.is_empty():
			_fell = {"top": -INF, "past": [], "zoom": 0.0, "lz": log(tan(deg_to_rad(fov) * 0.5)), "zs": [], "sizes": []}
		var lz := log(tan(deg_to_rad(fov) * 0.5))
		if sim.vel.y < 0.0:
			# (how quickly it widens or narrows, over a tenth of a second)
			(_fell.zs as Array).append(lz)
			(_fell.sizes as Array).append(_scale(cam, fov, pts))
			if (_fell.zs as Array).size() > 6:
				_fell.zoom = maxf(_fell.zoom, absf(lz - float(_fell.zs[-7])) / (6.0 * dt))
		_fell.top = maxf(_fell.top, sim.pos.y)
		var l := _px(cam, fov, sim.land_pos)
		var there: bool = sim.land_known and l.z > 0.1 and absf(l.x) < 0.95 * asp and l.y > -0.97 and l.y < 0.97
		(_fell.past as Array).append([out60, out, there and crown.y < 0.97 and crown.z > 0.1, crown.y < 0.66 and crown.z > 0.1, there and absf(l.x) < 0.6 * asp and l.y > -0.60 and crown.y < 0.66 and absf(mid.x) < 0.6 * asp, there and l.y <= -0.60, there and absf(l.x) >= 0.6 * asp, _scale(cam, fov, pts), cam, fov, crown.y if crown.z > 0.1 else 9.0, absf(crown.y - foot.y) * 0.5, sim.vert_air])
		if (_fell.past as Array).size() > 30:
			(_fell.past as Array).pop_front()
	elif not _fell.is_empty():
		var drop: float = _fell.top - sim.pos.y
		if drop >= 0.8 and sim.state == SkaterSim.S.RIDE and not down:
			_put("land zoom", _fell.zoom)
			_down_now = {"t": 0.0, "h": looks, "f": f, "drop": drop, "n": 0, "out60": 0, "out": 0, "all": 0.0, "net": 0.0, "most": 0.0, "begins": -1.0, "behind": -1.0, "fall_n": 0, "fall_in": 0, "fall_head": 0, "fall_crop": 0, "side": 0.0}
			var past: Array = _fell.past
			for i in past.size():
				if i >= past.size() - int(0.4 / dt):
					_down_now.n += 1
					_down_now.out60 += int(past[i][0])
					_down_now.out += int(past[i][1])
				_down_now.fall_n += 1
				_down_now.fall_in += int(past[i][2])
				_down_now.fall_head += int(past[i][3])
				_down_now.fall_crop += int(past[i][4])
				_cnt("land fall deep", int(past[i][5]))
				_cnt("land fall close", int(float(past[i][10]) > 0.84))
				_cnt("land fall wide", int(past[i][6]))
		if not _down_now.is_empty() and drop >= 0.8 and bool((_fell.past as Array)[-1][12]) and (_fell.past as Array).size() >= 30:
			# (an air off a wall: how large he is drawn in the last of it, and where the foot of the wall is half a second out)
			var pa: Array = _fell.past
			var k: int = pa.size() - int(0.4 / dt)
			var most := 0.0
			for i in range(k, pa.size()):
				most = maxf(most, float(pa[i][7]))
			_down_now.grew = most / maxf(float(pa[k][7]), 0.001) - 1.0
			_down_now.touch = float(pa[-1][7])
			_down_now.least = 9.0
			_down_now.sizes = _fell.sizes
			_down_now.touched = (_fell.sizes as Array).size() - 1
			var ft := _foot_of(sim)
			var p := _px(pa[0][8], pa[0][9], ft)
			_cnt("land airs")
			_cnt("land foot low half", int(p.z > 0.1 and absf(p.x) < asp and p.y > -0.98 and p.y < 0.0))
			_put("land foot y", p.y if p.z > 0.1 else -9.0)
			# (and in the rest of that half second: pictures in which it is in, and 0.35, 0.25 and 0.15 s out)
			for i in pa.size():
				var pi := _px(pa[i][8], pa[i][9], ft)
				_cnt("foot pics")
				_cnt("foot in", int(pi.z > 0.1 and absf(pi.x) < asp and pi.y > -0.98))
			for w: Array in [[0.35, "foot 35"], [0.25, "foot 25"], [0.15, "foot 15"]]:
				var at: int = maxi(pa.size() - int(float(w[0]) / dt), 0)
				var pw := _px(pa[at][8], pa[at][9], ft)
				_cnt(w[1], int(pw.z > 0.1 and absf(pw.x) < asp and pw.y > -0.98))
				_put(w[1] + " y", pw.y if pw.z > 0.1 else -9.0)
			_put("land size half", float(pa[0][11]))
			var tip := 0.0
			for i in range(1, pa.size()):
				tip = maxf(tip, rad_to_deg(absf(asin(clampf(-(pa[i][8] as Transform3D).basis.z.y, -1, 1)) - asin(clampf(-(pa[i - 1][8] as Transform3D).basis.z.y, -1, 1)))) / dt)
			_put("land tips", tip)
		_fell = {}


## How a metre of him is drawn from the peak of an air off a wall to 0.8 s after the touch (rounds/02/camera_judges_2: "he surges: small in 12, large in 14, smaller again by 16 to 17"):
## how much larger it gets in any 0.3 s before the touch, how much smaller in any 0.5 s after it (both no more than 25 %), and how large it is at the peak, half a second and a quarter
## before the touch, and there.
func _swells(of: Array, touch: int, now: Dictionary, dt: float) -> void:
	if touch < 12:
		return
	var grows := 0.0
	for i in range(1, touch + 1):
		for k in range(1, mini(int(roundf(0.3 / dt)), i) + 1):
			grows = maxf(grows, float(of[i]) / float(of[i - k]) - 1.0)
	var back := 0.0
	for i in range(touch, of.size()):
		for k in range(1, mini(int(roundf(0.5 / dt)), of.size() - 1 - i) + 1):
			back = maxf(back, 1.0 - float(of[i + k]) / float(of[i]))
	_cnt("swell of")
	_cnt("swell grows", int(grows > 0.25))
	_cnt("swell back", int(back > 0.25))
	_put("swell grows", 100.0 * grows)
	_put("swell back", 100.0 * back)
	_put("swell peak", float(of[0]))
	_put("swell half", float(of[maxi(touch - int(0.5 / dt), 0)]))
	_put("swell quarter", float(of[maxi(touch - int(0.25 / dt), 0)]))
	_put("swell near", float(of[maxi(touch - int(0.15 / dt), 0)]))
	_put("swell touch", float(of[touch]))
	_put("swell after", float(of[mini(touch + int(0.5 / dt), of.size() - 1)]))
	var row := ""
	var i := touch % 6
	while i < of.size():
		row += "%s%.3f" % [" | " if i == touch else " ", float(of[i])]
		i += 6
	swells.append("%s %d from %.1f m, %.2f s: grows %.0f, back %.0f:%s" % [name, now.f, now.drop, touch * dt, 100.0 * grows, 100.0 * back, row])


## A metre at his chest, of the height of the picture.
func _scale(cam: Transform3D, fov: float, pts: PackedVector3Array) -> float:
	return 1.0 / (2.0 * maxf(cam.origin.distance_to(pts[J.CHEST]), 0.3) * tan(deg_to_rad(fov) * 0.5))


## The foot of what he has come down on: along the slope, downhill, until it is level.
func _foot_of(sim: SkaterSim) -> Vector3:
	var at := sim.pos
	var out := Vector3(sim.up.x, 0, sim.up.z)
	if out.length() < 0.05:
		return at
	out = out.normalized()
	for i in 14:
		var p := sim.pos + out * 0.35 * i
		if wq.ray(p + Vector3.UP * 1.5, p + Vector3.DOWN * 6.0):
			at = wq.hit_pos
			if wq.hit_n.y > 0.985:
				return at
	return at


## The lip under him.
func _lip(sim: SkaterSim, p: Vector3) -> Vector3:
	var k := Vector3(sim.takeoff_up.x, 0, sim.takeoff_up.z)
	if k.length() < 0.2:
		return sim.takeoff_pos
	var along := k.normalized().cross(Vector3.UP)
	return sim.takeoff_pos + along * (p - sim.takeoff_pos).dot(along)


func table() -> Dictionary:
	for k: String in _run.keys():
		_end(k)
	return {
		"APPROACH seen %": "%.1f" % share("to seen", "to of"), "  pictures": str(n.get("to of", 0)), "  behind him % ": "%.1f" % share("to behind", "to of"), "  out of it % ": "%.1f" % share("to out", "to of"), "  3 to 8 m %": "%.1f" % share("to seen far", "to of far"), "  under 3 m %": "%.1f" % share("to seen near", "to of near"),
		"EDGE seen %": "%.1f" % share("edge seen", "edge of"), "  of pictures": str(n.get("edge of", 0)), "  behind him %": "%.1f" % share("edge behind him", "edge of"), "  out of it %": "%.1f" % share("edge out of it", "edge of"), "  hidden %": "%.1f" % share("edge hidden", "edge of"),
		"INDOORS large %": "%.2f" % share("large", "indoors"), "  hat-hips p99": "%.3f" % q("large in", 0.99), "  of pictures ": str(n.get("indoors", 0) * 3),
		"BETWEEN > 10": str(n.get("between times", 0)), "  % of pictures": "%.2f" % share("between", "pictures"),
		"WALL > 90 deg/s %": "%.1f" % share("wall fast", "wall"), "  turn p95": "%.0f" % q("wall turn", 0.95), "  > 10 pictures": str(n.get("wall fast times", 0)), "  wall pictures": str(n.get("wall", 0)),
		"AIR all in %": "%.1f" % share("air all", "air of"), "  ground %": "%.1f" % share("air ground", "air of"), "  horizon %": "%.1f" % share("air horizon", "air of"), "  lip %": "%.1f" % share("air lip", "air of"), "  size p50": "%.2f" % q("air size", 0.5),
		"VERT under 30 %": "%.1f" % share("vert small", "vert of"), "  upright under 30 %": "%.1f" % share("vert low", "vert of"), "  fills p10": "%.2f" % q("vert fills", 0.1), "  fills p50": "%.2f" % q("vert fills", 0.5), "  head and lip %": "%.1f" % share("vert both", "vert of"), "  horizon at top %": "%.1f" % share("vert horizon", "vert top"), "  vert pictures": str(n.get("vert of", 0)),
		"AIRCAM all six %": "%.0f" % share("aircam all", "aircam"), "  airs": str(n.get("aircam", 0)), "  lens low %": "%.0f" % share("aircam low ok", "aircam"), "  he rises %": "%.0f" % share("aircam up ok", "aircam"), "  lip in %": "%.0f" % share("aircam lip ok", "aircam"),
		"  no pan %": "%.0f" % share("aircam pan ok", "aircam"), "  as large %": "%.0f" % share("aircam size ok", "aircam"), "  low at the wall %": "%.0f" % share("aircam down ok", "aircam"), "  lens over lip p50": "%.2f" % q("aircam low", 0.5), "  risen p50": "%.2f" % q("aircam rise", 0.5), "  turned p50": "%.0f" % q("aircam pan", 0.5),
		"  size at peak p50": "%.2f" % q("aircam size", 0.5), "  size at lip p50": "%.2f" % q("aircam size0", 0.5), "  lens over hips p50": "%.2f" % q("aircam down", 0.5), "  lip a base line %": "%.0f" % share("aircam line ok", "aircam"), "  landing seen by half %": "%.0f" % share("aircam face ok", "aircam"), "  room over him %": "%.0f" % share("aircam room ok", "aircam"), "  under the lip at peak p50": "%.0f" % q("aircam base", 0.5), "  least in the fall p50": "%.2f" % q("aircam small", 0.5), "  size after it p50": "%.2f" % q("aircam size2", 0.5), "  hand p90": "%.2f" % q("aircam hand", 0.9),
		"  turned in the fall p50": "%.0f" % q("aircam fall", 0.5), "  fastest in it p90": "%.0f" % q("aircam fastest", 0.9), "THIRD all %": "%.0f" % share("aircam all big", "aircam big"), "  airs of 1.2 m": str(n.get("aircam big", 0)), "  low first %": "%.0f" % share("third low first ok", "aircam big"), "  no climb %": "%.0f" % share("third no climb ok", "aircam big"), "  rose %": "%.0f" % share("third rose ok", "aircam big"), "  head %": "%.0f" % share("third head ok", "aircam big"), "  board %": "%.0f" % share("third board ok", "aircam big"), "  lip there %": "%.0f" % share("third lip ok", "aircam big"), "  whole %": "%.0f" % share("third whole ok", "aircam big"),
		"  landing %": "%.0f" % share("third landing ok", "aircam big"), "  no roll %": "%.0f" % share("third no roll ok", "aircam big"), "  line %": "%.0f" % share("third line ok", "aircam big"), "  room %": "%.0f" % share("third room ok", "aircam big"), "  still before %": "%.0f" % share("third pan ok", "aircam big"), "  hips %": "%.0f" % share("third down ok", "aircam big"), "  head p50": "%.0f" % q("third head", 0.5), "  board p50": "%.0f" % q("third board", 0.5), "  under lip p50": "%.0f" % q("third base", 0.5), "  under lip later p50": "%.0f" % q("third base2", 0.5), "  tips p50": "%.1f" % q("third tip", 0.5), "  whole p50": "%.2f" % q("third whole", 0.5), "  whole p10": "%.2f" % q("third whole", 0.1), "  lens up p90": "%.2f" % q("third most_up", 0.9), "  roll p90": "%.1f" % q("aircam roll", 0.9),
		"  hall: window behind %": "%.0f" % share("third bright", "third lit of"), "  hall: dark behind %": "%.0f" % share("third dark", "third lit of"), "  tip after p50": "%.1f" % q("aircam tip2", 0.5), "  tip after p90": "%.1f" % q("aircam tip2", 0.9), "  up over him after %": "%.0f" % share("aircam stood up", "aircam down again"), "  over hips after p90": "%.2f" % q("aircam high2", 0.9), "  up after p50": "%.2f" % q("aircam up2", 0.5), "  up after p90": "%.2f" % q("aircam up2", 0.9),
		"  after it > 150 deg/s": "%.1f" % share("aircam quick", "aircam after"),
		"RIDE outside the middle 60 %": "%.2f" % share("ride out60", "ride pics"), "LAND outside the middle 60 %": "%.1f" % share("land out60", "land of"), "  landings": str(n.get("landings", 0)), "  over 8 pictures outside %": "%.0f" % share("landings lost", "landings"), "  off the middle p50 (halves)": "%.2f" % q("land side", 0.5), "  off the middle p90 ": "%.2f" % q("land side", 0.9), "  some of him cut off %": "%.1f" % share("land out", "land of"),
		"  in the fall: landing and head in %": "%.0f" % share("land fall in", "land fall of"), "  in the fall: cap under the crop %": "%.0f" % share("land fall head", "land fall of"), "  in the fall: both in the crop %": "%.0f" % share("land fall crop", "land fall of"), "  airs off a wall": str(n.get("land airs", 0)), "  foot of it in the lower half, 0.5 s out %": "%.0f" % share("land foot low half", "land airs"), "  foot of it, y p50": "%.2f" % q("land foot y", 0.5), "  foot of it in, of the last 0.5 s %": "%.0f" % share("foot in", "foot pics"), "  foot of it in 0.35 s out %": "%.0f" % share("foot 35", "land airs"), "  foot of it in 0.25 s out %": "%.0f" % share("foot 25", "land airs"), "  foot of it in 0.15 s out %": "%.0f" % share("foot 15", "land airs"), "  foot of it, y 0.25 s out p50": "%.2f" % q("foot 25 y", 0.5), "  how large he is 0.5 s out p50": "%.3f" % q("land size half", 0.5), "  cap nearer the top than 8 % in the fall %": "%.1f" % share("land fall close", "land fall of"), "  larger in any 0.3 s of the fall p50 %": "%.0f" % q("swell grows", 0.5), "  larger in any 0.3 s of the fall p90 %": "%.0f" % q("swell grows", 0.9), "  ... by more than 25, % of the airs": "%.0f" % share("swell grows", "swell of"), "  smaller in any 0.5 s after p50 %": "%.0f" % q("swell back", 0.5), "  smaller in any 0.5 s after p90 %": "%.0f" % q("swell back", 0.9), "  ... by more than 25, % of the airs ": "%.0f" % share("swell back", "swell of"), "  a metre at the peak p50": "%.3f" % q("swell peak", 0.5), "  ... 0.5 s out p50": "%.3f" % q("swell half", 0.5), "  ... 0.25 s out p50": "%.3f" % q("swell quarter", 0.5), "  ... 0.15 s out p50": "%.3f" % q("swell near", 0.5), "  ... at the touch p50": "%.3f" % q("swell touch", 0.5), "  ... 0.5 s after p50": "%.3f" % q("swell after", 0.5), "  grows in the last 0.4 s, p50 %": "%.0f" % q("land grew", 0.5), "  grows in the last 0.4 s, p90 %": "%.0f" % q("land grew", 0.9), "  drops back in 0.4 s, p50 %": "%.0f" % q("land back", 0.5), "  drops back in 0.4 s, p90 %": "%.0f" % q("land back", 0.9), "  pumps more than 8 %, %": "%.0f" % share("land pumps", "land airs"), "  tips at the most p90 deg/s": "%.0f" % q("land tips", 0.9), "  it zooms, most in an air p50": "%.2f" % q("land zoom", 0.5), "  it zooms, most in an air p90": "%.2f" % q("land zoom", 0.9), "  ... the landing under it %": "%.0f" % share("land fall deep", "land fall of"), "  ... beside it %": "%.0f" % share("land fall wide", "land fall of"), "  begins to turn p50": "%.2f" % q("land begins", 0.5), "  turned p50 ": "%.0f" % q("land turned", 0.5), "  turned p90 ": "%.0f" % q("land turned", 0.9), "  quickest p50": "%.0f" % q("land most", 0.5), "  quickest p90": "%.0f" % q("land most", 0.9), "  behind him after p50": "%.2f" % q("land behind", 0.5), "  behind him after p90": "%.2f" % q("land behind", 0.9),
		"MAN airs of 0.5 s": str(n.get("man airs", 0)), "  off a wall": str(n.get("man vert airs", 0)),
		"  all of it: in the picture %": "%.1f" % share("man whole", "man of"), "  ... inner 85 %": "%.1f" % share("man 85", "man of"), "  ... the pairs' crop %": "%.1f" % share("man crop", "man of"), "  ... over its top %": "%.1f" % share("man over", "man of"), "  ... under it %": "%.1f" % share("man under", "man of"), "  ... beside it, crop %": "%.1f" % share("man beside", "man of"), "  airs out of it over 0.15 s %": "%.0f" % share("man lost", "man airs"),
		"  walls: in the picture %": "%.1f" % share("man vert whole", "man vert of"), "  walls: inner 85 %": "%.1f" % share("man vert 85", "man vert of"), "  walls: the pairs' crop %": "%.1f" % share("man vert crop", "man vert of"), "  walls: over its top %": "%.1f" % share("man vert over", "man vert of"), "  walls: under it %": "%.1f" % share("man vert under", "man vert of"), "  walls: beside it %": "%.1f" % share("man vert beside", "man vert of"), "  walls: out of it over 0.15 s %": "%.0f" % share("man vert lost", "man vert airs"),
		"  walls, the height: in the picture %": "%.1f" % share("man vert top whole", "man vert top of"), "  walls, the height: inner 85 %": "%.1f" % share("man vert top 85", "man vert top of"), "  walls, the height: the pairs' crop %": "%.1f" % share("man vert top crop", "man vert top of"), "  walls, the height: over its top %": "%.1f" % share("man vert top over", "man vert top of"),
		"  walls, at the touch: board under the pairs' crop %": "%.1f" % share("touch under", "touch of"), "  walls, at the touch: within 2.5 % of it %": "%.1f" % share("touch near", "touch of"), "  walls, at the touch: airs with the board under it %": "%.0f" % share("touches under", "touches"), "  walls, at the touch: lowest, p50 (halves)": "%.2f" % q("touch low", 0.5), "  walls, at the touch: lowest, p10 (halves)": "%.2f" % q("touch low", 0.1), "  walls, at the touch: cap over it %": "%.1f" % share("touch over", "touch of"),
		"  walls, how large in the middle: mean": "%.3f" % (share("man vert mid sum", "man vert airs") / 100000.0), "  walls, how large in the middle: p10": "%.3f" % q("man vert mid", 0.1), "  walls, how large in the middle: p50": "%.3f" % q("man vert mid", 0.5), "  flat, how large in the middle: p50": "%.3f" % q("man flat mid", 0.5),
		"  flat: in the picture %": "%.1f" % share("man flat whole", "man flat of"), "  flat: inner 85 %": "%.1f" % share("man flat 85", "man flat of"), "  flat: the pairs' crop %": "%.1f" % share("man flat crop", "man flat of"), "  flat: over its top %": "%.1f" % share("man flat over", "man flat of"), "  flat: under it %": "%.1f" % share("man flat under", "man flat of"), "  flat: out of it over 0.15 s %": "%.0f" % share("man flat lost", "man flat airs"),
		"PHOTO board seen %": "%.1f" % share("photo board", "photo of"), "  board long p50": "%.2f" % q("photo long", 0.5), "  holding hand seen %": "%.1f" % share("photo hand", "photo hold"), "  photo pictures": str(n.get("photo of", 0)), "  of them holding": str(n.get("photo hold", 0)),
		"FALL above %": "%.1f" % share("fall above", "fall"), "  level %": "%.1f" % share("fall level", "fall on the ground"), "  hidden % ": "%.1f" % share("fall hidden", "fall"), "  from the feet %": "%.1f" % share("fall feet", "fall lies"), "  lying pictures": str(n.get("fall lies", 0)),
	}


func report(show := 4) -> void:
	var t := table()
	for w: String in swells:
		print("   SWELL " + w)
	for w: String in men:
		print("   MAN " + w)
	landings.sort_custom(func(a: Array, b: Array) -> bool: return a[4] > b[4])
	for l: Array in landings.slice(0, show * 3):
		print("   LAND %s %d from %.1f m: outside the middle 60 %% %d of %d pictures, cut off %d; begins to turn %.2f, behind him %.2f s after, turned %.0f, quickest %.0f; landing and head in the last half second %d of %d, cap under the crop %d" % [l[0], l[1], l[2], l[4], l[3], l[5], l[6], l[7], l[8], l[9], l[11], l[10], l[12]])
	print("  --- the critic's rules")
	for k: String in t:
		print("  %-20s %s" % [k, t[k]])
	var keys := _kinds.keys()
	keys.sort()
	for k: String in keys:
		print("   edge %-52s %4d pictures, not seen %3d (%.0f %%)" % [k, _kinds[k][0], _kinds[k][1], 100.0 * _kinds[k][1] / _kinds[k][0]])
	worst.sort_custom(func(x, y): return x[1] > y[1])
	var told := {}
	for w: Array in worst:
		told[w[0]] = told.get(w[0], 0) + 1
		if told[w[0]] <= show:
			print("   %-10s %s from %d, %d pictures: %s" % [w[0], w[2], w[3], int(w[1]), w[4]])
