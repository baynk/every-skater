extends TestCase
## Ryan: "if he's doing a board slide on a ledge, his trucks go into the ledge." On drawn frames: no wheel, truck or part of the deck is in
## what the board lies on, it lies on it (it does not float over it), and it does not jump there.
##
## Every grind on every kind of edge, with the solid on either side, forwards and fakie, regular and switch, from a quarter of a second before
## the lock until a quarter of a second after the end, 60 pictures a second. The edges are the kit's, so what is inside is known exactly: the
## board (tools/board/make_board.py, as points on its faces and rims) is held against the signed distance to each of them. Then every edge of the
## real place, by rays; and three faults put there on purpose have to be seen.
##
## Before the lock it counts from where he is in the air. Up a ramp he comes rolling: how deep the wheels are in the curve of the wall then is in
## the table (`ride`), but that is how he rolls, not how it lies, and is not judged here.
##
## The whole table:  T43_FULL=1 T43_OUT=/path/base  (writes base.json and base.txt; base.jsonl as it goes, and goes on from there);
## one of it: T43_ONLY=edge:grind [T43_WAY=10 (side +1, way 0)] [T43_TRACE=1] [T43_WHOLE=1 the whole body]; the level: T43_LEVEL=/path/base [T43_EDGE=id]

const DEEP := 5.0                # mm: a part deeper than this in a solid can be seen
const BAD := 15.0                # mm: ... and is ugly
const GAP := 8.0                 # mm: a board that far over what it lies on floats
const SETTLE := 0.10             # s: from the lock until it has to lie on it
const STALL := 0.34              # s: ... that much later where he rolls up to a coping and is turned on to it (so long _tick_stall takes; it is set down at its end)
const JUMP := 25.0               # mm: one picture that does not fit between the one before and the one after
const JUMP_END := 25.0           # mm: ... where an edge runs out: he stays on it to its end now (main, Nov 27), and what hangs 9 cm beside it has to be up in a tenth of a second
const FPS := 60
const ROUND := 0.25              # s before the lock and after the end

const HEAD := 4.5                # degrees towards the edge
const V := 5.6
const L := 5.6                   # how long what he grinds is

const STICK := {"5050": [0, 0], "50": [0, -1], "nose": [0, 1], "crook": [-1, 1], "smith": [1, -1], "feeble": [1, -1], "board": [1, 0], "lip": [-1, 0], "noseslide": [1, 1], "tailslide": [-1, -1]}
const LEDGE := ["5050", "50", "nose", "crook", "smith", "board", "lip", "noseslide", "tailslide"]
const BAR := ["5050", "50", "nose", "crook", "feeble", "board", "lip", "noseslide", "tailslide"]
const EDGES := ["kerb15", "ledge30", "ledge45", "ledge60", "ledge100", "bench", "wall20", "coping", "ramp", "stall", "round", "flatbar", "handrail", "hubba", "curve"]
const BARS := ["round", "flatbar", "handrail"]
## goofy, rides fakie, how he leaves
const WAYS := [[false, false, "pop"], [false, true, "end"], [true, false, "side"], [true, true, "end"]]


# ---- the board as points -------------------------------------------------------------------

const L2 := 0.4075
const W2 := 0.103
const TH := 0.0105
const TOP := 0.100


static func prof(z: float) -> float:
	var w := 0.040
	var t := clampf((absf(z) - 0.232) / w, 0.0, 1.0)
	return 0.31530 * (w * t * t * t * (1.0 - 0.5 * t) + maxf(absf(z) - 0.272, 0.0))


static func half_width(z: float) -> float:
	var a := absf(z)
	if a < 0.275:
		return W2 - 0.0016 * (a / 0.275) * (a / 0.275)
	var t := (a - 0.275) / (L2 - 0.275)
	return (W2 - 0.0016) * sqrt(maxf(0.0, 1.0 - pow(t, 2.25)))


static func top_y(x: float, z: float) -> float:
	var s := smoothstep(0.22, 0.34, absf(z))
	return TOP + prof(z) + 0.0085 * pow(absf(x) / W2, 2.3) * (1.0 - 0.55 * s)


const HANGER := [[0.0, 0.0172], [0.012, 0.0165], [0.028, 0.0135], [0.045, 0.0118], [0.060, 0.0108], [0.0665, 0.0085]]
const TREAD := [[-0.0154, 0.0190], [-0.0104, 0.0248], [-0.0055, 0.0270], [0.0, 0.0270], [0.0055, 0.0270], [0.0104, 0.0248], [0.0154, 0.0190]]

static var _pts: Array = []          # [name, PackedVector3Array, AABB]
static var _under: Array = []        # [PackedVector3Array, AABB]: the underside, finely


static func _boxed(nm: String, p: PackedVector3Array) -> void:
	var b := AABB(p[0], Vector3.ZERO)
	for q in p:
		b = b.expand(q)
	_pts.append([nm, p, b])


static func parts() -> Array:
	if not _pts.is_empty():
		return _pts
	var deck := PackedVector3Array()
	var kick := [PackedVector3Array(), PackedVector3Array()]
	for i in 42:
		var z := lerpf(-L2, L2, i / 41.0)
		var w := half_width(z)
		var to: PackedVector3Array = deck if absf(z) <= 0.232 else kick[0 if z < 0.0 else 1]
		for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var p := Vector3(w * k, top_y(w * k, z) - TH, z)
			to.append(p)
			if absf(k) == 1.0:
				to.append(p + Vector3(0, TH, 0))
		if absf(z) <= 0.232:
			deck = to
		else:
			kick[0 if z < 0.0 else 1] = to
	_boxed("deck", deck)
	for q: PackedVector3Array in kick:
		_boxed("kick", q)
	var und := PackedVector3Array()
	for i in 82:
		var z := lerpf(-L2, L2, i / 81.0)
		for x: float in [-0.085, -0.057, -0.028, 0.0, 0.028, 0.057, 0.085]:
			if absf(x) <= half_width(z):
				und.append(Vector3(x, top_y(x, z) - TH, z))
	_boxed("under", und)
	_under = _pts.pop_back().slice(1)
	for s: float in [-1.0, 1.0]:
		var plate := PackedVector3Array()
		var hanger := PackedVector3Array()
		var axle := PackedVector3Array()
		for x: float in [-0.027, 0.0, 0.027]:
			for z: float in [0.1505, 0.19, 0.2295]:
				plate.append(Vector3(x, 0.0785, z * s))
		for x: float in [-0.0205, 0.0205]:
			for z: float in [0.163, 0.217]:
				plate.append(Vector3(x, 0.0735, z * s))
		for a in 8:
			plate.append(Vector3(0.0105 * cos(TAU * a / 8.0), 0.0645, (0.217 + 0.0105 * sin(TAU * a / 8.0)) * s))
		_boxed("plate", plate)
		for m: float in [-1.0, 1.0]:
			for h: Array in HANGER:
				if h[0] == 0.0 and m < 0.0:
					continue
				var cy := 0.027 + 0.0035 + (0.004 if float(h[0]) < 0.02 else 0.0)
				for a in 12:
					hanger.append(Vector3(float(h[0]) * m, cy + float(h[1]) * cos(TAU * a / 12.0), 0.19 * s + float(h[1]) * sin(TAU * a / 12.0)))
			for a in 4:
				axle.append(Vector3(0.104 * m, 0.027 + 0.004 * cos(TAU * a / 4.0), 0.19 * s + 0.004 * sin(TAU * a / 4.0)))
			var wheel := PackedVector3Array()
			for t: Array in TREAD:
				for a in 16:
					wheel.append(Vector3(0.0865 * m + float(t[0]), 0.027 + float(t[1]) * cos(TAU * a / 16.0), 0.19 * s + float(t[1]) * sin(TAU * a / 16.0)))
			_boxed("wheel", wheel)
		_boxed("hanger", hanger)
		_boxed("axle", axle)
	return _pts


# ---- solids --------------------------------------------------------------------------------
# ["box", mn, mx]  ["prism", normals, offsets]  ["tube", points, r]  ["ring", cx, cz, r0, r1, y0, y1, side, from, to (rad)]  ["ramp", lip x, dir, h, R]
# ["floor", y, x from, x to]

## The deepest of these points in it: [mm, index] (mm 0 if none is inside).
static func deepest(solid: Array, p: PackedVector3Array) -> Array:
	var best := 0.0
	var at := -1
	match solid[0]:
		"box":
			var mn: Vector3 = solid[1]
			var mx: Vector3 = solid[2]
			for i in p.size():
				var q := p[i]
				if q.y >= mx.y or q.x <= mn.x or q.x >= mx.x or q.y <= mn.y or q.z <= mn.z or q.z >= mx.z:
					continue
				var d := minf(minf(minf(mx.y - q.y, q.y - mn.y), minf(q.x - mn.x, mx.x - q.x)), minf(q.z - mn.z, mx.z - q.z))
				if d > best:
					best = d
					at = i
		"prism":
			var n: PackedVector3Array = solid[1]
			var o: PackedFloat32Array = solid[2]
			for i in p.size():
				var q := p[i]
				var d := 9.0
				for k in n.size():
					d = minf(d, o[k] - n[k].dot(q))
					if d <= best:
						break
				if d > best:
					best = d
					at = i
		"tube":
			var t: PackedVector3Array = solid[1]
			var r: float = solid[2]
			for i in p.size():
				var q := p[i]
				for k in t.size() - 1:
					var d := r - q.distance_to(Geometry3D.get_closest_point_to_segment(q, t[k], t[k + 1]))
					if d > best:
						best = d
						at = i
		"ring":
			for i in p.size():
				var q := p[i]
				if q.y >= float(solid[6]) or q.y <= float(solid[5]):
					continue
				var r := Vector2(q.x - float(solid[1]), q.z - float(solid[2])).length()
				var d := minf(minf(float(solid[4]) - r, r - float(solid[3])), minf(float(solid[6]) - q.y, q.y - float(solid[5])))
				var th := atan2(float(solid[2]) - q.z, (float(solid[1]) - q.x) * float(solid[7]))
				d = minf(d, r * minf(float(solid[9]) - th, th - float(solid[8])))
				if d > best:
					best = d
					at = i
		"ramp":
			var R: float = solid[4]
			for i in p.size():
				var q := p[i]
				var x := (q.x - float(solid[1])) * float(solid[2])      # > 0: over the deck
				if q.y >= float(solid[3]):
					continue
				var c := Vector2(x - float(solid[5]), q.y - R).length() - R
				var d := c if x < 0.0 else minf(float(solid[3]) - q.y, maxf(c, x))
				if d > best:
					best = d
					at = i
		"floor":
			for i in p.size():
				var q := p[i]
				if q.y >= float(solid[1]) or q.x < float(solid[2]) or q.x > float(solid[3]) or q.z < float(solid[4]) or q.z > float(solid[5]):
					continue
				var d := float(solid[1]) - q.y
				if d > best:
					best = d
					at = i
	return [best * 1000.0, at]


