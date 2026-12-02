extends "res://tests/prove/lib/rig.gd"
## The provers' rig (one skater, the real score, the tape) with a person's hands between what is wanted (`want`) and the
## buttons, eyes that are 0.15 s behind what nobody can foresee (the wobble of a balance), and a judge who watches: `show` is
## what somebody who films skateboarding would give for what has been landed so far, in tricks (a plain kickflip is about 1).

const Hands := preload("res://tests/director/lib/hands.gd")
const Aim := preload("res://src/game/aim_help.gd")

static var AIDED := false         # a player's hands go through the game's own help before the simulation gets them (aim_help.gd, as session.gd does it; find_runs --aids on)
static var KEYS := false          # ... and they are hands on keys (hands.gd, keys; find_runs --hands keys)
var aim: Aim = null
var pressed := PackedByteArray()  # with AIDED: what is pressed on a pad, tick after tick (the tape has what the simulation got)
const EDGES := [35, 40]           # (bytes from the middle at which the help asks "more than?" of a stick that is a float's width off: one more)
const SEE := 18                   # ticks: so old is what he knows of his balance
const KICKFLIP := 120.0           # points (as the score pays them, unworn) that are one of `show`
static var FLAT_PART := 0.28       # of that on plain ground
const FLAT_ROW: Array[float] = [1.0, 0.7, 0.4, 0.2, 0.1]  # one after another on plain ground
const POOR := [2.2, 0.9, 0.0]     # what a landing of that quality takes
const STALE_SPOT: Array[float] = [1.0, 0.22, 0.06]
static var SPUN := 1.1             # for every 180 degrees over 360 that he turns in a big air
static var ANOTHER := 0.85         # times its worth, when a big air has the grab of the last one, and once more when it has its turn
static var POP := 0.22             # a small air is worth so much more when it is popped 0.95 m high, and so much less from 0.45
static var UP_ON_TO := 0.8         # for a jump up on to something
static var OFF_IN_A_MANUAL := 1.6  # what it takes to roll off a step on two wheels with no pop
static var MANUAL_PART := 0.65     # of what a manual was worth
static var STALE_STAY: Array[float] = [1.0, 1.0, 1.0, 0.8, 0.55, 0.35]     # the first trick on a thing in one visit to it, the second, ...
const STALE_NAME: Array[float] = [1.0, 0.78, 0.6, 0.46, 0.36, 0.3]
const AGAIN_AFTER := 4.0          # s: back on the same thing so much later is a second visit
const SWITCH := 0.86             # for a trick in switch when more than half of them were
static var IDLE_FROM := 2.0       # s: from then on the wait costs much
static var FREE_IDLE := 1.6       # s between two tricks that nobody minds (room for a push)
static var TOO_LONG := 6.0        # for a second more without anything, after 2.2 of them
static var HOPS := 16             # so many little hops (under HOP s, not far down) are something; one straight out of a grind is half of one
const HOP := 0.8                  # s
const HIGH := 1.15                # ... and from here on it is a real one
static var HOP_WORTH := 0.58      # of what a real one of those points is worth
static var STANDS := 1.2           # s of a manual after which it is standing around ...
static var STANDS_COST := 1.5      # ... and what a second of that takes
const ZONE_NEW := 2.5             # for the first trick in a district
const TOUCH := 0.3                # of a trick onto an edge that is left at once
static var LONG := 1.4            # for a second more of a grind, from LONG_FROM on, to LONG_TO
static var LONG_FROM := 0.8
static var LONG_TO := 2.4
static var POSE := 3.0            # s of a grind without a kink in it after which it is one pose ...
static var POSE_COST := 1.6       # ... and what a second more of that takes
static var CRAWL := 3.0           # for a second on an edge more than it would be at CRAWL_V: who crawls along it is no picture
const CRAWL_V := 3.0              # m/s
static var PART := 0.5            # of a grind's worth goes by how much of the edge it was (of nine metres of it, when it is longer)
const KINK := 0.12                # the edge goes up or down by so much more: something has happened
static var GRIND_V := 3.6         # m/s: who goes slower on an edge has been on it for less, as it looks
static var MANUALS := 7           # so many are something; each one more takes TIRED more than the last (the eighth nothing)
static var FLATS := 9             # ... and so many flips on plain ground
const TIRED := 0.14
static var EARLY := 0.9                # the same thing at the beginning of a run ...
static var LATE := 1.3                 # ... and at its end
static var WALK := 1.4                 # times what rolling slowly takes
static var TURNS := 1.3                # rad: turned by so much in about a second and a half nobody minds
static var GRABBED := 0.4         # for a hand on the board in an air of more than 1.1 s ...
static var HELD := 2.4            # ... and for how much of the air it was there
static var HELD_TO := 1.0         # ... up to this part of it: what is held longer is one shape for the rest
static var FLIPPED := 0.0         # for a flip in an air with a hand on the board: something turns while the hand is not there
static var LINKED := 1.8          # for a big air (BIG s) straight after another one
const BIG := 1.25
static var FROM_1_3 := 1.6         # for an air of 1.3 s and more (half of it at 1.28)
static var FAR := 0.3              # for every metre of an air over FAR_FROM
const FAR_FROM := 5.0
static var WALL_SECS := 0.57       # s of wheels on a wall that make it a wallride (from 0.12 s on it begins to be one)
var slow_span: Array = []         # [from, to] s of the run in which he goes slowly because he means to
var walk := 1.0                   # times what rolling slowly takes, in this run (a small line, low and slow, may be just that)
const LINK := 2.0                 # s between them, at most
static var KINDS: Array[float] = [0.72, 0.88, 1.0, 1.12, 1.2]  # times its worth, when so many kinds of things were done in ten seconds
const SOON := 10.0
static var NOTHING := 0.6         # an air of less than that does not end a wait
const GRAB_NAMES: Array[String] = ["Indy", "Melon", "Nosegrab", "Tailgrab", "Mute", "Crail", "Stalefish", "Method"]

