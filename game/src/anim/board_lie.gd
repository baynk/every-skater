extends RefCounted
## How the board lies on an edge. The simulation says what is ground and where; the board that is drawn lies there by its own measures
## (tools/board/make_board.py) on what is really under it, found with rays across the edge: on a kerb, a wide ledge, a thin wall, a bar,
## down a slope, round a bend. Nothing of it is inside, and what it slides on it touches. (What the real thing does: rounds/01/slides/real.txt.
## What holds it: tests/cases/t43_ledges.gd.)
##
## On an edge the board's pose is told against the edge, else against the rider's frame; that is the `base`. Whoever draws it calls
##   step()   once a picture: where the edge is and what is around it; true if the base or the pin is another one than it was
##   goal()   how the board lies there for this grind, told against the base
##   hold()   a pose told against the base: in the rider's frame, and kept out of what is solid

const UNDER := 0.0895            # the deck's underside over the wheels' bottoms
const AXLE := 0.19
const PLATE_OUT := 0.2295        # a baseplate from the middle of the board: its far end,
const PLATE_IN := 0.1505         # and its near one
const WHEEL_OUT := 0.1045        # from the middle of a truck to the end of its axle
const NOSE_AT := 0.2405          # nose and tail lie on a corner between the plate and where they go up
const OVER := 0.06               # across a ledge the middle of the board is that far in from the corner, for a tip of 20 degrees
const INSIDE := 0.04             # along it the middle of a truck is
const THIN := 0.29               # a top no wider than that fits between the trucks
const STATION := 0.25            # m along an edge between two looks across it
const REACH_IN := 0.46           # how far in and out the look goes
const HIGH := 0.34               # from how far above it
const DEEP := 0.50               # and how far down
const BESIDE := 0.004            # what is no further in than this stands beside the face, not in it
const ROAD := 0.012              # wheels that hang out keep so far off the road
const MOST_IN := 0.45            # rad: no board is turned further than that to be out of something (its inside up;
const MOST_OUT := 0.20           # its outside up)
const LET_GO := 0.032            # s: what has been pushed out of something comes back like this when it is not there any more
const SET_IN := 0.34             # s: so long the simulation takes to turn a board on to a coping (_tick_stall)
const SET_OVER := {"5050": 0.10, "board": 0.04, "noseslide": 0.04, "tailslide": 0.20}   # m: so high it has to go to come over the corner
const AFTER := 0.40              # s: so long after an edge the board is still kept out of it
const END_PAST := 0.05           # m: a hand beyond the end is where it has to be out of everything
const END_DOWN := 0.065          # s: ... and comes down again behind it
const END_RISE := 0.22           # s: so long before an end it begins to be lifted over what comes up beside the edge there
const LATE := 0.05               # s: so much before and after its time a lock is still as good as sure
const PIPE_R := 0.030            # the pipe along a steel coping (drawn only: tools/level/kit.py), its middle so far in and down
const PIPE_IN := 0.015
const PIPE_DOWN := 0.018
const MIDDLE := Vector3(0, 0.09, 0)
const SLIDES := ["board", "lip", "noseslide", "tailslide"]
const ACROSS := ["board", "lip"]
const BACK := ["50", "smith", "feeble"]     # on the back truck
const FRONT := ["nose", "crook"]
const PIN_AT := {"smith": 0.178, "feeble": 0.173}     # turned as they are, the truck on the edge is only so far from the middle of the board along it


# ---- the board -------------------------------------------------------------------------------
# chains of points along everything that can touch: the underside of the deck in its middle and along both sides, hangers, wheels, baseplates

static var PTS := PackedVector3Array()
static var RAD := PackedFloat32Array()      # how thick it is there, square to the board's x axis (a wheel, a hanger)
static var LINK := PackedByteArray()        # 1: goes on from the one before
static var TRUCK := PackedByteArray()       # 1: of a truck (a wheel, a hanger)

const HANGER := [[0.0, 0.0172, 0.0173], [0.012, 0.0165, 0.0180], [0.020, 0.0150, 0.0175], [0.028, 0.0135, 0.0170], [0.036, 0.0127, 0.0178], [0.045, 0.0118, 0.0187], [0.052, 0.0113, 0.0192], [0.060, 0.0108, 0.0197], [0.0665, 0.0085, 0.0220]]
const WHEEL := [[-0.0160, 0.0175], [-0.0104, 0.0248], [-0.0055, 0.0270], [0.0055, 0.0270], [0.0104, 0.0248], [0.0160, 0.0175], [0.0180, 0.0040]]
const RIMS := [[[0.0055, 0.0270], [-100.0, -70.0, -35.0, 35.0, 70.0, 100.0]], [[0.0154, 0.0190], [-90.0, -45.0, 45.0, 90.0]]]
const ALONG := [0.4075, 0.39, 0.36, 0.33, 0.30, 0.285, 0.272, 0.262, 0.252, 0.244, 0.235, 0.21, 0.17, 0.13, 0.09, 0.045, 0.0]


static func rise(z: float) -> float:
	var t := clampf((absf(z) - 0.232) / 0.040, 0.0, 1.0)
	return 0.31530 * (0.040 * t * t * t * (1.0 - 0.5 * t) + maxf(absf(z) - 0.272, 0.0))


static func half_width(z: float) -> float:
	var a := absf(z)
	if a < 0.275:
		return 0.103 - 0.0016 * (a / 0.275) * (a / 0.275)
	var t := (a - 0.275) / 0.1325
	return 0.1014 * sqrt(maxf(0.0, 1.0 - pow(t, 2.25)))


static func under(x: float, z: float) -> float:
	return UNDER + rise(z) + 0.0085 * pow(absf(x) / 0.103, 2.3) * (1.0 - 0.55 * smoothstep(0.22, 0.34, absf(z)))


## How high the hanger's underside is over the wheels' bottoms, so far from the truck's middle.
static func hanger_y(x: float) -> float:
	var a := absf(x)
	for i in HANGER.size() - 1:
		if a <= float(HANGER[i + 1][0]):
			return lerpf(HANGER[i][2], HANGER[i + 1][2], (a - float(HANGER[i][0])) / (float(HANGER[i + 1][0]) - float(HANGER[i][0])))
	return 0.0220


static func _add(p: Vector3, r: float, goes_on: bool, truck := false) -> void:
	PTS.append(p)
	RAD.append(r)
	LINK.append(1 if goes_on else 0)
	TRUCK.append(1 if truck else 0)


static func _model() -> void:
	if not PTS.is_empty():
		return
	for side: float in [0.0, -1.0, 1.0]:
		for i in 2 * ALONG.size() - 1:
			var z: float = -float(ALONG[i]) if i < ALONG.size() else float(ALONG[2 * ALONG.size() - 2 - i])
			var x := side * half_width(z)
			_add(Vector3(x, under(x, z), z), 0.0, i > 0)
	for z: float in [-AXLE, AXLE]:
		for i in 2 * HANGER.size() - 1:
			var j := HANGER.size() - 1 - i if i < HANGER.size() else i - HANGER.size() + 1
			var h: Array = HANGER[j]
			_add(Vector3(float(h[0]) * (-1.0 if i < HANGER.size() else 1.0), float(h[2]) + float(h[1]), z), h[1], i > 0, true)
		for m: float in [-1.0, 1.0]:
			for i in WHEEL.size():
				_add(Vector3((0.0865 + float(WHEEL[i][0])) * m, 0.027, z), WHEEL[i][1], i > 0, true)
			# and its rims, for when it stands across an edge or up a wall
			for q: Array in RIMS:
				for a: float in q[1]:
					for x: float in [-float(q[0][0]), float(q[0][0])]:
						_add(Vector3((0.0865 + x) * m, 0.027 - float(q[0][1]) * cos(deg_to_rad(a)), z + float(q[0][1]) * sin(deg_to_rad(a))), 0.0, false, true)
		var o := signf(z)
		for x: float in [-0.027, 0.027]:
			_add(Vector3(x, 0.0785, PLATE_IN * o), 0.0, false)
			_add(Vector3(x, 0.0785, PLATE_OUT * o), 0.0, true)
		_add(Vector3(0, 0.0645, 0.2275 * o), 0.0, false)
		_add(Vector3(0, 0.0735, 0.163 * o), 0.0, true)


## How far the board is turned against the edge (degrees, + = nose to the left). side +1: the solid is to the right.
static func yaw_of(grind: String, side: float) -> float:
	match grind:
		"board":
			return -90.0 * side
		"lip":
			return 90.0 * side
		"noseslide":
			return -86.0 * side
		"tailslide":
			return 86.0 * side
		"crook":
			return -24.0 * side
		"smith":
			return 20.0 * side
		"feeble":
			return -21.0 * side
	return 0.0


