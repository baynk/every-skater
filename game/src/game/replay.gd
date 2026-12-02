class_name Replay
extends Node3D
## A piece of what was skated, seen again from the film: from before its first trick, at any speed, forwards and backwards, picture
## by picture; filmed by somebody who stands beside it with a long lens or rolls along with it, or as it was seen, or from all round.
## Nothing of it happens and nothing of it counts: the run stands still meanwhile.

const STEP := 0.05               # seconds between the places of the path that are looked at
const LEAD := 0.9                # seconds of rolling before the first trick
const TAIL := 1.2                # and after the last
const TAIL_FALL := 2.1           # and after the fall that ended it
const LONGEST := 60.0
const HOLD := 1.0                # the last picture stands this long before it begins again
const SPEEDS := [1.0, 0.5, 0.25]
const CAMERAS := ["Filmed", "As skated", "Round him"]
const PICTURE := 1.0 / 60.0
const EYES := [0.18, 0.95, 1.45] # heights of him that have to be seen
const CLEAR := 1.5               # nothing stands nearer to the lens than this
const OVER_WATER := 0.45         # nor is there water nearer below it
const WAIT := 0.4                # seconds it stays dark at most until it is known where the first shot is filmed from
const LOOKS := 1200              # rays and spheres sent out in a picture to find where to film from, while it runs. (Counted, not timed: on a
                                 # slow Mac the same is seen as on a fast one.) One takes 1.2 us
const DARK_LOOKS := 5000         # ... and in a picture of the dark
const AHEAD_LOOKS := 600         # ... and while he still skates, or the picture stands
const PIECE := 240               # places of the way that are worked out in a picture, when there is something else to do meanwhile
const FILLS := 0.50              # of the height of the picture: somebody upright, from where somebody stands
const ROUND_IN := 3.0            # m/s: round him, the lens comes nearer no quicker than that (a trunk is seen coming)
const TIPS := [0.28, 0.75, 1.6, 4.0, 9.0]      # round him: how steeply from above, where there is no room for less

var session: Session
var on := false
var clip := {}                   # {kind, title, sub, line, t0, t1, items}
var items: Array = []            # what is done in it: {name, pts, at (seconds)}
var t0 := 0.0
var t1 := 0.0
var now := 0.0
var paused := false
var by_hand := false             # somebody goes through it while it runs: it does not run by itself meanwhile
var went := 0.0                  # how far it has gone in this picture, in its own seconds: for whatever goes with it
var speed := 0                   # which of SPEEDS
var camera := 0                  # which of CAMERAS
var shot := -1
var shots: Array = []            # {from, to, kind: skated, tripod or dolly, ...}
var dark := 0.0                  # the cut back to its beginning, 0..1
var aside_to := 0.0              # 1: he is shown right of the middle, where the page is not
var aside := 0.0
var orbit := 0.0                 # round him: from where
var water: Array = []            # {level, min: [x, z], max: [x, z]}
var tripod := Camera3D.new()
var still := 0                   # pictures since anything moved
var looks := LOOKS
var rated := 0                   # places looked at (for tests)
var _wq: WorldQuery
var _live: SkaterSim
var _was_running := false
var _held_fall := false          # a fall that was under way waits until it is over
var _held := 0.0
var _opening := false            # it has just begun, by itself, and comes out of the dark
var _wait := -1.0                # it is dark, and the first shot has no place yet: for how long
var _quiet := true               # nothing of it has been heard in the last picture
var _path := PackedVector3Array()      # every STEP from t0 - 1 to t1 + 1: where he stands
var _body := PackedVector3Array()      # ... and the middle of him
var _look := PackedVector3Array()      # ... and where a calm hand points
var _roll := PackedVector3Array()      # ... and where somebody rolls along
var _kind := PackedByteArray()
var _cuts := PackedFloat32Array()
var _planned := 0
var _ready_for := {}
var _prep := {}                  # what is being got ready: {c, h, k, eased}
var _weights := {}               # reach -> how much the places round one count
var _leg := 2.0                  # m: a sphere is sent no farther than that at once
var _fresh := true
var _rd := 3.0
var _tip := 0.28


func _init() -> void:
	tripod.near = 0.06
	tripod.far = 1200.0
	add_child(tripod)


func setup(s: Session) -> void:
	session = s
	water = s.sim.water
	look_round(get_world_3d())


func look_round(w: World3D) -> void:
	_wq = WorldQuery.new(w)


func clear() -> void:
	stop()
	_ready_for = {}
	_prep = {}
	shots = []
	clip = {}


