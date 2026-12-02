extends RefCounted
## Watches one skater tick by tick for what must never happen to him, whatever he is doing: through anything solid
## (riding, flying, grinding, on a wall, stumbling, lying, getting up), inside anything, without ground under him,
## under the lowest ground or out of the place, put down in or under something after a fall.
##
##   g.begin()                       before a start of one's own
##   g.before(); sim.tick(inp, dt); g.after()      every tick
##
## What is watched: three points of the body (board, hips, head) must not cross a surface between ticks, those where his
## height says; a rider on the ground has ground within reach; a fallen body's middle does not cross anything either;
## it stays 5 cm from everything and lies on something at the end; after a fall he stands free, and is not put inside anything.

const DT := 1.0 / 120.0
const BOARD := 0.09                     # above the wheels' bottoms, the middle of the board
const DECK := 0.10                      # ... on an edge, where the deck is
const ROLL := 0.12                      # ... and rolling, over any lip
const HIPS := 0.80
const LIE := 0.30                       # the middle of somebody who lies
const TALL := 1.6                       # a head that is up, drawn: told apart from the simulation's own
const ROOM := 1.45                      # what somebody who is put down must have over him
const REACH := 0.45                     # the ground below whoever is on it
const TURN := 0.94                      # (a head that is thrown round by a quarter turn in a tick goes through nothing)
const UNDER := 0.3                      # below the lowest of the level
const CORNER := 0.05                     # so far through the corner of an edge the middle of a board may go that tips over it
const CLEAR := 0.049                     # the middle of somebody who lies stays so far from everything
const END := int((SkaterSim.DOWN_T - 0.05) * 120.0)      # ticks: as long as he lies, by himself
const LATE := 5                          # ... and so many later he is looked at once more, when it lay on nothing then
const HUNG := 48                         # ticks in which a body has not moved at all although nothing is under it
const GONE := 8                         # ticks without any ground, riding on it
const ACROSS := 6                       # ticks in which a surface lies across him, between his board and his head: he is seen in it
const LIMIT := 2                        # events of one kind that are kept in one run
const EVERY := 12                       # ticks between looks at the rarer things

var w
var sim: SkaterSim
var space: PhysicsDirectSpaceState3D
var events: Array = []
var ticks := 0
var counts := {}

var _ray := PhysicsRayQueryParameters3D.new()
var _p0 := Vector3.ZERO
var _u0 := Vector3.UP
var _s0 := 0
var _v0 := Vector3.ZERO
var _h0 := 1.38
var _l0 := Vector3.ZERO                 # ... and how much lower trunk and head were in the air
var _sees := false                      # (a simulation that says what is left between body and board)
var _was_grounded := false
var _gap := 0
var _out := 0
var _inside := 0
var _across := 0
var _log := []                           # what has been said in the last half second: [tick, names]
var _tick_bail := 0
var lay_on := ""                         # what he lay on when he had lain as long as he does: ground, water, nothing (or he was still flying)
var _feet := Vector3.ZERO                # just off what he was on when he fell
var _m0 := Vector3.ZERO
var _ma := Vector3.ZERO                  # ... where it was 12 ticks and 6 ticks before he has lain as long as he does
var _mb := Vector3.ZERO
var _mc := Vector3.ZERO                  # ... and six and three ticks before the second look
var _md := Vector3.ZERO
var _late := false                       # it lay on nothing at the first look, and has not been looked at again
var _close := 0
var _hung := 0                           # ticks in which somebody who lies has not moved by half a millimetre


func setup(world, s: SkaterSim) -> void:
	w = world
	sim = s
	_sees = sim.has_method("legs_seen")
	space = w.space
	_ray.collision_mask = 1
	_ray.hit_back_faces = true
	_ray.hit_from_inside = false


## A new start: nothing that was before it counts.
func begin() -> void:
	ticks = 0
	events = []
	counts = {}
	_gap = 0
	_out = 0
	_inside = 0
	_across = 0
	_log = []
	_tick_bail = 0
	_hung = 0
	_late = false


func before() -> void:
	_p0 = sim.pos
	_u0 = sim.up
	_s0 = sim.state
	_v0 = sim.vel
	_h0 = sim.head
	_l0 = _low(_s0)
	_m0 = middle()
	_was_grounded = sim.grounded


func after() -> void:
	ticks += 1
	var ev := sim.events
	var p := sim.pos
	var u := sim.up
	var s := sim.state
	if not ev.is_empty():
		_log.append([ticks, _names(ev)])
		while _log.size() > 12 or ticks - int(_log[0][0]) > 60:
			_log.pop_front()
	if _s0 == SkaterSim.S.BAIL and s == SkaterSim.S.BAIL:
		_lying(p)
	elif _s0 == SkaterSim.S.BAIL:
		if _late:
			_on_nothing()
		# (he has got up: not a way he went)
		_stood(p, u, ev)
		_gap = 0
	elif s == SkaterSim.S.BAIL:
		_fell(p, u)
	else:
		_moved(p, u, s, ev)
	if s == SkaterSim.S.BAIL:
		_across = 0
	else:
		_in_something(p, u, s)
	_look(p, u, s)