## How far the nearest of these points is from it (mm, under 0: inside).
static func nearest(solid: Array, p: PackedVector3Array) -> float:
	var best := 9.0
	match solid[0]:
		"box":
			var c: Vector3 = (solid[1] + solid[2]) * 0.5
			var h: Vector3 = (solid[2] - solid[1]) * 0.5
			for i in p.size():
				var q := (p[i] - c).abs() - h
				var d := Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
				best = minf(best, d)
		"prism":
			var n: PackedVector3Array = solid[1]
			var o: PackedFloat32Array = solid[2]
			for i in p.size():
				var d := -9.0
				for k in n.size():
					d = maxf(d, n[k].dot(p[i]) - o[k])
				best = minf(best, d)
		"tube":
			var t: PackedVector3Array = solid[1]
			for i in p.size():
				for k in t.size() - 1:
					best = minf(best, p[i].distance_to(Geometry3D.get_closest_point_to_segment(p[i], t[k], t[k + 1])) - float(solid[2]))
		"ring":
			for i in p.size():
				var q := p[i]
				var r := Vector2(q.x - float(solid[1]), q.z - float(solid[2])).length()
				var th := atan2(float(solid[2]) - q.z, (float(solid[1]) - q.x) * float(solid[7]))
				var a := maxf(r - float(solid[4]), float(solid[3]) - r)
				var b := maxf(q.y - float(solid[6]), float(solid[5]) - q.y)
				var c := r * maxf(th - float(solid[9]), float(solid[8]) - th)
				best = minf(best, Vector3(maxf(a, 0.0), maxf(b, 0.0), maxf(c, 0.0)).length() + minf(maxf(a, maxf(b, c)), 0.0))
		"ramp":
			var R: float = solid[4]
			for i in p.size():
				var q := p[i]
				var x := (q.x - float(solid[1])) * float(solid[2])
				if q.y >= float(solid[3]):
					best = minf(best, Vector2(maxf(-x, 0.0), q.y - float(solid[3])).length())
				else:
					var c := Vector2(x - float(solid[5]), q.y - R).length() - R
					best = minf(best, -c if x < 0.0 else -minf(float(solid[3]) - q.y, maxf(c, x)))
		"floor":
			pass
	return best * 1000.0


static func box_of(so: Array) -> AABB:
	match so[0]:
		"box":
			return AABB(so[1], so[2] - so[1])
		"prism":
			return so[3]
		"tube":
			var b := AABB(so[1][0], Vector3.ZERO)
			for q: Vector3 in so[1]:
				b = b.expand(q)
			return b.grow(so[2])
		"ring":
			return AABB(Vector3(so[1] - so[4], so[5], so[2] - so[4]), Vector3(2.0 * so[4], so[6] - so[5], 2.0 * so[4]))
		"ramp":
			return AABB(Vector3(so[1] - 5.0, -1.0, -60.0), Vector3(10.0, so[3] + 1.0, 120.0))
	return AABB(Vector3(so[2], so[1] - 5.0, so[4]), Vector3(so[3] - so[2], 5.0, so[5] - so[4]))


static func prism(pts2: PackedVector2Array, x0: float, x1: float) -> Array:
	# a convex outline in (z, y), counter-clockwise seen from +x, between two x
	var n := PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0)])
	var o := PackedFloat32Array([-x0, x1])
	var c := Vector2.ZERO
	for q in pts2:
		c += q / pts2.size()
	for i in pts2.size():
		var a := pts2[i]
		var b := pts2[(i + 1) % pts2.size()]
		var e := (b - a).normalized()
		var m := Vector2(e.y, -e.x)
		if m.dot(c - a) > 0.0:
			m = -m
		n.append(Vector3(0, m.y, m.x))
		o.append(m.dot(a))
	var b := AABB(Vector3(x0, pts2[0].y, pts2[0].x), Vector3.ZERO)
	for q in pts2:
		b = b.expand(Vector3(x1, q.y, q.x))
	return ["prism", n, o, b]


# ---- the places ------------------------------------------------------------------------------

## One kind of edge with the solid on side s (1: to his right), around x = cx; he comes along -z and the edge begins near z = 0.
## Adds to the kit and gives {solids, start, dir, speed, script times}.
func _place(k: TestKit, kind: String, s: float, cx: float) -> Dictionary:
	var out := {"at": Vector3(cx - s * 0.62, 0, 4.9), "dir": HEAD * s, "v": V, "pop": 0.46, "solids": [], "cx": cx, "lock": 0.58, "stick": 0.62}
	var X := func(a: float, b: float) -> Vector2:      # from a to b into the solid, as ordered x
		return Vector2(minf(cx + a * s, cx + b * s), maxf(cx + a * s, cx + b * s))
	var floor_x: Vector2 = X.call(-5.0, 0.0)
	var one := func(y0: float, h: float, w: float) -> void:
		var x: Vector2 = X.call(0.0, w)
		k.box("granite", Vector3(x.x, y0, -L), Vector3(x.y, h, 0.4), true)
		(out.solids as Array).append(["box", Vector3(x.x, y0 if y0 > 0.0 else -1.0, -L), Vector3(x.y, h, 0.4)])
	match kind:
		"kerb15":
			one.call(0.0, 0.15, 3.0)
			out.at.z = 6.2
		"ledge30":
			one.call(0.0, 0.30, 0.9)
			out.at.z = 5.6
		"ledge45":
			one.call(0.0, 0.45, 0.6)
		"ledge60":
			one.call(0.0, 0.60, 0.6)
			out.at.z = 4.6
		"ledge100":
			var p: Vector2 = X.call(-3.0, 3.0)
			k.box("concrete", Vector3(p.x, 0, 0.9), Vector3(p.y, 0.56, 12.0), false)
			one.call(0.0, 1.0, 0.6)
			out.at.y = 0.56
		"bench":
			one.call(0.37, 0.45, 0.5)
			var x: Vector2 = X.call(0.16, 0.34)
			for z: float in [0.2, -L + 0.2]:
				k.box("granite", Vector3(x.x, 0, z - 0.2), Vector3(x.y, 0.37, z), false)
				(out.solids as Array).append(["box", Vector3(x.x, 0, z - 0.2), Vector3(x.y, 0.37, z)])
		"wall20":
			one.call(0.0, 0.45, 0.20)
		"round":
			k.rail("steel", PackedVector3Array([Vector3(cx, 0.40, 0.4), Vector3(cx, 0.40, -L)]), 0.028)
			out.solids = [["tube", PackedVector3Array([Vector3(cx, 0.40, 0.4), Vector3(cx, 0.40, -L)]), 0.028]]
		"flatbar":
			k.box("steel", Vector3(cx - 0.045, 0.33, -L), Vector3(cx + 0.045, 0.43, 0.4), false)
			k.edges.append({"pts": PackedVector3Array([Vector3(cx, 0.43, 0.4), Vector3(cx, 0.43, -L)]), "kind": "rail", "surf": "steel", "out": Vector3.ZERO, "up": Vector3.UP, "width": 0.09, "group": k.group})
			out.solids = [["box", Vector3(cx - 0.045, 0.33, -L), Vector3(cx + 0.045, 0.43, 0.4)]]
		"handrail", "hubba":
			var p: Vector2 = X.call(-3.0, 3.0)
			if kind == "hubba":
				p = X.call(-3.0, 0.0)
			k.box("concrete", Vector3(p.x, 0, 0.0), Vector3(p.y, 1.80, 12.0), false)
			k.stairs("concrete", Vector3((p.x + p.y) * 0.5, 1.80, 0.0), Vector3(0, 0, -1), p.y - p.x, 12, 0.15, 0.29)
			out.at.y = 1.80
			var y := 2.20
			if kind == "handrail":
				var r := 0.028
				var line := PackedVector3Array([Vector3(cx, y, 0.6), Vector3(cx, y, 0.2), Vector3(cx, y - 1.8, 0.2 - 3.48), Vector3(cx, y - 1.8, -L)])
				k.rail("steel", line, r)
				out.solids = [["tube", line, r]]
			else:
				var x: Vector2 = X.call(0.0, 0.45)
				var a := Vector3(x.x, 0, 0)
				var b := Vector3(x.y, 0, 0)
				var top := PackedVector2Array([Vector2(0.6, y), Vector2(0.2, y), Vector2(0.2 - 3.48, y - 1.8), Vector2(-L, y - 1.8)])
				for i in 3:
					var z0 := top[i].x
					var z1 := top[i + 1].x
					var h0 := top[i].y
					var h1 := top[i + 1].y
					k.quad("granite", Vector3(a.x, h0, z0), Vector3(b.x, h0, z0), Vector3(b.x, h1, z1), Vector3(a.x, h1, z1))
					for q: Vector3 in [a, b]:
						k.quad("granite", Vector3(q.x, 0, z0), Vector3(q.x, h0, z0), Vector3(q.x, h1, z1), Vector3(q.x, 0, z1))
					(out.solids as Array).append(prism(PackedVector2Array([Vector2(z0, -1.0), Vector2(z0, h0), Vector2(z1, h1), Vector2(z1, -1.0)]), x.x, x.y))
				for z: float in [0.6, -L]:
					var h: float = y if z > 0.0 else y - 1.8
					k.quad("granite", Vector3(a.x, 0, z), Vector3(b.x, 0, z), Vector3(b.x, h, z), Vector3(a.x, h, z))
				var e := PackedVector3Array()
				for q in top:
					e.append(Vector3(cx, q.y, q.x))
				k.edges.append({"pts": e, "kind": "ledge", "surf": "granite", "out": Vector3(-s, 0, 0), "up": Vector3.UP, "width": 0.0, "group": k.group})
		"curve":
			# the outside of a round ledge: he goes round it, it is on the inside of the bend
			var R := 4.0
			var h := 0.42
			var e := PackedVector3Array()
			var o := PackedVector3Array()
			var e2 := PackedVector3Array()
			for i in 33:
				var th := lerpf(-0.10, 1.45, i / 32.0)
				var d := Vector3(-s * cos(th), 0, -sin(th))
				o.append(d)
				e.append(Vector3(cx + s * R, h, 0) + d * R)
				e2.append(Vector3(cx + s * R, h, 0) + d * (R - 0.6))
			for i in 32:
				k.quad("granite", e[i], e[i + 1], e2[i + 1], e2[i])
				k.quad("granite", e[i], e[i + 1], e[i + 1] - Vector3(0, h, 0), e[i] - Vector3(0, h, 0))
				k.quad("granite", e2[i], e2[i + 1], e2[i + 1] - Vector3(0, h, 0), e2[i] - Vector3(0, h, 0))
			for i in [0, 32]:
				k.quad("granite", e[i], e2[i], e2[i] - Vector3(0, h, 0), e[i] - Vector3(0, h, 0))
			k.edges.append({"pts": e, "kind": "ledge", "surf": "granite", "out": Vector3(-s, 0, 0), "up": Vector3.UP, "width": 0.0, "group": k.group, "outs": o})
			out.solids = [["ring", cx + s * R, 0.0, R - 0.6, R, -1.0, h, s, -0.10, 1.45]]
			out["ring"] = [s, cx + s * R]
			out["far"] = -1.45
			out.dir = 0.0
			out.at.x = cx - s * 0.16
		"coping", "ramp", "stall":
			var R := 1.6
			var A := 84.0
			var base := Vector3(cx - s * R * sin(deg_to_rad(A)), 0, -8.0)
			var h := k.quarter("concrete", base, Vector3(s, 0, 0), 44.0, R, A, 3.0)
			k.edges[-1].surf = "steel"
			# (as in the level: the line is 3 mm in from the lip, the pipe stands 12 mm out of the deck and is only drawn)
			k.edges[-1].pts = PackedVector3Array([k.edges[-1].pts[0] + Vector3(s * 0.003, 0, 0), k.edges[-1].pts[1] + Vector3(s * 0.003, 0, 0)])
			out.solids = [["ramp", cx, s, h, R, -R * sin(deg_to_rad(A))], ["tube", PackedVector3Array([Vector3(cx + s * 0.018, h - 0.018, 20.0), Vector3(cx + s * 0.018, h - 0.018, -30.0)]), 0.030]]
			if kind == "coping":
				# along the deck, an ollie down onto it
				out.at = Vector3(cx + s * 0.66, h, 4.9)
				out.dir = -HEAD * s
			elif kind == "stall":
				# straight up the wall, and set down on it
				out.at = Vector3(cx - s * 4.4, 0, 3.0)
				out.dir = 90.0 * s
				out.v = 6.2
				out.pop = -1.0
				out.lock = 0.30
				out.stick = 9.0
				out["wall"] = 0.55
			else:
				# up the wall
				out.at = Vector3(cx - s * 3.6, 0, 3.0)
				out.dir = 38.0 * s
				out.v = 6.6
				out.pop = -1.0
				out.lock = 0.30
				out.stick = 0.30
	if not kind in ["coping", "ramp", "stall"]:
		var below := 0.0
		(out.solids as Array).append(["floor", below, floor_x.x, floor_x.y, -L, 1.0])
	if not kind in ["coping", "ramp", "stall", "curve"]:
		out["far"] = -L
	out["boxes"] = (out.solids as Array).map(box_of)
	return out


