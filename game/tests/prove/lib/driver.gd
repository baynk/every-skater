extends RefCounted
## Drives one simulated skater tick by tick and watches for what must never happen.
##
## Watched every tick (see also the notes at each check): the board centre (pos + up*0.08) and the body (pos + up*0.9, in the air less what legs have
## brought the board up by) must not cross a collision
## triangle on their way from the last tick to this one; the line from shins to shoulders must not either
## (that catches thin bars between the two); no jump of more than 3 cm that the velocity does not explain and
## no event announces; no loss of more than 2 m/s, no knock and no fall without something taller than 5 cm
## within 0.4 m in front; nothing that turns him without knocking him; nothing that he goes up without a jump.

const DT := 1.0 / 120.0
const BOARD := 0.08
const FACED := 12                      # ticks in which the line of his legs, that has come to a face, can go through it
const DECK := 0.10
const BODY := 0.90
const AX_LO := 0.14
const AX_HI := 1.30
const AX_LOW_HI := 1.00
const JUMP := 0.03
const SNAP := 0.06
const APART := 0.25                     # the picture this far from where he is: not eased, misplaced
const APART_MIN := 2.5e-5               # 5 mm, squared: nothing to look at
const LOSS := 2.0
const SEE := 0.40
const VISIBLE := 0.05

const UNDER_DECK := 0.08                # what is lower than this between the trucks does not touch the deck
const OFF_TICKS := 12                   # within this long a launch ...
const OFF_GAP := 0.02                   # ... has put this much air under the wheels
const SUNK := 0.03                      # both trucks this far under the ground over them ...
const SUNK_TICKS := 6                   # ... for so long: the wheels are in it
const AXLE := 0.18
const HANG_TICKS := 6                   # in the air, velocity but no motion
const SKY := 60                         # half a second in the air and another one bend a free flight by 2.45 m, each
const SKY_BEND := 0.8                   # half of it by 0.61: bent by less than this, and by less than this ...
const SKY_HALF := 0.3                   # ... in both of them (no kick), something holds him up
const SKY_ROOM := 0.5                   # ... and he has not got away from there either
const SKY_LONGER := 300                 # ticks a run goes on that ends in the air
const SWALLOW_TICKS := 8
const SWALLOW_V := 3.3                  # legs reach 0.28 m, worth 2.34 m/s; this would take 0.55 m

# (these, whatever the thing is called)
const HIT_WHY := ["Caught in the tree", "Caught ", "Hit ", "Clipped ", "Ran into ", "Hung up", "Wedged in"]
const CLIP_WHY := ["Clipped ", "Knocked ", "Came down on ", "Ran into "]
const TURN_V := 4.5                     # m/s: faster than this ...
const TURN := 33.0                      # ... nothing turns him by this many degrees in one tick, but he is knocked by it
const KNOCK_TICKS := 6                  # (what he has been knocked by may go on turning him for so long)
const PASS_TICKS := 30                  # nor in this many, on the flat, with the hands off the stick, ...
const PASS_V := 3.0                     # ... faster than this
const PASS_FLAT := 0.985
const HANDS_OFF := 14                   # ticks until the trucks are straight after the stick was let go
const LANDED := 36                      # ticks in which a landing askew comes straight
const KERB_V := 2.7                     # m/s, all in all, that is a walk: faster nobody goes up a kerb who has not asked for it
const POP_KEPT := 24                    # ticks after POP was let go (or FLIP pressed) in which he is about to jump
const WHEELS := 0.025
const BEFORE := 0.30                    # m
const LOCK_KEPT := 13                   # ticks after LOCK was let go in which a lock still counts as asked for (0.10 s, and one)

var w                                   # world.gd
var sim: SkaterSim
var inp := SimInput.new()
var found: Array = []                   # faults of this run
var ticks := 0                          # of this run
var total_ticks := 0
var bail := ""
var events: Array = []                  # [tick, name] of this run, when wanted
var keep_events := false
var near_p := Vector3.ZERO              # closest approach to this point is measured
var near_d := 9e9
var t0 := {}                            # start of the run, for reproductions
var tape: Array = []                    # [tick, x, y, bits] when they change
var watch_axis := true
var outside := false                    # the run began outside the play area: nobody gets there
var snaps: Array = []                   # how far each landing moved the board at once, over 3 cm
var _clip_seen := false                 # what was clipped in this air could be seen
var _knock_at := -1000                  # tick in which he was last knocked
var pauses := 0                         # single ticks in the air without motion (a wall was touched)
var _off := {}                          # the wheels have just left ground that is still there: launch or hiccup?
var _still := 0
var _sunk := 0
var _lock_up := 999                     # ticks since LOCK was last down
var _pop_up := 999                      # ... and POP or FLIP
var _hands := 999                       # ticks since anything was steered
var _landed := 999
var _rode: Array = []                   # [pos, up], ticks on the ground, so far back
var _went := PackedVector3Array()       # his velocity, hands off, tick by tick
var _sky := PackedVector3Array()        # where he was in this air, tick by tick
var _v_ring: Array = []
var drops := PackedInt32Array([0, 0, 0, 0])   # how many (all runs), by the speed he rolled to the lip at: under 4 m/s, to 5, to 6.6, over (told)
var _dropping := false                   # rolling over a coping and down the wall: the game says so (drop_in) and is at it
var _faced := {}                        # a face that the line of his legs has come to, and whether it goes on through it