var want := SimInput.new()
var hand := Hands.new()
var zone_of := Callable()         # (position) -> name of the district
var less := {}                    # obstacle -> what part of its worth it has here (other runs have it already)
var likes := {}                   # kind (air, grind, wall, manual; flat: an air on plain ground; big: an air of BIG s and more) -> times its worth

# what has been seen of the balance
var _b := PackedFloat32Array()
var _bv := PackedFloat32Array()

# the judge
var show := 0.0
var shown := 0                    # of `landed`, how many have been judged
var last_t1 := 0.0
var last_on := 0
var last_kind := ""
var visits := {}                  # obstacle -> [visits, when it was last touched]
var names := {}                   # trick without its stance -> times
var seen_zones := {}              # district -> [tricks, first at]
var kinds := {}                   # kind -> times
var idle_pen := 0.0
var idle_most := 0.0
var slow_pen := 0.0
var flats := 0                    # tricks on plain ground since the last one on something
var poor := 0                     # landings that were not good
var sw := 0                       # tricks in switch
var flat_all := 0                 # flips on plain ground so far
var hops := 0.0                   # little hops so far
var turn := 0.0                   # how far he has turned lately, rolling (rad)
var turn_pen := 0.0
var _dir := 0.0
var _dir_at := -9                 # tick at which he had that heading
var fells := 0
var stumble_why := ""             # why he stumbled last
var airs: Array = []              # [t, secs, metres over the take-off, metres down, quality, impact, off a wall, how far, s a hand was on the board]
var grinds: Array = []            # [t, secs, metres, what, metres of the edge that were behind him, how long it is, s of the longest pose]
var recent: Array = []            # [when, kind] of the last ten seconds
var last_big: Array = []          # the grab and the turn of the last big air
var _was_manual := 0
var _off_manual := 0
static var _turns: RegEx = null
var big_t1 := -9.0                # when the last big air was over
var held := 0.0                   # s a hand has been on the board in this air
var g_at: Array = []              # of the grind he is in: [grind_t, behind, length, last slope, when it began to be one pose, longest pose]


func setup(world, s: SkaterSim = null) -> void:
	super.setup(world, s)
	hands = _hands
	if AIDED:
		aim = Aim.new()
		aim.setup(sim)
		hand.keys = KEYS
	_b.resize(SEE)
	_bv.resize(SEE)


func _hands() -> void:
	hand.tick(want, inp)
	if aim != null:
		_helped()


