extends RefCounted
## Looks at the filmer's pictures, one after the other, and says what a person in front of the screen would (rounds/02/rehearsal/verdict.md, worst
## thing 7; rounds/01/pairs/verdict.md, "The camera"): what is between the lens and him, for how long and how much of him; what else fills the picture
## in front of him; whether he is filmed from the front or from beside while he rolls somewhere the picture does not show; jumps and lurches of the
## picture; steep from above; head or feet cut off; in his back. And what the picture is like: how large he is, where in it, how fast the ground goes by.
## Used by cam_see.gd (recorded plays) and camera_lines.gd's kin (real ones). frame() once for every picture; cut() when it is another shot.

const ASPECT := 16.0 / 9.0
const GX := 16
const GY := 9
# the judges' crop of the pairs (rounds/01/pairs/spec.json): the middle 60 % of the width, 17 to 80 % of the height (15-19 to 78)
const CROP_X := 0.60
const CROP_TOP := 0.17
const CROP_LOW := 0.80

enum { HEAD, CHEST, HIPS, LH, RH, LK, RK, LF, RF, NOSE, TAIL, FEET, UP_V, BODY_V }
const W: Array[float] = [1.6, 1.6, 1.4, 0.4, 0.4, 0.9, 0.9, 1.0, 1.0, 0.7, 0.7]     # how much each of them is of him

var wq: WorldQuery
var groups := {}                 # names of obstacles
var leaf := {}                   # cells with leaves in them (tools/check/crowns.py): leaves are not solid, no ray sees them
var leaf_cell := 0.25
var name := ""
var faults: Array = []           # {kind, play, from, to, worst, words}
var n := {}                      # counts of pictures
var lists := {}                  # numbers to take quantiles of
var f := -1                      # the picture
var since := 99.0                # s since the last cut
var rolls := 0.0                 # s since he last left the ground, fell, turned
var turned := 99.0
var head_was := 99.0
var _open := {}                  # faults that are going on
var _was := {}
var _lens: Array = []            # of the picture before, whatever he does: where, which way it looks, was he down
var _hist: Array = []            # of the last pictures: [size, rel, yaw, t]
var _air := 0
var _drop := -1                  # pictures since he left the ground
var _drop_y := 0.0
var _past: Array = []
var _share := 0.0
var _share_mid := 0.0
var _share_near := 0.0           # within 1.5 m of the lens
var _share_what := ""
var _z_was := Vector3.ZERO
# what he passes, beside him, is measured as it was from Nov 27 to 29 (95a766fb, bca45828): three judges who did not know what they saw were shown the worst of it drawn with the game's own
# skater and said for a column in passing (four strips), two rows of columns (two) and the end of a ledge (one), each by two of three or three, that nothing is in the way of seeing him or where
# he goes ("at speed it is just something whipping past", "pairs of columns open like a gate", "simply the wall he is beside"; rounds/04/camera_way). For going round a column all three said
# it is, and that it disturbs (1 to 2 of 3: "for about 0.4 s you cannot see where the turn leads"): there the old measure stands
var passing := false
var in_tube := false             # (the walls of a pipe are all round him)
var every := 3                   # how often the whole picture is looked at for what is near


func setup(q: WorldQuery, meta: Dictionary) -> void:
	wq = q
	groups = meta.get("groups", {})
	var fa := FileAccess.open("res://tests/crowns.json", FileAccess.READ)
	if fa != null and meta.has("trees"):
		var d: Dictionary = JSON.parse_string(fa.get_as_text())
		leaf_cell = d.cell
		var c: Array = d.cells
		for i in range(0, c.size(), 3):
			leaf[Vector3i(int(c[i]), int(c[i + 1]), int(c[i + 2]))] = true


func leaves_at(p: Vector3) -> bool:
	return leaf.has(Vector3i((p / leaf_cell).floor()))


func play(nm: String) -> void:
	cut()
	name = nm
	f = -1