var _ray := PhysicsRayQueryParameters3D.new()
var _sees := false                      # (a simulation that says what is left between body and board)
var _cap := PhysicsShapeQueryParameters3D.new()
var _cap_shape := CapsuleShape3D.new()
var _space: PhysicsDirectSpaceState3D
var _fresh: Array = []                  # a skater who has done nothing yet: reset() alone leaves traces of the last run
var _seen := {}
var _last := Vector4(9, 9, -1, 0)


func setup(world, s: SkaterSim = null) -> void:
	w = world
	_space = w.space
	sim = s if s != null else SkaterSim.new()
	_sees = sim.has_method("legs_seen")
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(sim)
	_fresh = sim.save()
	_ray.collision_mask = 1
	_ray.hit_back_faces = true
	_ray.hit_from_inside = false
	_cap_shape.radius = 0.01
	_cap_shape.height = AX_HI - AX_LO
	_cap.shape = _cap_shape
	_cap.collision_mask = 1
	_cap.margin = 0.0


# ---- starting ---------------------------------------------------------------------------------

func _begin(kind: String, seed_: int) -> void:
	found = []
	_seen = {}
	events = []
	ticks = 0
	bail = ""
	near_d = 9e9
	tape = []
	_last = Vector4(9, 9, -1, 0)
	snaps = []
	_clip_seen = false
	_knock_at = -1000
	pauses = 0
	_still = 0
	_sunk = 0
	_lock_up = 999
	_pop_up = 999
	_hands = 999
	_landed = 999
	_went.clear()
	_rode.clear()
	_sky.clear()
	_off = {}
	_v_ring = []
	_dropping = false
	_faced = {}
	inp.clear()
	sim.events.clear()
	outside = not w.in_play(sim.pos, 0.5)
	t0 = {"kind": kind, "seed": seed_, "pos": sim.pos, "vel": sim.vel, "up": sim.up, "fwd": sim.fwd, "goofy": sim.goofy}


## In the air, wheels at p, flying v. `legs` (t, T, A): in the middle of an ollie, t seconds after its pop, whose legs bring the
## board up and down under him (`v` is the body's then, and `pop` what the jump was, as jumps are told).
func start_air(p: Vector3, v: Vector3, f: Vector3, seed_ := 1, legs := Vector3.ZERO, pop := SkaterSim.POP_V_MIN) -> void:
	sim.restore(_fresh)
	sim.reset(p, f, 0.0, seed_)
	sim.pos = p
	sim.up = Vector3.UP
	sim.fwd = f.slide(Vector3.UP).normalized()
	sim.vel = v
	sim.surf = "concrete"
	sim.surf_group = 0
	sim._in = inp
	inp.clear()
	sim._to_air("pop")
	sim.pop_v = pop                     # (as after a small jump: what LOCK may make of it is told from that)
	if legs.z > 0.0:
		sim.legs_t = legs.x
		sim.legs_T = legs.y
		sim.legs_A = legs.z
		sim.air_t = legs.x
		sim.vel.y += SkaterSim.legs_vel(legs.x, legs.y, legs.z)
	_begin("air", seed_)
	if legs.z > 0.0:
		t0.legs = legs
		t0.pop = pop
		t0.body = v


## Rolling on a surface with normal n, wheels at p.
func start_ride(p: Vector3, n: Vector3, f: Vector3, speed: float, seed_ := 1) -> void:
	sim.restore(_fresh)
	sim.reset(p, f if absf(f.y) < 0.99 else Vector3.RIGHT, 0.0, seed_)
	sim.pos = p
	sim.up = n
	sim.fwd = f.slide(n).normalized()
	sim.vel = sim.fwd * speed
	sim.grounded = true
	sim._contact_prev = true
	_begin("ride", seed_)


## The same start once more, to the last bit.
func start_again(s: Dictionary) -> void:
	var legs: Vector3 = s.get("legs", Vector3.ZERO)
	if s.kind == "air":
		# (what is kept is the board's speed: the body's is without what the legs do)
		var v: Vector3 = s.vel
		if legs.z > 0.0:
			v = s.body if s.has("body") else v - Vector3.UP * SkaterSim.legs_vel(legs.x, legs.y, legs.z)
		start_air(s.pos, v, s.fwd, s.seed, legs, float(s.get("pop", SkaterSim.POP_V_MIN)))
	else:
		start_ride(s.pos, s.up, s.fwd, 0.0, s.seed)
	sim.fwd = s.fwd
	sim.vel = s.vel
	sim.up = s.up
	var body: Vector3 = t0.get("body", Vector3.ZERO)
	_begin(s.kind, s.seed)
	if legs.z > 0.0:
		t0.legs = legs
		t0.pop = s.get("pop", SkaterSim.POP_V_MIN)
		t0.body = body