# ---- what he is crossed by ------------------------------------------------------------------------

func _moved(p: Vector3, u: Vector3, s: int, ev: Array) -> void:
	var board0 := _deck(_s0)
	var board1 := _deck(s)
	var up_flip := _u0.dot(u)
	var wall_new := (_s0 == SkaterSim.S.WALL or s == SkaterSim.S.WALL) and sim.wall_t < 0.15
	# (a kerb gone up, as a jump says: the board goes over its edge)
	var hopped := _said(ev, "hop") or _said(ev, "lift")
	if p.distance_squared_to(_p0) > 1e-10 and not hopped:
		_cross("board", _p0 + _u0 * board0, p + u * board1, s, ev)
	if up_flip > TURN and not wall_new:
		var l := _low(s)
		_cross("hips", _p0 + _u0 * _hips(_h0) - _l0, p + u * _hips(sim.head) - l, s, ev)
		_cross("head", _p0 + _u0 * _h0 - _l0, p + u * sim.head - l, s, ev)
		# (as main's order has it, 1.6 m up: only while the simulation has him standing as tall as he goes)
		if _h0 > 1.3 and sim.head > 1.3:
			_cross("1.6 m", _p0 + _u0 * TALL - _l0, p + u * TALL - l, s, ev)
	# ground under whoever is on it
	if s == SkaterSim.S.RIDE and sim.grounded:
		if _ground(p, u, sim.fwd):
			_gap = 0
		else:
			_gap += 1
			if _gap == GONE:
				_note("no ground under him", {"air": REACH}, s)
	else:
		_gap = 0


## Does a surface lie across the line from over his board to his head, for longer than a moment? (what he has turned into, or stands in:
## no point of him has to have crossed it on its way)
func _in_something(p: Vector3, u: Vector3, s: int) -> void:
	_ray.from = p + u * LIE
	_ray.to = p + u * maxf(sim.head - 0.05, LIE + 0.2) - _low(s)
	var h := space.intersect_ray(_ray)
	if h.is_empty():
		_across = 0
		return
	_across += 1
	if _across == ACROSS:
		_note("across something", {"hit": w.who(h), "n": h.normal, "deep": snappedf((h.position as Vector3).distance_to(_ray.to), 0.01)}, s)


## Is there ground within reach under the board: its middle, a truck, or one side of it? (a board over an edge hangs there on one)
func _ground(p: Vector3, u: Vector3, f: Vector3) -> bool:
	var fw := f.slide(u)
	if fw.length() < 0.1:
		fw = u.cross(Vector3.RIGHT)
	fw = fw.normalized()
	var side := fw.cross(u)
	for o: Vector3 in [Vector3.ZERO, fw * 0.20, fw * -0.20, side * 0.10, side * -0.10]:
		_ray.from = p + o + u * 0.30
		_ray.to = p + o - u * REACH
		if not space.intersect_ray(_ray).is_empty():
			return true
	return false


## How far above the wheels the middle of the board is taken. A board that rolls over a lip has the lip that far up between its
## trucks before it is hung up on (program A's question); through it he is when the deck's middle is.
func _deck(s: int) -> float:
	return DECK if s == SkaterSim.S.GRIND else (ROLL if s == SkaterSim.S.RIDE else BOARD)


## Trunk and head are where his body is: what legs have brought the board up by in the air, they are nearer to it (and what is left of
## legs that have gone off, in a simulation that has that).
func _low(s: int) -> Vector3:
	if s != SkaterSim.S.AIR:
		return Vector3.ZERO
	return Vector3.UP * (float(sim.call("legs_seen")) if _sees else sim.legs())


## Hips: no higher than the head less a little.
func _hips(head: float) -> float:
	return minf(HIPS, head - 0.15)


func _cross(what: String, a: Vector3, b: Vector3, s: int, ev: Array) -> void:
	if a.distance_squared_to(b) < 1e-10:
		return
	_ray.from = a
	_ray.to = b
	var h := space.intersect_ray(_ray)
	if h.is_empty():
		return
	if what == "board" and _corner(h, a, b):
		counts["cut a corner"] = int(counts.get("cut a corner", 0)) + 1
		return
	_note("went through: " + what, {"hit": w.who(h), "n": h.normal, "at_hit": h.position, "moved": snappedf(a.distance_to(b), 0.001)}, s, _names(ev))


