extends RefCounted
## How much of him is hidden from a lens, out of where his bones are drawn (the places cam_rec.gd writes down): cam_lost.gd, cam_app.gd.

const Judge := preload("res://tests/cam_judge.gd")
enum { HEAD, CHEST, HIPS, LH, RH, LK, RK, LF, RF, NOSE, TAIL, FEET, UP_V, BODY_V }

var judge: RefCounted
var wq: WorldQuery
var what := ""
var near := 99.0
var low := false
var feet := false                 # both his feet and both ends of his board are hidden


func setup(q: WorldQuery, meta: Dictionary) -> void:
	wq = q
	judge = Judge.new()
	judge.setup(q, meta)


## His places and how much of him each is: head, trunk (its two sides), hips, arms, thighs, shins, feet and the board's ends.
func places(p: PackedVector3Array) -> Array:
	var up := (p[HEAD] - p[HIPS]).normalized()
	var side := (p[LH] - p[RH])
	side = (side - up * side.dot(up)).normalized() if (side - up * side.dot(up)).length() > 0.1 else (p[NOSE] - p[TAIL]).normalized()
	return [[p[HEAD] + up * 0.10, 0.7], [p[HEAD], 0.9], [p[CHEST] + side * 0.16, 0.9], [p[CHEST] - side * 0.16, 0.9], [(p[CHEST] + p[HIPS]) * 0.5 + side * 0.12, 0.8], [(p[CHEST] + p[HIPS]) * 0.5 - side * 0.12, 0.8], [p[HIPS], 1.0],
		[p[LH], 0.3], [p[RH], 0.3], [(p[LH] + p[CHEST] + side * 0.18) * 0.5, 0.3], [(p[RH] + p[CHEST] - side * 0.18) * 0.5, 0.3],
		[(p[HIPS] + p[LK]) * 0.5, 0.7], [(p[HIPS] + p[RK]) * 0.5, 0.7], [p[LK], 0.6], [p[RK], 0.6], [(p[LK] + p[LF]) * 0.5, 0.5], [(p[RK] + p[RF]) * 0.5, 0.5], [p[LF], 0.5], [p[RF], 0.5], [p[NOSE], 0.35], [p[TAIL], 0.35]]


## How much of him is hidden. What hides most of it, how near the lens that is and whether it hides him from below (a parapet) or altogether stay in what, near and low.
func share(x: Transform3D, fov: float, p: PackedVector3Array) -> float:
	var hid := 0.0
	var all := 0.0
	var names := {}
	near = 99.0
	var top := false
	var under := 0
	for q: Array in places(p):
		var at: Vector3 = q[0]
		var c: Vector3 = judge._ndc(x, fov, at)
		if c.z < 0.1 or absf(c.x) > 1.0 or absf(c.y) > 1.0:
			continue
		all += q[1]
		var to := x.origin - at
		var l := to.length()
		if l > 0.3 and wq.ray(x.origin, at + to / l * 0.14):
			hid += q[1]
			near = minf(near, wq.hit_pos.distance_to(x.origin))
			var w: String = String(judge._what()).get_slice(" at ", 0)
			names[w] = float(names.get(w, 0.0)) + q[1]
			top = top or at == p[HEAD]
			under += int(at == p[LF] or at == p[RF] or at == p[NOSE] or at == p[TAIL])
	what = ""
	for w: String in names:
		if what == "" or names[w] > names[what]:
			what = w
	low = not top
	feet = under == 4
	return hid / all if all > 2.0 else 0.0