## Where legs have the board after k ticks of them, from t seconds after the pop on (as the simulation adds them up).
static func legs_by(k: int, legs: Vector3) -> float:
	var y := 0.0
	if legs.z > 0.0:
		for j in range(1, k + 1):
			y += SkaterSim.legs_vel(legs.x + j * DT, legs.y, legs.z) * DT
	return y


## Trunk and head are where his body is: what legs have brought the board up by in the air, they are nearer to it (and what is left of
## legs that have gone off, in a simulation that has that).
func _low() -> Vector3:
	if sim.state != SkaterSim.S.AIR:
		return Vector3.ZERO
	return Vector3.UP * (float(sim.call("legs_seen")) if _sees else sim.legs())


# ---- ticking ------------------------------------------------------------------------------------

func tick() -> void:
	var p0 := sim.pos
	var u0 := sim.up
	var v0 := sim.vel
	var s0 := sim.state
	var g0 := sim.grounded
	var o0 := sim.snap_off
	var e0 := p0 + o0
	# (in a grind pos is the line of the edge: the board lies beside it, by what its grind is, and is drawn there)
	var m0 := sim.board_mid()
	var w0 := (v0 + sim.snap_v) * DT
	var f0 := sim.fwd
	var l0 := _low()
	if inp.x != _last.x or inp.y != _last.y or inp.bits() != int(_last.z):
		_last = Vector4(inp.x, inp.y, inp.bits(), 0)
		tape.append([ticks, inp.x, inp.y, inp.bits()])
	_lock_up = 0 if inp.lock else _lock_up + 1
	_pop_up = 0 if inp.pop or inp.flip else _pop_up + 1
	_hands = 0 if inp.x != 0.0 or inp.left or inp.right else _hands + 1
	_landed += 1
	sim.tick(inp, DT)
	ticks += 1
	total_ticks += 1
	var p1 := sim.pos
	var u1 := sim.up
	var v1 := sim.vel
	var s1 := sim.state
	var l1 := _low()
	var m1 := sim.board_mid()
	var n1 := sim.drawn_mid()
	if s1 != SkaterSim.S.GRIND:
		# (who leaves it goes on from the line)
		m0 = p0
	var d := p1.distance_squared_to(near_p)
	if d < near_d:
		near_d = d
	var ev := sim.events
	if s1 == SkaterSim.S.BAIL and s0 != SkaterSim.S.BAIL:
		bail = sim.bail_why
		# (off the map, under the river's bed, is told as that)
		if w.in_play(p1, 0.5) and w.inside(p1 + u1 * 0.5) and w.inside(p1 + u1 * 0.12):
			_note("inside", {"object": "fell in there: " + bail}, s0, s1, "bail")
	if s0 == SkaterSim.S.BAIL and s1 == SkaterSim.S.BAIL:
		if not ev.is_empty():
			_take(ev)
		return
	# --- crossing
	# (in a slide the deck lies on the edge and pos, where the wheels' bottoms are, hangs below it: the deck counts)
	# (in the tick of a lock it goes over the edge's line first, and from there to where it lies beside it: up a ramp on to a coping the straight way would be through its corner)
	var locks := s1 == SkaterSim.S.GRIND and s0 != SkaterSim.S.GRIND
	_ray.from = m0 + u0 * (DECK if s0 == SkaterSim.S.GRIND else BOARD)
	_ray.to = (p1 if locks else m1) + u1 * (DECK if s1 == SkaterSim.S.GRIND else BOARD)
	var h := _space.intersect_ray(_ray)
	if h.is_empty() and locks and m1 != p1:
		_ray.from = p1 + u1 * DECK
		_ray.to = m1 + u1 * DECK
		h = _space.intersect_ray(_ray)
	if not h.is_empty():
		_crossed("board", h, u0, u1, s0, s1, ev)
	# --- the wheels over a kerb's edge through its face: up there without having jumped
	if s0 == SkaterSim.S.RIDE and s1 == SkaterSim.S.RIDE and g0 and sim.grounded:
		# (along the ground as it was a board's length before: a kerb lifts one truck after the other)
		_rode.append([p0, u0])
		while Vector3(_rode[0][0]).distance_squared_to(p0) > BEFORE * BEFORE:
			_rode.pop_front()
		if not _seen.has("went up a kerb"):
			var rp: Vector3 = _rode[0][0]
			var ru: Vector3 = _rode[0][1]
			var a := p0 - ru * ((p0 - rp).dot(ru) - WHEELS)
			var b := p1 - ru * ((p1 - rp).dot(ru) - WHEELS)
			_ray.from = a
			_ray.to = b
			h = _space.intersect_ray(_ray)
			if not h.is_empty() and absf(Vector3(h.normal).dot(ru)) < 0.3 and (b - a).dot(h.normal) < 0.0:
				# (what is met from within the ground is no kerb)
				_ray.from = p0 + u0 * (WHEELS + 0.015)
				_ray.to = a
				if _space.intersect_ray(_ray).is_empty():
					var high := _how_high(h.position, h.normal, ru)
					if high > VISIBLE + 0.005:
						_note("went up a kerb", {"high": snappedf(high, 0.001), "speed": snappedf(v0.length(), 0.01), "said": false}, s0, s1, _names(ev))
	elif not _rode.is_empty():
		_rode.clear()
	# a wallride begins with the body still coming round to the wall: not judged for 0.15 s
	var turning := s1 == SkaterSim.S.WALL and sim.wall_t < 0.15
	_ray.from = p0 + u0 * BODY - l0
	_ray.to = p1 + u1 * BODY - l1
	h = _space.intersect_ray(_ray)
	if not h.is_empty() and not turning:
		_crossed("body", h, u0, u1, s0, s1, ev)
	if watch_axis and s1 != SkaterSim.S.BAIL and not turning:
		var top := AX_LOW_HI if sim.loading or sim.since_land < 0.15 else AX_HI
		_ray.from = p1 + u1 * AX_LO
		_ray.to = p1 + u1 * top - l1
		h = _space.intersect_ray(_ray)
		if not h.is_empty():
			_crossed("legs", h, u0, u1, s0, s1, ev)
		elif p0.distance_squared_to(p1) > 0.0016 and u0.dot(u1) > 0.98:
			# moving further in a tick than a thin bar is thick
			var tall := top - AX_LO - l1.dot(u1)
			_cap.transform = Transform3D(_basis(u1), p0 + u1 * (AX_LO + tall * 0.5))
			_cap_shape.height = tall
			_cap.motion = p1 - p0
			var f := _space.cast_motion(_cap)
			if not f.is_empty() and f[0] < 1.0:
				_cap.transform.origin += _cap.motion * f[1]
				var ri := _space.get_rest_info(_cap)
				if not ri.is_empty():
					# met head on, not slid along: the centre line at that height must cross it too
					var hh := (Vector3(ri.point) - p0 - _cap.motion * f[1]).dot(u1)
					for o: float in [0.0, 0.008, -0.008]:
						_ray.from = p0 + u1 * (hh + o)
						_ray.to = p1 + u1 * (hh + o) + _cap.motion.normalized() * 0.01
						h = _space.intersect_ray(_ray)
						if not h.is_empty():
							# (the last centimetre is beyond where he is: a face that he has come to and no further is grazed)
							_ray.to -= _cap.motion.normalized() * 0.01
							var near := _space.intersect_ray(_ray).is_empty()
							_crossed("legs", h, u0, u1, s0, s1, ev, near)
							if near:
								_faced = {"h": h, "up": hh + o, "until": ticks + FACED}
							break
		if not _faced.is_empty():
			# (slowly, or in a tick of its own)
			var q := p1 + u1 * float(_faced.up) - Vector3(_faced.h.position)
			if ticks > int(_faced.until) or q.length() > 0.5:
				_faced = {}
			elif q.dot(_faced.h.normal) < -0.004:
				_crossed("legs", _faced.h, u0, u1, s0, s1, ev)
				_faced = {}
	# --- the wheels in the ground: lower than it under both trucks, for longer than it takes to roll over a corner
	var deep := _deep(p1, u1) if s1 == SkaterSim.S.RIDE and sim.grounded else 0.0
	_sunk = _sunk + 1 if deep > SUNK else 0
	if _sunk == SUNK_TICKS:
		_note("sunk", {"by": snappedf(deep, 0.001)}, s0, s1, "")
	# --- the picture: drawn at pos + snap_off, it must not go through anything either, nor be far from where he is
	var o1 := sim.snap_off
	if s1 != SkaterSim.S.BAIL and (o0.length_squared() > APART_MIN or o1.length_squared() > APART_MIN):
		if n1.distance_squared_to(m1) > APART * APART and not _seen.has("drawn apart"):
			var x := {"by": snappedf(n1.distance_to(m1), 0.001), "before": v0}
			if s1 == SkaterSim.S.WALL:
				# (how he comes to it: 90 is straight at it)
				x.wall = sim.wall_n
				for e: Dictionary in ev:
					if e.e == "wall":
						x.plant = e.get("plant", false)
						x.was = snappedf(o0.length(), 0.001)
				x.deg = snappedf(rad_to_deg(asin(clampf(-Vector3(v0.x, 0, v0.z).normalized().dot(Vector3(sim.wall_n.x, 0, sim.wall_n.z).normalized()), -1.0, 1.0))), 0.1)
			_note("drawn apart", x, s0, s1, _names(ev))
		# (as it is eased on to the line of an edge, which is where its trucks or its wood are: how it is turned and lifted over the edge beside that is the picture's, t43)
		_ray.from = e0 + u0 * (DECK if s0 == SkaterSim.S.GRIND else BOARD)
		_ray.to = p1 + o1 + u1 * (DECK if s1 == SkaterSim.S.GRIND else BOARD)
		h = _space.intersect_ray(_ray)
		if not h.is_empty():
			_crossed("drawn board", h, u0, u1, s0, s1, ev)
		_ray.from = e0 + u0 * BODY - l0
		_ray.to = p1 + o1 + u1 * BODY - l1
		h = _space.intersect_ray(_ray)
		if not h.is_empty() and not turning:
			_crossed("drawn body", h, u0, u1, s0, s1, ev)
	# --- jumps
	var dp := p1 - p0
	var dev := minf((dp - v1 * DT).length_squared(), (dp - v0 * DT).length_squared())
	var de := p1 + sim.snap_off - e0
	if s1 == SkaterSim.S.AIR and s0 == SkaterSim.S.AIR and dp.length_squared() < 4e-6 and v1.length_squared() > 1.0:
		# stopped dead in the air for a tick: one is a touch of a wall, many are a skater hanging there
		pauses += 1
		_still += 1
		if _still == HANG_TICKS:
			_note("hang", {"speed": snappedf(v1.length(), 0.01)}, s0, s1, "")
	else:
		_still = 0
		if dev > JUMP * JUMP:
			if ev.is_empty():
				_note("jump", {"by": snappedf(sqrt(dev), 0.001)}, s0, s1, "")
			elif dev > SNAP * SNAP and s1 == SkaterSim.S.RIDE and s0 == SkaterSim.S.AIR:
				_note("snap", {"by": snappedf(sqrt(dev), 0.001)}, s0, s1, "land")
		# the picture is drawn at pos + snap_off: what is eased there is not seen to jump
		# (anything between the motion it had and the motion it has now is no jump, easing included)
		var seen := (de - Geometry3D.get_closest_point_to_segment(de, w0, (v1 + sim.snap_v) * DT)).length_squared()
		if seen > JUMP * JUMP and s1 != SkaterSim.S.BAIL:
			_note("eye jump", {"by": snappedf(sqrt(seen), 0.001)}, s0, s1, _names(ev))
	# --- held up in the air: whatever his velocity says, whoever flies falls
	if s1 == SkaterSim.S.AIR:
		_sky.append(p1)
		var n := _sky.size()
		if n > SKY * 2 and n % 12 == 0 and _bend(SKY) > -SKY_BEND and _bend(SKY / 2) > -SKY_HALF and _bend(SKY / 2, SKY) > -SKY_HALF:
			var far := maxf(_sky[n - 1].distance_to(_sky[n - 1 - SKY]), _sky[n - 1].distance_to(_sky[n - 1 - 2 * SKY]))
			var what := "hang" if far < SKY_ROOM else "held up"
			if int(_seen.get(what, 0)) < 1:
				_note(what, {"for": snappedf(n * DT, 0.1), "moved": snappedf(far, 0.01), "speed": snappedf(v1.length(), 0.01)}, s0, s1, "")
	elif not _sky.is_empty():
		_sky.clear()
	# --- a lip that takes the launch away: still on the surface although the velocity pointed well off it
	# (a drop-in the game tells is what it looks like: no launch is taken, the wall is)
	for e: Dictionary in ev:
		if e.e == "drop_in":
			_dropping = true
			var sp := float(e.speed)
			drops[0 if sp < 4.0 else (1 if sp < 5.0 else (2 if sp <= 6.6 else 3))] += 1
	if _dropping and sim.drop_t < 0.0:
		_dropping = false
		_v_ring.clear()
	if s1 == SkaterSim.S.RIDE and sim.grounded and not _dropping:
		_v_ring.append(v1)
		if _v_ring.size() > SWALLOW_TICKS:
			_v_ring.pop_front()
			var off: float = _v_ring[0].dot(u1)
			if off > SWALLOW_V:
				_note("swallowed lip", {"off": snappedf(off, 0.01), "speed": snappedf(v1.length(), 0.01)}, s0, s1, "")
				_v_ring.clear()
	elif not _v_ring.is_empty():
		_v_ring.clear()
	if not _off.is_empty():
		_left_the_ground(s1)
	# --- losses
	var lost := v0.length() - v1.length()
	var knocked := false
	var landed := false
	var rattled := false
	for e in ev:
		match e.e:
			"stumble", "bail" when String(e.why).ends_with("the stairs"):
				knocked = true
				rattled = true
			"stumble":
				# clipped in the air and stumbling on landing: the cause was up there
				if not (s0 == SkaterSim.S.AIR and _clip_seen and _one_of(e.why, CLIP_WHY)):
					knocked = true
			"bail":
				if _one_of(e.why, HIT_WHY):
					knocked = true
			"land":
				landed = true
				_landed = 0
			"lock":
				if _lock_up > LOCK_KEPT:
					_note("lock unasked", {"LOCK up for": snappedf(_lock_up * DT, 0.01) if _lock_up < 999 else "ever"}, s0, s1, "lock")
				# only the speed along the edge is kept: that is what a grind is
				if sim.stall:
					if lost > LOSS:
						_note("stall stop", {"lost": snappedf(lost, 0.01)}, s0, s1, "lock")
					lost = 0.0
				else:
					lost = absf(v0.dot(sim.fwd)) - v1.length()
			"hop":
				# up a kerb: crouched or about to jump, or at a walk (the whole speed: however slanted he meets it)
				# (beside a wall it is LOCK that asks for a hop: up the wall)
				if e.get("wall", false):
					if _lock_up > LOCK_KEPT:
						_note("lock unasked", {"LOCK up for": snappedf(_lock_up * DT, 0.01) if _lock_up < 999 else "ever"}, s0, s1, "hop")
				elif _pop_up > POP_KEPT and float(e.get("h", 0.0)) > VISIBLE and v0.length() > KERB_V:
					_note("went up a kerb", {"high": snappedf(e.h, 0.001), "speed": snappedf(v0.length(), 0.01), "said": true}, s0, s1, "hop")
			"air":
				_clip_seen = false
			"bump":
				if s0 == SkaterSim.S.AIR and _visible_reason(p0, u0, v0, f0, true):
					_clip_seen = true
			"roll_off":
				# is there ground under both trucks after all? (a launch over a crest shows in what follows)
				var f1 := sim.fwd * 0.19
				if g0 and w.ground_near(p1 + f1, u1) and w.ground_near(p1 - f1, u1):
					_off = {"tick": ticks, "gap": 0.0, "pos": p1, "s0": s0, "s1": s1}
	for e in ev:
		if e.e == "stumble" or e.e == "bail":
			_knock_at = ticks
	if s0 == SkaterSim.S.RIDE and s1 == SkaterSim.S.RIDE and ticks - _knock_at > KNOCK_TICKS and v0.length_squared() > TURN_V * TURN_V and v1.length_squared() > 1.0:
		var by := rad_to_deg(v0.slide(u1).angle_to(v1))
		if by > TURN:
			_note("turned at once", {"by": snappedf(by, 0.1), "speed": snappedf(v0.length(), 0.01)}, s0, s1, _names(ev))
	# the same in passing: over a quarter of a second, when no hand steers, no slope and no landing askew turns him
	if s0 == SkaterSim.S.RIDE and s1 == SkaterSim.S.RIDE and sim.grounded and u1.y > PASS_FLAT and _hands > HANDS_OFF and _landed > LANDED and ticks - _knock_at > KNOCK_TICKS and v1.length_squared() > 1.0:
		if _went.size() > PASS_TICKS:
			_went.remove_at(0)
		_went.append(v1.slide(Vector3.UP))
		if _went[0].length_squared() > PASS_V * PASS_V:
			var by := rad_to_deg(_went[0].angle_to(_went[_went.size() - 1]))
			if by > TURN and not _seen.has("turned in passing") and not _seen.has("turned at once"):
				_note("turned in passing", {"by": snappedf(by, 0.1), "speed": snappedf(_went[0].length(), 0.01), "in": _went.size() - 1}, s0, s1, _names(ev))
	elif not _went.is_empty():
		_went.clear()
	if knocked or lost > LOSS:
		if landed and not knocked:
			# a landing takes the speed that went into the ground; only what it takes along it counts
			var vt := v0 - u1 * v0.dot(u1)
			lost = vt.length() - v1.length()
			if lost > LOSS:
				# the landing itself took it (sketchy): its own heading, not an unexplained stop
				_note("hard landing", {"lost": snappedf(lost, 0.01), "speed": snappedf(v0.length(), 0.01), "quality": sim.land_quality}, s0, s1, "land")
		elif not (rattled and _step_ahead(p1, v0)) and not _visible_reason(p0, u0, v0, f0, s0 == SkaterSim.S.AIR) and not _in_a_tree(ev, p0, u0):
			var why := ""
			for e in ev:
				why += ("," if why != "" else "") + String(e.e) + (":" + String(e.why) if e.has("why") else "")
			_note("stopped", {"lost": snappedf(lost, 0.01), "speed": snappedf(v0.length(), 0.01)}, s0, s1, why)
	if not ev.is_empty():
		_take(ev)