# ---- what there is to see -------------------------------------------------------------------------

func best_clip() -> Dictionary:
	var l: Dictionary = session.run_log.best()
	return _line_clip(l, "best", "Best line") if not l.is_empty() else {}


func lost_clip() -> Dictionary:
	var l: Dictionary = session.run_log.best_lost()
	return _line_clip(l, "lost", "The one that got away") if not l.is_empty() else {}


## The last seconds of whatever has been going on.
func last_clip(secs: float) -> Dictionary:
	var f := session.film
	if f.size() < 8:
		return {}
	var b := f.last_t()
	var a := maxf(f.first_t(), b - secs)
	var its: Array = []
	for l: Dictionary in session.run_log.lines:
		its.append_array(l.items)
	if session.score.open:
		its.append_array(session.score.items)
	its = its.filter(func(i): return float(i.at) > a and float(i.at) <= b + 0.1)
	return {"kind": "last", "title": last_name(b - a), "line": {}, "t0": a, "t1": b, "items": _items_of(its)}


static func last_name(secs: float) -> String:
	var n := maxi(1, int(round(secs)))
	return "The last second" if n == 1 else "The last %d seconds" % n


func _items_of(l: Array) -> Array:
	return l.map(func(i): return {"name": i.name, "pts": int(i.pts), "at": float(i.at) + 1.0 / 120.0})


func _line_clip(l: Dictionary, kind: String, title: String) -> Dictionary:
	var f := session.film
	var its := _items_of(l.items)
	if f.size() < 8:
		return {}
	var first: float = its[0].at if not its.is_empty() else float(l.begin)
	first = minf(first, float(l.begin) + 1.0 / 120.0)
	# back from the first trick to where he still rolled, and has for a moment
	var t := first - 0.02
	var low := maxf(f.first_t(), first - 12.0)
	for c in f.cuts(low, first):
		# (nothing of the getting up of before, as far as there is room for that)
		low = maxf(low, maxf(c + 0.02, minf(f.settled(c), first - 0.30)))
	var calm := 0.0
	while t > low and calm < 0.12:
		calm = calm + PICTURE if f.kind_at(t) == 0 else 0.0
		t -= PICTURE
	var a := maxf(low, t + calm - LEAD)
	var last: float = its[-1].at if not its.is_empty() else first
	var b := last + TAIL
	if l.lost:
		b = float(l.end) + TAIL_FALL
	b = minf(b, f.last_t())
	for c in f.cuts(maxf(last, float(l.end)), b):
		b = minf(b, c - 0.03)
	if not l.lost:
		# a fall after it is not part of it
		var q := last
		while q < b:
			if f.kind_at(q) == 2:
				b = q - 0.04
				break
			q += PICTURE
	a = maxf(a, b - LONGEST)
	return {"kind": kind, "title": title, "line": l, "t0": a, "t1": b, "items": its}


# ---- getting it ready ------------------------------------------------------------------------------

## Finds the way he goes in it and cuts it up. The places to film from are looked for bit by bit (plan).
func prepare(c: Dictionary) -> bool:
	if not _can(c):
		return false
	if not prepared(c):
		_begin(c)
		while not _go_on(1 << 30):
			pass
	return true


func prepared(c: Dictionary) -> bool:
	return _ready_for.hash() == c.hash() and not shots.is_empty()


func _can(c: Dictionary) -> bool:
	return not c.is_empty() and float(c.t1) - float(c.t0) >= 0.8


## The same a piece at a time, for who has something else to do meanwhile (PIECE): `n` places of the way, worked out. True when it is ready.
func prepare_some(c: Dictionary, n := PIECE) -> bool:
	if not _can(c):
		return false
	if prepared(c):
		return true
	if _prep.get("h", 0) != c.hash():
		_begin(c)
	return _go_on(n)


func _begin(c: Dictionary) -> void:
	_prep = {"c": c, "h": c.hash(), "k": 0, "eased": false}
	_ready_for = {}
	shots = []
	clip = c
	items = c.items
	t0 = c.t0
	t1 = c.t1
	_cuts = session.film.cuts(t0, t1)
	var n := int(ceil((t1 - t0) / STEP)) + 1
	_path.resize(n)
	_body.resize(n)
	_kind.resize(n)
	_look.resize(n)
	_roll.resize(n)