# ---- playing ---------------------------------------------------------------------------------

## Leans to every edge, and takes it as what the stick asks for: this table is about how each grind lies, not about which of them may be taken from where (that is t56's).
class Asked:
	extends SkaterSim

	var leans_free := true
	var after_stick := false         # ... but not before the stick has said which it is (a slide on the nose or the tail is come to 24 cm in front of the edge)

	func _leans(jump: bool, hand: float) -> bool:
		return leans_free and not (after_stick and absf(_in.x) < 0.1 and absf(_in.y) < 0.1) or super._leans(jump, hand)

	func _fitting(P: EdgeSet.Poly, seg: int, f: float, along: float, dl: float, c: Vector3, side: Vector3, head: Vector3, sideways: bool, from_ground: bool) -> String:
		var got := super._fitting(P, seg, f, along, dl, c, side, head, sideways, from_ground)
		var t := (P.pts[seg + 1] - P.pts[seg]).normalized() * (1.0 if along > 0.0 else -1.0)
		var rgt := t.cross(Vector3.UP).normalized()
		var pout := P.out_at(P.cum[seg] + clampf(f, 0.0, P.cum[seg + 1] - P.cum[seg]))
		var gs := 1
		if pout != Vector3.ZERO:
			gs = 1 if pout.dot(rgt) < 0.0 else -1
		else:
			gs = -1 if ((pos if from_ground else takeoff_pos) - c).dot(rgt) > 0.0 else 1
		# (what lies further from here is another edge's)
		var asked := _pick_grind(P, sideways, t, rgt, gs)
		var d := dl * signf(pout.dot(side)) if pout != Vector3.ZERO else absf(dl)
		return asked if absf(d - float((LIES if pout != Vector3.ZERO else LIES_BAR)[asked])) < 0.17 else got


## The board only: what it lies on does not ask for the body, and a hundred plays with it are a hundred seconds.
class BoardOnly:
	extends RiderAnimator

	func _feet(_tp: Pose, _dt: float, _free: Array, _slide_ok: Array, _fi: int, _m: float) -> void:
		pass

	func _solve(_dt: float, _fi: int, _m: float) -> void:
		pass

	func _find_walls() -> void:
		pass

	func _find_roofs() -> void:
		pass


static func make(h: Node3D, sim: SkaterSim, whole := false) -> RiderAnimator:
	var an: RiderAnimator = RiderAnimator.new() if whole else BoardOnly.new()
	h.add_child(an)
	an.setup(sim, Hero.build())
	return an


## One picture against the solids of a place: [deepest mm, part, where on it, nearest mm, what it should lie on is that near]
static func look(xf: Transform3D, pl: Dictionary, on: bool, slide: bool) -> Array:
	var pts := parts()
	var deep := 0.0
	var part := ""
	var at := Vector3.ZERO
	var gap := 999.0
	var seat := 999.0
	for i in pl.solids.size():
		var so: Array = pl.solids[i]
		var box: AABB = pl.boxes[i]
		var wide := box.grow(0.06)
		var road: bool = so[0] == "floor"
		for pp: Array in pts:
			var pb: AABB = xf * (pp[2] as AABB)
			var hit := pb.intersects(box)
			var near: bool = on and not road and pp[0] in ["hanger", "wheel", "axle"] and pb.intersects(wide)
			if not (hit or near):
				continue
			var w: PackedVector3Array = xf * (pp[1] as PackedVector3Array)
			if hit:
				var d := deepest(so, w)
				if d[0] > deep:
					deep = d[0]
					part = "%s/road" % pp[0] if road else pp[0]
					at = (pp[1] as PackedVector3Array)[d[1]]
			if near:
				var g := nearest(so, w)
				gap = minf(gap, g)
				if not slide and pp[0] == "hanger":
					seat = minf(seat, g)
		if on and not road and (xf * (_under[1] as AABB)).intersects(wide):
			var g := nearest(so, xf * (_under[0] as PackedVector3Array))
			gap = minf(gap, g)
			if slide:
				seat = minf(seat, g)
	return [deep, part, at, gap, seat]


## He stands at the start of a place.
static func put(sim: SkaterSim, an: RiderAnimator, pl: Dictionary, way: Array) -> void:
	sim.goofy = way[0]
	# (up a wall the one just reaches the coping, the other comes there as fast as it may)
	sim.reset(pl.at, Vector3(sin(deg_to_rad(pl.dir)), 0, -cos(deg_to_rad(pl.dir))), pl.v * (0.96 if pl.has("wall") and way[0] else 1.0), 7)
	sim.push_rest = 99.0
	if way[1]:
		sim.switched = true
		sim.board_rev = true
	if pl.has("drop"):
		# put into the air over an edge of the real place (it puts him down on the ground first)
		sim.pos = pl.at
		sim.up = Vector3.UP
		sim.fwd = Vector3(sin(deg_to_rad(pl.dir)), 0, -cos(deg_to_rad(pl.dir)))
		sim.vel = pl.drop
		sim._to_air("roll")
		sim.air_t = 0.25
		sim.events.clear()
	an.teleport()


## What his thumbs do at t.
static func ask(inp: SimInput, sim: SkaterSim, pl: Dictionary, s: float, type: String, way: Array, t: float, lock_t: float, end_t: float) -> void:
	# (one that is being turned on to a coping can not be popped yet)
	var on_it := lock_t + (STALL if pl.has("wall") else 0.0)
	inp.pop = pl.pop >= 0.0 and t >= float(pl.pop) - 0.40 and t < float(pl.pop) or lock_t >= 0.0 and way[2] != "end" and t > on_it + 0.25 and t < on_it + 0.55
	inp.lock = t >= float(pl.lock) and end_t < 0.0
	inp.x = 0.0
	inp.y = 0.0
	if sim.state == SkaterSim.S.GRIND:
		inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1.0, 1.0)
		if way[2] == "side" and lock_t >= 0.0 and t > lock_t + 0.50:
			inp.x = -s
	elif lock_t < 0.0 and pl.has("wall"):
		# (set down on a coping it is the whole stick one way)
		if sim.pos.y > float(pl.wall):
			inp.x = s if type == "board" else 0.0
			inp.y = {"noseslide": 1.0, "tailslide": -1.0}.get(type, 0.0)
	elif lock_t < 0.0 and t >= float(pl.stick):
		inp.x = float(STICK[type][0]) * s
		inp.y = float(STICK[type][1])