static func _one_of(why: String, list: Array) -> bool:
	for q: String in list:
		if why.begins_with(q):
			return true
	return false


## How far the ground is above the wheels, at the truck where it is less.
func _deep(p: Vector3, u: Vector3) -> float:
	var least := 9.0
	for k: float in [AXLE, -AXLE]:
		var c := p + sim.fwd * k
		_ray.from = c + u * 0.45
		_ray.to = c
		var h := _space.intersect_ray(_ray)
		if h.is_empty() or Vector3(h.normal).dot(u) < 0.5:
			return 0.0
		least = minf(least, (Vector3(h.position) - c).dot(u))
	return least


## Nobody skates a tree: he fell for that, and a tree is where he is (under his board, or within a forearm of it). What he fell for is what he sees.
func _in_a_tree(ev: Array, p: Vector3, u: Vector3) -> bool:
	var says := false
	for e in ev:
		says = says or e.e == "bail" and String(e.why) == "Caught in the tree"
	if not says:
		return false
	var c := p + u * 0.10
	for d: Vector3 in [-u, sim.fwd, -sim.fwd, u.cross(sim.fwd), sim.fwd.cross(u), (sim.fwd - u).normalized(), (-sim.fwd - u).normalized()]:
		var h: Dictionary = w.ray(c, c + d * 0.4)
		if not h.is_empty() and w.who(h).ends_with("/Tree"):
			return true
	return false