# ---- what is around an edge ---------------------------------------------------------------------

## A cut across it: how high it is (over the edge), so far in (+) or out (-).
class Cut:
	var u := PackedFloat32Array()
	var h := PackedFloat32Array()
	var c := 0.0                 # where the top begins,
	var far := 9.0               # where it ends
	var pu := 0.0                # what the board lies on first: the corner, the crown of a bar or a pipe
	var pw := 0.0
	var out := -0.5              # how high the ground in front of it is
	var bar := false
	var flat := true             # the top is, from c to far
	var plans := {}              # what has been found for a grind on it
	var _most := -99.0

	func at(x: float) -> float:
		if flat and x >= c and x <= far:
			return 0.0
		var n := u.size()
		if x <= u[0]:
			return h[0]
		for i in range(1, n):
			if x < u[i]:
				return h[i - 1] + (h[i] - h[i - 1]) * (x - u[i - 1]) / (u[i] - u[i - 1])
		return h[n - 1]

	## Nothing of it is higher.
	func roof() -> float:
		if _most < -98.0:
			_most = 0.0
			for y in h:
				_most = maxf(_most, y)
		return _most

	## How far it is, level, from a place that is inside of what is solid to where that is no higher: outwards (-1) or inwards (1).
	func away(x: float, w: float, way: int) -> float:
		if flat and x >= c and x <= far and w > out:
			return x - c if way < 0 else far - x
		var b := x
		var hb := at(x)
		var n := u.size()
		for k in n:
			var i := n - 1 - k if way < 0 else k
			if u[i] >= x if way < 0 else u[i] <= x:
				continue
			if h[i] <= w:
				return absf(x - lerpf(b, u[i], (hb - w) / maxf(hb - h[i], 1e-5)))
			b = u[i]
			hb = h[i]
		return 9.0

	func like(o: Cut) -> bool:
		if bar != o.bar or absf(c - o.c) > 0.004 or absf(minf(far, 1.0) - minf(o.far, 1.0)) > 0.01 or absf(pu - o.pu) > 0.003 or absf(pw - o.pw) > 0.003:
			return false
		for x: float in [-0.40, -0.25, -0.12, -0.05, 0.02, 0.08, 0.15, 0.22, 0.30, 0.40]:
			if absf(at(x) - o.at(x)) > 0.006:
				return false
		return true


static func plain(bar: bool, hw: float) -> Cut:
	var k := Cut.new()
	k.bar = bar
	if bar:
		hw = maxf(hw, 0.015)
		k.c = -hw
		k.far = hw
		k.flat = false
		k.u = PackedFloat32Array([-hw - 0.001, -hw, -0.7 * hw, -0.4 * hw, 0.0, 0.4 * hw, 0.7 * hw, hw, hw + 0.001])
		k.h = PackedFloat32Array([-DEEP, -hw, -0.29 * hw, -0.084 * hw, 0.0, -0.084 * hw, -0.29 * hw, -hw, -DEEP])
	else:
		k.u = PackedFloat32Array([-0.001, 0.0])
		k.h = PackedFloat32Array([-DEEP, 0.0])
	return k


var _cuts := {}                  # Vector3i(poly, station, side) -> Cut
var _wq: WorldQuery
var _edges: EdgeSet


static func line_at(P: EdgeSet.Poly, x: float) -> Vector3:
	if P.closed:
		x = fposmod(x, P.length)
	var n := P.cum.size()
	var i := clampi(P.cum.bsearch(x) - 1, 0, n - 2)
	while i < n - 2 and x > P.cum[i + 1]:
		i += 1
	while i > 0 and x < P.cum[i]:
		i -= 1
	var l := P.cum[i + 1] - P.cum[i]
	return P.pts[i] + (P.pts[i + 1] - P.pts[i]) * ((x - P.cum[i]) / l if l > 1e-6 else 0.0)


func _ray(o: Vector3, n: Vector3) -> float:
	if _wq.ray(o + n * HIGH, o - n * DEEP):
		return (_wq.hit_pos - o).dot(n)
	return -DEEP


## The cut at a station of an edge. `side`: which way "in" is against the run of its points.
func cut(poly: int, k: int, side: int) -> Cut:
	var key := Vector3i(poly, k, side)
	if _cuts.has(key):
		return _cuts[key]
	if _cuts.size() > 900:
		_cuts.clear()
	var P := _edges.polys[poly]
	var bar := P.out == Vector3.ZERO and P.kind == "rail"
	var x := k * STATION
	var beyond := not P.closed and (x < -0.001 or x > P.length + 0.001)
	var c := plain(bar, P.width * 0.5)
	if not P.closed and not beyond:
		# (not exactly on its end)
		x = clampf(x, minf(0.02, 0.5 * P.length), maxf(P.length - 0.02, 0.5 * P.length))
	if _wq != null:
		_look(c, P, x, side, beyond)
	elif beyond:
		_nothing(c)
	for d: int in [-1, 1]:
		var o: Cut = _cuts.get(Vector3i(poly, k + d, side))
		if o != null and o.like(c):
			c = o
			break
	_cuts[key] = c
	return c


static func _road() -> Cut:
	var k := Cut.new()
	k.c = -9.0
	k.pu = -9.0
	k.flat = false
	k.u = PackedFloat32Array([-9.0, -8.9, 8.9, 9.0])
	k.h = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	return k


static func _nothing(c: Cut) -> void:
	c.c = 9.0
	c.far = 9.0
	c.flat = false


func _look(c: Cut, P: EdgeSet.Poly, x: float, side: int, beyond: bool) -> void:
	var e := line_at(P, x)
	var t := (line_at(P, x + 0.05) - line_at(P, x - 0.05)).normalized()
	var r := t.cross(Vector3.UP).normalized()
	var n := r.cross(t)
	var i := r * float(side)
	var us: Array
	if c.bar:
		var w := maxf(P.width * 0.5, 0.015)
		us = [-REACH_IN, -0.30, -0.16, -w - 0.03, -w * 1.15, -w * 0.96, -w * 0.8, -w * 0.5, -w * 0.25, 0.0, w * 0.25, w * 0.5, w * 0.8, w * 0.96, w * 1.15, w + 0.03, 0.16, 0.30, REACH_IN]
	else:
		us = [-REACH_IN, -0.34, -0.25, -0.18, -0.12, -0.08, -0.05, -0.025, -0.008, 0.005, 0.02, 0.04, 0.07, 0.11, 0.15, 0.19, 0.23, 0.27, 0.31, 0.36, 0.41, REACH_IN]
	var u := PackedFloat32Array()
	var h := PackedFloat32Array()
	for x1: float in us:
		var y := _ray(e + i * x1, n)
		# a step between this one and the last: where exactly
		if not u.is_empty() and absf(y - h[-1]) > 0.02:
			var a := u[-1]
			var b := x1
			var ya := h[-1]
			var yb := y
			while b - a > 0.0012:
				var m := 0.5 * (a + b)
				var ym := _ray(e + i * m, n)
				if absf(ym - ya) < absf(ym - yb):
					a = m
					ya = ym
				else:
					b = m
					yb = ym
			if a > u[-1] + 1e-4:
				u.append(a)
				h.append(ya)
			if b < x1 - 1e-4:
				u.append(b)
				h.append(yb)
		u.append(x1)
		h.append(y)
	if P.kind == "coping" and P.surf.contains("steel"):
		_pipe(u, h)
	# the top: what is about as high as the edge and hangs together with it
	var mid := 0
	for k in u.size():
		if u[k] <= (0.001 if c.bar else 0.012):
			mid = k
	if h[mid] < -0.05 and mid + 1 < u.size():
		mid += 1
	if h[mid] < -0.05 or h[mid] > 0.10:
		# nothing there, or something stands on it
		if beyond:
			c.u = u
			c.h = h
			_nothing(c)
		return
	c.u = u
	c.h = h
	var drop := 0.04
	var a := mid
	while a > 0 and absf(h[a - 1] - h[a]) < 0.02 and h[a - 1] > -drop:
		a -= 1
	var b := mid
	while b < u.size() - 1 and absf(h[b + 1] - h[b]) < 0.02 and h[b + 1] > -drop:
		b += 1
	c.c = u[a]
	c.far = u[b] if b < u.size() - 1 else 9.0
	c.flat = true
	var top := -9.0
	for k in range(a, b + 1):
		c.flat = c.flat and absf(h[k]) < 0.0015
		if u[k] < c.c + 0.07 or c.bar:
			top = maxf(top, h[k])
	if c.bar:
		c.pu = (c.far + c.c) * 0.5
		c.pw = top
	else:
		for k in range(a, b + 1):
			if h[k] > top - 0.001:
				c.pu = u[k]
				c.pw = h[k]
				break
	c.out = -DEEP
	for k in a:
		if u[k] > -0.40 and u[k] < c.c - 0.05:
			c.out = maxf(c.out, h[k])