## An edge is taken by who comes down on it (since Nov 27 nobody is moved to one further than a hand's breadth unless he leans to it): so far to the side the start of a play is moved
## that he comes down by himself where the board lies in that grind.
static func _by_himself(sim: SkaterSim, an: RiderAnimator, pl: Dictionary, kind: String, s: float, type: String, way: Array) -> Vector3:
	var by := Vector3.ZERO
	for again in 2:
		var q := pl.duplicate()
		q.at += by
		put(sim, an, q, way)
		var inp := SimInput.new()
		var flew := false
		for i in int(2.4 * 120):
			if i % 2 == 0:
				ask(inp, sim, q, s, type, way, i / 120.0, -1.0, -1.0)
				inp.lock = false
			sim.tick(inp, 1.0 / 120.0)
			sim.events.clear()
			flew = flew or sim.state == SkaterSim.S.AIR
			if not flew or sim.state != SkaterSim.S.AIR or sim.vel.y > 0.0:
				if flew and sim.state != SkaterSim.S.AIR:
					break
				continue
			var best := 1.2
			var c := Vector3.ZERO
			var out := Vector3.ZERO
			for P: EdgeSet.Poly in sim.edges.polys:
				for k in P.pts.size() - 1:
					var f := clampf(EdgeSet.closest_t(P.pts[k], P.pts[k + 1], sim.pos), 0.0, 1.0)
					var e: Vector3 = P.pts[k].lerp(P.pts[k + 1], f)
					var d := Vector2(e.x - sim.pos.x, e.z - sim.pos.z).length() + absf(e.y - sim.pos.y) * 0.3
					# (of a thin wall, the edge on the side he comes from)
					if kind == "wall20" and P.out_at(lerpf(P.cum[k], P.cum[k + 1], f)).x * s > 0.1:
						continue
					if d < best and f > 0.0 and f < 1.0:
						best = d
						c = e
						out = P.out_at(lerpf(P.cum[k], P.cum[k + 1], f))
			if best > 1.1 or sim.pos.y > c.y - SkaterSim.HANGER + 0.02:
				continue
			if out == Vector3.ZERO:
				out = Vector3(sim.pos.x - c.x, 0, sim.pos.z - c.z)
				out = out.normalized() if out.length() > 0.02 else Vector3(-s, 0, 0)
				# (from the side he comes from)
				if out.x * -s < 0.0:
					out = -out
				by += out * (float(SkaterSim.LIES_BAR[type]) - (sim.pos - c).dot(out))
			else:
				# (not over the other edge of a thin wall)
				by += out * ((float(SkaterSim.LIES[type]) if kind != "wall20" else maxf(SkaterSim.LIES[type], -0.02)) - (sim.pos - c).dot(out))
			break
	by.y = 0.0
	by.z = 0.0
	return by.limit_length(0.6)