## As session.gd: what the pad (or the keys) says (here as bytes, as a tape keeps them and ten_runs.py presses them), and then what the help makes of it.
func _helped() -> void:
	var bx := _byte(inp.x)
	var by := _byte(inp.y)
	pressed.append(bx)
	pressed.append(by)
	pressed.append(inp.bits())
	inp.x = (bx - 128) / 100.0
	inp.y = (by - 128) / 100.0
	if hand.keys:
		# (a key of a direction is down: the game's own question, Controls.keyed. What it has made of it is what the hands reckon with)
		aim.hands(inp, bx != 128)
		hand.worth = absf(inp.x) if bx != 128 and inp.x * (bx - 128) > 0.0 else 1.0
	else:
		aim.hands(inp, false)


static func _byte(v: float) -> int:
	var b := clampi(int(round(v * 100.0)) + 128, 28, 228)
	return b + (1 if b > 128 else -1) if absi(b - 128) in EDGES else b


func begin(at: Dictionary, secs := 120.0) -> void:
	super.begin(at, secs)
	pressed = PackedByteArray()
	if aim != null:
		aim.reset()
	want.clear()
	hand.reset()
	_b.fill(0.0)
	_bv.fill(0.0)
	show = 0.0
	shown = 0
	last_t1 = 0.0
	last_on = 0
	last_kind = ""
	visits = {}
	names = {}
	seen_zones = {}
	kinds = {}
	idle_pen = 0.0
	idle_most = 0.0
	slow_pen = 0.0
	flats = 0
	poor = 0
	sw = 0
	flat_all = 0
	hops = 0.0
	turn = 0.0
	turn_pen = 0.0
	_dir_at = -9
	airs = []
	grinds = []
	recent = []
	big_t1 = -9.0
	last_big = []
	_was_manual = 0
	_off_manual = 0
	held = 0.0
	g_at = []


func step() -> void:
	super.step()
	var i := sim.ticks % SEE
	_b[i] = sim.bal
	_bv[i] = sim.bal_v
	_judge()


## The balance as he knows it: how it was when he last could see it, and how it goes on from there.
func seen_bal() -> Vector2:
	var i := (sim.ticks + 1) % SEE
	var b := _b[i]
	var v := _bv[i]
	return Vector2(b + v * SEE * DT, v)


# ---- the judge ------------------------------------------------------------------------------------