static func _pipe(u: PackedFloat32Array, h: PackedFloat32Array) -> void:
	for k: float in [-1.0, -0.98, -0.9, -0.8, -0.65, -0.5, -0.33, -0.16, 0.0, 0.16, 0.33, 0.5, 0.65, 0.8, 0.9, 0.98, 1.0]:
		var x := PIPE_IN + PIPE_R * k
		var j := u.bsearch(x)
		if j > 0 and j < u.size() and absf(u[j] - x) > 1e-5:
			var y := lerpf(h[j - 1], h[j], (x - u[j - 1]) / (u[j] - u[j - 1]))
			u.insert(j, x)
			h.insert(j, y)
	for k in u.size():
		var d := (u[k] - PIPE_IN) / PIPE_R
		if absf(d) <= 1.0:
			h[k] = maxf(h[k], -PIPE_DOWN + PIPE_R * sqrt(1.0 - d * d))


# ---- where it is ----------------------------------------------------------------------------------

var on := false                  # the pose is told against the edge
var base := Transform3D.IDENTITY # in the world
var frame := Transform3D.IDENTITY
var near := false                # there is an edge the board could go into
var soon := {}                   # one he will be on though nobody has aimed at it: {type, side, t}, as sim.lock_guess() tells of one he aims at
var _due := {}                   # the last that was known of it, and of which edge
var to := Basis.IDENTITY         # how the edge runs where he will come down on it
var E := Transform3D.IDENTITY    # the edge there: across to the right, square to it up, back along it
var s := 1.0                     # 1: the solid is to the right
var type := "5050"
var world := Transform3D.IDENTITY     # the board as it was drawn last
var pin := MIDDLE                # what of the board its pose is told by: what lies on the edge goes there, the rest turns about it
var other := false               # the base is not the one of the last picture
var over := 0.0                  # how far the board's middle is to the right of the edge
var _poly := -1
var _x := 0.0
var _dir := 1.0
var _side := 1
var _one: Cut                    # what is under the board and comes next is all the same: this
var _bent := false               # the line is not straight under the board
var _dev := PackedVector3Array() # how it runs then, against E: its corners, from behind
var _lo := -9.0                  # it begins and ends so far along (m from the middle of the board)
var _hi := 9.0
var stalled := false             # set down on a coping (as it was at the last picture)
var _end_t := END_RISE               # s: how long before the end it begins (by how soon it is seen)
var _end_as := ""
var _end_need := Vector3.ZERO    # (turned, lifted, out)
var _end_was := Vector3.ZERO
var setting := -1.0              # s since he began to set the board down on a coping he rolled up to (-1: he does not)
var _set: Array = []             # where it was then (off, how fast, turned so far, how fast)
var base_v := Vector3.ZERO       # what the base moved with until now
var base_w := Vector3.ZERO       # ... and turned with (rad/s, in the world)
var turns := Vector3.ZERO        # what it turns with from now on, where that is known: round a bend
var _tip := Vector2.ZERO         # what is drawn is turned and moved by, to be out of things, and how fast that changes
var _lift := Vector2.ZERO
var _out := Vector2.ZERO
var bed := 0.0                  # how much a deck across a bend lies over where a straight one does
var tilt := 0.0                 # how much further it is tipped over the truck it stands on than it was set down (degrees; people's boards: 11 to 37 in a 5-0, 24 in a nosegrind, 24 and 33 in a crook)
const TILT := {"50": 6.0, "nose": 7.0, "crook": 8.0}
var _left := 9.0                 # s since it was on an edge
var _uu := PackedFloat32Array()
var _ww := PackedFloat32Array()
var _lies := MIDDLE              # what would lie on the edge that is near
var _turned_at := MIDDLE
var _idx := PackedInt32Array()
var _cs: Array[Cut] = []
var _cl: Array[Cut] = []
var _clean := Transform3D.IDENTITY # a pose on an edge that was found to be out of everything,
var _clean_on: Cut                  # on this cut
var _clean_as := ""                 # in this grind
var _thick := Vector2.ZERO       # where the lowest of something thick is against its middle (across, up), for a radius of 1
var _roads: Array[Cut] = []
var _fresh := true
var _turned_about := false
var _between := false            # on an edge and off it again between two pictures
var _rides := false              # off an edge and on the road already
var _ground := false             # ... and no edge is near any more
static var ROAD_CUT := _road()


func reset() -> void:
	_went_known = false
	_over = false
	_behind = Vector3.ZERO
	_behind_r = Vector3.ZERO
	on = false
	near = false
	_fresh = true
	_tip = Vector2.ZERO
	_lift = Vector2.ZERO
	_out = Vector2.ZERO
	_left = 9.0
	bed = 0.0
	_poly = -1
	_due = {}
	setting = -1.0
	stalled = false
	_between = false
	over = 0.0
	pin = MIDDLE


## The place and what is around it, for this picture. `f`: the rider's frame in the world; `ago`: how far what is drawn is behind the last tick.
func step(sim: SkaterSim, f: Transform3D, ago: Vector3, dt: float) -> bool:
	_model()
	frame = f
	if sim.edges != _edges or sim.wq != _wq:
		_edges = sim.edges
		_wq = sim.wq
		_cuts.clear()
	var was := on
	var was_base := base
	var was_poly := _poly
	on = false
	near = false
	_ground = false
	_rides = false
	soon = {}
	over = 0.0
	_left += dt
	_pops = sim.state == SkaterSim.S.AIR and sim.takeoff_kind in ["pop", "hop"]
	if sim.state == SkaterSim.S.GRIND and sim.grind_poly >= 0:
		type = sim.grind_type
		_dir = float(sim.grind_dir)
		s = float(sim.grind_side)
		_poly = sim.grind_poly
		var P := _edges.polys[_poly]
		_x = sim.grind_s + _dir * ago.dot(sim.fwd)
		on = true
		near = true
		_left = 0.0
		if sim.stall:
			# (as he will sit on it: on the way there the board is turned, not what it is told against)
			_x = sim.grind_s
			E = _straight(P, _x)
			if E.basis.z.dot(Basis(sim.stall_q1).x) > 0.0:
				_dir = -_dir
				E = _straight(P, _x)
		else:
			E = _edge_frame(P, _x)
			setting = -1.0
		# (set down as it comes, and tipped when he stands; not round a bend, where its end would come down on what comes next)
		var tips: float = 0.0 if sim.stall else float(TILT.get(type, 0.0)) * smoothstep(0.05, 0.28, sim.grind_t)
		if tips > 0.0:
			for d: float in [-0.35, 0.30 + 0.14 * absf(sim.grind_v)]:
				tips *= 1.0 - smoothstep(0.02, 0.10, E.basis.z.angle_to(_edge_frame(P, _x + _dir * d).basis.z))
		tilt = lerpf(tilt, tips, 1.0 - exp(-dt / 0.040))
		base = E
	else:
		tilt = 0.0
		base = f
		setting = -1.0
		_rides = sim.state == SkaterSim.S.RIDE and _left < AFTER
		if sim.state == SkaterSim.S.AIR or _rides:
			near = _edge_by(sim, f, dt)
		if sim.state != SkaterSim.S.AIR or not near:
			_due = {}
		_ground = _rides and not near
	_side = int(s * _dir)
	if near:
		_surround()
	if _ground:
		# the road is solid too, and the board is not standing on it yet
		near = true
		E = f
		s = 1.0
		type = "5050"
		_one = ROAD_CUT
		_bent = false
		_lo = -9.0
		_hi = 9.0
	var was_pin := pin
	_lies = _plan(_here()).at if near and not _ground else MIDDLE
	pin = _lies if on else MIDDLE
	other = was != on or _between
	_between = false
	if on and was and not _fresh:
		# one edge goes on as another, or off one and onto another between two pictures
		other = _turned_about or _poly != was_poly or (base.origin - was_base.origin - base_v * dt).length() > 0.10
	stalled = on and sim.stall
	turns = Vector3.ZERO
	if other and on and not stalled:
		var d := 0.004 / maxf(absf(sim.grind_v), 1.0)
		turns = rotvec(_edge_frame(_edges.polys[_poly], _x + _dir * sim.grind_v * d).basis * base.basis.inverse()) / d
		turns *= smoothstep(24.0, 16.0, turns.length())        # (round a corner it is thrown anyway)
	if not other and not _fresh:
		base_w = (rotvec(base.basis * was_base.basis.inverse()) / maxf(dt, 1e-4)).limit_length(12.0)
	_fresh = false
	_turned_about = false
	return other or pin.distance_squared_to(was_pin) > 1e-8