## Plays one: {edge, side, type, way, ok, got, n, deep, part, at, phase, s5, s15, gap, gaps, touch, seat, jump, ...}. `fault` (Transform3D, Dictionary)
## -> Transform3D puts something wrong with what is drawn, for proving that it is seen.
static func play(sim: SkaterSim, an: RiderAnimator, pl: Dictionary, kind: String, s: float, type: String, way: Array, fault := Callable(), frames_out: Array = []) -> Dictionary:
	if sim is Asked:
		sim.leans_free = kind != "wall20"      # (a wall so thin has two edges to lean to)
		sim.after_stick = type in ["noseslide", "tailslide"]
	if not kind in ["coping", "ramp", "stall", "curve", "handrail"] and not pl.has("drop"):
		pl = pl.duplicate()
		pl.at += _by_himself(sim, an, pl, kind, s, type, way)
	put(sim, an, pl, way)
	var r := {"edge": kind, "side": int(s), "type": type, "way": WAYS.find(way), "ok": false, "got": "", "n": 0, "deep": 0.0, "part": "", "at": [0.0, 0.0, 0.0], "when": 0.0, "phase": "", "n5": 0, "n15": 0, "gap": 0.0, "ngap": 0, "non": 0, "touch": -1.0, "seat": 0.0, "nseat": 0, "jump": 0.0, "jump_at": 0.0, "turn": 0.0, "ride": 0.0, "phases": {}, "end": ""}
	var inp := SimInput.new()
	var hist: Array = []          # [time, xf, phase, the edge he is on]
	var lock_t := -1.0
	var end_t := -1.0
	var t := 0.0
	var slide: bool = type in ["board", "lip", "noseslide", "tailslide"]
	var settle := SETTLE
	for f in int(4.2 * FPS):
		t = f / float(FPS)
		ask(inp, sim, pl, s, type, way, t, lock_t, end_t)
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				if e.e == "lock" and lock_t < 0.0:
					lock_t = t
					settle = SETTLE + (STALL if sim.stall else 0.0)
					r.got = e.type
					r.ok = e.type == type
				elif e.e == "grind_end" and end_t < 0.0:
					end_t = t
					r.end = e.why
				elif e.e == "bail":
					r.end = "bail: " + String(e.why)
			sim.events.clear()
		an.update(1.0 / FPS, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			if end_t < 0.0:
				r.ok = false
			break
		if end_t < 0.0 and lock_t < 0.0 and sim.state == SkaterSim.S.RIDE:
			if t > float(pl.stick) + 0.9 and pl.pop >= 0.0 or pl.has("drop") and t > 0.1:
				break
			if pl.pop >= 0.0:
				continue
		if lock_t < 0.0 and t > 2.4:
			break
		if end_t >= 0.0 and t > end_t + ROUND:
			break
		if pl.has("most") and lock_t >= 0.0 and t > lock_t + float(pl.most):
			break
		var xf := an.board.global_transform
		if fault.is_valid():
			xf = fault.call(xf, {"t": t, "lock": lock_t, "end": end_t, "f": f, "grind": sim.state == SkaterSim.S.GRIND})
		if OS.has_environment("T43_TRACE") and "lie" in an:
			var e := xf.basis.get_euler() * 57.2958
			print("      %.3f st %d pos %s  at %7.4f %7.4f %7.4f  pitch %6.1f yaw %6.1f roll %6.1f   bp %s off %s v %s   turn %s   tip %.1f lift %.4f out %.4f  base %s  come %.2f %s" % [t, sim.state, (sim.pos - Vector3(pl.cx, 0, 0)).snapped(Vector3.ONE * 0.001), xf.origin.x - float(pl.cx), xf.origin.y, xf.origin.z, e.x, e.y, e.z, an.bp.snapped(Vector3.ONE * 0.1), an.b_off.snapped(Vector3.ONE * 0.0001), an.b_off_v.snapped(Vector3.ONE * 0.01), (an.b_turn * 57.2958).snapped(Vector3.ONE * 0.1), rad_to_deg(an.lie._tip.x), an.lie._lift.x, an.lie._out.x, (an.lie.base.origin - Vector3(pl.cx, 0, 0)).snapped(Vector3.ONE * 0.0001), an.come, "%s %.3f" % [an.guess.type, an.guess.t] if not an.guess.is_empty() else ""])
		hist.append([t, xf, ("ride" if sim.state == SkaterSim.S.RIDE else "air") if lock_t < 0.0 else ("on" if sim.state == SkaterSim.S.GRIND else "out"), sim.grind_poly if sim.state == SkaterSim.S.GRIND else -1,
			# (near an end where the ground comes up beside it, it is on its way up already)
			sim.state == SkaterSim.S.GRIND and "lie" in an and an.lie.rising_for_the_end()])
	r["lock_t"] = lock_t
	r["end_t"] = end_t
	for q: Array in hist:
		frames_out.append(q)
	if lock_t < 0.0:
		r.ok = false
		return r
	if end_t < 0.0:
		end_t = t
	var ends := PackedVector3Array([Vector3(0, 0.1, -0.4), Vector3(0, 0.1, 0.4), Vector3(0.1, 0.1, 0), Vector3(-0.1, 0.1, 0)])
	for i in hist.size():
		var q: Array = hist[i]
		if q[0] < lock_t - ROUND or q[0] > end_t + ROUND:
			continue
		var ph: String = q[2]
		if ph == "on" and q[0] < lock_t + settle:
			ph = "in"
		if pl.has("poly") and int(q[3]) >= 0 and sim.edges.polys[q[3]] != pl.poly:
			# (in the level one edge goes on as another)
			pl = pl.duplicate()
			pl["poly"] = sim.edges.polys[q[3]]
		var m: Array = rays(q[1], pl, q[2] == "on", slide) if pl.has("wq") else look(q[1], pl, q[2] == "on", slide)
		if OS.has_environment("T43_TRACE"):
			print("      %.3f %-4s deep %5.1f %-7s gap %5.1f seat %5.1f" % [q[0], ph, m[0], m[1], m[3], m[4]])
		var z: Array = r.phases.get(ph, [0, 0.0, 0])
		r.phases[ph] = [z[0] + 1, maxf(z[1], m[0]), z[2] + (1 if m[0] > DEEP else 0)]
		if ph == "ride":
			r.ride = maxf(r.ride, m[0])
			m[0] = 0.0
		else:
			r.n += 1
		if m[0] > DEEP:
			r.n5 += 1
		if m[0] > BAD:
			r.n15 += 1
		if m[0] > r.deep:
			r.deep = m[0]
			r.part = m[1]
			r.at = [m[2].x, m[2].y, m[2].z]
			r.when = q[0] - lock_t
			r.phase = ph
		if q[2] == "on":
			if r.touch < 0.0 and m[3] < GAP:
				r.touch = q[0] - lock_t
			if q[0] >= lock_t + settle and not q[4] and not _past(pl, q[1], type):
				r.non += 1
				if m[3] > GAP:
					r.ngap += 1
				r.gap = maxf(r.gap, m[3])
				if m[4] > GAP:
					r.nseat += 1
				r.seat = maxf(r.seat, m[4])
		if i >= 2 and i + 1 < hist.size():
			var a: PackedVector3Array = (hist[i - 2][1] as Transform3D) * ends
			var b: PackedVector3Array = (hist[i - 1][1] as Transform3D) * ends
			var c: PackedVector3Array = (q[1] as Transform3D) * ends
			var d: PackedVector3Array = (hist[i + 1][1] as Transform3D) * ends
			for k in 4:
				var v := c[k] - b[k]
				var j := v.distance_to(Geometry3D.get_closest_point_to_segment(v, b[k] - a[k], d[k] - c[k])) * 1000.0
				if j > r.jump:
					r.jump = j
					r.jump_at = q[0] - lock_t
			r.turn = maxf(r.turn, rad_to_deg((hist[i - 1][1] as Transform3D).basis.get_rotation_quaternion().angle_to((q[1] as Transform3D).basis.get_rotation_quaternion())))
	return r


# ---- the real place, by rays -------------------------------------------------------------------

static func _on(P: EdgeSet.Poly, x: float) -> Vector3:
	var i := clampi(P.cum.bsearch(x) - 1, 0, P.cum.size() - 2)
	return P.pts[i].lerp(P.pts[i + 1], clampf((x - P.cum[i]) / maxf(P.cum[i + 1] - P.cum[i], 1e-6), 0.0, 1.0))


## The same of a picture on an edge of the level: what is solid there is whatever a ray meets. A point that is covered from above and cannot be
## seen from the open side either is inside; how deep is how far the nearest surface is. The pipe of a steel coping is only drawn: it is added.
static func rays(xf: Transform3D, pl: Dictionary, on: bool, slide: bool) -> Array:
	var wq: WorldQuery = pl.wq
	var P: EdgeSet.Poly = pl.poly
	var deep := 0.0
	var part := ""
	var at := Vector3.ZERO
	var gap := 999.0
	var seat := 999.0
	# the edge where the board is
	var mid := xf * Vector3(0, 0.09, 0)
	var x := 0.0
	var best := 9.0
	for i in P.pts.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(mid, P.pts[i], P.pts[i + 1])
		if q.distance_to(mid) < best:
			best = q.distance_to(mid)
			x = P.cum[i] + P.pts[i].distance_to(q)
	if best > 1.0:
		return [0.0, "", at, gap, seat]
	var t := (_on(P, minf(x + 0.05, P.length)) - _on(P, maxf(x - 0.05, 0.0))).normalized()
	var r := t.cross(Vector3.UP).normalized()
	var n := r.cross(t)
	var out := P.out_at(x)
	var bar := out == Vector3.ZERO
	var o := (out - t * out.dot(t)).normalized() if not bar else r
	o = (o - n * o.dot(n)).normalized()
	var pipe: bool = P.kind == "coping" and P.surf.contains("steel")
	var seen := {}
	for pp: Array in parts():
		var step: int = {"deck": 2, "kick": 2, "plate": 2, "hanger": 3, "axle": 2, "wheel": 5}[pp[0]]
		var w: PackedVector3Array = xf * (pp[1] as PackedVector3Array)
		for i in range(0, w.size(), step):
			var p := w[i]
			if pipe:
				var xp := x + (p - mid).dot(t)
				var c := _on(P, clampf(xp, 0.0, P.length)) - o * 0.015 - n * 0.018
				var rel := p - c
				rel -= t * rel.dot(t)
				if not P.closed and (xp < 0.0 or xp > P.length):
					rel += n          # (it ends where the coping does)
				if 0.030 - rel.length() > deep * 0.001:
					deep = (0.030 - rel.length()) * 1000.0
					part = pp[0] + "/pipe"
					at = (pp[1] as PackedVector3Array)[i]
				if on:
					gap = minf(gap, (rel.length() - 0.030) * 1000.0)
					if not slide and pp[0] == "hanger" or slide and pp[0] in ["deck", "kick"]:
						seat = minf(seat, (rel.length() - 0.030) * 1000.0)
			if not wq.ray(p + n * 0.40, p):
				continue
			if not wq.ray(p + o * 0.40, p) or bar and not wq.ray(p - o * 0.40, p):
				continue
			var d := 0.40
			for k: Vector3 in ([n, o, -n, -o] if bar else [n, o, (n + o).normalized()]):
				if wq.ray(p, p + k * d):
					d = minf(d, wq.hit_pos.distance_to(p))
			if d * 1000.0 > deep:
				deep = d * 1000.0
				part = pp[0]
				at = (pp[1] as PackedVector3Array)[i]
	if on:
		for g: Array in [["under", _under[0], 1], ["hanger", null, 2], ["wheel", null, 3]]:
			var list: Array = [_under] if g[0] == "under" else parts().filter(func(pp: Array) -> bool: return pp[0] == g[0]).map(func(pp: Array) -> Array: return [pp[1], pp[2]])
			for l: Array in list:
				var w: PackedVector3Array = xf * (l[0] as PackedVector3Array)
				for i in range(0, w.size(), g[2]):
					if wq.ray(w[i] + n * 0.02, w[i] - n * 0.06):
						var d := maxf((w[i] - wq.hit_pos).dot(n), 0.0) * 1000.0
						gap = minf(gap, d)
						if slide == (g[0] == "under") and g[0] != "wheel":
							seat = minf(seat, d)
	return [deep, part, at, gap, seat]


## The edge has an end, and what lay on it is past it: from there on there is nothing to lie on, whatever the simulation calls it.
static func _past(pl: Dictionary, xf: Transform3D, type: String) -> bool:
	if pl.has("poly"):
		var P: EdgeSet.Poly = pl.poly
		if P.closed:
			return false
		for e in 2:
			var p := P.pts[0] if e == 0 else P.pts[-1]
			var t := (P.pts[0] - P.pts[1]).normalized() if e == 0 else (P.pts[-1] - P.pts[-2]).normalized()
			var a := (xf.origin - p).dot(t)
			if type in ["nose", "crook", "50", "smith", "feeble"]:
				var b := (xf * Vector3(0, 0, -0.19) - p).dot(t)
				var c := (xf * Vector3(0, 0, 0.19) - p).dot(t)
				a = maxf(b, c) if (type in ["nose", "crook"]) == (t.dot(pl.drop) > 0.0) else minf(b, c)
			if a > 0.0 and xf.origin.distance_to(p) < 1.0:
				return true
		return false
	var way := func(p: Vector3) -> float: return p.z
	if pl.has("ring"):
		way = func(p: Vector3) -> float: return -atan2(-p.z, float(pl.ring[0]) * (float(pl.ring[1]) - p.x))
	var z: float = way.call(xf.origin)
	if type in ["nose", "crook", "50", "smith", "feeble"]:
		var a: float = way.call(xf * Vector3(0, 0, -0.19))
		var b: float = way.call(xf * Vector3(0, 0, 0.19))
		z = minf(a, b) if type in ["nose", "crook"] else maxf(a, b)
	return pl.has("far") and z < float(pl.far)


func _build(kinds: Array) -> Dictionary:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -60, 40.0 * kinds.size(), 60)
	var places := {}
	var i := 0
	for kind: String in kinds:
		for s: float in [1.0, -1.0]:
			k.group = i + 1
			places["%s%+d" % [kind, int(s)]] = _place(k, kind, s, i * 14.0)
			i += 1
	k.commit()
	await tree.physics_frame
	await tree.physics_frame
	var es := EdgeSet.new()
	for e: Dictionary in k.edges:
		var p := es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width, false, "", e.get("group", 0))
		if e.has("outs"):
			p.outs = e.outs
	es.build()
	var sim: SkaterSim = Asked.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), es)
	return {"sim": sim, "places": places}


## T43_ONLY: edge, edge:grind, :grind, several of them with commas between.
static func _wanted(only: String, kind: String, type := "") -> bool:
	if only == "":
		return true
	for q in only.split(","):
		if q.get_slice(":", 0) in ["", kind] and (type == "" or q.get_slice_count(":") < 2 or q.get_slice(":", 1) == type):
			return true
	return false


static func types_of(kind: String) -> Array:
	if kind == "ramp":
		return ["5050", "board"]         # (a stick held forwards or back on the way up is a manual)
	if kind == "stall":
		return ["5050", "board", "noseslide", "tailslide"]
	return BAR if kind in BARS else LEDGE


# ---- the tests ---------------------------------------------------------------------------------