func cut() -> void:
	for k: String in _open.keys():
		_close(k)
	_was = {}
	_lens = []
	_hist.clear()
	_past.clear()
	_drop = -1
	since = 0.0
	turned = 99.0
	head_was = 99.0
	_share = 0.0
	_share_mid = 0.0
	_share_near = 0.0


func _cnt(k: String, by := 1) -> void:
	n[k] = int(n.get(k, 0)) + by


func _put(k: String, v: float) -> void:
	if not lists.has(k):
		lists[k] = PackedFloat32Array()
	lists[k].append(v)


func q(k: String, p: float) -> float:
	if not lists.has(k):
		return 0.0
	var a: PackedFloat32Array = lists[k]
	a = a.duplicate()
	a.sort()
	return a[int((a.size() - 1) * p)]


func _close(k: String) -> void:
	var o: Dictionary = _open[k]
	_open.erase(k)
	if o.n >= o.least or o.worst >= o.at_once:
		faults.append({"kind": k, "play": name, "from": o.from, "to": o.from + o.n - 1, "n": o.n, "worst": o.worst, "words": o.words, "pos": o.pos, "state": o.state})


## A fault that goes on as long as `is`; it is one when it lasts `least` pictures, or is once as bad as `at_once`.
func _run(k: String, is_so: bool, worst: float, words: String, sim: SkaterSim, least: int, at_once := 1e9) -> void:
	if is_so:
		if not _open.has(k):
			_open[k] = {"from": f, "n": 0, "worst": -1e9, "words": words, "least": least, "at_once": at_once, "pos": sim.pos.snappedf(0.1), "state": SkaterSim.S.keys()[sim.state]}
		var o: Dictionary = _open[k]
		o.n += 1
		if worst > o.worst:
			o.worst = worst
			o.words = words
		_cnt(k)
	elif _open.has(k):
		_close(k)


func _ndc(cam: Transform3D, fov: float, p: Vector3) -> Vector3:
	var l := cam.affine_inverse() * p
	var z := -l.z
	if z < 0.05:
		return Vector3(9, 9, z)
	var t := tan(deg_to_rad(fov) * 0.5)
	return Vector3(l.x / (z * t * ASPECT), l.y / (z * t), z)


func _what() -> String:
	var g := wq.hit_group
	return "%s at %s" % [groups.get(str(g), {}).get("name", "ground" if g == 0 else str(g)) if g != 0 else wq.hit_surf, wq.hit_pos.snappedf(0.1)]


## Would this point be in the picture of that camera, with nothing in front of it?
func _seen(cam: Transform3D, fov: float, p: Vector3) -> bool:
	var c := _ndc(cam, fov, p)
	if c.z < 0.1 or absf(c.x) > 1.0 or absf(c.y) > 1.0:
		return false
	return not wq.ray(cam.origin, p + (cam.origin - p).normalized() * 0.25)


func place_seen(cam: Transform3D, fov: float, p: Vector3) -> bool:
	if _seen(cam, fov, p):
		return true
	var k := 0
	var r := (p - cam.origin).cross(Vector3.UP).normalized()
	for o: Vector3 in [r * 0.5, r * -0.5, r * 0.25 + Vector3.UP * 0.3, r * -0.25 + Vector3.UP * 0.3]:
		if _seen(cam, fov, p + o):
			k += 1
	return k >= 3


## How much of him is hidden (0 to 1), and by what, how near to the lens.
func hidden(eye: Vector3, pts: PackedVector3Array) -> Array:
	var h := 0.0
	var all := 0.0
	var what := ""
	var near := 99.0
	for i in W.size():
		var p := pts[i]
		var to := eye - p
		var L := to.length()
		all += W[i]
		if L < 0.2:
			continue
		if wq.ray(eye, p + to / L * 0.14):
			h += W[i]
			var d := wq.hit_pos.distance_to(eye)
			if d < near:
				near = d
				what = _what()
	return [h / all, what, near]