static func rotvec(b: Basis) -> Vector3:
	var q := b.get_rotation_quaternion()
	var v := Vector3(q.x, q.y, q.z) * (1.0 if q.w >= 0.0 else -1.0)
	var l := v.length()
	return v * (2.0 * atan2(l, absf(q.w)) / l) if l > 1e-9 else Vector3.ZERO


## The rider's frame turns round under a board that stays: front is back now.
func turn_about() -> void:
	base.basis = base.basis * Basis(Vector3.UP, PI)
	_turned_about = true


## How far it goes on before him (m), as far as that is known.
func ahead() -> float:
	return _hi if on else 9.0


## Off an edge only a moment ago: the board is still going where it was going.
func leaving() -> bool:
	return not on and _left < AFTER


## Off it, though no picture may have shown him on it (his frame has been turned along it all the same: the board has not).
func let_go() -> void:
	_left = 0.0
	_between = not on


## At the end of a picture.
func after(sim: SkaterSim) -> void:
	base_v = sim.fwd * sim.grind_v if on else sim.vel


func _straight(P: EdgeSet.Poly, x: float) -> Transform3D:
	var t := (line_at(P, x + 0.05) - line_at(P, x - 0.05)).normalized() * _dir
	var r := t.cross(Vector3.UP)
	r = r.normalized() if r.length() > 0.05 else Vector3.RIGHT
	return Transform3D(Basis(r, r.cross(t), -t), line_at(P, x))


## How an edge runs at m, taken together over `a` to both sides (what is nearest counts most).
static func runs(P: EdgeSet.Poly, m: float, a: float) -> Vector3:
	var t := Vector3.ZERO
	var last := P.pts.size() - 2
	for k in (3 if P.closed else 1):
		var r := (k - 1) * P.length if P.closed else 0.0
		for i in range(maxi(P.cum.bsearch(m - a - r) - 2, 0), last + 1):
			var x0 := P.cum[i] + r - m
			var x1 := P.cum[i + 1] + r - m
			if x0 > a and (i > 0 or P.closed):
				break
			# (past its ends it goes on as it was)
			if not P.closed and i == 0:
				x0 = -a
			if not P.closed and i == last:
				x1 = a
			x0 = clampf(x0, -a, a)
			x1 = clampf(x1, -a, a)
			if x1 - x0 > 1e-6:
				t += (P.pts[i + 1] - P.pts[i]).normalized() * ((x1 - x0) * 0.5 / a + (sin(PI * x1 / a) - sin(PI * x0 / a)) * 0.5 / PI)
	return t.normalized()


## Where it is and how it runs under the board. It is looked at over a piece longer than the way of one picture: round a kink the board is turned,
## not thrown.
func _edge_frame(P: EdgeSet.Poly, x: float) -> Transform3D:
	var c := x
	var ax: float = PIN_AT.get(type, AXLE)
	if type in BACK:
		c = x - _dir * ax
	elif type in FRONT:
		c = x + _dir * ax
	var t: Vector3
	var o := line_at(P, c)
	if type == "5050":
		var p := line_at(P, c + _dir * AXLE)
		var q := line_at(P, c - _dir * AXLE)
		t = (p - q).normalized()
		o = (p + q) * 0.5
	else:
		# (with the weight on the back truck what is ahead of it has to come up sooner, all of it if the front one hangs beside the edge; with the
		# weight on the front one what is behind it stays up longer)
		var by := 0.0
		var a := 0.34
		match type:
			"50":
				by = 0.04
				a = 0.60
			"nose", "crook":
				by = -0.05
				a = 0.60
			"smith", "feeble":
				by = ax
				a = 0.42
		t = runs(P, c + _dir * by, a) * _dir
		if (type == "smith" or type == "feeble") and P.pts.size() > 2:
			# (down it goes when it gets there)
			var y := (runs(P, c, a) * _dir).y
			if y > t.y:
				t = Vector3(t.x, 0, t.z).normalized() * sqrt(1.0 - y * y) + Vector3(0, y, 0)
	var r := t.cross(Vector3.UP)
	r = r.normalized() if r.length() > 0.05 else Vector3.RIGHT
	var n := r.cross(t)
	if type in BACK:
		o += t * ax
	elif type in FRONT:
		o -= t * ax
	elif type != "5050":
		# the width of the deck lies on both sides of a kink: on the corner of one that bends down, over one that bends up
		var m := (line_at(P, c + _dir * 0.07) + line_at(P, c - _dir * 0.07)) * 0.5
		o = m + n * maxf((o - m).dot(n), 0.0) + r * (o - m).dot(r)
	return Transform3D(Basis(r, n, -t), o)


## The edge he is coming down on, or has just left, if the board could touch it.
func _edge_by(sim: SkaterSim, f: Transform3D, dt: float) -> bool:
	var poly := -1
	var b := f.origin + f.basis.y * UNDER
	var gone: bool = sim.last_poly >= 0 and sim.lock_cool > 0.0 and _left < AFTER
	if gone:
		poly = sim.last_poly
	elif sim.state != SkaterSim.S.AIR:
		return false
	elif sim.aim_poly >= 0:
		poly = sim.aim_poly
	elif sim.lock_air:
		var best := 0.45
		for id in _edges.near(b):
			var d := b.distance_to(Geometry3D.get_closest_point_to_segment(b, _edges.seg_a[id], _edges.seg_b[id]))
			if d < best:
				best = d
				poly = _edges.seg_poly[id]
	if poly < 0:
		return false
	var P := _edges.polys[poly]
	var best := 9.0
	var x := 0.0
	var last := P.pts.size() - 2
	for i in last + 1:
		var ab := P.pts[i + 1] - P.pts[i]
		var l := maxf(P.cum[i + 1] - P.cum[i], 1e-5)
		# (a little over its ends too: for the half of the board that is still over it)
		var along := clampf((b - P.pts[i]).dot(ab) / l, -0.45 if i == 0 else 0.0, l + (0.45 if i == last else 0.0))
		var d := b.distance_to(P.pts[i] + ab * (along / l))
		if d < best:
			best = d
			x = P.cum[i] + along
	if best > 0.55:
		return false
	var t := (line_at(P, x + 0.05) - line_at(P, x - 0.05)).normalized()
	if absf(t.y) > 0.95:
		return false
	_poly = poly
	_x = x
	_dir = 1.0 if sim.vel.dot(t) > 0.0 else -1.0
	E = _straight(P, x)
	to = E.basis
	var out := P.out_at(clampf(x, 0.0, P.length))
	if out != Vector3.ZERO:
		s = 1.0 if out.dot(E.basis.x) < 0.0 else -1.0
	elif not gone:
		s = -1.0 if (sim.takeoff_pos - P.pts[0]).dot(E.basis.x) > 0.0 else 1.0
	if not gone:
		var g := sim.lock_guess()
		if g.is_empty():
			soon = _soon(sim, P)
			# (due, and not on it yet: it will be, in one of the next ticks)
			if soon.is_empty() and _due.get("poly", -1) == poly and float(_due.t) < LATE:
				soon = {"type": _due.type, "side": _due.side, "t": float(_due.t) - dt, "x": _due.x}
			g = soon
		_due = {"type": g.type, "side": g.side, "t": g.t, "x": g.x, "poly": poly} if not g.is_empty() and float(g.t) > -LATE else {}
		type = g.type if not g.is_empty() else "5050"
		if not g.is_empty() and P.pts.size() > 2:
			to = _edge_frame(P, x + _dir * sim.vel.dot(-E.basis.z) * maxf(float(g.t), 0.0)).basis
	else:
		_due = {}
	return true