## (a calmer way costs three times what a place does)
func _go_on(budget: int) -> bool:
	var f := session.film
	var n := _path.size()
	var k: int = _prep.k
	if not _prep.eased:
		while k < n and budget > 0:
			var t := minf(t0 + k * STEP, t1)
			_path[k] = f.pos_at(t)
			_body[k] = f.body_at(t)
			_kind[k] = f.kind_at(t)
			if _kind[k] == 2:
				_path[k] = _body[k] - Vector3.UP * 0.5
			k += 1
			budget -= 1
		_prep.k = k
		if k < n:
			return false
		_prep.eased = true
		k = 0
	while k < n and budget > 0:
		_look[k] = _eased(_body, k, 3.4, 8) - Vector3.UP * 0.10
		_roll[k] = _eased(_path, k, 9.0, 20)
		k += 1
		budget -= 3
	_prep.k = k
	if k < n:
		return false
	_cut_up()
	_planned = 0
	_ready_for = _prep.c
	_prep = {}
	return true


## A calmer way through the same places; never across a cut.
func _eased(p: PackedVector3Array, k: int, wide: float, reach: int) -> Vector3:
	if not _weights.has(reach):
		var g := PackedFloat64Array()
		for i in range(-reach, reach + 1):
			g.append(exp(-pow(i / wide, 2.0)))
		_weights[reach] = g
	var by: PackedFloat64Array = _weights[reach]
	var sum := Vector3.ZERO
	var w := 0.0
	var lo := 0
	var hi := p.size() - 1
	var tk := t0 + k * STEP
	for c in _cuts:
		if c <= tk + 0.001:
			lo = maxi(lo, int(ceil((c - t0) / STEP)))
		else:
			hi = mini(hi, int(floor((c - t0 - 0.001) / STEP)))
	hi = maxi(hi, lo)
	for i in by.size():
		sum += p[clampi(k + i - reach, lo, hi)] * by[i]
		w += by[i]
	return sum / w


## The shots: cut where he only rolls, every few seconds, and wherever the film itself cuts.
func _cut_up() -> void:
	shots = []
	var a := t0
	var ends := Array(_cuts)
	ends.append(t1)
	for e: float in ends:
		if e - a > 0.05:
			_cut_part(a, e)
		a = e


func _cut_part(a: float, b: float) -> void:
	var can: Array = []
	for k in range(1, _kind.size() - 1):
		var t := t0 + k * STEP
		if t > a and t < b and _kind[k] == 0 and _kind[k - 1] == 0 and _kind[k + 1] == 0:
			can.append(t)
	var cur := a
	while b - cur > 6.5:
		var pick := -1.0
		var cost := 1.0e9
		for c: float in can:
			var s := c - cur
			if s < 2.2:
				continue
			if s > 8.0 and pick >= 0.0:
				break
			var w := absf(s - 4.4) + (4.0 if b - c < 2.2 else 0.0)
			if w < cost:
				cost = w
				pick = c
		if pick < 0.0:
			break
		shots.append({"from": cur, "to": pick, "kind": "skated"})
		cur = pick
	shots.append({"from": cur, "to": b, "kind": "skated"})


func _k(t: float) -> float:
	return clampf((t - t0) / STEP, 0.0, _path.size() - 1.0)


## Along one of the ways, at a time; never across a cut.
func _on(p: PackedVector3Array, t: float) -> Vector3:
	var x := _k(t)
	var i := mini(int(x), p.size() - 1)
	var j := mini(i + 1, p.size() - 1)
	for c in _cuts:
		if absf(c - t) < STEP * 2.5:
			# near one: straight, and only with what is on this side of it
			if c > t:
				return p[i] if c <= t0 + j * STEP else p[i].lerp(p[j], x - i)
			return p[j] if c > t0 + i * STEP else p[i].lerp(p[j], x - i)
	return p[i].cubic_interpolate(p[j], p[maxi(i - 1, 0)], p[mini(j + 1, p.size() - 1)], x - i)


# ---- where to film from ----------------------------------------------------------------------------

## Looks for places, so many rays and spheres long; true when there is one for every shot (or it is known that there is none).
func plan(n: int) -> bool:
	var end := _wq.queries + n
	while _planned < shots.size():
		if not _plan_some(shots[_planned], end):
			return false
		_planned += 1
	return true