## How far the last 2 x n ticks of this air (up to `ago` ticks ago) bend from a straight line (m, down is minus).
func _bend(n: int, ago := 0) -> float:
	var i := _sky.size() - 1 - ago
	return _sky[i].y - 2.0 * _sky[i - n].y + _sky[i - 2 * n].y


## A launch leaves air under the wheels; a hiccup over ground that goes on comes down at once, or never leaves it.
func _left_the_ground(s1: int) -> void:
	var since: int = ticks - int(_off.tick)
	if s1 == SkaterSim.S.AIR:
		var u := sim.up
		for k: float in [0.0, 0.19, -0.19]:
			var a := sim.pos + sim.fwd * k + u * 0.16
			_ray.from = a
			_ray.to = a - u * 0.60
			var h := _space.intersect_ray(_ray)
			_off.gap = maxf(_off.gap, 0.44 if h.is_empty() else a.distance_to(h.position) - 0.16)
		if float(_off.gap) >= OFF_GAP:
			_off = {}
			return
		if since < OFF_TICKS:
			return
	elif s1 != SkaterSim.S.RIDE:
		_off = {}
		return
	_note("lost the ground", {"for": since, "gap": snappedf(_off.gap, 0.001), "at": _off.pos}, _off.s0, _off.s1, "roll_off")
	_off = {}