## He holds on to whatever comes, and comes down on this edge without having aimed at it (it slopes up towards him, or he asked too late for it):
## when, and what it will be.
func _soon(sim: SkaterSim, P: EdgeSet.Poly) -> Dictionary:
	if not sim._lock_on() or sim.flip_id != "" or sim.aim_poly >= 0 or sim.vert_air:
		return {}
	var b := E.basis.inverse()
	var p := b * (sim.pos - E.origin)
	var v := b * sim.vel
	var g := (b * Vector3.UP) * SkaterSim.G
	# (as if it went on straight: his wheels a hanger under it)
	var h := p.y + SkaterSim.HANGER
	var d := v.y * v.y + 2.0 * g.y * h
	if h < 0.0 or d < 0.0 or g.y < 1.0:
		return {}
	var t := (v.y + sqrt(d)) / g.y
	var x := p.x + (v.x - 0.5 * g.x * t) * t
	var along := v.z - 0.5 * g.z * t
	var end := -along * t
	if t > 0.30 or absf(x) > SkaterSim.WOOD or not P.closed and (end < (-_x if _dir > 0.0 else _x - P.length) or end > (P.length - _x if _dir > 0.0 else _x)):
		return {}
	if absf(v.z) < 0.7 or absf(v.x) > absf(v.z) * tan(deg_to_rad(SkaterSim.LOCK_ANGLE)):
		return {}
	var head := b * sim.fwd
	if Vector2(head.x, head.z).length() < 0.1 or Vector2(head.x, head.z).normalized().y > 0.34:
		return {}
	var yaw := rad_to_deg(head.angle_to(Vector3.FORWARD))
	var kind := sim.would_be(P, clampf(_x - _dir * along * t, 0.0, P.length), _dir, x, minf(yaw, 180.0 - yaw) > 58.0)
	# (further out it is taken by its nose or its tail only, by who has turned it across by then)
	if kind == "" or absf(x) > SkaterSim.DECK_SIDE and not (kind in ["noseslide", "tailslide"] and sim.slide_stick + t > SkaterSim.TURNED_TO):
		return {}
	return {"type": kind, "side": int(s), "t": t, "x": x}


## What is under the board and comes next: all the same or not; how the line bends, where it begins and ends.
func _surround() -> void:
	var P := _edges.polys[_poly]
	_one = null
	for k in range(-2, 4):
		var c := cut(_poly, roundi((_x + _dir * k * STATION) / STATION), _side)
		if k == -2:
			_one = c
		elif _one != c:
			_one = null
			break
	_lo = -9.0
	_hi = 9.0
	if not P.closed:
		_hi = P.length - _x if _dir > 0.0 else _x
		_lo = -_x if _dir > 0.0 else _x - P.length
	_bent = false
	if P.pts.size() > 2:
		_dev.clear()
		var inv := E.affine_inverse()
		var at: Array[float] = [-0.50, 0.50]
		for k in P.cum.size():
			# (round a closed one it may be the other way about)
			for r: float in ([-P.length, 0.0, P.length] if P.closed else [0.0]):
				var a := (P.cum[k] + r - _x) * _dir
				if absf(a) < 0.50:
					at.append(a)
		at.sort()
		for a in at:
			var d := inv * line_at(P, _x + _dir * a)
			_dev.append(d)
			_bent = _bent or Vector2(d.x, d.y).length() > 0.0015


## The cut so far along from the middle of the board.
func _under(t: float) -> Cut:
	if _one != null:
		return _one
	var P := _edges.polys[_poly]
	var x := _x + _dir * t
	var k := roundi(x / STATION)
	if not P.closed:
		# a look at one that lies beyond an end is for what is beyond it
		if x < 0.0:
			k = mini(k, -1)
		elif x > P.length:
			k = maxi(k, floori(P.length / STATION + 1e-4) + 1)
		else:
			k = clampi(k, 0, floori(P.length / STATION + 1e-4))
	return cut(_poly, k, _side)


# ---- the board against it -----------------------------------------------------------------------------

## Every point of the chains in the cut: how far in, how high. `A`: the board against E.
func _lay(A: Transform3D, bend: bool) -> PackedVector3Array:
	var q: PackedVector3Array = A * PTS
	var a := A.basis.x
	var f := sqrt(maxf(1.0 - a.y * a.y, 0.0001))
	var kx := a.x * a.y / f
	_thick = Vector2(kx, -f)
	var n := q.size()
	if _uu.size() != n:
		_uu.resize(n)
		_ww.resize(n)
	for i in n:
		var r := RAD[i]
		_uu[i] = s * (q[i].x + r * kx)
		_ww[i] = q[i].y - r * f
	if bend:
		var last := _dev.size() - 2
		for i in n:
			var z := q[i].z
			var k := 0
			while k < last and z < _dev[k + 1].z:
				k += 1
			var d0 := _dev[k]
			var d1 := _dev[k + 1]
			var t := clampf((d0.z - z) / maxf(d0.z - d1.z, 1e-5), 0.0, 1.0)
			_uu[i] -= s * (d0.x + (d1.x - d0.x) * t)
			_ww[i] -= d0.y + (d1.y - d0.y) * t
	return q


## How much a board has to be lifted to lie on this cut (under 0: let down). What stands beside a face does not count, nor, in a smith or a
## feeble, the truck that belongs there.
func _rise(A: Transform3D, c: Cut) -> float:
	_lay(A, false)
	var up := -9.0
	var one: bool = type == "smith" or type == "feeble"
	for i in _uu.size():
		if one and TRUCK[i] == 1 and PTS[i].z < 0.0:
			continue
		var u := _uu[i]
		var w := _ww[i]
		if u > c.c and u < c.far:
			if w > c.pw - 0.006 or (u > c.c + BESIDE and u < c.far - BESIDE):
				up = maxf(up, c.at(u) - w)
		else:
			up = maxf(up, minf(c.at(u), -0.02) - w)
		if LINK[i] == 1:
			var u0 := _uu[i - 1]
			for k in 3:
				var x: float = c.c if k == 0 else (c.far if k == 1 else c.pu)
				if (u0 - x) * (u - x) < 0.0:
					var y := _ww[i - 1] + (w - _ww[i - 1]) * (x - u0) / (u - u0)
					var hh := c.at(x)
					if y > hh - 0.07:
						up = maxf(up, hh - y)
	return up


## The turn about the edge (rad, the inside up) that brings what is further in than the contact out of the top.
func _tip_of(A: Transform3D, p: Vector2, c: Cut) -> float:
	var psi := 0.0
	var b := A
	for it in 6:
		_lay(b, false)
		var more := 0.0
		for i in _uu.size():
			var d := _uu[i] - p.x
			if d < 0.035 or _uu[i] > c.far - BESIDE:
				continue
			var v := c.at(_uu[i]) - _ww[i]
			if v > 0.0002:
				more = maxf(more, v / d)
		if more < 0.0003:
			break
		psi = minf(psi + atan(more), 0.70)
		b = _turned(A, p, psi)
	return psi


func _turned(A: Transform3D, p: Vector2, psi: float) -> Transform3D:
	var o := Vector3(s * p.x, p.y, 0)
	var r := Basis(Vector3.BACK, s * psi)
	return Transform3D(r * A.basis, o + r * (A.origin - o))


## What lies where on this cut in the grind at hand, and how the board is turned there.
class Plan:
	var p := Vector2.ZERO        # the place across the edge,
	var at := Vector3.ZERO       # what of the board lies there,
	var yaw := 0.0               # degrees,
	var pitch := 0.0
	var psi := 0.0               # and the turn about it (rad) that brings the rest out of the top
	var lies := {}               # ... and how it lies, for each fiftieth of his balance
	var room := {}               # ... and how much further it can be tipped there (degrees), for each tenth of it


func _plan(c: Cut) -> Plan:
	var key := "%s%d" % [type, int(s)]
	if c.plans.has(key):
		return c.plans[key]
	var q := Plan.new()
	q.yaw = yaw_of(type, s)
	q.p = Vector2(c.pu, c.pw)
	q.at = Vector3(0, UNDER, 0)
	var top := c.far - c.c
	var mid := Vector2((c.c + c.far) * 0.5, c.pw if c.bar else 0.0)
	if type in ACROSS:
		if top < THIN:
			q.p = mid
		else:
			# over a low kerb further in, so that the wheels outside hang clear of the road
			q.at.z = -s * clampf(OVER + (c.out + 0.130 + ROAD) * 2.7, OVER, 0.14) / sin(deg_to_rad(q.yaw))
	elif type in SLIDES:
		# the plate and the wheels hang beside it
		var z := maxf(NOSE_AT, AXLE + 0.0375 + q.p.x - c.c)
		if top < 0.15:
			# the whole of it fits beside the plate, and the board lies on its middle
			z = PLATE_OUT + 0.003 + top * 0.5
			q.p = mid
		q.at.z = z * (-1.0 if type == "noseslide" else 1.0)
		q.at.y = under(0.0, z)
	else:
		var in_by := INSIDE
		if top < 0.155:
			in_by = 0.0
			q.p = mid
		match type:
			"50":
				q.pitch = 14.0
			"nose":
				q.pitch = -14.0
			"crook":
				q.pitch = -13.0
			"smith":
				q.pitch = -13.0
				in_by = 0.022
				q.yaw = s * rad_to_deg(asin(clampf((in_by + WHEEL_OUT + 0.004 - c.c) / (2.0 * AXLE), 0.0, 0.8)))
			"feeble":
				q.pitch = -9.0
				q.yaw = -s * rad_to_deg(asin(clampf((c.far - q.p.x + WHEEL_OUT + 0.004) / (2.0 * AXLE), 0.0, 0.8)))
		q.at.z = AXLE if type in BACK else (-AXLE if type in FRONT else 0.0)
		q.at.x = -s * in_by / maxf(cos(deg_to_rad(q.yaw)), 0.5)
		q.at.y = hanger_y(q.at.x)
	for it in 6:
		var A := _posed(q, 0.0)
		q.psi = _tip_of(A, q.p, c)
		if type != "smith" and type != "feeble":
			break
		# turned until the truck that is not on the edge is beside it, all of it
		A = _turned(A, q.p, q.psi)
		A.origin.y += _rise(A, c)
		var m := _into(A, c)
		if m < 0.0004:
			break
		q.yaw += s * rad_to_deg(m / (2.0 * AXLE)) * (1.0 if type == "smith" else -1.0)
	c.plans[key] = q
	return q