func _plan_some(s: Dictionary, end: int) -> bool:
	if not s.has("try"):
		# what it is about: the middle of the longest thing done in it
		var best := 0
		var run := 0
		var key: float = (float(s.from) + float(s.to)) * 0.5
		for i in range(int(_k(s.from)), int(_k(s.to))):
			if _kind[i] == 1:
				run += 1
				if run > best:
					best = run
					key = t0 + (i + 1 - run * 0.5) * STEP
			else:
				run = 0
		s.key = key
		var dir := _on(_path, key + 0.15) - _on(_path, key - 0.15)
		dir.y = 0.0
		s.dir = dir.normalized() if dir.length() > 0.1 else Vector3(0, 0, -1)
		var him := PackedVector3Array()
		var t: float = s.from
		while t <= float(s.to):
			him.append(_on(_path, t))
			t += STEP * 2.0
		s.him = him
		s.try = []
		# somebody who rolls along, if there is nowhere to stand
		for d: float in [2.7, 3.6]:
			for deg: float in [35.0, 65.0, 100.0, 145.0]:
				for side: float in [1.0, -1.0]:
					for h: float in [0.55, 1.15]:
						s.try.append(["dolly", d, deg * side, h])
		for r: float in [5.0, 7.5, 10.5]:
			for deg: float in [35.0, 62.0, 90.0, 118.0, 145.0]:
				for side: float in [1.0, -1.0]:
					for h: float in [0.5, 1.5, 2.6]:
						s.try.append(["tripod", r, deg * side, h])
		s.cost = 1.0e9
	while true:
		if s.has("pending"):
			var p: Dictionary = s.pending
			if not p.has("v"):
				if not _seen_on(p, s.him, end):
					return false
				if not _worth(p, float(s.cost)):
					s.erase("pending")
			else:
				match _clear_on(p, s.him, end):
					"later":
						return false
					"":
						s.cost = p.cost
						s.got = p.got
				s.erase("pending")
		elif s.try.is_empty():
			return _done_with(s)
		else:
			var c: Array = s.try.pop_back()
			rated += 1
			var p := _rate_tripod(s, c) if c[0] == "tripod" else _rate_dolly(s, c)
			if not p.is_empty():
				s.pending = p
		if _wq.queries >= end:
			return s.try.is_empty() and not s.has("pending") and _done_with(s)
	return false


func _done_with(s: Dictionary) -> bool:
	s.erase("try")
	s.erase("him")
	# (nothing is done to what is on the screen: it has it the next time it comes)
	if not on or _wait >= 0.0 or shot < 0 or not is_same(s, shots[shot]):
		_take(s)
	return true


## What has been found out about a shot is so from now on.
func _take(s: Dictionary) -> void:
	if s.has("got") and not s.has("try"):
		s.merge(s.got, true)
		s.erase("got")


## How he is seen from a place with a lens: {why: what speaks against it ("" is nothing), seen: how much of him, near, far, turn, tip}.
## `him`: where he stands, every 2 STEP. `eye`: one place, or one for each of his.
func view(eye: Variant, him: PackedVector3Array, lens: float) -> Dictionary:
	var v := _seen_from(eye, him)
	if v.why == "":
		v.why = _clear(eye, him, lens)
	return v


func _seen_from(eye: Variant, him: PackedVector3Array) -> Dictionary:
	var p := {"eye": eye}
	_seen_on(p, him, 1 << 60)
	return p.v


## The same, until so many rays and spheres have been sent out: false when it is not through with it (what `p` has been asked already is kept in it).
func _seen_on(p: Dictionary, him: PackedVector3Array, end: int) -> bool:
	var eye: Variant = p.eye
	var many: bool = eye is PackedVector3Array
	var near := 1.0e9
	var far := 0.0
	var seen := 0.0
	var all := 0
	var turn := 0.0
	var tip := 0.0
	var pan := 0.0
	var pd := Vector3.ZERO
	var row := 0
	var from := 0
	if p.has("half"):
		var h: Array = p.half
		from = h[0]
		near = h[1]
		far = h[2]
		seen = h[3]
		all = h[4]
		turn = h[5]
		tip = h[6]
		pan = h[7]
		pd = h[8]
		row = h[9]
	for i in range(from, him.size()):
		if _wq.queries >= end:
			p.half = [i, near, far, seen, all, turn, tip, pan, pd, row]
			return false
		var q: Vector3 = eye[i] if many else eye
		if _wet(q):
			p.v = {"why": "in the water"}
			return true
		var d := him[i] + Vector3.UP - q
		var l := d.length()
		near = minf(near, l)
		far = maxf(far, l)
		if l < 1.9:
			p.v = {"why": "he comes too near"}
			return true
		var hid := false
		for k in EYES.size():
			all += 1
			if _wq.ray(q, him[i] + Vector3.UP * float(EYES[k])):
				hid = hid or k > 0
			else:
				seen += 1.0
		# a post a hand beside the line of sight is in the way too
		if not hid and not _free(q, (him[i] + Vector3.UP * 0.95 - q) * 0.94, 0.09):
			hid = true
			seen -= 0.5
		row = row + 1 if hid else 0
		if row >= 3 or all - seen > 1.0 + 0.07 * EYES.size() * him.size():
			p.v = {"why": "something stands between"}
			return true
		d /= l
		tip = maxf(tip, absf(d.y))
		if pd != Vector3.ZERO:
			turn = maxf(turn, pd.angle_to(d) / (STEP * 2.0))
			pan += pd.angle_to(d)
		pd = d
	p.v = {"why": "", "seen": seen / maxi(all, 1), "near": near, "far": far, "turn": turn, "tip": tip, "pan": pan}
	return true