## In at one face of a corner and out at the other, and less than 5 cm of the way inside: an edge the board tips over, nothing it goes
## through (what it goes through has faces that look opposite ways, and who is still inside meets the same face again).
func _corner(h: Dictionary, a: Vector3, b: Vector3) -> bool:
	_ray.from = b
	_ray.to = a
	var o := space.intersect_ray(_ray)
	if o.is_empty():
		return false
	var d := (h.position as Vector3).distance_to(o.position)
	return d > 1e-4 and d < CORNER and (h.normal as Vector3).dot(o.normal) > -0.5


## Somebody who lies: the middle of his body is a ray away from where it was, it keeps clear of everything, and in the end it lies on
## something (or in the water).
func _lying(p: Vector3) -> void:
	var a := _m0
	var b := middle()
	_tick_bail += 1
	if a.distance_squared_to(b) > 1e-8 or _tick_bail == 1:
		_ray.from = a
		_ray.to = b
		if _tick_bail == 1:
			# (from the wheels, off what he was on, to where the body is: on something steep the point over the wheels lies on its face)
			_ray.from = _feet
			_ray.to = b + (_feet - b).limit_length(0.02)
		var h := space.intersect_ray(_ray)
		if not h.is_empty():
			_note("lying: went through", {"hit": w.who(h), "n": h.normal, "at_hit": h.position, "speed": snappedf(sim.vel.length(), 0.01), "after": _tick_bail, "why": sim.bail_why}, sim.state)
	if w.touches(b, CLEAR):
		_close += 1
		if _close == 1:
			_note("lying: within 5 cm of something", {"after": _tick_bail, "why": sim.bail_why, "hit": _touching(b)}, sim.state)
	if _tick_bail % EVERY == 0:
		_inside = _inside + 1 if w.inside(b) else 0
		if _inside == 3:
			_note("lying: inside something", {"after": _tick_bail, "why": sim.bail_why}, sim.state)
	# held up where nothing is under him: who falls falls
	_hung = _hung + 1 if a.distance_squared_to(b) < 2.5e-7 else 0
	if _hung == HUNG and not _held(b) and not w.in_water(p):
		_note("lying: held up", {"speed": snappedf(sim.vel.length(), 0.01), "why": sim.bail_why}, sim.state)
	if _tick_bail == END - 12:
		_ma = b
	elif _tick_bail == END - 6:
		_mb = b
	if _tick_bail == END:
		# (thrown up high enough he may still be flying; or he has slid off something just now: he falls as a stone does)
		var pull := ((b - _mb) - (_mb - _ma)).y / (36.0 * DT * DT)
		lay_on = "water" if w.in_water(p) else ("ground" if _held(b) else ("flying" if a.distance_to(b) > 2.5 * DT or pull < -6.0 else "nothing"))
		# (just coming over a corner he does not fall as a stone yet: a moment later he does)
		_late = lay_on == "nothing"
	elif _late and _tick_bail == END + LATE:
		var pull := ((b - _md) - (_md - _mc)).y / (9.0 * DT * DT)
		if w.in_water(p) or _held(b) or pull < -6.0:
			lay_on = "water" if w.in_water(p) else ("ground" if _held(b) else "flying")
			_late = false
		else:
			_on_nothing()
	if _tick_bail == END + LATE - 6:
		_mc = b
	elif _tick_bail == END + LATE - 3:
		_md = b


func _on_nothing() -> void:
	_late = false
	_note("lying: on nothing after 2.5 s", {"speed": snappedf(sim.vel.length(), 0.01), "why": sim.bail_why}, sim.state)


## The middle of the body of somebody who has fallen (the simulation's own, if it has one: over the wheels it lies on what is steep).
func middle() -> Vector3:
	var off = sim.get("bail_off")
	return sim.pos + (off if off is Vector3 else Vector3.UP * LIE)


## What a small ball there touches.
func _touching(c: Vector3) -> String:
	for k in 14:
		var d := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * k / 8.0)
		if k >= 8:
			d = ([Vector3.UP, Vector3.DOWN, Vector3(1, 1, 0), Vector3(-1, 1, 0), Vector3(0, -1, 1), Vector3(0, -1, -1)] as Array[Vector3])[k - 8].normalized()
		var h: Dictionary = w.ray(c, c + d * 0.09)
		if not h.is_empty():
			return w.who(h)
	return ""