func _posed(q: Plan, roll: float, more := 0.0) -> Transform3D:
	var r := Basis(Vector3.UP, deg_to_rad(q.yaw)) * Basis(Vector3.RIGHT, deg_to_rad(q.pitch + signf(q.pitch) * more)) * Basis(Vector3.BACK, deg_to_rad(roll))
	var o := Vector3(s * q.p.x, q.p.y, 0) - r * q.at
	o.z = 0.0
	return Transform3D(r, o)


## The board on this cut, told against the edge, for the grind at hand. `bal`: what his balance asks of it (-1..1).
func _lie(c: Cut, bal: float) -> Transform3D:
	var q := _plan(c)
	var more := roundi(minf(tilt, _room(c, q, bal)) * 8.0) if tilt > 0.0 else 0
	var key := roundi(bal * 50.0) * 100 + more
	if not q.lies.has(key):
		q.lies[key] = _lie_so(c, q, roundi(bal * 50.0) / 50.0, more / 8.0)
	return q.lies[key]


## How much further it may be tipped before another part of it comes down on the stone and lifts what it stands on.
func _room(c: Cut, q: Plan, bal: float) -> float:
	var b := roundi(bal * 10.0)
	if not q.room.has(b):
		var r := _rise(_put(q, b / 10.0, 0.0), c)
		var k := 0.0
		while k < 8.0 and _rise(_put(q, b / 10.0, k + 0.5), c) < maxf(r, 0.0) + 0.0012:
			k += 0.5
		q.room[b] = k
	return q.room[b]


func _put(q: Plan, bal: float, more: float) -> Transform3D:
	var across: bool = type in SLIDES
	var A := _posed(q, (-7.0 if type in ACROSS else -4.0) * bal if across else 0.0, more)
	# along an edge he leans the way he loses his balance, but not into the stone
	var lean := 0.0 if across else deg_to_rad(s * -7.0 * bal)
	var psi := q.psi + (lean if q.psi < 0.02 else maxf(lean, 0.0) * 0.6)
	if psi != 0.0:
		A = _turned(A, q.p, psi)
	return A


func _lie_so(c: Cut, q: Plan, bal: float, more := 0.0) -> Transform3D:
	var A := _put(q, bal, more)
	A.origin.y += _rise(A, c)
	if type == "smith" or type == "feeble":
		var m := _into(A, c)
		if m > 0.0005:
			A.origin.x += s * minf(m, 0.06) * (-1.0 if type == "smith" else 1.0)
			A.origin.y += _rise(A, c)
	return A


## How far the truck that is not on the edge is in it, sideways.
func _into(A: Transform3D, c: Cut) -> float:
	_lay(A, false)
	var most := 0.0
	var mid := (c.c + minf(c.far, 1.0)) * 0.5
	for i in _uu.size():
		if TRUCK[i] == 0 or PTS[i].z > 0.0 or _ww[i] > c.at(clampf(_uu[i], c.c, c.far)) - 0.001:
			continue
		if type == "smith" and _uu[i] > c.c - 0.003 and _uu[i] < mid:
			most = maxf(most, _uu[i] - (c.c - 0.003))
		elif type == "feeble" and _uu[i] < c.far + 0.003 and _uu[i] > c.c:
			most = maxf(most, c.far + 0.003 - _uu[i])
	return most


## The cut under what lies on the edge.
func _here(ahead := 0.0) -> Cut:
	return _under(clampf((-AXLE if type in BACK else (AXLE if type in FRONT else 0.0)) + ahead, _lo, _hi))


## How it would lie there, told against the edge.
func pose(bal: float) -> Transform3D:
	var c := _here()
	var A := _lie(c, bal)
	# what comes next along it and is another shape: whichever asks for more
	var d := _here(STATION)
	if d != c:
		var B := _lie(d, bal)
		if B.basis.y.y < A.basis.y.y - 0.002:
			A = B
	return A


## The board on the edge for the grind at hand, told against the base.
func goal(sim: SkaterSim) -> Transform3D:
	var A := pose(sim.bal)
	bed = 0.0
	if _bent and type in SLIDES:
		# the deck is as wide along it as it is: it lies on the bend with what comes to it first
		var up := -9.0
		_lay(A, true)
		for i in _uu.size():
			if TRUCK[i] == 0:
				var c := _one if _one != null else _under(-(A * PTS[i]).z)
				if _uu[i] > c.c and _uu[i] < c.far:
					up = maxf(up, c.at(_uu[i]) - _ww[i])
		# (on a corner between its middle and its sides too)
		var inv := A.affine_inverse()
		for k in range(1, _dev.size() - 1):
			var d := _dev[k]
			if absf(d.z) > 0.14 or (d.y - _dev[k - 1].y) / maxf(_dev[k - 1].z - d.z, 1e-4) - (_dev[k + 1].y - d.y) / maxf(d.z - _dev[k + 1].z, 1e-4) < 0.05:
				continue
			var c := _one if _one != null else _under(-d.z)
			var u := maxf(c.c, -0.40)
			while u < minf(c.far, 0.45):
				var b := inv * (d + Vector3(s * u, c.at(u + 0.0005), 0))
				if absf(b.z) < 0.40 and absf(b.x) < half_width(b.z):
					up = maxf(up, (b.y - under(b.x, b.z)) * A.basis.y.y)
				u += 0.02
		bed = clampf(up, -0.03, 0.03)
	if not type in ["noseslide", "tailslide"]:
		over = A.origin.x
	return A


## He has come up to a coping and sets it down there: from here, with that speed, turned so far against how it will lie.
func set_from(off: Vector3, off_v: Vector3, turn: Vector3, turn_v: Vector3) -> void:
	setting = 0.0
	# (on its trucks it is turned along the edge first, still against the wall, and then over on to it: what it is rolled up, and the rest)
	var r := _turn(turn)
	var up := r.y
	var roll := atan2(-up.x, up.y) if type == "5050" else 0.0
	_set = [off, off_v, turn, turn_v, roll, rotvec(Basis(Vector3.BACK, -roll) * r)]


## The way from there: on up, over the corner, and down on it. -> where its pin is, its turn, and how fast they change
func set_down(to: Vector3, dt: float) -> Array:
	setting += dt
	var a := _set_at(setting, to)
	var b := _set_at(setting + 0.001, to)
	if setting >= SET_IN:
		setting = -1.0
	return [a[0], (b[0] - a[0]) / 0.001, a[1], (b[1] - a[1]) / 0.001]


func _set_at(t: float, to: Vector3) -> Array:
	var u := clampf(t / SET_IN, 0.0, 1.0)
	var k := u * u * (3.0 - 2.0 * u)
	var h := u * (1.0 - u) * (1.0 - u) * SET_IN
	var up := maxf(float(SET_OVER[type]) - maxf(_set[1].y, 0.0) * 0.148 * SET_IN, 0.0)
	var over_it := sin(PI * pow(u, 0.8))
	var turn: Vector3 = _set[2] * (1.0 - k)
	if type == "5050":
		turn = rotvec(Basis(Vector3.BACK, float(_set[4]) * (1.0 - smoothstep(0.2, 1.0, u))) * _turn(_set[5] * (1.0 - smoothstep(0.0, 0.8, u))))
	return [(_set[0] as Vector3).lerp(to, k) + _set[1] * h + Vector3(0, up * over_it * over_it, 0), turn + _set[3] * h]


static func _turn(v: Vector3) -> Basis:
	var l := v.length()
	return Basis(v / l, l) if l > 1e-7 else Basis.IDENTITY


## A pose told against the base: in the rider's frame, and out of what is solid.
func hold(x: Transform3D, dt: float) -> Transform3D:
	if on:
		x.origin.y += bed
	else:
		_lift.x += bed
		bed = 0.0
	world = _guard(base * x, dt)
	return frame.affine_inverse() * world