func _take(ev: Array) -> void:
	if keep_events:
		for e in ev:
			events.append([ticks, e])
	ev.clear()


static func _basis(u: Vector3) -> Basis:
	if u.y > 0.9999:
		return Basis.IDENTITY
	return Basis(Quaternion(Vector3.UP, u))


## Is something taller than 5 cm within 0.4 m in front (or under, when flying down at it)?
func _visible_reason(p: Vector3, u: Vector3, v: Vector3, f := Vector3.ZERO, air := false) -> bool:
	var sp := v.length()
	if sp < 0.05:
		return true
	var m := v / sp * (SEE + sp * DT)
	# bottom of the lowest ball is 5 cm over the wheels
	for q: Array in [[VISIBLE + 0.10, 0.10], [0.36, 0.14], [0.72, 0.21], [1.05, 0.17], [1.38, 0.17]]:
		var c: Vector3 = p + u * float(q[0])
		if not air and float(q[0]) < 0.2:
			# (what comes up between the trucks is ridden over until it touches the deck, 8 cm over the wheels)
			var t: Dictionary = w.rest(c, float(q[1]) + 0.02)
			if not t.is_empty():
				var at: Vector3 = t.point - p
				if at.dot(u) < UNDER_DECK and absf(at.dot(f)) < 0.2 and f.length_squared() > 0.5:
					c += u * 0.06
		if w.sweep(c, m, q[1]) < 1.0 or w.touches(c, float(q[1]) + 0.02):
			return true
	if air and f.length_squared() > 0.5:
		# coming down on a bar or on the edge of something: it is under the board, not in front, and can be seen too
		# (the board: 20 cm wide, from its wheels' bottoms, and 1.5 cm that nobody sees, to 10 cm over them; from two ticks
		# before, so that what it is in by now is met from outside: its side, its rim or a bar, never the open ground)
		var h: Dictionary = w.box_meets(Vector3(0.20, 0.115, 0.80), Basis(f.cross(u), u, -f), p + u * 0.0425 - v * DT * 2.0, v * DT * 3.6)
		if not h.is_empty() and (absf(Vector3(h.normal).dot(u)) < 0.5 or _edge_like(h.point, h.normal)):
			return true
	return false