func _judge() -> void:
	if sim.state == SkaterSim.S.AIR and _was_manual != 0 and not events.any(func(e): return e.e == "pop"):
		_off_manual = _was_manual
	_was_manual = sim.manual if sim.state == SkaterSim.S.RIDE else 0
	for e: Dictionary in events:
		match e.e:
			"grab_end":
				held += float(e.get("dur", 0.0))
			"land":
				var q := int(e.get("quality", 2))
				airs.append([snappedf(sim.time, 0.01), snappedf(float(e.air), 0.01), snappedf(float(e.height), 0.01), snappedf(float(e.drop), 0.01), q, snappedf(float(e.impact), 0.1), bool(e.vert), snappedf(float(e.dist), 0.1), snappedf(held, 0.01)])
				held = 0.0
				if _off_manual != 0 and float(e.drop) > 0.2:
					rolled_off(_off_manual)
				_off_manual = 0
				if q < 2:
					poor += 1
					show -= POOR[q]
			"grind_end":
				var g: Array = g_at if not g_at.is_empty() else [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
				grinds.append([snappedf(sim.time, 0.01), snappedf(float(e.get("dur", 0.0)), 0.01), snappedf(float(e.get("len", 0.0)), 0.1), e.get("type", ""), snappedf(g[1], 0.1), snappedf(g[2], 0.1), snappedf(maxf(g[5], float(g[0]) - float(g[4])), 0.01)])
				g_at = []
				held = 0.0
			"stumble":
				show -= 6.0
				stumble_why = String(e.get("why", ""))
			"bail":
				show -= 25.0
	if sim.state == SkaterSim.S.GRIND and sim.grind_poly >= 0:
		_on_edge()
	if sim.state == SkaterSim.S.GRIND and GRIND_V > 0.1:
		slow_pen += 0.5 * walk_at(sim.time) * slow(sim.grind_v + 1.2) * DT
	if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.9:
		slow_pen += walk_at(sim.time) * slow(sim.vel.length()) * DT
		var h := atan2(sim.vel.x, sim.vel.z)
		turn_pen += turned(absf(wrapf(h - _dir, -PI, PI)) if _dir_at == sim.ticks - 1 else 0.0)
		_dir = h
		_dir_at = sim.ticks
	else:
		turned(0.0)
	while shown < landed.size():
		_item(landed[shown])
		shown += 1


## What of the edge there is behind him when he gets on it, and how long he is on it without anything changing.
func _on_edge() -> void:
	var P: EdgeSet.Poly = sim.edges.polys[sim.grind_poly]
	var slope: float = (sim.edges.at(sim.grind_poly, sim.grind_s)[1] as Vector3).y * sim.grind_dir
	if g_at.is_empty() or sim.grind_t < float(g_at[0]):
		g_at = [sim.grind_t, 0.0 if P.closed else (sim.grind_s if sim.grind_dir > 0 else P.length - sim.grind_s), P.length, slope, sim.grind_t, 0.0]
	elif absf(slope - float(g_at[3])) > KINK:
		g_at[5] = maxf(g_at[5], sim.grind_t - float(g_at[4]))
		g_at[4] = sim.grind_t
		g_at[3] = slope
	g_at[0] = sim.grind_t


static func plain(name: String) -> String:
	var s := name
	for p: String in ["Fakie ", "Switch ", "Nollie ", "Frontside ", "Backside ", "FS ", "BS ", "Fs ", "Bs "]:
		s = s.replace(p, "")
	if s.ends_with(" to Fakie") and not s.begins_with("Rock") and not s.begins_with("Wallride"):
		s = s.trim_suffix(" to Fakie")
	return s.strip_edges()


func _item(it: Dictionary) -> void:
	var full := float(it.full)
	if full < 15.0:
		return
	var on := int(it.on)
	var name := plain(it.name)
	var k: String = it.kind
	var f := 1.0
	var stay := 1.0
	if on != 0:
		var v: Array = visits.get(on, [0, -99.0, 0])
		if float(it.t0) - float(v[1]) > AGAIN_AFTER:
			v = [int(v[0]) + 1, it.t1, 1]
		else:
			v = [maxi(int(v[0]), 1), it.t1, int(v[2]) + 1]
		visits[on] = v
		f *= STALE_SPOT[mini(int(v[0]) - 1, STALE_SPOT.size() - 1)] * float(less.get(on, 1.0))
		stay = STALE_STAY[mini(int(v[2]) - 1, STALE_STAY.size() - 1)]
		f *= stay
	var n := int(names.get(name, 0))
	names[name] = n + 1
	f *= STALE_NAME[mini(n, STALE_NAME.size() - 1)]
	if k == last_kind and k != "grind":
		f *= 0.85
	f *= room(k, last_kind, float(it.t0) - last_t1)
	f *= float(likes.get("flat" if k == "air" and on == 0 else k, 1.0))
	kinds[k] = int(kinds.get(k, 0)) + 1
	if String(it.name).begins_with("Switch"):
		sw += 1
		if sw * 2 > _done() + 1:
			f *= SWITCH
	var worth := fresh_worth(it, airs[-1] if not airs.is_empty() else [], grinds[-1] if not grinds.is_empty() else [], flats)
	var sort := _sort(it)
	if sort == "air":
		f *= float(likes.get("big", 1.0))
	f *= KINDS[clampi(_sorts(sort, float(it.t0), float(it.t1)) - 1, 0, KINDS.size() - 1)]
	if sort == "air" and ANOTHER < 1.0:
		var mine := [grab_of(String(it.name)), turn_of(String(it.name))]
		if not last_big.is_empty():
			f *= (ANOTHER if mine[0] == last_big[0] else 1.0) * (ANOTHER if mine[1] == last_big[1] else 1.0)
		last_big = mine
	if sort == "air":
		if float(it.t0) - big_t1 < LINK and big_t1 > 0.0:
			show += LINKED * stay
		big_t1 = float(it.t1)
	if on != 0:
		flats = 0
		f *= lerpf(EARLY, LATE, clampf(float(it.t1) / maxf(seconds, 1.0), 0.0, 1.0))
	elif k == "air":
		flats += 1
		flat_all += 1
	show += worth * f
	# what there has been enough of
	var air: Array = airs[-1] if not airs.is_empty() else []
	var hop: bool = k == "air" and (air.is_empty() or float(air[1]) < HOP and float(air[3]) < 1.0)
	if hop:
		hops += 0.5 if last_kind == "grind" and float(it.t0) - last_t1 < 0.15 else (1.5 if on == 0 else 1.0)
	if hop and hops > HOPS + 0.5:
		show -= worth * f + TIRED * minf(hops - HOPS - 1.0, 5.0)
	elif k == "manual" and int(kinds[k]) > MANUALS:
		show -= worth * f + TIRED * float(mini(int(kinds[k]) - MANUALS - 1, 5))
	elif k == "air" and on == 0 and flat_all > FLATS and (airs.is_empty() or float(airs[-1][1]) < 1.1):
		show -= worth * f + TIRED * float(mini(flat_all - FLATS - 1, 5))
	# how long nothing happened before it (a little ollie, a turn on the ground: that is still waiting)
	if not (NOTHING > 0.0 and (k == "revert" or k == "air" and worth < NOTHING)):
		var gap := float(it.t0) - last_t1
		if gap > 0.0:
			idle_pen += idle(gap)
			idle_most = maxf(idle_most, gap)
		last_t1 = float(it.t1)
	if k == "manual":
		idle_pen += STANDS_COST * maxf(float(it.t1) - float(it.t0) - STANDS, 0.0)
	last_on = on
	last_kind = k
	if zone_of.is_valid():
		var z: String = zone_of.call(sim.pos)
		if z != "":
			if not seen_zones.has(z):
				seen_zones[z] = [0, sim.time]
				show += ZONE_NEW
			seen_zones[z][0] += 1


## Tricks so far.
func _done() -> int:
	var n := 0
	for k: String in kinds:
		n += int(kinds[k])
	return n


## What a trick would give that is done for the first time, on something that is new: `air` and `grind` as in airs and grinds.
static func fresh_worth(it: Dictionary, air: Array, grind: Array, flat_n: int) -> float:
	var full := float(it.full)
	var on := int(it.on)
	match String(it.kind):
		"grind":
			var d := minf(float(grind[1]), float(grind[2]) / GRIND_V) if not grind.is_empty() else 1.0
			var v := 0.9 + full / 160.0 * lerpf(TOUCH, 1.0, clampf(d / 0.6, 0.0, 1.0)) + LONG * clampf(d - LONG_FROM, 0.0, LONG_TO - LONG_FROM)
			if grind.size() > 6:
				v = v * lerpf(1.0, clampf(float(grind[2]) / clampf(float(grind[5]), 1.5, 9.0), 0.0, 1.0), PART) - POSE_COST * maxf(float(grind[6]) - POSE, 0.0) - CRAWL * maxf(float(grind[1]) - float(grind[2]) / CRAWL_V, 0.0)
			return v
		"wall":
			var d := float(it.t1) - float(it.t0)
			return (1.2 + full / 160.0) * (clampf((d - 0.12) / maxf(WALL_SECS - 0.12, 0.01), 0.0, 1.0) if WALL_SECS > 0.0 else 1.0) + 2.2 * minf(d, 1.2)
		"manual":
			return (0.15 + full / 160.0) * MANUAL_PART
		"revert":
			return 0.15
	var big := 0.0
	if not air.is_empty():
		big = 2.4 * maxf(float(air[1]) - 0.8, 0.0) + 2.0 * maxf(float(air[1]) - 1.25, 0.0) + 5.0 * maxf(float(air[1]) - 1.45, 0.0)
		big += FROM_1_3 * smoothstep(1.2, 1.36, float(air[1]))
		if SPUN > 0.0 and float(air[1]) > 1.1:
			big += SPUN * maxf(turn_of(String(it.name)) - 360.0, 0.0) / 180.0
		big += UP_ON_TO * clampf((-float(air[3]) - 0.15) / 0.3, 0.0, 1.0) * (1.0 if float(air[1]) < BIG else 0.0)
		if FAR > 0.0 and air.size() > 7:
			big += FAR * maxf(float(air[7]) - FAR_FROM, 0.0)
		big += 0.7 * maxf(float(air[2]) - 1.0, 0.0) + 1.0 * maxf(float(air[2]) - 2.2, 0.0) + 0.35 * maxf(float(air[3]) - 0.8, 0.0)
		if float(air[1]) > 1.1:
			for g: String in GRAB_NAMES:
				if g in String(it.name):
					big += GRABBED + HELD * (clampf(float(air[8]) / (float(air[1]) - 0.35), 0.0, HELD_TO) if air.size() > 8 else 0.17)
					if FLIPPED > 0.0 and "flip" in String(it.name).to_lower():
						big += FLIPPED
	if on == 0:
		return FLAT_PART * full / KICKFLIP * FLAT_ROW[mini(flat_n, FLAT_ROW.size() - 1)] + big
	var part := 1.0
	if not air.is_empty() and float(air[3]) < 1.0:
		part = lerpf(HOP_WORTH, 1.0, clampf((float(air[1]) - HOP) / (HIGH - HOP), 0.0, 1.0))
	if POP > 0.0 and not air.is_empty() and float(air[1]) < BIG:
		part *= lerpf(1.0 - POP, 1.0 + POP, clampf((float(air[2]) - 0.45) / 0.5, 0.0, 1.0))
	return (0.6 + full / 160.0) * part + big


## Degrees that are turned in it ("360 Flip" is the board's).
static func turn_of(name: String) -> float:
	if _turns == null:
		_turns = RegEx.create_from_string("\\b(180|360|540|720|900|1080)\\b(?! (Flip|Shove|Pop|Heelflip|Hardflip|Laser))")
	var m := _turns.search(name)
	return float(m.get_string(1)) if m != null else 0.0


static func grab_of(name: String) -> String:
	for g: String in GRAB_NAMES:
		if g in name:
			return g
	return ""


## He has left the ground in a manual with no pop.
func rolled_off(was_manual: int) -> void:
	if was_manual != 0 and OFF_IN_A_MANUAL > 0.0:
		show -= OFF_IN_A_MANUAL


## What of five it is, for who looks at it: a big air, a flip (or a turn) in a small one, an edge, a manual, a wall.
func _sort(it: Dictionary) -> String:
	match String(it.kind):
		"air":
			return "flip" if airs.is_empty() or float(airs[-1][1]) < BIG else "air"
		"grind":
			return "edge"
	return it.kind


## How many of them there have been in the last ten seconds, with this one.
func _sorts(sort: String, t0: float, t1: float) -> int:
	while not recent.is_empty() and float(recent[0][0]) < t0 - SOON:
		recent.pop_front()
	recent.append([t1, sort])
	var all := {}
	for q: Array in recent:
		if q[1] != "revert":
			all[q[1]] = true
	return all.size()


static func idle(gap: float) -> float:
	return maxf(gap - FREE_IDLE, 0.0) * 0.8 + maxf(gap - IDLE_FROM, 0.0) * 6.0 + maxf(gap - IDLE_FROM - 0.2, 0.0) * TOO_LONG


## What a trick of this kind is worth less, so soon (s) after one of that kind.
static func room(kind: String, after: String, gap: float) -> float:
	return 0.5 if kind == "air" and after == "air" and gap < 0.4 else 1.0


## For ten seconds that are looked at, after the judges of m50 (rounds/02/pairs_5): no shape held through a big air, no standing like a post between tricks,
## pops of some height, and not a manual to fill the time.
static func taste_moments() -> void:
	HELD_TO = 0.55
	FLIPPED = 1.6
	POP = 0.5
	IDLE_FROM = 1.4
	FREE_IDLE = 1.0
	MANUAL_PART = 0.4
	STANDS = 0.9


## As it was judged until Nov 27 10:45, before eight pairs had been looked at by three judges (to compare).
static func taste_before_pairs() -> void:
	LONG = 0.9
	STANDS = 1.5
	STANDS_COST = 0.6
	LONG_TO = 6.8
	POSE = 1.0e9
	CRAWL = 0.0
	PART = 0.0
	GRABBED = 0.8
	HELD = 0.0
	LINKED = 0.0
	KINDS = [1.0]
	NOTHING = 0.0
	TOO_LONG = 0.0
	SPUN = 0.0
	ANOTHER = 1.0
	POP = 0.0
	UP_ON_TO = 0.0
	OFF_IN_A_MANUAL = 0.0
	MANUAL_PART = 1.0
	FLAT_PART = 0.42
	STALE_STAY = [1.0]
	WALK = 1.0
	FROM_1_3 = 0.0
	FAR = 0.0
	WALL_SECS = 0.0


## As it was judged on Nov 26 (to compare).
static func old_taste() -> void:
	taste_before_pairs()
	LONG_TO = 7.0
	FREE_IDLE = 1.1
	HOPS = 9999
	HOP_WORTH = 1.0
	LONG = 0.55
	LONG_FROM = 1.0
	GRIND_V = 0.01
	MANUALS = 9999
	FLATS = 9999
	EARLY = 1.0
	LATE = 1.0
	TURNS = 1.0e9


## Another tick in which he has turned by so much (rad): what it takes.
func turned(by: float) -> float:
	turn = turn * (1.0 - DT / 1.5) + by
	return 3.0 * maxf(turn - TURNS, 0.0) * DT


## All of it, as of now: what was landed, less what was waited for.
func worth() -> float:
	return show - idle_pen - idle(maxf(sim.time - last_t1 - (0.4 if sim.state == SkaterSim.S.AIR else 0.0), 0.0)) - slow_pen - turn_pen


func walk_at(t: float) -> float:
	return 0.05 if slow_span.size() == 2 and t >= float(slow_span[0]) and t < float(slow_span[1]) else walk


## What a second of rolling (not in the air, not on an edge, not on a wall) at that speed takes.
static func slow(v: float) -> float:
	return WALK * (2.4 if v < 3.0 else (1.1 if v < 4.4 else (0.35 if v < 5.4 else 0.0)))


func show_text() -> String:
	return "%.4f %.4f %d %.4f %s %d %d %d" % [show, idle_pen, shown, last_t1, visits.keys(), names.size(), poor, airs.size()]


# ---- saving ---------------------------------------------------------------------------------------

func save() -> Dictionary:
	var s := super.save()
	s.hand = hand.save()
	if aim != null:
		s.aim = aim.save()
		s.pressed = pressed.duplicate()
	s.want = [want.x, want.y, want.bits()]
	s.b = _b.duplicate()
	s.bv = _bv.duplicate()
	s.judge = [show, shown, last_t1, last_on, last_kind, visits.duplicate(true), names.duplicate(), seen_zones.duplicate(true), kinds.duplicate(), idle_pen, idle_most, slow_pen, poor, airs.duplicate(), grinds.duplicate(), flats, sw, flat_all, turn, turn_pen, _dir, _dir_at, hops, recent.duplicate(), big_t1, held, g_at.duplicate(), last_big.duplicate(), _was_manual, _off_manual]
	return s


func restore(s: Dictionary) -> void:
	super.restore(s)
	hand.restore(s.hand)
	if aim != null:
		aim.restore(s.aim)
		pressed = s.pressed.duplicate()
	want.x = s.want[0]
	want.y = s.want[1]
	want.set_bits(s.want[2])
	_b = s.b.duplicate()
	_bv = s.bv.duplicate()
	var j: Array = s.judge
	show = j[0]
	shown = j[1]
	last_t1 = j[2]
	last_on = j[3]
	last_kind = j[4]
	visits = j[5].duplicate(true)
	names = j[6].duplicate()
	seen_zones = j[7].duplicate(true)
	kinds = j[8].duplicate()
	idle_pen = j[9]
	idle_most = j[10]
	slow_pen = j[11]
	poor = j[12]
	airs = j[13].duplicate()
	grinds = j[14].duplicate()
	flats = j[15]
	sw = j[16]
	flat_all = j[17]
	turn = j[18]
	turn_pen = j[19]
	_dir = j[20]
	_dir_at = j[21]
	hops = j[22]
	recent = j[23].duplicate()
	big_t1 = j[24]
	held = j[25]
	g_at = j[26].duplicate()
	last_big = j[27].duplicate()
	_was_manual = j[28]
	_off_manual = j[29]