## A sphere goes that way and meets nothing. The engine looks at everything that lies in the box round the whole of a way: of one that goes ten
## metres slantwise through the place that is thousands of triangles, so it goes it in pieces.
func _free(p: Vector3, way: Vector3, r: float) -> bool:
	var n := maxi(1, int(ceil(way.length() / _leg)))
	for k in n:
		if _wq.sweep(p + way * (float(k) / n), way / n, r) < 1.0:
			return false
	return true


## In the water, or less than so much over it.
func _wet(p: Vector3, over := OVER_WATER) -> bool:
	return p.y < _level(p) + over


## How high the water stands there; far below everything where there is none.
func _level(p: Vector3) -> float:
	var y := -1.0e6
	for w: Dictionary in water:
		if p.x > w.min[0] and p.x < w.max[0] and p.z > w.min[1] and p.z < w.max[1]:
			y = maxf(y, float(w.level))
	return y


## Nothing in front of the lens, all the way.
func _clear(eye: Variant, him: PackedVector3Array, lens: float) -> String:
	return _clear_on({"eye": eye, "lens": lens}, him, 1 << 60)


## The same, until so many rays and spheres have been sent out: "later" when it is not through with it (what `p` has been asked already is kept in it).
func _clear_on(p: Dictionary, him: PackedVector3Array, end: int) -> String:
	var eye: Variant = p.eye
	var lens: float = p.lens
	var many: bool = eye is PackedVector3Array
	var last: Vector3 = p.get("last", Vector3.ZERO)
	var wide := deg_to_rad(lens) * 0.6
	for i in range(int(p.get("i", 0)), him.size()):
		var at_: Vector3 = eye[i] if many else eye
		var d := (him[i] + Vector3.UP * 0.8 - at_).normalized()
		if i > 0 and i < him.size() - 1 and (d.angle_to(last) < wide if not many else i % 4 != 0):
			continue
		last = d
		var why := _before_lens(at_, him[i] + Vector3.UP * 0.8, lens)
		if why != "":
			return why
		if _wq.queries >= end:
			p.i = i + 1
			p.last = last
			return "later" if i + 1 < him.size() else ""
	return ""


## What is in the picture between the lens and him that should not be: anything within CLEAR of the lens, or much of it nearer than half way.
func _before_lens(p: Vector3, at_: Vector3, lens: float) -> String:
	var to := at_ - p
	var l := to.length()
	if l < 0.1:
		return "in him"
	var f := to / l
	var r := f.cross(Vector3.UP)
	r = r.normalized() if r.length() > 0.01 else Vector3.RIGHT
	var u := r.cross(f)
	var hh := tan(deg_to_rad(lens) * 0.5)
	var hw := hh * 16.0 / 9.0
	var reach := minf(CLEAR, l - 0.7)
	var nx := maxi(3, int(ceil(2.0 * hw * reach / 0.34)))
	var ny := maxi(2, int(ceil(2.0 * hh * reach / 0.5)))
	for i in nx:
		for j in ny:
			var x := -0.96 + 1.92 * i / float(nx - 1)
			var y := -0.90 + 1.80 * j / float(ny - 1)
			var d := (f + r * (x * hw) + u * (y * hh)).normalized()
			if _wq.sweep(p, d * reach, 0.17) < 1.0 and not _ground(p):
				return "something stands before the lens"
	# what fills the picture short of him
	var front := 0
	var n := 0
	for i in 9:
		for j in 5:
			var d := (f + r * ((-0.92 + 1.84 * i / 8.0) * hw) + u * ((-0.8 + 1.6 * j / 4.0) * hh)).normalized()
			n += 1
			if _wq.ray(p, p + d * l * 0.6) and not _ground(p):
				front += 1
	if front > n * 0.10:
		return "much stands in front"
	return ""