## How high a thing with this face is over the ground in front of it.
func _how_high(p: Vector3, n: Vector3, u: Vector3) -> float:
	var out := n.slide(u).normalized()
	_ray.from = p - out * 0.03 + u * 0.30
	_ray.to = p - out * 0.03 - u * 0.05
	var top := _space.intersect_ray(_ray)
	_ray.from = p + out * 0.06 + u * 0.10
	_ray.to = p + out * 0.06 - u * 0.40
	var low := _space.intersect_ray(_ray)
	if top.is_empty() or low.is_empty():
		return 0.0
	return (Vector3(top.position) - Vector3(low.position)).dot(u)


## A step down right in front of him.
func _step_ahead(p: Vector3, v: Vector3) -> bool:
	var d := Vector3(v.x, 0, v.z).normalized()
	for x: float in [0.1, 0.2, 0.3, 0.45]:
		var a := p + d * x
		_ray.from = a + Vector3.UP * 0.3
		_ray.to = a - Vector3.UP * 0.6
		var h := _space.intersect_ray(_ray)
		if h.is_empty() or p.y - float(h.position.y) > VISIBLE:
			return true
	return false


## Does the surface at p (normal n) end within 10 cm in some direction? (a bar, a rim, a corner; never plain ground or wall)
func _edge_like(p: Vector3, n: Vector3) -> bool:
	var a := n.cross(Vector3(0.31, 0.21, 0.93)).normalized()
	var b := n.cross(a)
	for k in 8:
		var q := p + (a * cos(TAU * k / 8.0) + b * sin(TAU * k / 8.0)) * 0.10
		if w.clear(q + n * 0.06, q - n * 0.05):
			return true
	return false