## Does the picture show where he goes? The places where he really will be in 0.6 and 1.0 s (feet), while he rolls or grinds: in the picture, not behind
## something, not behind himself.
func shows(cam: Transform3D, fov: float, pts: PackedVector3Array, soon: Vector3, k: String) -> void:
	_cnt("next_of_" + k)
	var c := _ndc(cam, fov, soon + Vector3.UP * 0.06)
	if c.z < 0.1 or absf(c.x) > 1.0 or absf(c.y) > 1.0:
		_cnt("next_out_" + k)
		return
	var a := _ndc(cam, fov, pts[FEET])
	var b := _ndc(cam, fov, pts[HEAD])
	if c.z > a.z and a.z > 0.1:
		# (as wide as a man is at his hips)
		var p := Vector2(c.x * ASPECT, c.y)
		var q := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x * ASPECT, a.y), Vector2(b.x * ASPECT, b.y))
		if p.distance_to(q) < 0.20 / (a.z * tan(deg_to_rad(fov) * 0.5)):
			_cnt("next_behind_him_" + k)
			return
	var p3 := soon + Vector3.UP * 0.06
	if wq.ray(cam.origin, p3 + (cam.origin - p3).normalized() * 0.2):
		_cnt("next_hidden_" + k)


## One picture. `pts`: see cam_rec.gd.
func frame(sim: SkaterSim, cam: Transform3D, fov: float, pts: PackedVector3Array, down: bool, dt := 1.0 / 60.0) -> void:
	f += 1
	since += dt
	_cnt("pictures")
	var eye := cam.origin
	var fw := -cam.basis.z
	var tn := tan(deg_to_rad(fov) * 0.5)
	var chest := pts[CHEST]
	var head := pts[HEAD]
	var feet := pts[FEET]
	var up := pts[UP_V]
	var far := eye.distance_to(chest)
	var flat := Vector3(sim.vel.x, 0, sim.vel.z)
	var sp := flat.length()
	var S := SkaterSim.S

	# --- hidden, all the same whether he stands or lies
	var hd := hidden(eye, pts)
	var cover: float = hd[0]
	_put("cover", cover)
	if cover > 0.05:
		_cnt("covered_some")
	_run("covered", cover >= 0.30, cover, "%.0f %% of him behind %s, %.1f m from the lens (he %.1f)" % [100.0 * cover, hd[1], hd[2], far], sim, 5, 0.6)
	# (into a fall, through it, up and on again: no cut there either when he hops on where he lies)
	if not _lens.is_empty() and (down or _lens[2]):
		var moved: float = eye.distance_to(_lens[0])
		var turned_by := rad_to_deg((-cam.basis.z).angle_to(_lens[1]))
		_put("down step", moved)
		_put("down turn", turned_by / dt)
		_run("step", moved > 0.25, moved, "lens %.2f m in one picture, %s" % [moved, "down" if down else "on again"], sim, 1)
		_run("whip", turned_by > 8.0, turned_by, "turned %.1f degrees in one picture, %s" % [turned_by, "down" if down else "on again"], sim, 1)
	_lens = [eye, -cam.basis.z, down]
	if down:
		_hist.clear()
		_cnt("down")
		_run("fall hidden", cover >= 0.45, cover, "%.0f %% of him behind %s" % [100.0 * cover, hd[1]], sim, 4)
		var hc := _ndc(cam, fov, pts[HIPS])
		var out := absf(hc.x) > 0.9 or absf(hc.y) > 0.9 or hc.z < 0.1
		_run("fall out", out, maxf(absf(hc.x), absf(hc.y)), "his hips at %.2f %.2f of the picture" % [hc.x, hc.y], sim, 3)
		_put("fall_far", far)
	# --- what else fills the picture in front of him
	if f % every == 0:
		_screen(cam, tn, far, feet, chest)
	# (a wall he rides along is beside him, not in front of him)
	var fills: bool = _share_mid >= 0.16 or _share >= 0.26 or _share_near >= 0.25
	if passing:
		fills = (_share_mid >= 0.36 and _share >= 0.25 or _share >= 0.33 and _share_mid >= 0.15 or _share_near >= 0.30) and (sim.vel.length() > 1.5 or down)
	_run("in front", fills and not in_tube, maxf(_share, _share_mid), "%.0f %% of the picture (%.0f of its middle, %.0f within 1.5 m) is %s, between lens and him" % [100.0 * _share, 100.0 * _share_mid, 100.0 * _share_near, _share_what], sim, 10 if passing else 6, 0.75 if passing else 1e9)
	_run("lens in", wq.touch(eye, 0.08), 1.0, "lens within 8 cm of something", sim, 1)
	if f % 5 == 0:
		_run("off the map", not wq.ray(eye, eye + Vector3.DOWN * 40.0), 1.0, "there is nothing under the lens", sim, 1)
	if not leaf.is_empty():
		var leaves := leaves_at(eye)
		for o: Vector3 in [cam.basis.x, -cam.basis.x, cam.basis.y, -cam.basis.y, fw]:
			leaves = leaves or leaves_at(eye + o * 0.12)
		_run("in leaves", leaves, 1.0, "lens in the leaves of a tree or a shrub", sim, 1)
		var k := 0
		for tp: Vector3 in [head, chest, pts[HIPS], feet]:
			var L := (tp - eye).length()
			for i in int(L / 0.2):
				if leaves_at(eye + (tp - eye) * (0.1 + i * 0.2) / L):
					k += 1
					break
		_run("leaves between", k >= 2, k, "leaves over %d of 4 places of him" % k, sim, 5)
	if not down:
		_run("near", far < 1.45, 1.45 - far, "lens %.2f m from his chest" % far, sim, 8, 0.65)
		var crown := head + up * 0.16 if (head - feet).dot(up) > 0.5 else head + (head - feet).normalized() * 0.16
		var hn := _ndc(cam, fov, crown)
		var fnn := _ndc(cam, fov, feet - up * 0.02)
		var head_out := hn.z < 0.1 or absf(hn.y) > 1.0 or absf(hn.x) > 1.0
		var feet_out := fnn.z < 0.1 or absf(fnn.y) > 1.0 or absf(fnn.x) > 1.0
		_run("head out", head_out, maxf(absf(hn.y), absf(hn.x)), "cap at %.2f %.2f of the picture, lens %.2f m away" % [hn.x, hn.y, far], sim, 2)
		_run("feet out", feet_out, maxf(absf(fnn.y), absf(fnn.x)), "feet at %.2f %.2f of the picture, lens %.2f m away" % [fnn.x, fnn.y, far], sim, 3)
		# --- the crop of the pairs
		var top := 1.0 - 2.0 * CROP_TOP
		var low := 1.0 - 2.0 * CROP_LOW
		_cnt("crop_of")
		var chop := hn.z < 0.1 or hn.y > top or absf(hn.x) > CROP_X
		var cfoot := fnn.z < 0.1 or fnn.y < low or absf(fnn.x) > CROP_X
		if chop or cfoot:
			_cnt("crop")
		_run("crop, head", sim.state == S.AIR and chop, maxf(hn.y, absf(hn.x)), "cap at %.2f %.2f of the picture in an air (the crop ends at %.2f %.2f), %.1f m up" % [hn.x, hn.y, CROP_X, top, feet.y - sim.takeoff_pos.y], sim, 4)
		_run("crop, board", sim.manual != 0 and (cfoot or fnn.y > top), -fnn.y, "board at %.2f %.2f of the picture in a manual (the crop ends at %.2f)" % [fnn.x, fnn.y, low], sim, 4)
		if sim.state == S.AIR:
			_cnt("crop_air_of")
			if chop:
				_cnt("crop_head_air")
		if sim.manual != 0:
			_cnt("crop_man_of")
			if cfoot or fnn.y > top:
				_cnt("crop_board_man")
		# --- what the picture is like
		var size := Vector2(hn.x * ASPECT, hn.y).distance_to(Vector2(fnn.x * ASPECT, fnn.y)) * 0.5
		if sim.state == S.RIDE and sim.up.y > 0.94 or sim.state == S.GRIND:
			_put("size", size)
			_put("feet_row", 0.5 - fnn.y * 0.5)
			_put("head_row", 0.5 - hn.y * 0.5)
			var b := "0" if sp < 2.0 else ("2" if sp < 4.0 else ("4" if sp < 6.0 else ("6" if sp < 8.0 else "8")))
			_put("size_" + b, size)
			_put("far_" + b, Vector2(eye.x - feet.x, eye.z - feet.z).length())
			_put("high_" + b, eye.y - feet.y)
			_put("fov_" + b, fov)
			_put("pitch_" + b, rad_to_deg(asin(clampf(fw.y, -1, 1))))
			# how fast the ground comes out under the picture: heights of the picture a second, at its bottom edge
			var pitch := asin(clampf(-fw.y, -1.0, 1.0))
			var th := pitch + deg_to_rad(fov) * 0.5 * 0.9
			var hgt := maxf(eye.y - feet.y, 0.1)
			var flow := sp * sin(th) * sin(th) / hgt / (cos(th - pitch) * cos(th - pitch)) / (2.0 * tn)
			_put("flow_" + b, flow)
		if sim.state == S.AIR:
			_put("size_air", size)
		# --- in front of him or beside
		var going := sp > 2.0 and (sim.state == S.RIDE and sim.up.y > 0.80 or sim.state == S.GRIND and not sim.stall or sim.state == S.AIR and not sim.vert_air)
		var ang := 0.0
		if going:
			ang = absf(rad_to_deg(flat.angle_to(Vector3(fw.x, 0, fw.z))))
			_cnt("going")
			_put("off", ang)
		_run("from the front", going and ang > 100.0, ang, "looks %.0f degrees off the way he goes at %.1f m/s" % [ang, sp], sim, 24)
		_run("from beside", going and ang > 55.0, ang, "looks %.0f degrees off the way he goes at %.1f m/s" % [ang, sp], sim, 48)
		# --- 4 m ahead of him in the picture (half a second after he last turned or came down)
		var heading := atan2(flat.x, flat.z) if sp > 0.5 else 99.0
		if head_was > 9.0 or heading > 9.0 or absf(wrapf(heading - head_was, -PI, PI)) > 0.016 or sim.state != S.RIDE:
			turned = 0.0
		else:
			turned += dt
		head_was = heading
		if sim.state == S.RIDE and sim.up.y > 0.9 and sp > 2.5 and turned > 0.5 and since > 0.6:
			_cnt("ahead_of")
			var a := _ndc(cam, fov, feet + flat.normalized() * 4.35 + Vector3.UP * 0.1)
			_run("ahead", not (a.z > 0.1 and absf(a.x) <= 1.0 and absf(a.y) <= 1.0), ang, "4 m ahead is at %.2f %.2f of the picture" % [a.x, a.y], sim, 6)
		elif _open.has("ahead"):
			_close("ahead")
		# --- steep from above
		var pit := -rad_to_deg(asin(clampf(fw.y, -1, 1)))
		_put("pitch", pit)
		_run("steep", pit > 24.0 and sim.state != S.WALL and up.y > 0.6, pit, "looks %.0f degrees down, %.1f m over his feet, %.1f m away" % [pit, eye.y - feet.y, far], sim, 20)
		# --- jumps and lurches: what it does against him and against where it looked
		_hist.append([log(maxf(size, 0.02)), eye - chest, atan2(fw.x, fw.z), asin(clampf(fw.y, -1, 1)), eye])
		if _hist.size() > 13:
			_hist.pop_front()
		if _hist.size() >= 13 and since > 0.35:
			var h0: Array = _hist[0]
			var h1: Array = _hist[12]
			var grow := absf(float(h1[0]) - float(h0[0]))
			var rel := (h1[1] as Vector3).length() - (h0[1] as Vector3).length()
			_put("rel", absf(rel) / (12.0 * dt))
			# (the mouth of the pipe was 1.7 to 2.0 m and twice to two and a half times as large; coming round him on a chord is less than half of that)
			_run("lurch", absf(rel) > 1.1 and grow > 0.35, absf(rel), "%.2f m %s in 0.2 s, he %s by %.0f %%" % [absf(rel), "nearer" if rel < 0.0 else "further", "grows" if h1[0] > h0[0] else "shrinks", 100.0 * (exp(grow) - 1.0)], sim, 1)
		if _hist.size() >= 2 and since > 0.06:
			var a0: Array = _hist[-2]
			var a1: Array = _hist[-1]
			var st := (a1[4] as Vector3).distance_to(a0[4])
			_put("step", st)
			_run("step", st > 0.25, st, "lens %.2f m in one picture (he %.2f)" % [st, sim.vel.length() * dt], sim, 1)
			var dy := absf(rad_to_deg(wrapf(float(a1[2]) - float(a0[2]), -PI, PI)))
			var dp := absf(rad_to_deg(float(a1[3]) - float(a0[3])))
			_put("pan", dy / dt)
			if rad_to_deg(acos(clampf((cam.basis.z).dot(_z_was), -1.0, 1.0))) / dt > 260.0:
				_cnt("fast")
			_put("tilt", dp / dt)
			_run("whip", dy > 8.0 or dp > 6.0, maxf(dy, dp), "turned %.1f, tilted %.1f degrees in one picture" % [dy, dp], sim, 1)
			if _hist.size() >= 3:
				var am: Array = _hist[-3]
				# what a hand with a camera cannot do: m/s from one picture to the next
				var jolt: float = (((a1[4] as Vector3) - (a0[4] as Vector3)) - ((a0[4] as Vector3) - (am[4] as Vector3))).length() / dt
				_put("jolt", jolt)
				_run("jolt", jolt > 3.0, jolt, "%.1f m/s quicker from one picture to the next" % jolt, sim, 1)
				var jp := absf(rad_to_deg(wrapf(float(a1[2]) - 2.0 * float(a0[2]) + float(am[2]), -PI, PI))) / dt
				_put("pan_jolt", jp)
		_z_was = cam.basis.z
		# --- a drop shown: was the place he came down on in the picture when he left the ground, and 0.3 s before
		_past.append([cam, fov])
		if _past.size() > 240:
			_past.pop_front()
		if sim.state == S.AIR:
			if _drop < 0:
				_drop = 0
				_drop_y = sim.takeoff_pos.y
			_drop += 1
		elif _drop >= 0:
			if _drop >= 27 and _drop_y - sim.pos.y > 1.0 and _past.size() > _drop + 18:
				_cnt("drops")
				for j in 2:
					var h: Array = _past[_past.size() - 1 - _drop - (0 if j == 0 else 18)]
					if place_seen(h[0], h[1], feet + Vector3.UP * 0.2):
						_cnt("drops_seen" if j == 0 else "drops_seen_before")
					elif j == 0:
						var c := _ndc(h[0], h[1], feet + Vector3.UP * 0.2)
						faults.append({"kind": "drop", "play": name, "from": f - _drop, "to": f, "n": _drop, "worst": _drop_y - sim.pos.y, "pos": sim.takeoff_pos.snappedf(0.1), "state": "AIR",
							"words": "down %.1f m: where it ends is at %.2f %.2f of the picture at the take-off%s" % [_drop_y - sim.pos.y, c.x, c.y, "" if absf(c.x) > 1.0 or absf(c.y) > 1.0 else ", hidden"]})
			_drop = -1
		# --- the landing of a jump in the picture while he flies
		if sim.state == S.AIR and sim.land_known and sim.air_t > 0.1 and sim.air_t + sim.land_t > 0.35:
			_cnt("land_of")
			var lc := _ndc(cam, fov, sim.land_pos)
			if lc.z > 0.1 and absf(lc.x) <= 1.0 and absf(lc.y) <= 1.0:
				_cnt("land_in")
		# --- a launch: his head, the lip he left and where he comes down, in one picture
		if sim.state == S.AIR and sim.vert_air and sim.air_t > 0.1:
			_cnt("vert_of")
			# (the lip under him: drifting along it, he leaves the place he came over it at behind)
			var lk := Vector3(sim.takeoff_up.x, 0, sim.takeoff_up.z)
			var along := lk.normalized().cross(Vector3.UP) if lk.length() > 0.2 else Vector3.ZERO
			var lip := _ndc(cam, fov, sim.takeoff_pos + along * (feet - sim.takeoff_pos).dot(along))
			var down_at := _ndc(cam, fov, sim.land_pos if sim.land_known else sim.takeoff_pos)
			var lip_in := lip.z > 0.1 and absf(lip.x) <= 1.0 and absf(lip.y) <= 1.0
			var down_in := down_at.z > 0.1 and absf(down_at.x) <= 1.0 and absf(down_at.y) <= 1.0
			if not head_out and lip_in:
				_cnt("vert_lip")
				if down_in:
					_cnt("vert_all")
			_run("launch", not (lip_in and not head_out), 1.0, "head %s, lip at %.2f %.2f, landing at %.2f %.2f of the picture, %.1f m over the lip" % ["out" if head_out else "in", lip.x, lip.y, down_at.x, down_at.y, feet.y - sim.takeoff_pos.y], sim, 6)
			_put("vert_pitch", rad_to_deg(asin(clampf(fw.y, -1, 1))))
			_put("vert_over", eye.y - feet.y)
			_put("vert_size", size)
		elif _open.has("launch"):
			_close("launch")
		# --- in his back at a landing
		if sim.state == S.RIDE and sim.since_land < 0.6:
			_run("in his back", far < 1.6, 1.6 - far, "lens %.2f m from his chest %.2f s after a landing" % [far, sim.since_land], sim, 6)
		elif _open.has("in his back"):
			_close("in his back")