const WENT := 0.05                     # s: so long after an edge has run out under him what it does is begun as it was, ...
const WENT_MOST := 56.0                # m/s2: ... by no more than that (16 mm a picture that its way is bent by)
const WENT_TURN := 110.0               # rad/s2
var _over := false                     # it was at the end of its edge
var _pops := false                     # he has jumped off it
var _went := Transform3D.IDENTITY      # as it was told last (world), how fast that went, and how far it is from where it is told now
var _went_v := Vector3.ZERO
var _went_w := Vector3.ZERO
var _went_known := false
var _behind := Vector3.ZERO
var _behind_v := Vector3.ZERO
var _behind_r := Vector3.ZERO
var _behind_w := Vector3.ZERO
var _told := Transform3D.IDENTITY


## Where an edge ends the board is its own again, on the way to its wheels: that way begins as fast as it was, not with all of its speed in one picture (a smith's board stood 5 degrees another way in the next picture, one on
## its nose was thrown 30 mm over).
func _as_it_went(w: Transform3D, dt: float) -> Transform3D:
	if on:
		# (where the ground is level with it beside its end: where a bank comes up under him that throws the board up by itself)
		_over = not stalled and not _edges.polys[_poly].closed and _hi < maxf(base_v.length(), 1.0) * dt * 1.5 + 0.02 and _end_as != "" and _end_need.length() >= 0.010
	elif _pops:
		# (he has popped off it)
		_over = false
	var out := w
	if _went_known and dt > 0.0 and dt < 0.1:
		if _behind != Vector3.ZERO or _behind_r != Vector3.ZERO:
			var e := RiderRig._ease_to(_behind, _behind_v, Vector3.ZERO, 0.035, dt, WENT_MOST)
			_behind = e[0]
			_behind_v = e[1]
			e = RiderRig._ease_to(_behind_r, _behind_w, Vector3.ZERO, 0.035, dt, WENT_TURN)
			_behind_r = e[0]
			_behind_w = e[1]
			if _behind.length() < 0.0005 and _behind_r.length() < 0.001:
				_behind = Vector3.ZERO
				_behind_r = Vector3.ZERO
			out = Transform3D(_turn(_behind_r) * w.basis, w.origin + _behind)
		if not on and _over and _left < WENT:
			var by := out.origin - (_went.origin + _went_v * dt)
			if by.length() > WENT_MOST * dt * dt:
				out.origin += by.limit_length(WENT_MOST * dt * dt) - by
				_behind = out.origin - w.origin
				_behind_v = (out.origin - _went.origin - w.origin + _told.origin) / dt
			var on_ := _turn(_went_w * dt) * _went.basis
			var r := rotvec(out.basis * on_.transposed())
			if r.length() > WENT_TURN * dt * dt:
				out.basis = (_turn(r.limit_length(WENT_TURN * dt * dt)) * on_).orthonormalized()
				_behind_r = rotvec(out.basis * w.basis.transposed())
				_behind_w = (rotvec(out.basis * _went.basis.transposed()) - rotvec(w.basis * _told.basis.transposed())) / dt
	else:
		_behind = Vector3.ZERO
		_behind_r = Vector3.ZERO
	_told = w
	return out


## As it is drawn (out of what is solid, too).
func _goes_as(w: Transform3D, dt: float) -> void:
	if _went_known and dt > 0.0 and dt < 0.1:
		_went_v = (w.origin - _went.origin) / dt
		_went_w = rotvec(w.basis * _went.basis.transposed()) / dt
	else:
		_went_v = Vector3.ZERO
		_went_w = Vector3.ZERO
	_went = w
	_went_known = true


## What it was pushed by comes back, slowly at first.
static func _fade(was: Vector2, dt: float, half := LET_GO) -> Vector2:
	var y := 1.386 / half
	var j := was.y + was.x * y
	var e := exp(-y * dt)
	var r := Vector2(e * (was.x + j * dt), e * (was.y - j * y * dt))
	return r if absf(r.x) > 1e-5 else Vector2.ZERO


## Turned about what lies there (rad, the inside up), lifted and moved out (m).
func _moved(A: Transform3D, tip: float, lift: float, out: float) -> Transform3D:
	A.origin += Vector3(-s * out, lift, 0)
	if tip == 0.0:
		return A
	var pv := A * _lies
	return _turned(A, Vector2(s * pv.x, pv.y), tip)


## Out of everything by the least that does.
func _guard(w: Transform3D, dt: float) -> Transform3D:
	# (off an end where the ground has come up it is let down as he comes round on to his wheels, not before)
	var half := LET_GO if on or _left > AFTER or _end_need.length() < 0.010 else END_DOWN
	_tip = _fade(_tip, dt, half)
	_lift = _fade(_lift, dt, half)
	_out = _fade(_out, dt, half)
	var A := E.affine_inverse() * w
	if _tip.x != 0.0 and _lies != _turned_at:
		# about another place now
		var d := A.basis * (_lies - _turned_at)
		d -= Basis(Vector3.BACK, s * _tip.x) * d
		_out.x += s * d.x
		_lift.x -= d.y
	_turned_at = _lies
	if _tip.x != 0.0 or _lift.x != 0.0 or _out.x != 0.0:
		A = _moved(A, _tip.x, _lift.x, _out.x)
	A = _before_end(A, dt)
	A = E.affine_inverse() * _as_it_went(E * A, dt)
	if near and absf(A.origin.x) < 0.62 and A.origin.y < 0.42 and A.origin.y > -0.45 and not _known(A):
		var n := _needs(A, _tip.x)
		_clean_on = _one if n == Vector3.ZERO and on and not _bent else null
		_clean = A
		_clean_as = type
		if n != Vector3.ZERO:
			A = _moved(A, n.x, n.y, n.z)
			if n.x != 0.0:
				_tip = Vector2(_tip.x + n.x, 0.0)
			if n.y != 0.0:
				_lift = Vector2(_lift.x + n.y, 0.0)
			if n.z != 0.0:
				_out = Vector2(_out.x + n.z, 0.0)
	_goes_as(E * A, dt)
	return E * A


## On its way to where the edge runs out with the ground level beside it: what hangs beside the edge has to be out of that by then. It is brought there over the last of the way,
## not in one picture.
func _before_end(A: Transform3D, _dt: float) -> Transform3D:
	# (so long before it, however fast he comes: at six metres a second 0.9 m of it are 0.15 s, and then a quarter of the way up was there in one picture, 29 to 41 mm)
	var v_ := maxf(base_v.length(), 1.0)
	if not on or stalled or _hi > maxf(0.9, (END_RISE + 0.03) * v_) or _one != null or _edges.polys[_poly].closed:
		_end_as = ""
		if on:
			_end_need = Vector3.ZERO
		return A
	var key := "%d %s %.0f %.0f" % [_poly, type, _dir, s]
	if _end_as != key:
		_end_as = key
		_end_t = clampf(_hi / v_, 0.03, END_RISE)
		# (as it would lie at the very end of it, however the edge bends until there)
		var P := _edges.polys[_poly]
		var here := [_x, E]
		_x = P.length if _dir > 0.0 else 0.0
		E = _edge_frame(P, _x)
		_surround()
		var B := A
		B.origin.z -= END_PAST
		_end_need = _needs(B, _tip.x).clamp(Vector3(-MOST_OUT, 0.0, -0.10), Vector3(MOST_IN, 0.095, 0.10)) if _one == null else Vector3.ZERO
		if _end_need.y > 0.004:
			_end_need.y += 0.007         # (and a finger's breadth: on the way there it is turned about, too)
		_x = here[0]
		E = here[1]
		_surround()
		_end_was = Vector3(_tip.x, _lift.x, _out.x)
	if _end_need.length() < 0.010:
		return A
	var w := smoothstep(_end_t, 0.040, _hi / v_)
	var want := _end_was + _end_need * w
	var by := Vector3(want.x - _tip.x if absf(want.x) > absf(_tip.x) else 0.0, maxf(want.y - _lift.x, 0.0), want.z - _out.x if absf(want.z) > absf(_out.x) else 0.0)
	if by == Vector3.ZERO:
		return A
	if by.x != 0.0:
		_tip = Vector2(_tip.x + by.x, 0.0)
	if by.y != 0.0:
		_lift = Vector2(_lift.x + by.y, 0.0)
	if by.z != 0.0:
		_out = Vector2(_out.x + by.z, 0.0)
	return _moved(A, by.x, by.y, by.z)


## Is it being lifted for that now?
func rising_for_the_end() -> bool:
	return _end_as != "" and _end_need.length() >= 0.010 and _hi / maxf(base_v.length(), 1.0) < _end_t