func _crossed(what: String, h: Dictionary, u0: Vector3, u1: Vector3, s0: int, s1: int, ev: Array, near := false) -> void:
	if int(_seen.get(what, 0)) >= 2 or near and int(_seen.get("near " + what, 0)) >= 2:
		return
	var graze := near
	if near:
		# (told twice at the most, and not in the way of what goes through)
		_seen["near " + what] = int(_seen.get("near " + what, 0)) + 1
	if what.ends_with("board"):
		# 3 cm higher and it would have been free: wheels over a lip, not through a thing
		_ray.from += Vector3.UP * 0.03
		_ray.to += Vector3.UP * 0.03
		graze = _space.intersect_ray(_ray).is_empty()
	var names := _names(ev)
	var swing := rad_to_deg(u0.angle_to(u1))
	var top := told(w.who(h), what, w.above_the_ground(h.position)) if not w._rolled.is_empty() else ""
	if top != "":
		_seen[what] = int(_seen.get(what, 0)) + 1
	_note(top + ("graze " if graze else "through ") + what, {"object": w.who(h), "at": h.position, "n": h.normal, "swing": snappedf(swing, 0.1), "high": snappedf((h.position - sim.pos).dot(u1), 0.01)}, s0, s1, names)
	if near and top == "":
		_seen[what] = int(_seen.get(what, 0)) - 1


## Main, Nov 27: trunks have to be proof for body and board; a leg or a picture in a tree's top, so high over the ground that nobody is there, is told by a word of its own.
const TREE_TOP := 2.5

static func told(who: String, what: String, high: float) -> String:
	return "tree's top: " if who.ends_with("/Tree") and high >= TREE_TOP and not what in ["board", "body"] else ""


static func _names(ev: Array) -> String:
	var s := ""
	for e in ev:
		s += ("," if s != "" else "") + String(e.e)
	return s


func _note(check: String, d: Dictionary, s0: int, s1: int, names: String) -> void:
	var slot := check.trim_prefix("through ").trim_prefix("graze ")
	_seen[slot] = int(_seen.get(slot, 0)) + 1
	d.check = check
	d.tick = ticks
	d.state = "%s>%s" % [SkaterSim.S.keys()[s0], SkaterSim.S.keys()[s1]]
	d.events = names
	d.pos = sim.pos
	d.vel = sim.vel
	found.append(d)


## After a run: where did it end?
func finish() -> void:
	if sim.state != SkaterSim.S.BAIL:
		var mid := sim.pos + sim.up * 0.5
		if w.below_world(sim.pos, sim.up):
			# nothing under the map is one thing, over the edge of the map another
			if w.in_play(sim.pos, 0.0):
				_note("below", {}, sim.state, sim.state, "")
			else:
				var over: float = w.above_the_ground(t0.pos)
				_note("off the map", {"began_over_the_ground": snappedf(over, 0.01) if over < 1e6 else 999.0}, sim.state, sim.state, "")
		elif w.inside(mid) and w.inside(sim.pos + sim.up * 0.12):
			_note("inside", {}, sim.state, sim.state, "")


# ---- players ------------------------------------------------------------------------------------

## Random hands: something changes on about every second rendered frame.
static func mash(i: SimInput, rng: RandomNumberGenerator, first := false) -> void:
	if first:
		i.x = [-1.0, 0.0, 0.0, 1.0][rng.randi() & 3]
		i.y = [-1.0, 0.0, 1.0, 1.0][rng.randi() & 3]
		i.set_bits(rng.randi() & rng.randi() & 127)
		return
	if rng.randf() < 0.5:
		return
	match rng.randi() % 4:
		0:
			i.x = [-1.0, -0.5, 0.0, 0.5, 1.0][rng.randi() % 5]
		1:
			i.y = [-1.0, 0.0, 1.0][rng.randi() % 3]
		_:
			i.set_bits(i.bits() ^ (1 << (rng.randi() % 7)))


## Run for n ticks. mode: "neutral", "mash", "fwd". fps: how often hands can change.
func run(n: int, mode: String, fps: int, rng: RandomNumberGenerator = null, stop_after_bail := 2) -> void:
	var per := int(120.0 / fps)
	var left := -1
	for k in n:
		if k % per == 0:
			if mode == "mash":
				mash(inp, rng, k == 0)
			elif mode == "fwd":
				inp.y = 1.0
		tick()
		if bail != "":
			if left < 0:
				left = stop_after_bail
			left -= 1
			if left < 0:
				break
	# still up there? hands off, and see whether he comes down
	if sim.state == SkaterSim.S.AIR:
		inp.clear()
		for k in SKY_LONGER:
			tick()
			if sim.state != SkaterSim.S.AIR:
				break


func repro(extra := {}) -> Dictionary:
	var r := t0.duplicate()
	r.tape = tape.duplicate(true)
	r.ticks = ticks
	for k in extra:
		r[k] = extra[k]
	return r