func test_the_table() -> void:
	var only := OS.get_environment("T43_ONLY")
	if OS.has_environment("T43_LEVEL") or OS.has_environment("T43_EDGE"):
		return
	var full := OS.has_environment("T43_FULL")
	var kinds: Array = EDGES.filter(func(k: String) -> bool: return _wanted(only, k))
	var w := await _build(kinds)
	var sim: SkaterSim = w.sim
	var an := make(holder, sim, OS.has_environment("T43_WHOLE"))
	var rows: Array = []
	var t0 := Time.get_ticks_msec()
	var n := 0
	var log_to := OS.get_environment("T43_OUT") + ".jsonl" if OS.has_environment("T43_OUT") else ""
	var done := _done(log_to)
	for kind: String in kinds:
		for type: String in types_of(kind):
			if not _wanted(only, kind, type):
				continue
			for s: float in [1.0, -1.0]:
				for wi in WAYS.size():
					if OS.has_environment("T43_WAY") and OS.get_environment("T43_WAY") != "%d%d" % [int(s), wi]:
						continue
					# (a quarter of the table, every way once in four: the whole of it takes T43_FULL)
					if not full and only == "" and wi != (n + (0 if s > 0.0 else 2)) % 4:
						continue
					var key := "%s|%s|%d|%d" % [kind, type, int(s), wi]
					if done.has(key):
						rows.append(done[key])
						continue
					var r := play(sim, an, w.places["%s%+d" % [kind, int(s)]], kind, s, type, WAYS[wi])
					rows.append(r)
					_note(log_to, key, r)
					if only != "":
						print("   %-9s %+d %-9s %d  %s got %-9s lock %.2f end %.2f %-6s  deep %5.1f %-7s %-22s %s@%+.2f  n5 %3d n15 %3d of %3d  gap %5.1f (%d)  touch %.2f seat %5.1f (%d)  jump %5.1f@%+.2f turn %.1f  %s" % [kind, int(s), type, wi, "ok " if r.ok else "NOT", r.got, r.lock_t, r.end_t, r.end, r.deep, r.part, r.at, r.phase, r.when, r.n5, r.n15, r.n, r.gap, r.ngap, r.touch, r.seat, r.nseat, r.jump, r.jump_at, r.turn, r.phases])
			n += 1
	info["plays"] = rows.size()
	info["seconds"] = (Time.get_ticks_msec() - t0) / 1000.0
	_judge(rows)
	if OS.has_environment("T43_OUT"):
		_write(OS.get_environment("T43_OUT"), rows)


## Three things put wrong on purpose, one at a time: each is seen, and as large as it is.
func test_it_sees_what_is_wrong() -> void:
	if OS.get_environment("T43_ONLY") != "" or OS.has_environment("T43_LEVEL") or OS.has_environment("T43_EDGE") or OS.has_environment("T43_OUT"):
		return
	var w := await _build(["ledge45", "round"])
	var an := make(holder, w.sim)
	var lay := func(f: Callable, kind: String, type: String) -> Dictionary:
		return play(w.sim, an, w.places[kind + "+1"], kind, 1.0, type, WAYS[0], f)
	var none := func(xf: Transform3D, _i: Dictionary) -> Transform3D: return xf
	for q: Array in [["ledge45", "board"], ["ledge45", "5050"], ["round", "5050"]]:
		var key := "%s on %s" % [q[1], q[0]]
		var r0: Dictionary = lay.call(none, q[0], q[1])
		check(r0.ok, key + ": no such grind")
		var r1: Dictionary = lay.call(func(xf: Transform3D, i: Dictionary) -> Transform3D:
			return Transform3D(xf.basis, xf.origin - Vector3(0, 0.012 if i.grind and i.t > i.lock + 0.2 else 0.0, 0)), q[0], q[1])
		check(r1.deep > 9.0 and r1.n5 > 10, "%s, 12 mm too low: %.1f mm inside in %d pictures" % [key, r1.deep, r1.n5])
		var r2: Dictionary = lay.call(func(xf: Transform3D, i: Dictionary) -> Transform3D:
			return Transform3D(xf.basis, xf.origin + Vector3(0, 0.030 if i.grind and i.t > i.lock + 0.2 else 0.0, 0)), q[0], q[1])
		check(r2.gap > 12.0 and r2.ngap > 10, "%s, 30 mm over it: %.1f mm in %d pictures" % [key, r2.gap, r2.ngap])
		var r3: Dictionary = lay.call(func(xf: Transform3D, i: Dictionary) -> Transform3D:
			return Transform3D(xf.basis, xf.origin + Vector3(0, 0.060 if i.lock >= 0.0 and absf(i.t - i.lock - 0.3) < 0.005 else 0.0, 0)), q[0], q[1])
		check(r3.jump > 50.0, "%s, one picture 60 mm off: %.1f mm" % [key, r3.jump])
	# as it was: the deck flat across the corner of a wide ledge, a truck in the stone
	var r4: Dictionary = lay.call(func(xf: Transform3D, i: Dictionary) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(0, 0.45 - 0.0885, xf.origin.z)) if i.grind else xf, "ledge45", "board")
	check(r4.deep > 70.0 and r4.part == "wheel", "a flat board across a ledge: %s %.1f mm inside" % [r4.part, r4.deep])


const AUDIT := preload("res://tests/motion_audit.gd")
const STANDS := [["ledge45", "board"], ["ledge45", "lip"], ["kerb15", "board"], ["ledge30", "lip"], ["ledge45", "noseslide"], ["ledge45", "tailslide"], ["ledge45", "smith"], ["ledge45", "crook"], ["ledge45", "5050"], ["round", "feeble"], ["flatbar", "board"], ["hubba", "lip"]]


## Standing on a board that lies like that: the soles are on the deck and nothing of the body jumps (the limits are motion_audit's).
func test_he_stands_on_it() -> void:
	if OS.has_environment("T43_LEVEL") or OS.has_environment("T43_EDGE") or OS.has_environment("T43_OUT"):
		return
	var only := OS.get_environment("T43_ONLY")
	if only != "" and not OS.has_environment("T43_WHOLE"):
		return
	var kinds: Array = []
	for q: Array in STANDS:
		if not q[0] in kinds and _wanted(only, q[0]):
			kinds.append(q[0])
	var w := await _build(kinds)
	var sim: SkaterSim = w.sim
	var an := make(holder, sim, true)
	var k := 0
	var most := {}
	for q: Array in STANDS:
		if not _wanted(only, q[0], q[1]):
			continue
		for s: float in [1.0, -1.0]:
			k += 1
			var wi: int = [0, 3, 1, 2][k % 4] if not OS.has_environment("T43_WAY") else int(OS.get_environment("T43_WAY").right(1))
			var m := {"lift": 0.0, "Hips": 0.0, "UpperChest": 0.0, "Knee": 0.0, "n": 0}
			var hist := {}
			var at: Dictionary = (w.places["%s%+d" % [q[0], int(s)]] as Dictionary).duplicate()
			if q[0] == "hubba":
				# (LOCK and the stick only as he comes down, as it was: with LOCK at the pop the jump is made to fit the hubba's level beginning, and four pictures after that lock he
				# goes over the bend, which is not what is looked at here)
				at.lock = 0.80
				at.stick = 0.80
			var r := play(sim, an, at, q[0], s, q[1], WAYS[wi], func(xf: Transform3D, i: Dictionary) -> Transform3D:
				var rig := an.rig
				for side in 2:
					if not (an.contact[side] and not an.sliding[side] and i.grind and i.t > i.lock + 0.1):
						continue
					var fg: Transform3D = rig.g[RiderRig.LF if side == 0 else RiderRig.RF]
					var fq := (fg.basis * (rig.rest_g[RiderRig.LF if side == 0 else RiderRig.RF].basis.inverse())).get_rotation_quaternion()
					var sole := fg.origin - fq * Vector3(0, rig.ankle_h, -rig.sole_shift)
					var inv := an.board.transform.affine_inverse()
					var near := 9.0
					for e: Vector3 in AUDIT.SOLE:
						var sp := inv * (sole + fq * e)
						near = minf(near, sp.y - RiderAnimator.DECK - Board.rise(sp.z))
					m.lift = maxf(m.lift, absf(near) * 1000.0)
					m.n += 1
				for j: Array in [["Hips", RiderRig.HIPS], ["Knee", RiderRig.LLL], ["Knee2", RiderRig.RLL]]:
					var p := an.global_transform * rig.g[j[1]].origin
					var h: Array = hist.get(j[0], [])
					h.append(p)
					if h.size() > 3:
						h.pop_front()
					hist[j[0]] = h
					if h.size() == 3 and (i.lock >= 0.0 and i.t > i.lock - 0.1 and absf(i.t - i.lock) > 0.03):
						m[String(j[0]).trim_suffix("2")] = maxf(m[String(j[0]).trim_suffix("2")], (h[2] - 2.0 * h[1] + h[0]).length() * 1000.0)
						if OS.has_environment("T43_TRACE") and j[0] == "Hips":
							print("      %.3f hips %s %.1f of %s st %d end %.2f lock %.2f" % [i.t, h[2], (h[2] - 2.0 * h[1] + h[0]).length() * 1000.0, (h[2] - 2.0 * h[1] + h[0]) * 1000.0, sim.state, i.end, i.lock])
				return xf)
			var key := "%s on %s (side %+d, way %d)" % [q[1], q[0], int(s), wi]
			most[key] = "lift %.1f hips %.1f knee %.1f" % [m.lift, m.Hips, m.Knee]
			if only != "":
				print("   ", key, "  ", most[key], "  ", r.end)
			check(r.ok, key + ": no such grind")
			check(m.n > 20, "%s: on the board in %d pictures" % [key, m.n])
			check(m.lift <= AUDIT.LIFT_MM, "%s: a sole %.1f mm off the deck" % [key, m.lift])
			check(m.Hips <= AUDIT.JUMP.Hips, "%s: the hips jump %.1f mm" % [key, m.Hips])
			check(m.Knee <= AUDIT.JUMP.Knee, "%s: a knee jumps %.1f mm" % [key, m.Knee])
	info["stands"] = most


class Stub:
	extends Node
	var anim: RiderAnimator
	var replay: Node = null