## What was hit last is only the ground (or a low thing on it), below the lens.
func _ground(p: Vector3) -> bool:
	return _wq.hit_n.y > 0.62 and _wq.hit_pos.y < p.y - 0.12


## One place to stand: can it be stood at, is he seen from there all the way, and how well does it look?
func _rate_tripod(s: Dictionary, c: Array) -> Dictionary:
	var kp := _on(_path, s.key)
	var p: Vector3 = kp + (s.dir as Vector3).rotated(Vector3.UP, deg_to_rad(c[2])) * float(c[1])
	if not _wq.ray(Vector3(p.x, kp.y + 3.2, p.z), Vector3(p.x, kp.y - 5.0, p.z)):
		return {}
	if _wq.hit_n.y < 0.5 or _wet(_wq.hit_pos, 0.0):
		return {}
	p.y = _wq.hit_pos.y + float(c[3])
	if _wq.touch(p, 0.28) or _wq.ray(p, kp + Vector3.UP):
		return {}
	var rk := (kp + Vector3.UP - p).length()
	# the lens that makes him half of the picture at the thick of it (two fifths were "often too far": he is crouched most of the time)
	var lens := clampf(rad_to_deg(2.0 * atan(1.75 / FILLS * 0.5 / rk)), 14.0, 48.0)
	# what it can cost at best
	var ang: float = absf(c[2])
	var least := absf(ang - 62.0) / 60.0 + absf(float(c[3]) - 0.8) * 0.25
	if least >= float(s.cost):
		return {}
	return {"eye": p, "lens": lens, "least": least, "rk": rk, "got": {"kind": "tripod", "pos": p, "fov": lens}}


## Somebody rolls along with him, always on the same side.
func _rate_dolly(s: Dictionary, c: Array) -> Dictionary:
	var off: Vector3 = (s.dir as Vector3).rotated(Vector3.UP, deg_to_rad(c[2])) * float(c[1])
	var least := 0.9 + absf(absf(c[2]) - 50.0) / 70.0 + absf(float(c[1]) - 2.7) * 0.3
	if least >= float(s.cost):
		return {}
	var him: PackedVector3Array = s.him
	var eyes := PackedVector3Array()
	for i in him.size():
		var t: float = float(s.from) + i * STEP * 2.0
		var p := _on(_roll, t) + off + Vector3.UP * float(c[3])
		if _wq.touch(p, 0.24):
			return {}
		eyes.append(p)
	for i in eyes.size() - 1:
		if _wq.ray(eyes[i], eyes[i + 1]):
			return {}
	return {"eye": eyes, "lens": 56.0, "least": least, "got": {"kind": "dolly", "off": off + Vector3.UP * float(c[3]), "fov": 56.0}}


## What has been seen from there (p.v) is good enough, and better than what there is (p.cost).
func _worth(p: Dictionary, than: float) -> bool:
	var v: Dictionary = p.v
	if v.why != "":
		return false
	if p.got.kind == "tripod":
		if v.near < 2.6 or v.far > 26.0 or v.turn > 1.7 or v.seen < 0.94 or v.tip > 0.75:
			return false
		# he is wanted from the front or the side, near, low, and not far away at the ends of it
		p.cost = (1.0 - v.seen) * 14.0 + maxf(0.0, v.turn - 0.9) * 1.2 + p.least + v.far / maxf(p.rk, 1.0) * 0.45 + v.tip * 0.8
	else:
		if v.near < 2.0 or v.far > 7.0 or v.turn > 1.7 or v.seen < 0.95 or v.tip > 0.6:
			return false
		p.cost = p.least + (1.0 - v.seen) * 14.0 + maxf(0.0, v.turn - 0.7) * 1.4 + v.tip * 0.8
	p.got.seen = v.seen
	return float(p.cost) < than


# ---- showing it ------------------------------------------------------------------------------------

func start(c: Dictionary) -> bool:
	if not prepare(c):
		return false
	if not on:
		# he may be falling just now: that waits
		_held_fall = session.fall.active and session.running
		if _held_fall:
			session.hold(true)
		_live = session.sim
		_was_running = session.running
		session.film.begin_showing()
		session.sim = session.film.ghost
		session.sound.sim = session.film.ghost
		session.running = true
		session.sound.hush()
		on = true
	aside = aside_to
	restart()
	_wait = 0.0 if _planned == 0 else -1.0
	speed = 0
	_show(0.0)
	dark = 1.0
	return true