## How much of the picture is something nearer than he is, the ground he rides on aside.
func _screen(cam: Transform3D, tn: float, far: float, feet: Vector3, chest: Vector3) -> void:
	var hits := 0
	var mid := 0
	var near := 0
	var most := minf(far * 0.80, far - 0.35)
	var eye := cam.origin
	_share_what = ""
	if most > 0.1:
		for iy in GY:
			for ix in GX:
				var nx := (ix + 0.5) / (GX * 0.5) - 1.0
				var ny := 1.0 - (iy + 0.5) / (GY * 0.5)
				var d := (cam.basis * Vector3(nx * tn * ASPECT, ny * tn, -1.0))
				# (as deep in the picture as that, not as far from the lens)
				if wq.ray(eye, eye + d * most):
					if wq.hit_n.y > 0.6 and wq.hit_pos.y < feet.y + 0.22:
						continue
					if wq.hit_pos.y < feet.y + 0.12:
						continue
					if wq.hit_pos.distance_to(eye) < minf(1.5, far * 0.5):
						near += 1
					var off := (chest - wq.hit_pos).dot(wq.hit_n)
					if off > 0.0 and off < 1.2:
						continue
					hits += 1
					if absf(nx) < 0.6 and absf(ny) < 0.8:
						mid += 1
						_share_what = _what()
					elif _share_what == "":
						_share_what = _what()
	_share = hits / float(GX * GY)
	_share_mid = mid / float(GX * GY * 0.48)
	_share_near = near / float(GX * GY)
	_put("share", _share)