## Sparks and grit come from where it lies: on the edge, at the truck that is on it or the middle of what slides.
func test_sparks_come_from_where_it_lies() -> void:
	if OS.get_environment("T43_ONLY") != "" or OS.has_environment("T43_LEVEL") or OS.has_environment("T43_EDGE") or OS.has_environment("T43_OUT"):
		return
	var w := await _build(["ledge45"])
	var sim: SkaterSim = w.sim
	var an := make(holder, sim)
	var st := Stub.new()
	st.anim = an
	var fo: Node = load("res://src/art/follow.gd").new()
	fo.session = st
	var worst := 0.0
	for type: String in LEDGE:
		for s: float in [1.0, -1.0]:
			var pl: Dictionary = w.places["ledge45%+d" % int(s)]
			var n := [0, 0.0, 0.0]
			play(sim, an, pl, "ledge45", s, type, WAYS[0], func(xf: Transform3D, i: Dictionary) -> Transform3D:
				if i.grind and i.lock >= 0.0 and i.t > i.lock + 0.2:
					var l: PackedVector3Array = fo._touching(sim)
					n[0] += 1 if not l.is_empty() else 0
					for p in l:
						n[1] = maxf(n[1], Vector2(p.x - float(pl.cx), p.y - 0.45).length())
						# ... and the nearest part of the drawn board is there
						var near := 9.0
						for z: float in [-0.36, -0.30, -0.24, -0.19, -0.1, 0.0, 0.1, 0.19, 0.24, 0.30, 0.36]:
							near = minf(near, absf((xf * Vector3(0, 0.05, z)).z - p.z))
						n[2] = maxf(n[2], near)
				return xf)
			check(n[0] > 5, "%s: nowhere in %d pictures" % [type, n[0]])
			check(n[1] < 0.012, "%s: sparks %.0f mm from the edge" % [type, n[1] * 1000.0])
			check(n[2] < 0.06, "%s: sparks %.0f mm along the edge from the board" % [type, n[2] * 1000.0])
			worst = maxf(worst, n[1])
	info["mm from the edge"] = snappedf(worst * 1000.0, 0.1)
	fo.free()
	st.free()


## Every edge of the real place, both ways along it, each with another grind (T43_FULL: with every one).
func test_the_level() -> void:
	if OS.get_environment("T43_ONLY") != "" or OS.has_environment("T43_OUT"):
		return
	var full := OS.has_environment("T43_FULL")
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var wq := WorldQuery.new(holder.get_world_3d())
	var sim: SkaterSim = Asked.new()
	sim.setup(wq, lv.edges)
	var an := make(holder, sim)
	var base := OS.get_environment("T43_LEVEL")
	var log_to := base + ".jsonl" if base != "" else ""
	var done := _done(log_to)
	var rows: Array = []
	var short := 0
	var k := 0
	for P: EdgeSet.Poly in lv.edges.polys:
		if OS.has_environment("T43_EDGE") and int(OS.get_environment("T43_EDGE")) != P.id:
			continue
		if P.length < 1.1:
			short += 1
			continue
		var bar: bool = P.out == Vector3.ZERO and P.kind == "rail"
		for d: float in [1.0, -1.0]:
			k += 1
			# (in the suite one edge in six, one way: the whole of it takes T43_LEVEL)
			if base == "" and not OS.has_environment("T43_EDGE") and k % 12 != 1:
				continue
			var types: Array = BAR if bar else LEDGE
			for ti in types.size():
				if not full and ti != (k * 2 + (0 if d > 0.0 else 5)) % types.size():
					continue
				var type: String = types[ti]
				var key := "%d|%d|%s" % [P.id, int(d), type]
				if done.has(key):
					rows.append(done[key])
					continue
				var r := _on_edge(sim, an, wq, P, d, type)
				r["id"] = P.id
				r["name"] = P.name
				r["zone"] = String(P.get_meta("zone", ""))
				r["kind"] = P.kind
				r["surf"] = P.surf
				rows.append(r)
				_note(log_to, key, r)
				if OS.has_environment("T43_EDGE"):
					print("   %d %s %+d %-9s got %-9s %s lock %.2f end %.2f %s deep %5.1f %-12s %s@%+.2f n5 %d of %d  gap %5.1f seat %5.1f jump %5.1f@%+.2f %s" % [P.id, P.kind, int(d), type, r.got, "ok " if r.ok else "NOT", r.lock_t, r.end_t, r.end, r.deep, r.part, r.phase, r.when, r.n5, r.n, r.gap, r.seat, r.jump, r.jump_at, r.phases])
	info["edges too short"] = short
	var lost := rows.filter(func(r: Dictionary) -> bool: return not r.ok).size()
	info["plays, not locked"] = [rows.size(), lost]
	for r: Dictionary in rows:
		if not r.ok:
			continue
		var what := "edge %d (%s, %s) %s" % [r.id, r.name, r.kind, r.type]
		check(r.deep <= DEEP, "%s: %s %.0f mm inside (%s, %+.2f s from the lock)" % [what, r.part, r.deep, r.phase, r.when])
		check(r.gap <= GAP, "%s: %.0f mm over it" % [what, r.gap])
		# (Red, and it stays so as long as the place and the simulation are what they are: edge 101, Wing Wall, tailslide, 35 mm at its end. The wall's top comes
		# down at 30 degrees and ends flush with the bank; the truck hangs 85 mm under it beside the wall until the last tick, and stands on the bank in the
		# next but one. Nobody slides a tail into a step of 85 mm: a real truck would stop there. Lifted sooner it floats over the edge, later it is in the bank.)
		# (where it runs out: as there)
		check(r.jump <= (JUMP_END if r.end == "end" and r.end_t >= 0.0 and absf(r.jump_at - (r.end_t - r.lock_t)) < 0.15 else JUMP), "%s: the board jumps %.0f mm at %+.2f s" % [what, r.jump, r.jump_at])
	check(lost <= rows.size() * 0.35, "only %d of %d got on" % [rows.size() - lost, rows.size()])
	if base != "":
		_write_level(base, rows, short)


## Where an edge runs out into ground that is level with it on both sides, how far past its end that is (m); -1: it does not, or another begins there.
static func _runs_out(edges: EdgeSet, wq: WorldQuery, P: EdgeSet.Poly, d: float) -> float:
	var e: Vector3 = P.pts[-1] if d > 0.0 else P.pts[0]
	var t := (e - (P.pts[-2] if d > 0.0 else P.pts[1])).normalized()
	var r := t.cross(Vector3.UP).normalized()
	if P.closed or r.length() < 0.5:
		return -1.0
	for id in edges.near(e):
		var Q: EdgeSet.Poly = edges.polys[edges.seg_poly[id]]
		if Q != P and not Q.closed and (Q.pts[0].distance_to(e) < 0.06 and (Q.pts[1] - Q.pts[0]).angle_to(t) < 0.66 or Q.pts[-1].distance_to(e) < 0.06 and (Q.pts[-2] - Q.pts[-1]).angle_to(t) < 0.66):
			return -1.0
	for x: float in [0.1, 0.2, 0.3, 0.4]:
		var level := 0
		for s: float in [-0.09, 0.09]:
			var p := e + t * x + r * s
			if wq.ray(p + Vector3.UP * 0.3, p - Vector3.UP * 0.5) and wq.hit_n.y > 0.5 and absf(wq.hit_pos.y - p.y) < 0.05:
				level += 1
		if level == 2:
			return x
	return -1.0


## An edge that runs out level with the ground is rolled off: the board comes up on to its wheels before the ground does it for it (tricks, Nov 27:
## Wing Wall's end, eight of nine grinds jump 27 to 52 mm there). Every such end of the level, one grind each (T43_FULL: all of them).
func test_the_ends_that_run_out() -> void:
	if OS.get_environment("T43_ONLY") != "" or OS.has_environment("T43_OUT") or OS.has_environment("T43_LEVEL") and not OS.has_environment("T43_ENDS"):
		return
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var wq := WorldQuery.new(holder.get_world_3d())
	var sim: SkaterSim = Asked.new()
	sim.setup(wq, lv.edges)
	var an := make(holder, sim)
	var ends := 0
	var plays := 0
	var on := 0
	var bad := {}
	var landings := {}
	for P: EdgeSet.Poly in lv.edges.polys:
		if P.length < 2.6 or OS.has_environment("T43_EDGE") and int(OS.get_environment("T43_EDGE")) != P.id:
			continue
		for d: float in [1.0, -1.0]:
			if _runs_out(lv.edges, wq, P, d) < 0.0:
				continue
			ends += 1
			var types: Array = BAR if P.bar() else LEDGE
			for ti in types.size():
				if not OS.has_environment("T43_FULL") and ti != ends % types.size():
					continue
				if OS.has_environment("T43_TYPE") and types[ti] != OS.get_environment("T43_TYPE"):
					continue
				# (from where there is a third of a second of it left when he is on it)
				# (from a slope he is as long in the air before it, and comes off it faster; up to an end he needs more of it)
				var rise := (_on(P, P.length if d > 0.0 else 0.0) - _on(P, P.length - 2.0 if d > 0.0 else 2.0)).y
				var back := minf(3.4 if rise < -0.25 or P.pts[0].distance_to(P.pts[-1]) > 3.0 and absf(P.pts[0].y - P.pts[-1].y) > 0.2 and (P.pts[-1].y > P.pts[0].y) == (d > 0.0) else 2.1, P.length - 0.3)
				var r := _on_edge(sim, an, wq, P, d, types[ti], P.length - back if d > 0.0 else back)
				plays += 1
				if r.lock_t < 0.0 or not r.ok or r.end == "slow":
					continue
				on += 1
				var what := "edge %d (%s) %+d %s" % [P.id, P.name, int(d), types[ti]]
				if OS.has_environment("T43_EDGE") or OS.has_environment("T43_FULL"):
					print("   %-46s lock %.2f end %.2f %-6s deep %5.1f %-7s %-4s gap %5.1f jump %5.1f@%+.2f turn %.1f" % [what, r.lock_t, r.end_t, r.end, r.deep, r.part, r.phase, r.gap, r.jump, r.jump_at - (r.end_t - r.lock_t), r.turn])
				if r.end != "end":
					bad[what] = "ended: %s" % r.end
				elif r.jump > JUMP_END and r.jump_at - (r.end_t - r.lock_t) > 0.15:
					# (how he comes down from it is not the end's affair: told, not judged here)
					landings[what] = "jumps %.0f mm at %+.2f s of the end" % [r.jump, r.jump_at - (r.end_t - r.lock_t)]
				elif r.jump > JUMP_END:
					bad[what] = "jumps %.0f mm at %+.2f s of the end" % [r.jump, r.jump_at - (r.end_t - r.lock_t)]
				elif r.deep > DEEP:
					bad[what] = "%s %.0f mm inside (%s)" % [r.part, r.deep, r.phase]
	info["ends, plays, on"] = [ends, plays, on]
	info["coming down"] = landings
	if not OS.has_environment("T43_EDGE"):
		check(ends > 30 and on > plays * 0.6, "%d ends, %d of %d on" % [ends, on, plays])
	check(bad.is_empty(), "%d of %d: %s" % [bad.size(), on, bad])


