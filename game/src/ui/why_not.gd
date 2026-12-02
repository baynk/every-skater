extends RefCounted
## Why a jump would not take the edge yet, in one word: what, put right, makes it one that would. A second skater, who is seen by nobody, is put a little nearer, along it, a little faster, and the grind help
## is asked about him: the word is the first that helps. (A fourth fresh person, Nov 29: "I could not tell what would have turned a long 'not yet' into 'now'".) Nothing of it touches him who skates.

const AIM := "res://src/game/aim_help.gd"
const EVERY := 0.25              # s between two questions
const NEARER := 0.55             # m beside it: where nearly every jump takes it (tests/now_try.gd)
const ALONG := 4.0               # degrees to it
const FAST := 5.5                # m/s
const SLOW := 3.5
const FAR := 1.1                 # m: what is asked about first
const SKEW := 30.0               # degrees
const TURN_FROM := 12.0          # degrees
const LAZY := 2.4                # m/s
const WORDS := {"closer": "closer", "off": "too close", "along": "turn", "faster": "faster", "slower": "slower"}
const PAIRS := [["along", "closer"], ["faster", "closer"], ["faster", "along"], ["faster", "along", "closer"]]

var asked := 0                   # questions put to the grind help
var _sim: SkaterSim = null
var _aim: RefCounted = null
var _in := SimInput.new()


var said := ""                   # the word there is now
var _plan: Array = []            # what is still to be tried: [[what is changed], the word for it]
var _wait := 0.0
var _base := Vector3.ZERO
var _t := Vector3.ZERO
var _o := Vector3.ZERO
var _is := {}


## Once in every drawn picture: one thing is tried (each is a skater put down and a question, half a millisecond). `e`: the edge it is of: {poly, s, at, dir}; `right`: it is on his right.
func tick(dt: float, sim: SkaterSim, e: Dictionary, right: bool) -> void:
	_wait -= dt
	if _plan.is_empty():
		if _wait > 0.0 or not _begin(sim, e, right):
			return
	_step()


## All of it at once. "" when it would be taken, or nobody can tell; "not yet" when nothing of this helps.
func word(sim: SkaterSim, e: Dictionary, right: bool) -> String:
	said = ""
	_plan = []
	if not _begin(sim, e, right):
		return ""
	while not _plan.is_empty():
		_step()
	return said


func forget() -> void:
	said = ""
	_plan = []
	_wait = 0.0


func _step() -> void:
	var p: Array = _plan.pop_front()
	if _takes(p[0]):
		said = p[1]
		_plan = []
	elif _plan.is_empty():
		said = "not yet"
	if _plan.is_empty():
		_wait = EVERY


func _begin(sim: SkaterSim, e: Dictionary, right: bool) -> bool:
	if sim.state != SkaterSim.S.RIDE or sim.edges == null or sim.wq == null or not e.has("poly"):
		return false
	if _sim == null or _sim.edges != sim.edges or _sim.wq != sim.wq:
		if not ResourceLoader.exists(AIM):
			return false
		_sim = SkaterSim.new()
		_sim.setup(sim.wq, sim.edges)
		_aim = (load(AIM) as GDScript).new()
		_aim.call("setup", _sim)
	_sim.goofy = sim.goofy
	_sim.fast = sim.fast
	_sim.water = sim.water
	var P := sim.edges.polys[int(e.poly)]
	var s0 := clampf(float(e.s) - 0.15, 0.0, P.length)
	var s1 := clampf(float(e.s) + 0.15, 0.0, P.length)
	_t = sim.edges.at(P.id, s1)[0] - sim.edges.at(P.id, s0)[0]
	_t = Vector3(_t.x, 0.0, _t.z).normalized() * float(e.get("dir", 1))
	var v := Vector3(sim.vel.x, 0.0, sim.vel.z)
	if _t.length() < 0.5 or v.length() < 0.2:
		return false
	# away from it, to his side
	_o = _t.cross(Vector3.UP) * (-1.0 if right else 1.0)
	var d := Vector3(sim.pos.x - (e.at as Vector3).x, 0.0, sim.pos.z - (e.at as Vector3).z)
	var lat := maxf(d.dot(_o), 0.0)
	_is = {"lat": lat, "deg": rad_to_deg(atan2(-v.dot(_o), v.dot(_t))), "v": v.length()}
	_base = sim.pos - _o * d.dot(_o)
	var order: Array = []
	if lat > FAR:
		order.append("closer")
	if absf(float(_is.deg)) > SKEW:
		order.append("along")
	if float(_is.v) < LAZY:
		order.append("faster")
	for k: String in ["closer", "along", "faster", "off", "slower"]:
		if not order.has(k):
			order.append(k)
	_plan = [[[], ""]]
	var turn := turn_word(float(_is.deg), right)
	for k: String in order:
		if _can(k, _is):
			_plan.append([[k], WORDS[k] if k != "along" else turn])
	# (two things at once: the one that is further from right is said)
	for p: Array in PAIRS:
		if p.all(func(k: String) -> bool: return _can(k, _is)):
			var w: String = order.filter(func(k: String) -> bool: return p.has(k))[0]
			_plan.append([p, WORDS[w] if w != "along" else turn])
	return true


## Which way he has to turn to go along it: `deg` towards it, `right`: it is on his right. ("Turn along" did not say which, to a seventh fresh person.)
static func turn_word(deg: float, right: bool) -> String:
	return "turn left" if (deg > 0.0) == right else "turn right"


static func _can(k: String, is_: Dictionary) -> bool:
	match k:
		"closer":
			return float(is_.lat) > NEARER
		"off":
			return float(is_.lat) < 0.45
		"faster":
			return float(is_.v) < FAST
		"slower":
			return float(is_.v) > SLOW
		"along":
			# (who rides along it is not told to: from twelve degrees on it can be seen that he does not)
			return absf(float(is_.deg)) >= TURN_FROM
	return true


func _takes(with: Array) -> bool:
	var lat: float = NEARER if with.has("closer") or with.has("off") else float(_is.lat)
	var a := deg_to_rad(ALONG if with.has("along") else float(_is.deg))
	var v: float = FAST if with.has("faster") else (SLOW if with.has("slower") else float(_is.v))
	_sim.reset(_base + _o * lat, (_t * cos(a) - _o * sin(a)).normalized(), v, 1)
	_sim.push_rest = 99.0
	_aim.call("reset")
	_in.clear()
	for i in 2:
		_sim.tick(_in, 1.0 / 120.0)
	_sim.events.clear()
	asked += 1
	return not (_aim.call("would_take") as Dictionary).is_empty()