func report(show := 6) -> void:
	for k: String in _open.keys():
		_close(k)
	var p := maxf(n.get("pictures", 0), 1)
	var mins: float = p / 3600.0
	print("%.1f minutes of pictures, %d of them lying" % [mins, n.get("down", 0)])
	print("  %-14s %6s %8s %8s  %s" % ["fault", "times", "a minute", "% of pic", "longest, worst"])
	var by := {}
	for x: Dictionary in faults:
		if not by.has(x.kind):
			by[x.kind] = []
		by[x.kind].append(x)
	for k: String in ["covered", "fall hidden", "fall out", "in front", "from the front", "from beside", "ahead", "near", "in his back", "lurch", "step", "jolt", "whip", "steep", "launch", "head out", "feet out", "drop", "lens in", "in leaves", "leaves between", "off the map", "crop, head", "crop, board"]:
		var a: Array = by.get(k, [])
		var long := 0
		var worst := 0.0
		for x: Dictionary in a:
			long = maxi(long, x.n)
			worst = maxf(worst, x.worst)
		print("  %-14s %6d %8.2f %8.3f  %d pictures, %.2f" % [k, a.size(), a.size() / mins, 100.0 * n.get(k, 0) / p, long, worst])
	print("  ahead hidden %.2f %% of %d; crop: head or feet out %.1f %%, head in airs %.1f %%, board in manuals %.1f %%; landing in the picture %.1f %%; drops seen %d, 0.3 s before %d, of %d; something of him covered %.2f %%" % [
		100.0 * n.get("ahead", 0) / maxf(n.get("ahead_of", 0), 1), n.get("ahead_of", 0), 100.0 * n.get("crop", 0) / maxf(n.get("crop_of", 0), 1), 100.0 * n.get("crop_head_air", 0) / maxf(n.get("crop_air_of", 0), 1),
		100.0 * n.get("crop_board_man", 0) / maxf(n.get("crop_man_of", 0), 1), 100.0 * n.get("land_in", 0) / maxf(n.get("land_of", 0), 1), n.get("drops_seen", 0), n.get("drops_seen_before", 0), n.get("drops", 0), 100.0 * n.get("covered_some", 0) / p])
	print("  size %.0f %% (tenths %.0f-%.0f), in the air %.0f; head row %.0f, feet row %.0f %%; off his way p50 %.0f p90 %.0f p99 %.0f deg; pan p99 %.0f, p99.9 %.0f deg/s; jolt p99 %.2f p99.9 %.2f m/s; pan jolt p99 %.0f p99.9 %.0f deg/s; turned faster than 260 deg/s in %.2f %%" % [100 * q("size", 0.5), 100 * q("size", 0.1), 100 * q("size", 0.9), 100 * q("size_air", 0.5),
		100 * q("head_row", 0.5), 100 * q("feet_row", 0.5), q("off", 0.5), q("off", 0.9), q("off", 0.99), q("pan", 0.99), q("pan", 0.999), q("jolt", 0.99), q("jolt", 0.999), q("pan_jolt", 0.99), q("pan_jolt", 0.999), 100.0 * n.get("fast", 0) / p])
	if n.get("vert_of", 0) > 0:
		print("  over a lip: %d pictures, head and lip in %.1f %%, the landing too %.1f %%; looks %.0f deg up or down (tenths %.0f to %.0f), lens %.2f m over his feet, he fills %.0f %% (tenths %.0f-%.0f)" % [n.vert_of, 100.0 * n.get("vert_lip", 0) / n.vert_of, 100.0 * n.get("vert_all", 0) / n.vert_of, q("vert_pitch", 0.5), q("vert_pitch", 0.1), q("vert_pitch", 0.9), q("vert_over", 0.5), 100 * q("vert_size", 0.5), 100 * q("vert_size", 0.1), 100 * q("vert_size", 0.9)])
	for b: String in ["0", "2", "4", "6", "8"]:
		if lists.has("size_" + b):
			print("  from %s m/s: %5d pictures, size %.0f %%, %.2f m back, %.2f m up, lens %.1f deg, pitch %.1f, ground %.2f pictures a second" % [b, lists["size_" + b].size(), 100 * q("size_" + b, 0.5), q("far_" + b, 0.5), q("high_" + b, 0.5), q("fov_" + b, 0.5), q("pitch_" + b, 0.5), q("flow_" + b, 0.5)])
	for k: String in by:
		var a: Array = by[k]
		a.sort_custom(func(x, y): return x.n * maxf(x.worst, 0.01) > y.n * maxf(y.worst, 0.01))
		for x: Dictionary in a.slice(0, show):
			print("   %-14s %s %d-%d (%d) %s at %s: %s" % [k, x.play, x.from, x.to, x.n, x.state, x.pos, x.words])