func stop() -> void:
	if not on:
		return
	on = false
	dark = 0.0
	session.film.end_showing()
	session.sim = _live
	session.sound.sim = _live
	session.running = _was_running
	if _held_fall:
		_held_fall = false
		session.hold(false)
	session.sound.hush()
	if session.cam != null:
		session.cam.make_current()


func restart() -> void:
	now = t0
	paused = false
	by_hand = false
	_held = 0.0
	_jumped()
	_opening = true


func toggle() -> void:
	if paused and now >= t1 - 0.001:
		restart()
		return
	paused = not paused
	still = 0
	_opening = false
	if paused:
		session.sound.hush()


func set_speed(i: int) -> void:
	speed = clampi(i, 0, SPEEDS.size() - 1)
	still = 0
	if speed > 0:
		session.sound.hush()


## So many pictures on, or back.
func step(n: int) -> void:
	paused = true
	seek(now + n * PICTURE)


func seek(t: float) -> void:
	now = clampf(t, t0, t1)
	_held = 0.0
	_jumped()


## Held: through it by hand, the longer the faster. `dir` -1 or 1, `held` seconds.
func scrub(dir: float, held: float) -> void:
	seek(now + dir * PICTURE * clampf(1.0 + (held - 0.3) * 3.0, 1.0, 9.0))


func next_camera() -> void:
	camera = (camera + 1) % CAMERAS.size()
	if camera == 2:
		var d := session.film.camera.origin - _on(_body, now)
		orbit = atan2(d.x, d.z)
	_fresh = true
	still = 0


func camera_name() -> String:
	return CAMERAS[camera]


func speed_name() -> String:
	return ["", "half speed", "quarter speed"][speed]


func _jumped() -> void:
	_fresh = true
	still = 0
	shot = -1
	_opening = false
	_quiet = true
	if session.sound != null:
		session.sound.hush()


## Once a drawn picture.
func update(dt: float) -> void:
	if not on:
		return
	# the places for the shots still to come; the first is looked for while it is dark, but not for long
	if _planned < shots.size():
		plan(looks if _wait < 0.0 else mini(DARK_LOOKS, looks * 4))
	if _wait >= 0.0:
		_wait += dt
		if _planned == 0 and _wait < WAIT and _opening:
			went = 0.0
			dark = 1.0
			_show(0.0, dt)
			return
		_wait = -1.0
	var was := now
	if not paused and not by_hand:
		now = minf(now + dt * float(SPEEDS[speed]), t1)
		if now >= t1:
			_held += dt
			if _held > HOLD:
				restart()
				was = now
	went = now - was
	if went > 0.0:
		still = 0
		_tell(was, now)
	else:
		still += 1
	# it comes out of the dark at its beginning and goes into it at its end, but not under somebody's hand
	if now - t0 > 0.16:
		_opening = false
	dark = clampf(1.0 - (HOLD - _held) / 0.14 if now >= t1 else 0.0, 0.0, 1.0)
	if _opening:
		dark = maxf(dark, clampf(1.0 - (now - t0) / 0.16, 0.0, 1.0))
	if paused or by_hand:
		dark = 0.0
	aside = lerpf(aside, aside_to, 1.0 - exp(-dt / 0.14))
	# stopped, the clothes come to rest in a moment, and then nothing is worked out any more
	_show(went if went > 0.0 else (0.0005 if still < 4 else 0.0), dt)
	_hear()


func _show(go: float, dt := 0.0) -> void:
	session.film.show(now, go)
	_film(dt)


## What happened meanwhile is heard (at full speed) and seen to stir the dust.
func _tell(a: float, b: float) -> void:
	var loud := speed == 0
	var fx: Object = null
	if ArtDirector.current != null and is_instance_valid(ArtDirector.current):
		fx = ArtDirector.current
	for e: Array in session.film.between(a, b):
		match e[1]:
			"e":
				if loud:
					session.sound.on_event(e[2])
				var fo: Node = (fx as Node).get_node_or_null("Follow") if fx != null else null
				if fo != null and fo.has_method("_on_event"):
					fo.call("_on_event", e[2])
			"thud":
				if loud:
					session.sound.on_thud(e[2][0], e[2][1], e[2][2])
				if fx != null and fx.get("fx") != null and float(e[2][0]) > 0.45:
					fx.fx.fell(e[2][1], e[2][0], session.film.ghost.surf)
			"board":
				if loud:
					session.sound.on_board_hit(e[2][0], e[2][1])
			"contact":
				if loud:
					session.sound.on_contact(e[2][0])


