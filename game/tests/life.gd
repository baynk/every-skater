extends RefCounted
## How much he moves as a camera behind him sees it: hips, shoulders, head and knees over his feet, across the way he goes (the same as tools/anim/life_people.py
## of people). `take` a picture, `measure` a list of pictures one after the other.

const ST := preload("res://tests/stance.gd")
const CH := ["hips_z", "hips_y", "sho_z", "sho_y", "head_z", "head_y", "sho_line", "knee", "lean_side", "lean_fwd", "knees_apart"]


## One picture's channels, from a stance picture `d` (its joints are in rider space) and the rider it is of. z is to his right, across the way he goes.
static func take(an: RiderAnimator, sim: SkaterSim, d: Dictionary) -> Dictionary:
	var P: Dictionary = d.joints
	var inv := an.global_transform.basis.inverse()
	var up := (inv * Vector3.UP).normalized()
	var go := sim.vel
	go.y = 0.0
	go = go.normalized() if go.length() > 0.5 else Vector3(sim.fwd.x, 0, sim.fwd.z).normalized()
	var x := (inv * go).normalized()
	var z := (inv * go.cross(Vector3.UP)).normalized()
	var ank: Vector3 = (P.ank_l + P.ank_r) * 0.5
	var pel: Vector3 = (P.hip_l + P.hip_r) * 0.5 - ank
	var sh: Vector3 = (P.sho_l + P.sho_r) * 0.5 - ank
	var top: Vector3 = P.get("head_top", P.head) - ank
	var sl: Vector3 = P.sho_r - P.sho_l
	var tr: Vector3 = P.neck - (P.hip_l + P.hip_r) * 0.5
	return {"hips_z": pel.dot(z), "hips_y": pel.dot(up), "sho_z": sh.dot(z), "sho_y": sh.dot(up), "head_z": top.dot(z), "head_y": top.dot(up),
		"sho_line": rad_to_deg(asin(clampf(sl.dot(up) / sl.length(), -1.0, 1.0))), "knee": 0.0, "lean_side": rad_to_deg(atan2(tr.dot(z), tr.dot(up))), "lean_fwd": rad_to_deg(atan2(tr.dot(x), tr.dot(up))),
		"knees_apart": absf((P.knee_l - P.knee_r).dot(z)), "legs_side": rad_to_deg(atan2(pel.dot(z), pel.dot(up))),
		"yaw_head": _yaw(an.qd * Vector3.BACK), "yaw_sho": _yaw((P.sho_r - P.sho_l).cross(Vector3.UP)), "yaw_hip": _yaw((P.hip_r - P.hip_l).cross(Vector3.UP)), "kn": [d.knee_l, d.knee_r], "ankles": (P.ank_l - P.ank_r).length(), "knees": (P.knee_l - P.knee_r).length(), "t": d.t}


static func _yaw(v: Vector3) -> float:
	return rad_to_deg(atan2(v.x, -v.z))


## The middle of how far each goes within 0.6 s, within 1.0 s, and from one picture to the next at five a second.
static func measure(list: Array) -> Dictionary:
	var n := list.size()
	var col := {}
	for c: String in CH:
		var v: Array = ST._smooth(list.map(func(f): return Vector3(f[c], 0, 0)))
		col[c] = v.map(func(p): return (p as Vector3).x)
	var kn: Array = []
	for s in 2:
		kn.append(ST._smooth(list.map(func(f): return Vector3(f.kn[s], 0, 0))).map(func(p): return (p as Vector3).x))
	var out := {}
	for c: String in CH:
		var r := {}
		for q: Array in [["range06", 36], ["range10", 60]]:
			var w: Array = []
			for i in range(0, n - int(q[1]), 6):
				if float(list[i + int(q[1])].t) - float(list[i].t) > float(q[1]) / 60.0 + 0.05:
					continue
				var lo := INF
				var hi := -INF
				if c == "knee":
					var best := 0.0
					for s in 2:
						lo = INF
						hi = -INF
						for j in range(i, i + int(q[1]) + 1):
							lo = minf(lo, kn[s][j])
							hi = maxf(hi, kn[s][j])
						best = maxf(best, hi - lo)
					w.append(best)
					continue
				for j in range(i, i + int(q[1]) + 1):
					lo = minf(lo, col[c][j])
					hi = maxf(hi, col[c][j])
				w.append(hi - lo)
			w.sort()
			r[q[0]] = w[w.size() / 2] if not w.is_empty() else -1.0
		var st: Array = []
		for i in range(0, n - 12):
			if float(list[i + 12].t) - float(list[i].t) > 0.25:
				continue
			st.append(maxf(absf(kn[0][i + 12] - kn[0][i]), absf(kn[1][i + 12] - kn[1][i])) if c == "knee" else absf(col[c][i + 12] - col[c][i]))
		st.sort()
		r["step"] = st[st.size() / 2] if not st.is_empty() else -1.0
		out[c] = r
	return out