## Put into the air a hand over an edge, going along it and down onto it, with the stick of one grind held.
static func _on_edge(sim: SkaterSim, an: RiderAnimator, wq: WorldQuery, P: EdgeSet.Poly, d: float, type: String, from := -1.0) -> Dictionary:
	var x := from if from >= 0.0 else clampf(P.length * 0.5 - d * minf(1.2, P.length * 0.3), 0.25, P.length - 0.25)
	var e := _on(P, x)
	var t := (_on(P, minf(x + 0.05, P.length)) - _on(P, maxf(x - 0.05, 0.0))).normalized() * d
	var r := t.cross(Vector3.UP).normalized()
	var out := P.out_at(x)
	var s := 1.0
	if out != Vector3.ZERO:
		s = 1.0 if out.dot(r) < 0.0 else -1.0
	var off := -r * s
	# (up to an end he has to have the speed for it)
	var v := sqrt(4.4 * 4.4 + 24.0 * maxf((P.pts[-1] if d > 0.0 else P.pts[0]).y - e.y, 0.0)) if from >= 0.0 else 4.4
	var slide: bool = type in ["board", "lip", "noseslide", "tailslide"]
	var head := rad_to_deg(atan2(t.x, -t.z))
	# (a fifth of a second's fall, and a quarter of a metre a second to it)
	var lie := float(SkaterSim.LIES[type]) if out != Vector3.ZERO else float(SkaterSim.LIES_BAR[type])
	var pl := {"at": e + Vector3(0, 0.34, 0) + off * (lie + 0.054), "dir": head, "v": 0.0, "drop": t * v + Vector3(0, -0.5, 0) - off * 0.25, "pop": -1.0, "lock": 0.03, "stick": 0.0, "wq": wq, "poly": P, "cx": e.x, "most": 0.95 if from >= 0.0 else 0.55}
	return play(sim, an, pl, "level", s, type, [false, false, "end"])


func _write_level(base: String, rows: Array, short: int) -> void:
	var by := {}
	for r: Dictionary in rows:
		for key: String in ["%s %s" % [r.kind, r.surf], "all of it"]:
			var g: Dictionary = by.get(key, {"plays": 0, "lost": 0, "n": 0, "n5": 0, "n15": 0, "deep": 0.0, "where": "", "gap": 0.0, "ngap": 0, "non": 0, "jump": 0.0, "over5": 0})
			g.plays += 1
			if not r.ok:
				g.lost += 1
			else:
				for x: String in ["n", "n5", "n15", "ngap", "non"]:
					g[x] += r[x]
				g.over5 += 1 if r.deep > DEEP else 0
				if r.deep > g.deep:
					g.deep = r.deep
					g.where = "%d %s %s %s %+.2f" % [r.id, r.type, r.part, r.phase, r.when]
				g.gap = maxf(g.gap, r.gap)
				g.jump = maxf(g.jump, r.jump)
			by[key] = g
	var txt := "The drawn board on the edges of the level (game/tests/cases/t43_ledges.gd, %d plays; %d edges under 1.1 m left out), by rays.\n\n" % [rows.size(), short]
	txt += "%-18s %6s %8s %7s %-38s %7s %7s %8s %7s %6s %7s\n" % ["edges", "plays", "no lock", "deep", "where", ">5", ">15", "plays >5", "gap", ">8", "jump"]
	var keys := by.keys()
	keys.sort()
	for key: String in keys:
		var g: Dictionary = by[key]
		txt += "%-18s %6d %8d %7.1f %-38s %6.1f%% %6.1f%% %8d %7.1f %5.1f%% %7.1f\n" % [key, g.plays, g.lost, g.deep, g.where, 100.0 * g.n5 / maxf(g.n, 1), 100.0 * g.n15 / maxf(g.n, 1), g.over5, g.gap, 100.0 * g.ngap / maxf(g.non, 1), g.jump]
	var fa := FileAccess.open(base + ".txt", FileAccess.WRITE)
	fa.store_string(txt)
	fa.close()
	fa = FileAccess.open(base + ".json", FileAccess.WRITE)
	fa.store_string(JSON.stringify({"deep_mm": DEEP, "by": by, "plays": rows}, " "))
	fa.close()


static var _code := ""


## A table takes long on a busy machine: what is done already (of the same code) stays done.
static func _stamp() -> String:
	if _code != "":
		return _code
	var all := ""
	for f: String in ["res://src/anim/rider_animator.gd", "res://src/anim/board_lie.gd", "res://src/sim/skater_sim.gd", "res://tests/cases/t43_ledges.gd"]:
		all += FileAccess.get_md5(f)
	_code = all.md5_text().left(8)
	return _code


static func _done(path: String) -> Dictionary:
	var out := {}
	if path == "" or not FileAccess.file_exists(path):
		return out
	var st := _stamp()
	for l in FileAccess.get_file_as_string(path).split("\n", false):
		var d: Variant = JSON.parse_string(l)
		if d is Dictionary and d.get("code", "") == st:
			out[d.key] = d.row
	return out


static func _note(path: String, key: String, row: Dictionary) -> void:
	if path == "":
		return
	var fa := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	fa.seek_end()
	fa.store_line(JSON.stringify({"code": _stamp(), "key": key, "row": row}))
	fa.close()


func _judge(rows: Array) -> void:
	var worst := {}
	for r: Dictionary in rows:
		var key := "%s on %s" % [r.type, r.edge]
		check(r.ok, "%s (side %+d, way %d): no such grind: %s %s" % [key, r.side, r.way, r.got, r.end])
		if not r.ok:
			continue
		var w: Array = worst.get(key, [0.0, 0.0, 0.0, 0.0, {}, {}])
		worst[key] = [maxf(w[0], r.deep), maxf(w[1], r.gap), maxf(w[2], r.seat), maxf(w[3], r.jump), r if r.deep >= w[0] else w[4], r if r.jump >= w[3] else w[5]]
	for key: String in worst:
		var w: Array = worst[key]
		var r: Dictionary = w[4]
		check(w[0] <= DEEP, "%s: %s %.0f mm inside (%s, %.2f s from the lock, side %+d way %d)" % [key, r.part, w[0], r.phase, r.when, r.side, r.way])
		check(w[1] <= GAP, "%s: %.0f mm over it, nothing touching" % [key, w[1]])
		check(w[2] <= GAP, "%s: what it lies on is %.0f mm from it" % [key, w[2]])
		check(w[3] <= JUMP, "%s: the board jumps %.0f mm (%.2f s from the lock, %.2f from the end, side %+d way %d)" % [key, w[3], w[5].jump_at, w[5].jump_at - (w[5].end_t - w[5].lock_t), w[5].side, w[5].way])


## One line for every grind on every kind of edge: the worst of both sides and all ways.
func _write(base: String, rows: Array) -> void:
	var by := {}
	for r: Dictionary in rows:
		var key := "%s|%s" % [r.edge, r.type]
		if not by.has(key):
			by[key] = []
		(by[key] as Array).append(r)
	var txt := "The drawn board against what it lies on (game/tests/cases/t43_ledges.gd, %d plays, 60 pictures a second, 0.25 s before the lock to 0.25 s after the end).\n" % rows.size()
	txt += "deep: deepest of any part of it in the solid (mm), over 5 / over 15: share of pictures; gap: nothing of it nearer than that (mm, from 0.10 s after the lock on, share of those pictures over 8);\n"
	txt += "seat: what it should lie on (underside in slides, hangers in grinds) is that far off; touch: s from the lock until anything touches; jump: mm, one picture that does not fit between its neighbours.\n\n"
	txt += "%-9s %-9s %5s %-12s %-6s %7s %7s %7s %6s %7s %6s %6s %6s %6s %s\n" % ["edge", "grind", "deep", "part", "phase", ">5", ">15", "gap", ">8", "seat", "touch", "jump", "turn", "ride", "plays (not locked)"]
	var table := []
	for kind: String in EDGES:
		for type: String in types_of(kind):
			var key := "%s|%s" % [kind, type]
			if not by.has(key):
				continue
			var g := {"edge": kind, "type": type, "deep": 0.0, "part": "", "phase": "", "n": 0, "n5": 0, "n15": 0, "gap": 0.0, "ngap": 0, "non": 0, "seat": 0.0, "touch": 0.0, "jump": 0.0, "turn": 0.0, "ride": 0.0, "plays": 0, "missed": 0}
			for r: Dictionary in by[key]:
				g.plays += 1
				if not r.ok:
					g.missed += 1
					continue
				if r.deep > g.deep:
					g.deep = r.deep
					g.part = r.part
					g.phase = r.phase
				for x: String in ["n", "n5", "n15", "ngap", "non"]:
					g[x] += r[x]
				for x: String in ["gap", "seat", "touch", "jump", "turn", "ride"]:
					g[x] = maxf(g[x], r[x])
			table.append(g)
			txt += "%-9s %-9s %5.1f %-12s %-6s %6.1f%% %6.1f%% %7.1f %5.1f%% %7.1f %6.2f %6.1f %6.1f %6.1f %d (%d)\n" % [kind, type, g.deep, g.part, g.phase, 100.0 * g.n5 / maxf(g.n, 1), 100.0 * g.n15 / maxf(g.n, 1), g.gap, 100.0 * g.ngap / maxf(g.non, 1), g.seat, g.touch, g.jump, g.turn, g.ride, g.plays, g.missed]
	var fa := FileAccess.open(base + ".txt", FileAccess.WRITE)
	fa.store_string(txt)
	fa.close()
	fa = FileAccess.open(base + ".json", FileAccess.WRITE)
	fa.store_string(JSON.stringify({"deep_mm": DEEP, "bad_mm": BAD, "gap_mm": GAP, "jump_mm": JUMP, "settle_s": SETTLE, "table": table, "plays": rows}, " "))
	fa.close()