## Does anything bear what lies there: ground under its middle, or under it to one side something that is not a wall?
func _held(c: Vector3) -> bool:
	_ray.from = c
	_ray.to = c - Vector3.UP * (LIE + REACH)
	if not space.intersect_ray(_ray).is_empty():
		return true
	for out: float in [0.36, 1.0]:
		for k in 8:
			var d := Vector3(out, -1.0, 0.0).rotated(Vector3.UP, TAU * k / 8.0).normalized()
			_ray.to = c + d * 0.45
			var h := space.intersect_ray(_ray)
			if not h.is_empty() and absf(h.normal.y) > 0.3 and (h.position as Vector3).distance_to(c) < 0.36:
				return true
	return false


func _fell(p: Vector3, u: Vector3) -> void:
	_tick_bail = 0
	_inside = 0
	_hung = 0
	_close = 0
	_late = false
	# (on an edge the wheels hang beside it, below its top: from where the deck is)
	_feet = p + u * (0.12 if _s0 == SkaterSim.S.GRIND else 0.06)
	lay_on = ""
	# (the fall begins where he was: the middle and the feet, inside nothing)
	if w.inside(p + u * 0.12) and w.inside(p + u * 0.5):
		_note("fell while inside something", {"why": sim.bail_why}, sim.state)


## He has been made to fall between two ticks.
func fell() -> void:
	_fell(sim.pos, sim.up)


## He has been put somewhere (practice, R): the same must hold as after a fall.
func placed() -> void:
	_p0 = sim.pos
	_u0 = sim.up
	_s0 = sim.state
	_h0 = sim.head
	_l0 = Vector3.ZERO
	_stood(sim.pos, sim.up, [], "put back")


## He has got up (or been put back). That must leave him standing on ground, with nothing in him.
func _stood(p: Vector3, u: Vector3, ev: Array, how := "got up") -> void:
	var bad := []
	if not _ground(p, u, sim.fwd):
		bad.append("no ground under him")
	for h: float in [0.30, 0.8, 1.3]:
		if w.inside(p + u * h):
			bad.append("inside something at %.1f m" % h)
	if not w.stands(p, u):
		bad.append("not free to stand")
	else:
		# (a roof so low that he is put down under it: the simulation's own height when it looks for a place)
		var roof: Dictionary = w.ray(p + u * 0.30, p + u * ROOM)
		if not roof.is_empty():
			bad.append("under something %.2f m up" % (float(roof.position.y) - p.y))
			bad.append(w.who(roof))
	if w.below_world(p, u):
		bad.append("below the world")
	if not w.in_play(p, 1.0) and not w.in_water(p) and not w.over_water(p):
		bad.append("outside the place")
	if not bad.is_empty():
		_note(how + ": " + bad[0], {"all": bad, "far": _far(ev)}, sim.state)


func _far(ev: Array) -> bool:
	for e: Dictionary in ev:
		if e.e == "respawn":
			return bool(e.get("far", false))
	return false


# ---- looked at now and then ---------------------------------------------------------------------

func _look(p: Vector3, u: Vector3, s: int) -> void:
	if ticks % EVERY != 0:
		return
	# (somebody who lies has no up of his own: what is looked from is above the point that lies on the ground)
	# (nothing is under whoever is out of the place: that is told below)
	if w.in_play(p, 0.0) and (p.y < w.lo.y - UNDER or w.void_below(middle() if s == SkaterSim.S.BAIL else p + u * 0.3)):
		_note("below the world", {"y": snappedf(p.y, 0.01)}, s)
	# out of the place, and not where water is
	_out = _out + 1 if not w.in_play(p, 0.6) and not w.in_water(p) and not w.over_water(p) else 0
	if _out == 3:
		_note("out of the place", {}, s)
	if s != SkaterSim.S.BAIL:
		var head := u * (sim.head - 0.05) - _low(s)
		var chest := u * 1.0 - _low(s)
		_inside = _inside + 1 if w.inside(p + head) and w.inside(p + chest) else 0
		if _inside == 2:
			_note("inside something", {"head and chest": true}, s)


# ---- telling ------------------------------------------------------------------------------------

func _said(ev: Array, name: String) -> bool:
	for e: Dictionary in ev:
		if e.e == name:
			return true
	return false


static func _names(ev: Array) -> String:
	var s := ""
	for e: Dictionary in ev:
		s += ("," if s != "" else "") + String(e.e) + (":" + String(e.why) if e.has("why") else "")
	return s


func _note(check: String, d: Dictionary, s: int, names := "") -> void:
	counts[check] = int(counts.get(check, 0)) + 1
	if int(counts[check]) > LIMIT:
		return
	var recent := []
	for l in _log:
		recent.append("%d %s" % [l[0], l[1]])
	var e := {"check": check, "tick": ticks, "at": sim.pos, "up": sim.up, "v": sim.vel, "was": SkaterSim.S.keys()[_s0], "is": SkaterSim.S.keys()[s], "events": names, "recent": recent}
	for k in d:
		e[k] = d[k]
	events.append(e)