## After a stop or a jump a grind or a slide that he is in the middle of is heard again, without its beginning.
func _hear() -> void:
	var loud := speed == 0 and went > 0.0
	if loud and _quiet:
		var g := session.film.ghost
		var began: Array = []
		if g.state == SkaterSim.S.GRIND:
			began = ["lock"]
		elif g.state == SkaterSim.S.RIDE and g.slide_dir != 0:
			began = ["slide", "revert"]
		if not began.is_empty():
			var e := session.film.last_of(began, now)
			if not e.is_empty():
				session.sound.go_on(e)
	_quiet = not loud


func _pick_shot() -> void:
	var k := 0
	for i in shots.size():
		if now >= float(shots[i].from) - 0.0001:
			k = i
	if k != shot:
		shot = k
		_fresh = true
		_take(shots[k])


func _film(dt: float) -> void:
	_pick_shot()
	var s: Dictionary = shots[shot]
	var kind: String = s.kind
	if camera == 1:
		kind = "skated"
	elif camera == 2:
		kind = "round"
	match kind:
		"tripod":
			tripod.global_position = s.pos
			tripod.look_at(_on(_look, now))
			tripod.fov = _lens(s)
		"dolly":
			tripod.global_position = _on(_roll, now) + (s.off as Vector3)
			tripod.look_at(_on(_look, now))
			tripod.fov = s.fov
		"round":
			_go_round(_on(_look, now) + Vector3.UP * 0.15, dt)
		_:
			tripod.global_transform = session.film.camera
			tripod.fov = session.film.fov
	if aside > 0.001:
		var r := get_viewport().get_visible_rect().size
		tripod.rotate_object_local(Vector3.UP, atan(0.34 * aside * tan(deg_to_rad(tripod.fov) * 0.5) * r.x / maxf(r.y, 1.0)))
	if not tripod.current:
		tripod.make_current()
	_fresh = false


## Round him, as far off as there is room: beside a wall from higher up, over water from over it.
func _go_round(at_: Vector3, dt: float) -> void:
	var tip := 0.0
	var most := 0.0
	for t: float in TIPS:
		var f := _room(at_, t)
		if f > most + 0.3:
			most = f
			tip = t
		if most > 1.9:
			break
	_tip = tip if _fresh else lerpf(_tip, tip, 1.0 - exp(-dt / 0.2))
	var free := _room(at_, _tip)
	if free < 0.9 and most > free:
		_tip = tip
		free = most
	# what he comes to in the next half second: nearer in good time, not from one picture to the next (it is known where he will be)
	var soon := free
	if went > 0.0 and not _fresh:
		for k in range(1, 9):
			var h := k * 0.065
			var t := now + h * float(SPEEDS[speed])
			if t < t1:
				soon = minf(soon, _room(_on(_look, t) + Vector3.UP * 0.15, _tip) + ROUND_IN * 0.9 * h)
	if _fresh:
		_rd = free
	elif soon < _rd:
		_rd = minf(maxf(soon, _rd - ROUND_IN * dt), free)
	else:
		_rd = lerpf(_rd, soon, 1.0 - exp(-dt / 0.35))
	var p := at_ + _way(_tip) * maxf(_rd, 0.05)
	p.y = maxf(p.y, _level(p) + OVER_WATER)
	if Vector2(p.x - at_.x, p.z - at_.z).length() < 0.15:
		p += Vector3(sin(orbit), 0.0, cos(orbit)) * 0.15      # (never straight down on him)
	tripod.global_position = p
	tripod.look_at(at_)
	tripod.fov = 58.0


func _way(tip: float) -> Vector3:
	return Vector3(sin(orbit), tip, cos(orbit)).normalized()


func _room(at_: Vector3, tip: float) -> float:
	var v := _way(tip) * 3.1
	if _wq.ray(at_, at_ + v):
		v = v.normalized() * minf(3.1, at_.distance_to(_wq.hit_pos))
	return _wq.sweep(at_, v, 0.16) * v.length()


func _lens(s: Dictionary) -> float:
	var d := 0.0
	var w := 0.0
	for i in range(-6, 7, 2):
		d += (_on(_body, clampf(now + i * STEP, s.from, s.to)) - (s.pos as Vector3)).length()
		w += 1.0
	d /= w
	# a third of it a fixed lens, the rest of it kept on him
	var keep := rad_to_deg(2.0 * atan(1.75 / FILLS * 0.5 / d))
	return clampf(lerpf(float(s.fov), keep, 0.7), 9.0, 58.0)


## How much of it is done: the tricks so far, the newest last.
func done() -> Array:
	return items.filter(func(i): return i.at <= now)