## On the same cut it has lain just so, and nothing of it was in anything.
func _known(A: Transform3D) -> bool:
	if _clean_on == null or _one != _clean_on or type != _clean_as or not on or _bent or _hi < 0.80 or _lo > -0.80:
		return false
	var d := (A.origin - _clean.origin)
	d.z = 0.0
	return d.length_squared() < 1e-7 and A.basis.x.distance_squared_to(_clean.basis.x) < 1e-6 and A.basis.z.distance_squared_to(_clean.basis.z) < 1e-6


## How far in (u, w) is, and the way out of it (across, up). `beside`: it belongs outside of the edge (-1) or behind it (1).
static func _in(c: Cut, u: float, w: float, beside: int) -> Vector3:
	var d := c.at(u) - w
	if d < 0.0004:
		return Vector3.ZERO
	if beside != 0 and d > 0.002:
		var b := c.away(u, w, beside)
		if b < 0.12:
			return Vector3(b, beside, 0.0) if b > 0.0006 else Vector3.ZERO
	var l := c.away(u, w, -1)
	var m := c.away(u, w, 1)
	if minf(l, m) < d:
		# nearer to a face than to the top
		if minf(l, m) < 0.0012:
			return Vector3.ZERO
		return Vector3(l, -1.0, 0.0) if l < m else Vector3(m, 1.0, 0.0)
	return Vector3(d, 0.0, 1.0) if d < 0.15 else Vector3.ZERO


## The turn about where it lies (rad), the lift and the way out (m) that bring a board out of everything, by the least that does: what is worst
## is put right first, by whatever moves it best. `tip`: so far it is turned already.
func _needs(A: Transform3D, tip: float) -> Vector3:
	var sum := Vector3.ZERO
	var pv := A * _lies
	# (it turns about where it lies; one that is not there yet, or that lies on its nose or tail, is not turned)
	var here := _here()
	var turns := 0.0
	if not _rides and not type in ["noseslide", "tailslide"]:
		turns = 100.0 * smoothstep(0.10, 0.05, absf(s * pv.x - here.pu)) * smoothstep(-0.08, -0.04, pv.y - here.pw) * lerpf(1.0, 0.06, smoothstep(0.02, 0.06, pv.y - here.pw))
	var one := 0
	var both := _rides and not _ground and type in ["noseslide", "tailslide"]
	if type == "smith" or both:
		one = -1
	elif type == "feeble":
		one = 1
	var B := A
	for again in 3:
		var q := _lay(B, _bent)
		var p0 := Vector2(s * (B * _lies).x, (B * _lies).y)
		# what is in, or nearly
		_idx.clear()
		_cs.clear()
		_cl.clear()
		# (what is high over all of it is not looked at)
		var roof := _one.roof() + 0.03 if _one != null and not _ground else 99.0
		for i in q.size():
			if _ww[i] > roof and (LINK[i] == 0 or _ww[i - 1] > roof):
				continue
			# (what is round is off it when the last of it is)
			var past := -q[i].z > _hi + RAD[i] or -q[i].z < _lo - RAD[i]
			var c := _one if _one != null else _under(-q[i].z if past else clampf(-q[i].z, _lo, _hi))
			var l := c
			var d := c.at(_uu[i]) - _ww[i]
			if _ground and d > -0.08 or _one == null and d > -0.16 and (past or _uu[i] < c.c - BESIDE):
				# on the road, beside an edge that changes, and past its ends: not what is there a hand further on, but what is there
				var r := _road_at(i, q[i])
				d = r.at(_uu[i]) - _ww[i]
				if _ground or past or d + _ww[i] < c.pw - 0.03:
					c = r
					if _ground or past:
						l = r
				else:
					d = c.at(_uu[i]) - _ww[i]
			if d > -0.03 or LINK[i] == 1 and _crosses(l, _uu[i - 1], _ww[i - 1], _uu[i], _ww[i])[0] > -0.03:
				_idx.append(i)
				_cs.append(c)
				_cl.append(l)
		if _idx.is_empty():
			break
		var got := Vector3.ZERO
		for it in 10:
			var cs := cos(got.x)
			var sn := sin(got.x)
			var px := p0.x - got.z
			var py := p0.y + got.y
			var worst := Vector3.ZERO
			var at := Vector2.ZERO
			for k in _idx.size():
				var i := _idx[k]
				var du := _uu[i] - p0.x
				var dw := _ww[i] - p0.y
				var u := px + cs * du - sn * dw
				var w := py + sn * du + cs * dw
				var besides: bool = one != 0 and TRUCK[i] == 1 and (both or PTS[i].z < 0.0)
				var v := _in(_cs[k], u, w, one if besides else 0)
				if v.x > worst.x:
					worst = v
					at = Vector2(u, w)
				if LINK[i] == 1 and not besides:
					du = _uu[i - 1] - p0.x
					dw = _ww[i - 1] - p0.y
					var x := _crosses(_cl[k], px + cs * du - sn * dw, py + sn * du + cs * dw, u, w)
					if x[0] > worst.x + 0.0005 and x[0] < 0.05:
						worst = Vector3(x[0], x[3], x[4])
						at = Vector2(x[1], x[2])
			if worst.x == 0.0:
				break
			var jt := worst.y * -(at.y - py) + worst.z * (at.x - px)
			var ks := worst.z * worst.z + 0.7 * worst.y * worst.y + turns * jt * jt
			var by := (worst.x + 0.0002) / ks
			got.y += worst.z * by
			got.z -= 0.7 * worst.y * by
			var a := clampf(tip + sum.x + got.x + turns * jt * by, -MOST_OUT, MOST_IN) - tip - sum.x
			if absf(a - got.x - turns * jt * by) > 1e-5:
				turns = 0.0         # no further than that
			got.x = a
		if got == Vector3.ZERO:
			break
		sum += got
		B = _moved(A, sum.x, sum.y, sum.z)
	return sum


## How high it is there, told against the edge.
func _high(x: float, y: float, z: float) -> float:
	if _wq.ray(E * Vector3(x, maxf(y, 0.0) + 0.16, z), E * Vector3(x, -DEEP, z)):
		return (_wq.hit_pos - E.origin).dot(E.basis.y)
	return -DEEP


## What is under (or over) one point, as a cut: as high everywhere; if the point is in the side of a step, the step.
func _road_at(i: int, q: Vector3) -> Cut:
	while _roads.size() <= i:
		_roads.append(_road())
	var c := _roads[i]
	var r := RAD[i]
	var x := q.x + s * r * _thick.x
	var y := q.y + r * _thick.y
	var h := _high(x, y, q.z)
	# (across and up as the bend has it)
	var du := _uu[i] - s * x
	var dw := _ww[i] - y
	c.u[1] = -8.9
	c.u[2] = 8.9
	c.c = -9.0
	c.far = 9.0
	c.pu = -9.0
	for k in 4:
		c.h[k] = h + dw
	if h - y > 0.012:
		for way: float in [-s, s]:
			var b := x + 0.05 * way
			var hb := _high(b, y, q.z)
			# (a little of it can still be in the road there: that is another matter)
			if hb > y + 0.012:
				continue
			var a := x
			for k in 5:
				var m := 0.5 * (a + b)
				var hm := _high(m, y, q.z)
				if hm > y + 0.012:
					a = m
				else:
					b = m
					hb = hm
			hb = minf(hb + dw, _ww[i] - 0.0005)
			if s * way < 0.0:
				c.u[1] = s * b + du
				c.u[2] = c.u[1] + 0.0001
				c.h[0] = hb
				c.h[1] = hb
				c.c = c.u[2]
				c.pu = c.c
			else:
				c.u[2] = s * b + du
				c.u[1] = c.u[2] - 0.0001
				c.h[2] = hb
				c.h[3] = hb
				c.far = c.u[1]
				c.pu = c.far
			break
	return c


## Where a piece of a chain goes over a corner: how far it is under that there, where that is, and the way out, square to it.
static func _crosses(c: Cut, u0: float, w0: float, u1: float, w1: float) -> Array:
	var r := [-9.0, 0.0, 0.0, 0.0, 1.0]
	if c.c > 8.0:
		return r
	for k in 3:
		var x: float = c.c if k == 0 else (c.far if k == 1 else c.pu)
		if (u0 - x) * (u1 - x) < 0.0:
			var y := w0 + (w1 - w0) * (x - u0) / (u1 - u0)
			var f := 1.0 / maxf(Vector2(u1 - u0, w1 - w0).length(), 1e-6)
			var up := absf(u1 - u0) * f
			var e := (c.at(x) - y) * up
			if e > r[0]:
				r = [e, x, y, -(w1 - w0) * f * signf(u1 - u0), up]
	return r
