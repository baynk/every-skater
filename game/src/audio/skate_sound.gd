class_name SkateSound
extends Node3D
## Plays recordings of real skateboarding when the simulation says so. Nothing here makes a sound itself: wheels are loops of wheels on
## that kind of ground, handed on from take to take, a grind is takes of grinding joined end to end.
## How loud everything is against the wheels was set beside films of real skating (tools/audio/real_events.py, mix_check.py films).

const WANTED: Array[String] = [
	"pop_concrete", "pop_wood", "flick", "catch", "board_tap", "land_light", "land_heavy", "land_wood", "land_sketchy", "push",
	"powerslide", "grind_metal", "grind_concrete", "grind_coping", "slide_metal", "slide_ledge", "lock_metal", "lock_concrete",
	"crack", "crack_one", "crack_wood", "kerb_bump", "coping_clack", "board_tumble", "board_hit_wall", "set_down", "bail", "thump", "splash", "scrape", "wheel_spin",
	"roll_smooth", "roll_rough", "roll_brick", "roll_slabs", "roll_wood", "roll_metal", "tick",
]

## Levels are those of the recording with the gain of its player, as the wheels are heard from where the camera rides: LUFS.
const NEAR := 3.0                       # dB the nearness of the camera (3.4 m) adds to every player
const MOST := 6.0                       # ... and all that a player may be turned up with it
const RUN_MOST := 14.0                  # ... what lasts: the recordings of grinding are soft ones and are turned up (with MOST metal lost 1 to 7 dB of what it was meant to have)
const HIT_MOST := 7.0                   # ... a hit (alone it then asks 1 dB of the last limiter)
const HEARS: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(2.3, 2.3), Vector2(3.6, 2.4), Vector2(4.85, 2.82), Vector2(6.0, 4.1), Vector2(7.0, 5.4), Vector2(8.0, 8.0)]      # lens, m -> heard from, m (hears)
const UNIT := 5.0                       # m at which a player is as loud as it is set, and from where on it is not heard
const FARTHEST := 90.0

## the wheels: the kinds of loop that make up a ground, and how far each is under the ground's own level
const ROLL := {
	"smooth": [["roll_smooth", 0.0]], "concrete": [["roll_smooth", -2.5], ["roll_rough", -3.5]], "asphalt": [["roll_rough", 0.0]], "rough": [["roll_rough", 0.0]],
	"brick": [["roll_brick", -0.5], ["roll_rough", -8.0]], "granite": [["roll_slabs", -0.5], ["roll_smooth", -7.0]], "tile": [["roll_brick", -3.0], ["roll_smooth", -3.0]],
	"wood": [["roll_wood", 0.0]], "bark": [["roll_wood", 0.0]], "steel": [["roll_metal", 0.0]], "gravel": [["roll_rough", 0.0]], "grass": [["roll_rough", 0.0]], "leaves": [["roll_rough", 0.0]],
}
## how loud they are at 5.5 m/s, LUFS
const ROLL_AT := {
	"smooth": -30.5, "concrete": -29.0, "tile": -29.0, "asphalt": -27.5, "rough": -27.5, "granite": -27.0, "brick": -26.0, "wood": -28.0, "bark": -28.0, "steel": -27.5,
	"gravel": -30.0, "grass": -34.0, "leaves": -32.0,
}
## grinds and slides at 6 m/s, LUFS; the sole of a shoe on the ground at 5; wheels spinning free after 7
const GRIND_AT := {"grind_metal": -22.0, "grind_concrete": -20.0, "grind_coping": -22.0, "slide_metal": -23.0, "slide_ledge": -24.0, "powerslide": -19.0, "scrape": -29.0, "wheel_spin": -33.5}
## takes that stand in for each other: trucks on a coping are trucks on concrete
const ALSO := {"grind_coping": ["grind_concrete"]}
## dB of every kind of hit on top of its recording; over HIT_MOST - NEAR the player is as loud as it goes
const TRIM := {
	"pop_concrete": 1.6, "pop_wood": 2.3, "flick": -10.5, "catch": -10.2, "board_tap": -18.3, "land_light": 2.6, "land_heavy": 0.6, "land_wood": 1.3, "land_sketchy": 2.0,
	"push": -11.5, "lock_metal": 1.0, "lock_concrete": 1.5, "ring": 1.0, "crack": -9.0, "crack_one": -10.5, "crack_wood": -11.0, "kerb_bump": -2.3, "coping_clack": 0.5,
	"board_tumble": -3.5, "board_hit_wall": -2.4, "set_down": -7.8, "bail": 1.6, "thump": 1.5, "splash": 0.0,
	"powerslide": 0.0, "grind_metal": 0.0, "grind_concrete": 0.0, "grind_coping": 0.0, "slide_metal": 0.0, "slide_ledge": 0.0, "scrape": 0.0, "wheel_spin": 0.0,
}
## The joints cut into the ground, metres apart in x and z, as they are drawn (src/art/materials.gd, panel_size). Stone by stone paving is
## in its loops.
const JOINTS := {"smooth": Vector2(5.2, 0.0), "slab": Vector2(3.0, 3.0), "concrete": Vector2(3.6, 3.6)}
## ... and those across the edges that are ground, metres apart along x or z, whichever way the edge runs (panel_axis)
const EDGE_JOINTS := {"granite": 1.5, "concrete": 2.4, "marble": 1.8}
## the ticks of wheels: metres from one to the next, on the average (9 to 15 a second in real rolling, rounds/04/sound/ticks.py); how loud against the wheels
const TICK_EVERY := {"smooth": 0.56, "tile": 0.5, "concrete": 0.44, "asphalt": 0.34, "rough": 0.34, "granite": 0.44, "wood": 0.7, "bark": 0.7, "steel": 0.9, "brick": 0.38, "gravel": 0.3}
const TICK := 13.5                       # dB over the wheels' own level that the peak of a middling one is set (a tick's file peaks at -6 dBFS)
const TICK_SD := 4.0                    # dB that their sizes spread
const RINGS := ["fs_243766"]
const RAILS := ["fs_655371"]
const RUMBLES := ["fs_262085", "fs_262079"]      # grinds of metal that are a third to a half rumble under 250 Hz, one with a surge as loud as a landing and no cause (s03 at 1.2 s): not played while there are others
const CHATTER := 0.42                   # m from one knock of the trucks along an edge to the next
const GRIT := {"smooth": 5.0, "tile": 7.0, "concrete": 3.0, "asphalt": 2.2, "rough": 2.2, "granite": 4.0, "wood": 9.0, "bark": 9.0, "steel": 9.0, "brick": 5.0}      # metres from one bit of grit to the next, on the average
const SLABS := ["forecourt", "terrace", "elbow"]        # where the smooth ground is slabs of 3 m
const AXLE := 0.19                      # from the middle of the board to the wheels, m
const APART := 10.0                     # seconds before a take is heard again, if others will do
const VOICES := 24
const OFF := -80.0
const SHADE_HZ := 2600.0                # above this slow wheels are duller
const FLICK := 0.10                     # s from the pop to the shoe leaving the nose
const METAL := 6.0                      # dB that the trucks' metal is under what grinds on stone, and the rail's under a deck that slides on it
const SWELLS := 0.050                   # s to half way: grinds and slides come up under their knock and die away when it is over, as trucks do (two critics saw them switched on and off)
const DIES := 0.042
const ROUGH := {"smooth": 0.7, "tile": 0.8, "concrete": 1.0, "wood": 0.9, "bark": 1.0, "granite": 1.3, "asphalt": 1.2, "brick": 1.6, "steel": 0.9, "rough": 1.3, "gravel": 1.6, "grass": 1.2, "leaves": 1.3}      # how much the ground shakes the wheels' level
const FELL := ["roll", "end", "hop"]      # he came off something: no pop before this landing
const ROOMLESS := -15.0                 # dB: what is softer than that has no room of its own (joints, taps)
const LAYERED := ["pop_concrete", "pop_wood", "land_light", "land_heavy", "land_wood", "lock_metal", "lock_concrete", "coping_clack"]      # hits with a second take under them
const LAYER := Vector2(2.0, 9.0)        # dB under the first: now nearly as loud, now hardly
const LAYER_OF := {"pop_wood": ["pop_wood", "pop_concrete"], "land_wood": ["land_wood", "land_light"]}      # ... and of what (there are few of a tail on wood)
const UNALIKE := ["pop_concrete", "pop_wood", "land_light", "land_heavy", "land_wood", "land_sketchy", "lock_metal", "lock_concrete", "coping_clack", "catch", "flick", "push", "set_down", "board_tap", "kerb_bump"]      # hits that are told apart only by which recording: spread wider in pitch and strength
const BITE := 0.75                       # s after a landing in which the wheels come: the blow alone, then they bite
const ALONE_FOR := 0.040                 # s that the blow stands alone
const BITES := 0.060                     # s to half way that they take to come then
const BITES_VERT := 0.140                # ... in a transition, where they were at their full level in one step (three judges)
const LATER := 0.012                     # s that the second of two recordings of one landing has its blow after the first (tools/audio/build_library.py: SECOND)
const LEGS := 0.43                      # of the height of a jump, what legs bring the board up by (skater_sim.gd: jump_of)
const LASTS := ["grind_metal", "grind_concrete", "slide_metal", "slide_ledge", "powerslide", "scrape"]      # what lasts and has a room (tools/audio/rooms.py: LAST)
## what begins with a blow that has to be heard soon
const HITS := ["pop_concrete", "pop_wood", "land_light", "land_heavy", "land_wood", "land_sketchy", "lock_metal", "lock_concrete", "coping_clack", "set_down", "thump", "catch", "flick", "kerb_bump", "board_tap", "ring",
	"crack", "crack_one", "crack_wood"]
const STAY := 0.15                      # how much nearer another recording of wheels must be (log of its centre) before it takes over

var lib := {}                           # category -> [{stream, file, strength, dur, centroid, lufs}]
var sim: SkaterSim
var played: Array = []                  # {t, cat, file, db, pitch, pos}: what was started, for tests and for the mix check
var keep_log := 400
var rng := RandomNumberGenerator.new()


## Wheels on one kind of ground: two players that hand over to each other every few seconds, so that no loop is heard going round.
class Deck:
	var cat := ""
	var takes: Array = []
	var recs := {}                      # recording -> how bright it is (natural log of its centre, Hz)
	var fam := ""                       # the recording that is heard
	var p: Array[AudioStreamPlayer] = []
	var take: Array = [{}, {}]
	var mix: Array[float] = [0.0, 0.0]
	var runs: Array[bool] = [false, false]
	var on := 0
	var left := 0.0
	var gain := OFF


## What can be seen of a player from outside.
class Seen:
	var playing := false
	var volume_db := OFF


## Something that lasts (a grind, a slide): takes joined end to end while it does.
class Run:
	var cat := ""
	var gain := OFF
	var pitch := 1.0
	var list: Array = []                # {player, take, age, left, fade, out, pitch, done}


var rooms: RoomSound                    # what the place gives back of it
var _pool: Array[AudioStreamPlayer] = []      # (not AudioStreamPlayer3D: that one fades the first 11 ms of everything in, and a hit is over by then)
var _base: Array[float] = []            # how loud each of them is before how far away it is, dB
var _where: Array[Vector3] = []
var _next := 0
var _order := {}                        # category -> files in the order they were last heard
var _heard := {}                        # file -> when
var _decks := {}
var _grinds := Run.new()
var _metal := Run.new()                 # the metal of the trucks in a grind on stone
var _slides := Run.new()
var _drag := Run.new()
var _spin := Run.new()
var _body := Run.new()                  # him, along the ground
var _ground := ""                       # what a part of him has last come down on
var _slid := 0.0                        # how fast he is taken to slide, m/s
var _board_at := Vector3.ZERO           # where the board was drawn, how fast it went up or down, and how that changes
var _board_vy := 0.0
var _board_ay := 0.0
var _alone_t := 0.0                     # seconds it has been rolling without him
var _free := -1.0                       # seconds the wheels have been turning free
var _spin_v := 0.0                      # how fast they were going when they left the ground
var _slide_gain := OFF
var _roll_now := OFF
var _soon: Array = []                   # {left, cat, db, pitch, ground}: knocks that are about to come
var _cells: Array = [Vector2i.ZERO, Vector2i.ZERO]
var _cells_of := ""
var _coped := 0.0                       # s in which the coping has been heard already
var _edge_of := ""                      # what it is of
var _edge_cells: Array = []             # the same of the edge that is ground
var _zone := ""
var _zone_t := 0.0
var _push_wait := -1.0
var _pushing := -1.0
var _push_on := 0.36                    # how long the shoe is on the ground, s
var _push_len := 0.98                   # and when the push is over
var _fades: Array = []                  # {p, stream, left, over, db}: one-shots that are cut short
var _was_surf := ""
var _was_up := 1.0
var _up := Vector3.UP
var _load := 0.0                        # m/s2 into the ground from its curve
var _knock := 0.0                       # dB the wheels are louder after a hit
var _drift := 0.0
var _drift_to := 0.0
var _drift_t := 0.0
var _second: AudioStreamPlayer          # the player of the last of them
var layers: Array = []                  # the second takes that were played under hits (as `played`: {cat, file, db, pitch, from})
var ticks: Array = []                  # {t, db, pitch, file}: the last of the ticks under the wheels, for tests and measures
var _tick_pool: Array[AudioStreamPlayer] = []
var _tick_next := 0
var _tick_m := 0.3                     # m to the next
var _tick_last: Array = []             # files heard last
var _chat := 0.3                       # m to the next knock of the trucks along an edge
var _ring := 1.0                       # the pitch this rail rings at
var _chat_t := 0.0                     # s that this edge has lasted
var _bite_half := 0.055                # s to half way that the wheels take to come after this landing
var _grit := 1.0                       # m to the next bit of grit
var _bite := 0.0                       # s since the wheels came down (a landing settles into rolling)
var wander := 1.0                      # how much of it (tests put it to 0)
var _grain := 0.0                      # how the ground shakes the level, quick (-1..1)
var _sway := 0.0                       # ... and slow
var _roll_rng := RandomNumberGenerator.new()          # (of its own: hits take the same takes as ever in tests)
var _off_wall := 0.0                    # s since he was on a wall (wheels swell and go there)
var _lull := 0.0                        # seconds the wheels stay quiet after something
var _far := 3.4                         # to the camera
var _ear := Vector3.ZERO                # where that is, if there is one
var _eared := false
var _last_pop := ""
var _slam_age := 99.0
var _slam_was := 0.0
var _slams := 0
var swallowed := 0                      # wrong numbers of the fall that were not played (_wrong); 0 when the fall tells the truth
var _told := {}                         # part of him -> [how fast it came last, seconds since, how often the same on end]
var _touched := {}                      # hand or foot -> seconds since it was heard on the ground
var _since_touch := 99.0

static var current: SkateSound          # the one that plays, for tools


static func read_library() -> Dictionary:
	var out := {}
	if not FileAccess.file_exists("res://audio/sfx_manifest.json"):
		return out
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sfx_manifest.json"))
	if not (m is Dictionary):
		return out
	for f in m.get("files", []):
		# every effect is a recording of skateboarding; the library also holds a few that are not, and they stay there
		if f.kind == "bed" or not (bool(f.get("skating", false)) or f.category == "splash") or not ResourceLoader.exists(f.file):          # (the splash is the one thing that is not skating: DECISIONS.md)
			continue
		var st: AudioStream = load(f.file)
		if st == null:
			continue
		if f.kind == "loop" and st is AudioStreamWAV and st.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = int(round(st.get_length() * st.mix_rate))
		if not out.has(f.category):
			out[f.category] = []
		out[f.category].append({"stream": st, "file": f.file, "strength": f.get("strength", "med"), "dur": float(f.duration), "centroid": float(f.get("centroid_hz", 2000)),
			"lufs": float(f.get("lufs", -20.0)), "surface": f.get("surface", ""), "src": f.get("source_id", f.file), "env": float(f.get("env_dbfs", -12.0)), "hit_at": float(f.get("hit_at", 0.0)), "soon_at": float(f.get("soon_at", 0.0)), "sharp_at": float(f.get("sharp_at", 0.0))})
	return out


## `seed_`: which order the takes come in. 0: another one every time somebody is listening, always the same one without a screen (every session, and every clip of it, used to begin with the same pops).
func open(s: SkaterSim, seed_ := 0) -> void:
	sim = s
	current = self
	if seed_ == 0:
		seed_ = maxi(1, int(Time.get_unix_time_from_system() * 1000.0) % 1000003) if Buses.real_mix else 7
	rng.seed = seed_
	_roll_rng.seed = seed_ + 84
	if lib.is_empty():
		lib = read_library()
	# (of the recordings of metal those that ring: a board let fall on a rail; and of grinding those that are a rail's)
	var clean: Array = lib.get("grind_metal", []).filter(func(t): return not String(t.get("src", "")) in RUMBLES)
	if clean.size() >= 5:
		lib["grind_metal"] = clean
	for q: Array in [["ring", "lock_metal", RINGS], ["grind_rail", "grind_metal", RAILS]]:
		var of: Array = lib.get(q[1], []).filter(func(t): return String(t.get("src", "")) in q[2])
		if not of.is_empty():
			lib[q[0]] = of
	rooms = RoomSound.new()
	add_child(rooms)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Hits"
		add_child(p)
		_pool.append(p)
		_base.append(OFF)
		_where.append(Vector3.ZERO)
	for i in 8:
		_tick_pool.append(_voice("Wheels"))
	for surf: String in ROLL:
		for q: Array in ROLL[surf]:
			if _decks.has(q[0]) or lib.get(q[0], []).is_empty():
				continue
			var d := Deck.new()
			d.cat = q[0]
			d.takes = lib[q[0]].duplicate()
			for t: Dictionary in d.takes:
				var of: Array = d.takes.filter(func(x): return x.get("src", x.file) == t.get("src", t.file)).map(func(x): return log(maxf(float(x.centroid), 1.0)))
				d.recs[t.get("src", t.file)] = of.reduce(func(a, b): return a + b, 0.0) / of.size()
			d.p = [_voice("Wheels"), _voice("Wheels")]
			_decks[q[0]] = d


func _exit_tree() -> void:
	if current == self:
		current = null


func _voice(bus := "Skate") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = OFF
	add_child(p)
	return p


## How far to the right of the picture's middle somebody is, -1 .. 1.
static func in_picture(cam: Camera3D, p: Vector3) -> float:
	var q := cam.global_transform.affine_inverse() * p
	return clampf(q.x / maxf(absf(q.z) * tan(deg_to_rad(cam.fov * 0.5)) * 1.78, 0.2), -1.0, 1.0)


## What the wheels of this ground are mostly made of.
func roll_cat(surf: String) -> String:
	return ROLL.get(surf, ROLL.smooth)[0][0]


## The wheels against their own level at 5.5 m/s, dB.
func roll_db() -> float:
	return _roll_now


## A grind against its own level at 6 m/s, dB.
func grind_db() -> float:
	return _grinds.gain


func slide_db() -> float:
	return _slides.gain


## The takes of a grind that are heard, and the loudest of a slide: for those who look in from outside (t30).
var _grind: Array:
	get:
		return _grinds.list.map(func(v): return {"player": _seen(v)})
var _slide: Seen:
	get:
		var out := Seen.new()
		for v: Dictionary in _slides.list:
			if not out.playing or float(v.db) > out.volume_db:
				out = _seen(v)
		return out


func _seen(v: Dictionary) -> Seen:
	var out := Seen.new()
	out.playing = v.player.playing or not Buses.real_mix
	out.volume_db = v.db
	return out


func spin_heard() -> float:
	return _run_heard(_spin)


func drag_heard() -> float:
	return _run_heard(_drag)


func body_heard() -> float:
	return _run_heard(_body)


## How loud the takes of the grind are together, LUFS.
func grind_heard() -> float:
	return _run_heard(_grinds)


func grind_pitch() -> float:
	return _grinds.pitch


func metal_heard() -> float:
	return _run_heard(_metal)


func _run_heard(r: Run) -> float:
	var pw := 0.0
	for v: Dictionary in r.list:
		pw += pow(10.0, (float(v.take.get("lufs", -20.0)) + float(v.db)) / 10.0)
	return 10.0 * log(maxf(pw, 1e-9)) / log(10.0)


## The recordings the wheels are made of at this moment.
func rolling() -> Array:
	var out: Array = []
	for c: String in _decks:
		var d: Deck = _decks[c]
		for i in 2:
			if d.gain > -60.0 and d.mix[i] > 0.0 and not d.take[i].is_empty():
				out.append(d.take[i].file)
	return out


# ---- what speed does to wheels ------------------------------------------------------------

## dB against 5.5 m/s. (Slower than 4 it goes down less: a camera turns itself up when there is little to hear.)
static func speed_db(v: float) -> float:
	# (over 5.5 m/s 17 dB for ten times the speed, it was 24: no film says which (tracked speeds: 1 to 5.5 m/s); it is what lets the hits of a fast line stand out of it: at 8 m/s 1.1 dB less)
	return ((24.0 if v < 5.5 else 17.0) * log(clampf(v, 4.0, 12.5) / 5.5) + 10.5 * log(clampf(v, 0.25, 4.0) / 4.0)) / log(10.0)


## Smooth ground hisses a little higher; paving is heard stone by stone, so its rhythm goes with the speed.
static func speed_pitch(v: float, cat: String) -> float:
	var e: float = {"roll_brick": 0.55, "roll_slabs": 0.60, "roll_wood": 0.45}.get(cat, 0.26)
	return clampf(pow(maxf(v, 0.5) / 5.5, e), 0.55, 1.6)


## Slow wheels are duller: dB of what is above SHADE_HZ.
static func speed_shade(v: float) -> float:
	return -8.5 * clampf((6.5 - v) / 5.0, 0.0, 1.0)


# ---- one-shots --------------------------------------------------------------------------

## A take that has not been heard for longest, or nearly; `strength` prefers takes of that weight when there are any.
func _take(cat: String, strength := "") -> Dictionary:
	var all: Array = lib.get(cat, [])
	for c: String in ALSO.get(cat, []):
		all = all + lib.get(c, [])
	if all.is_empty():
		return {}
	var now := sim.time if sim != null else 0.0
	var order: Array = _order.get(cat, [])
	var out_of_turn := order.slice(maxi(0, order.size() - int(all.size() * 0.6))) if all.size() > 1 else []
	if all.size() == 2:
		out_of_turn = order.slice(maxi(0, order.size() - 1))
	var can := all.filter(func(t): return not out_of_turn.has(t.file))
	if can.is_empty():
		can = all
	if strength != "":
		var of := can.filter(func(t): return t.strength == strength)
		if not of.is_empty():
			can = of
	var rested := can.filter(func(t): return now - float(_heard.get(t.file, -99.0)) >= APART)
	if rested.is_empty() and strength != "":
		# (rather one of another weight than the same again)
		rested = all.filter(func(t): return not out_of_turn.has(t.file) and now - float(_heard.get(t.file, -99.0)) >= APART)
	if not rested.is_empty():
		can = rested
	var t: Dictionary = can[rng.randi_range(0, can.size() - 1)]
	order.erase(t.file)
	order.append(t.file)
	_order[cat] = order
	_heard[t.file] = now
	return t


## `told`: what it is called in the list of what was played, when a recording does for something else (trucks leaving a rail).
## `on_blow`: begun at its blow and not at its beginning; `late`: so that the blow comes that much later than with `on_blow`.
func one(cat: String, db: float, at: Vector3, pitch := 1.0, strength := "", told := "", on_blow := false, late := 0.0) -> AudioStreamPlayer:
	if Buses.leaving:
		return null
	var t := _take(cat, strength)
	if t.is_empty():
		return null
	var k := _next
	for i in VOICES:
		if not _pool[(_next + i) % VOICES].playing:
			k = (_next + i) % VOICES
			_next = (k + 1) % VOICES
			break
	var p := _pool[k]
	# (no two pops are alike: their pitch and their strength spread more than a recording does, two critics saw all hits with the same edge and fade)
	var loose := cat in UNALIKE
	var land := cat.begins_with("land_")
	var spread := rng.randf_range(-1.0, 1.0)
	if loose:
		spread = rng.randf_range(-2.6, 0.1) if land else rng.randf_range(-2.2, 1.0)
	var two := loose and cat in LAYERED and told == ""
	var under := _roll_rng.randf_range(LAYER.x, LAYER.y) if two else 0.0
	# (two that are heard together are as loud as one was: what the second brings the first is softer by)
	var g := minf(db + float(TRIM.get(cat, 0.0)) + spread - (10.0 * log(1.0 + pow(10.0, -under / 10.0)) / log(10.0) + (1.9 if cat == "land_wood" else 0.5 if land else 0.0) if two else 0.0), HIT_MOST - NEAR)
	var wide := rng.randf_range(0.97, 1.03)
	if loose:
		wide = rng.randf_range(0.965, 1.03) if land else rng.randf_range(0.91, 1.09) if cat.begins_with("pop_") else rng.randf_range(0.94, 1.065)
	var tune := clampf(pitch * wide, 0.6, 1.7)
	p.stop()
	_fades = _fades.filter(func(f): return f.p != p)
	p.stream = t.stream
	_base[k] = g
	_where[k] = at
	p.volume_db = at_ear(g, hears(_ear.distance_to(at)) if _eared else _far)
	p.pitch_scale = tune
	var from := maxf(begins(cat, t, on_blow) - late * tune, 0.0)
	Buses.play(p, from)
	if g > ROOMLESS:
		rooms.hit(cat, g, tune)
	_second = null
	if two:
		_layer(cat, t.file, g, tune, at, on_blow, under)
	_note(told if told != "" else cat, t.file, g, at, tune, from)
	return p


## Under a hit another take of the same kind, softer, a moment later and tuned otherwise: of a small library no two hits are the same recording (two critics and three judges heard the same takes come back). Not told of in `played`: it is in `layers`.
func _layer(cat: String, than: String, g: float, tune: float, at: Vector3, on_blow: bool, under: float) -> void:
	var of: Array = []
	for c: String in LAYER_OF.get(cat, [cat]):
		of += lib.get(c, []).filter(func(t): return t.file != than)
	if of.is_empty():
		return
	var t: Dictionary = of[_roll_rng.randi_range(0, of.size() - 1)]
	var k := _next
	for i in VOICES:
		if not _pool[(_next + i) % VOICES].playing:
			k = (_next + i) % VOICES
			_next = (k + 1) % VOICES
			break
	var p := _pool[k]
	var db := g - under
	var tt := clampf(tune * _roll_rng.randf_range(0.93, 1.08), 0.6, 1.7)
	p.stop()
	_fades = _fades.filter(func(f): return f.p != p)
	p.stream = t.stream
	_base[k] = db
	_where[k] = at
	p.volume_db = at_ear(db, hears(_ear.distance_to(at)) if _eared else _far)
	p.pitch_scale = tt
	var from := maxf(begins(cat, t, on_blow) + _roll_rng.randf_range(0.0, 0.004), 0.0)
	Buses.play(p, from)
	_second = p
	layers.append({"cat": cat, "file": t.file, "db": db, "pitch": tt, "from": from})
	if layers.size() > 64:
		layers.remove_at(0)


## Where in its recording a hit is begun: right before its blow, so that it is heard with its picture (`on_blow`: a fall too, which else begins as it was recorded).
static func begins(cat: String, t: Dictionary, on_blow: bool) -> float:
	var file := String(t.file).get_file()
	if HIT_AT.has(file):
		return maxf(0.0, float(HIT_AT[file]) - LEAD) if on_blow else 0.0
	# (built with the library, where the recording crosses nothing: begun in the middle it does not click)
	return float(t.get("sharp_at", 0.0)) if cat in HITS else 0.0


## How far off the skating is heard, with the lens `d` metres from it: at the board and from 8 m on where the lens is, between them it follows the lens only weakly up to 4.85 m. The camera went from 2.7 to 3.5 and then to 4.7 m off (Ryan: higher and farther, as Tony
## Hawk's), and with it the skating by 4.5 dB under the place and the music; so it is as loud as it was in round 7. The way back from 4.85 to 8 m is so long that the level goes no quicker with the lens than it did in round 7 (airs are 1 dB louder for it, big ones 3).
## Measured over the ten runs of the sound pairs with tests/cam_move.gd (tools/audio/levels_from_lens.py).
static func hears(d: float) -> float:
	for i in range(1, HEARS.size()):
		if d <= HEARS[i].x:
			return lerpf(HEARS[i - 1].y, HEARS[i].y, (d - HEARS[i - 1].x) / (HEARS[i].x - HEARS[i - 1].x))
	return d


## How loud what is played `far` metres from the camera is set, dB: as AudioStreamPlayer3D has it for what is in front of the camera.
static func at_ear(db: float, far: float, most := HIT_MOST) -> float:
	return maxf(minf(db + 20.0 * log(UNIT / maxf(far, 0.05)) / log(10.0), most) - 3.01 + 20.0 * log(maxf(1.0 - far / FARTHEST, 1e-4)) / log(10.0), OFF)


## A pop stays where it was: what is still heard gets quieter as the camera goes.
func _follow() -> void:
	for i in VOICES:
		if _pool[i].playing:
			_pool[i].volume_db = at_ear(_base[i], hears(_ear.distance_to(_where[i])) if _eared else _far)


## The same in a little while; `ground`: only if the wheels are still on it then.
func _later(secs: float, cat: String, db: float, pitch := 1.0, ground := true, told := "") -> void:
	_soon.append({"left": secs, "cat": cat, "db": db, "pitch": pitch, "ground": ground, "told": told})


func _note(cat: String, file: String, db: float, at: Vector3, pitch := 1.0, from := 0.0) -> void:
	played.append({"t": sim.time if sim != null else 0.0, "cat": cat, "file": file, "db": db, "pitch": pitch, "pos": at, "from": from})
	if played.size() > keep_log:
		played = played.slice(played.size() - keep_log / 2)


func on_event(e: Dictionary) -> void:
	var at: Vector3 = e.get("pos", Vector3.ZERO)
	match e.e:
		"pop":
			_pop(e, at)
		"flip", "flip_more":
			# the shoe leaves the nose a moment after the tail has hit
			var wait := FLICK - sim.air_t if sim != null and sim.state == SkaterSim.S.AIR and e.e == "flip" else 0.0
			if wait > 0.01:
				_later(wait, "flick", 0.0, 1.0, false)
			else:
				one("flick", 0.0 if e.e == "flip" else -3.0, at)
		"catch":
			one("catch", 0.0 if e.get("clean", false) else -2.0, at)
		"grab":
			one("board_tap", 6.0, at, 0.96)
		"grab_end":
			if not e.get("late", false):
				one("board_tap", -2.0, at, 1.06)
		"air":
			_left(e, at)
		"push":
			# (an event that says them says them in a replay too; the simulation that runs has them anyway)
			_push_wait = float(e.get("down", sim.push_down if sim != null else 0.18))
			_push_on = float(e.get("on", sim.push_on if sim != null else 0.30))
			_push_len = float(e.get("len", sim.push_len if sim != null else 0.90))
			_pushing = 0.0
		"land":
			_land(e, at)
		"lock":
			_lock(e, at)
		"grind_end":
			_grind_left(e, at)
		"grind_on":
			_grind_over(e, at)
		"slide", "revert":
			_slide_start(e)
		"slide_end", "revert_end":
			_slide_gain = OFF
		"manual_end":
			if e.get("why", "") not in ["bail", "pop"]:
				one("set_down", -5.0, at)
		"bump":
			one("kerb_bump", clampf(-12.0 + float(e.get("speed", 1.0)) * 2.2, -11.0, 0.0), at)
		"hop":
			one("kerb_bump", clampf(-12.0 + (sim.vel.length() if sim != null else 4.0) * 1.2, -10.0, -2.0), at)
		"clip":
			one("kerb_bump", -2.0, at)
		"stumble":
			# (a foot down, or the board caught again)
			one("land_sketchy", -6.5, at)
			one("push", -3.0, at, 0.92, "", "shoe")
		"brush":
			# a hand to the wall; low, a shoe or the board along it
			one("push", clampf(-9.0 + 2.5 * float(e.get("dv", 1.0)), -8.0, 0.0), at, 0.95 if e.get("low", false) else 1.22, "", "shoe" if e.get("low", false) else "palm")
		"knock":
			var dv := float(e.get("dv", 2.0))
			if e.get("board", true):
				one("board_hit_wall", clampf(-12.0 + 2.6 * dv, -9.0, 1.0), at)
			else:
				one("push", clampf(-6.0 + 2.5 * dv, -6.0, 2.0), at, 1.15, "", "palm")
				one("thump", clampf(-14.0 + 2.0 * dv, -12.0, -5.0), at, 0.9, "", "", true)
		"no_pop":
			one("board_tap", -6.0, at)
		"drop_in":
			# the tail is stood on and lets go, then the front wheels come down on the wall
			one("coping_clack", -8.0, at)
			_coped = 0.25
			_later(0.14, "set_down", -3.0, 1.0, false)
		"step":
			one("kerb_bump", clampf(-11.0 + float(e.get("impact", 3.0)) * 2.0, -9.0, 2.0), at)
		"wall":
			one("land_light", -7.0 + (2.0 if e.get("plant", false) else 0.0), at, 1.05)
		"wall_end":
			# off it again, the wheels leaving the wall; a pop off it is heard as a pop
			if e.get("why", "") == "plant":
				one("set_down", -4.0, at)
		"bail":
			_grind_stop()
			_free = -1.0
			_slide_gain = OFF
			_push_wait = -1.0
			_pushing = -1.0
			_soon.clear()
			_slam_age = 99.0
			_slam_was = 0.0
			_slams = 0
			_ground = String(sim.surf) if sim != null else ""
			if String(e.get("why", "")) == "In the river":
				_splash(e, at)
		"respawn":
			one("set_down", -4.0, at)
		"hand_down":
			palm(at, float(e.get("v", 1.5)))
		"foot_down":
			# the sole of a shoe that he puts down beside the board to stand (the body tells it when it touches)
			one("push", clampf(-14.0 + 2.0 * float(e.get("v", 0.8)), -14.0, -10.0), at, 0.92, "", "shoe")


func _pop(e: Dictionary, at: Vector3) -> void:
	var surf: String = e.get("surf", "concrete")
	var pw := float(e.get("pow", 0.5))
	var soft := surf in ["grass", "leaves", "gravel"]
	var out_of: bool = e.get("grind", false)
	var wood: bool = surf in ["wood", "bark"] and not (_last_pop == "pop_wood" and lib.get("pop_wood", []).size() < 2)
	_last_pop = "pop_wood" if wood else "pop_concrete"
	# over wood a tail on concrete stands in every other time, a little lower: there is one take of a tail on wood
	var db := lerpf(-7.0, -1.4, pw) - (9.0 if soft else 0.0) - (1.5 if surf in ["wood", "bark"] and not wood else 0.0) - (2.5 if out_of else 0.0)
	_short(one(_last_pop, db, at, lerpf(1.04, 0.98, pw) * (0.90 if surf in ["wood", "bark"] and not wood else 1.0)), lerpf(2.4, 5.2, pw) + _roll_rng.randf_range(-0.6, 0.6))
	if out_of and surf == "steel":
		# (the bar rings as the tail leaves it)
		one("lock_metal", -11.5, at, 1.05, "", "off_metal")
	_lull = 0.02


## Off the ground. Over a lip the wheels knock on it, the front ones, then the back ones; then they turn by themselves.
func _left(e: Dictionary, at: Vector3) -> void:
	_spin_v = sim.vel.length() if sim != null else 5.0
	_free = 0.0
	if e.get("vert", false):
		one("coping_clack", -10.5, at)
		_later(2.0 * AXLE / maxf(_spin_v, 1.5), "coping_clack", -12.5, 1.03, false)
	elif e.get("kind", "") == "roll":
		one("crack_one", -2.0, at)


## How fast the board comes down, m/s: with what his body brings, and from the height legs had it up at.
static func slap(e: Dictionary) -> float:
	var imp := float(e.get("impact", 4.0))
	if e.get("vert", false):
		# what the curve takes along is not felt, but he comes down on it from where he was, and it is heard
		return sqrt(imp * imp + pow(0.55 * 4.905 * float(e.get("air", 0.5)), 2.0))
	if e.get("kind", "") == "pop":
		# (up on to something legs do not bring it all the way down again)
		return sqrt(imp * imp + 2.0 * 9.81 * LEGS * clampf(float(e.get("height", 0.0)) + minf(float(e.get("drop", 0.0)), 0.0), 0.0, 0.95))
	return imp


## How loud a landing is, dB against one that comes down at 3.6 m/s: an ollie on the flat comes down at 3 to 4.2 m/s, a drop of two metres at 7; in a
## transition all but 1 or 2 of it is taken along. With no pop (off a ledge, off the end of a rail, rolled down) the board stays under his feet and nobody's legs
## slap it down: in films 4 to 9 dB less, the less the further down.
static func land_db(e: Dictionary) -> float:
	var imp := slap(e)
	# (an ollie on the flat, 4 m/s, was as loud as a drop of two metres, for the limiter has no more room up there: three judges heard one size. So the small ones are softer, as much as films allow: the flat 1.3 over its pop, they have 0.3 to 4.8)
	var db := clampf((imp - 4.3) * (2.1 if imp < 4.3 else 1.0), -9.0, 3.2)
	if e.get("vert", false):
		return db + 0.2
	if e.get("kind", "pop") in FELL:
		return maxf(db - lerpf(3.8, 2.4, clampf((imp - 3.0) / 3.5, 0.0, 1.0)), -10.0)
	# (up on to something: legs draw the board up under him and set it down)
	return db - 0.2 if float(e.get("drop", 0.0)) < -0.15 else db


func _land(e: Dictionary, at: Vector3) -> void:
	var surf: String = e.get("surf", "concrete")
	var imp := slap(e)
	var q := int(e.get("quality", 2))
	var db := land_db(e)
	if surf in ["grass", "leaves", "gravel"]:
		db -= 8.0
	var k := lerpf(1.05, 0.95, clampf(imp / 9.0, 0.0, 1.0))
	# down in a transition he comes on to it from high up: the weight is a second recording, as it is in a drop
	var weight: bool = e.get("vert", false) and imp > 3.6 and (imp <= 5.6 or surf in ["wood", "bark"] or q == 0)
	# (a clean one is all four wheels at once)
	var clean := q >= 2 or weight
	if surf in ["wood", "bark"]:
		_short(one("land_wood", db, at, k, "", "", clean), imp)
	elif q == 0:
		one("land_sketchy", db, at)
	elif imp > 5.6:
		# four wheels and the whole weight on the deck: the two are two recordings
		one("land_heavy", db, at, 1.0, "heavy" if imp > 8.0 else "", "", true)
		one("land_light", db - 4.5, at, 0.94, "", "", true, LATER)
	else:
		_short(one("land_light", db, at, k, "", "", clean), imp)
		# (nobody sets all four wheels down at once every time: now and then one truck is a moment later than the other)
		if wander > 0.0 and _roll_rng.randf() < 0.45 and imp > 1.8:
			_later(_roll_rng.randf_range(0.014, 0.045), "land_light", db - _roll_rng.randf_range(6.5, 10.0), k * _roll_rng.randf_range(1.02, 1.12), true, "axle")
	_bite = BITE
	_bite_half = BITES_VERT if e.get("vert", false) else BITES
	_weigh(imp, db, at)
	Buses.bass_gives_way(lerpf(5.0, 11.0, clampf((imp - 2.5) / 4.5, 0.0, 1.0)))
	if imp > 6.0 and surf not in ["grass", "leaves", "gravel"]:
		# (trucks and deck rattle after a hard one)
		_later(_roll_rng.randf_range(0.055, 0.10), "set_down", -6.0 - 3.0 * _roll_rng.randf() + 0.8 * minf(imp - 6.0, 3.0), _roll_rng.randf_range(0.82, 1.22))
	if surf == "steel":
		one("lock_metal", db - 11.5, at, 0.8, "", "off_metal")
	if weight:
		_short(one("land_heavy", db - 4.0, at, 1.05, "", "", true, LATER), minf(imp, 4.6))
	_free = -1.0
	_knock = maxf(_knock, 1.5 * clampf(imp / 5.0, 0.2, 1.0))


## A soft landing is short and dry, a hard one rings on: the softer the sooner its recording is let go of (they were all one shape).
func _short(p: AudioStreamPlayer, imp: float) -> void:
	if p == null or imp > 5.6:
		return
	var hard := clampf((imp - 1.6) / 4.0, 0.0, 1.0)
	for q: AudioStreamPlayer in [p, _second]:
		if q != null:
			_fades.append({"p": q, "stream": q.stream, "left": lerpf(0.040, 0.16, hard) * _roll_rng.randf_range(0.55, 1.6), "over": lerpf(0.07, 0.24, hard) * _roll_rng.randf_range(0.6, 1.5), "db": _base[_pool.find(q)]})


## He goes into the river: the only thing that is not cut from skateboarding (DECISIONS.md), water in recordings of water, played slower as it is one body and not a glass. Louder the faster he goes in.
func _splash(e: Dictionary, at: Vector3) -> void:
	var v: Vector3 = e.get("vel", Vector3.ZERO)
	one("splash", clampf(-9.0 + 1.1 * (maxf(v.length(), 1.0) - 1.0), -9.0, -1.5), at, 0.62)


## The weight under a landing (the bottom of one, played slower: tools/audio/build_library.py, thump): the harder he comes down the more, under a soft one none.
func _weigh(imp: float, db: float, at: Vector3) -> void:
	var w := minf(db, 0.0) - 8.5 + 0.75 * (imp - 3.8)
	if w > -13.0 and imp > 2.8:
		one("thump", minf(w, -4.5), at, 1.0, "", "", true)


func _lock_cat(surf: String, kind: String) -> String:
	if surf == "steel":
		return "lock_metal"
	return "coping_clack" if kind == "coping" else "lock_concrete"


func _lock(e: Dictionary, at: Vector3) -> void:
	var v := float(e.get("speed", 5.0))
	one(_lock_cat(e.get("surf", "concrete"), e.get("kind", "")), clampf(-4.5 + v * 0.8, -4.0, 1.0), at)
	if not e.get("stall", false):
		_grind_on(e)


## What a grind sounds like as long as it lasts.
func _grind_on(e: Dictionary, begin := true) -> void:
	var surf: String = e.get("surf", "concrete")
	var sl: bool = SkaterSim.GRINDS[e.type].slide
	_edge_of = surf
	if surf == "steel":
		_grinds.cat = "slide_metal" if sl else "grind_metal"
	elif e.get("kind", "") == "coping" and not sl:
		_grinds.cat = "grind_coping"
	else:
		_grinds.cat = "slide_ledge" if sl else "grind_concrete"
	if begin:
		_chat_t = 0.0
		_ring = _roll_rng.randf_range(0.82, 1.12)
		_chat = 0.15
		_grinds.gain = -8.0
		_run_take(_grinds, 0.0)


## On to the next edge without a pop: its trucks knock on it, and if it is of something else it sounds like that.
func _grind_over(e: Dictionary, at: Vector3) -> void:
	if _grinds.cat == "":
		return
	one(_lock_cat(e.get("surf", "concrete"), e.get("kind", "")), clampf(-13.0 + float(sim.grind_v if sim != null else 5.0) * 0.6, -12.0, -7.0), at, 1.05, "", "on_" + String(e.get("surf", "concrete")))
	var was := _grinds.cat
	var gain := _grinds.gain
	_grind_on({"type": e.get("type", sim.grind_type if sim != null else "5050"), "surf": e.get("surf", "concrete"), "kind": e.get("kind", "")}, false)
	if _grinds.cat != was:
		_run_take(_grinds, 0.06)
	_grinds.gain = gain


func _grind_stop() -> void:
	_grinds.cat = ""


## Off it: the trucks knock against its end; popped out of it, the pop is what is heard, and a slam is a slam.
func _grind_left(e: Dictionary, at: Vector3) -> void:
	var was := _grinds.cat
	_grind_stop()
	var why: String = e.get("why", "end")
	if why in ["pop", "bail"] or (was == "" and not e.get("stall", false)):
		return
	var cat := _lock_cat(e.get("surf", "concrete"), e.get("kind", ""))
	var v := sim.grind_v if sim != null else 5.0
	one(cat, clampf(-12.0 + v * 0.5, -11.5, -8.0), at, 1.06, "", "off_" + cat.trim_prefix("lock_").trim_suffix("_clack"))


# ---- what lasts --------------------------------------------------------------------------

func _run_take(r: Run, fade: float) -> void:
	if Buses.leaving:
		return
	var t := _take("grind_rail" if r.cat == "grind_metal" and lib.has("grind_rail") and _roll_rng.randf() < 0.6 else r.cat)
	if t.is_empty():
		return
	var p := _voice()
	p.stream = t.stream
	p.volume_db = OFF
	var dur := float(t.dur)
	# (joined on, it begins somewhere in its own first part, so that no join sounds like the last)
	var from := rng.randf_range(0.0, minf(0.12, maxf(dur - 0.30, 0.0))) if fade > 0.0 else 0.0
	var k := rng.randf_range(0.975, 1.025)
	p.pitch_scale = r.pitch * k
	Buses.play(p, from)
	r.list.append({"player": p, "db": OFF, "take": t, "age": 0.0, "left": maxf(dur - from - 0.015, 0.1), "fade": fade, "out": minf(0.16, dur * 0.45), "pitch": k, "done": false})
	_note(r.cat, t.file, float(GRIND_AT.get(r.cat, -21.0)) - float(t.get("lufs", -20.0)), global_position, r.pitch * k)


## One frame of something that lasts: `want` dB against its own level, OFF when it is over.
func _run_on(r: Run, want: float, pitch: float, dt: float, up: float, down: float) -> void:
	r.gain = move_db(r.gain, want, dt, up if want > r.gain else down)
	r.pitch = pitch
	if want > OFF and r.cat != "":
		var last: Dictionary = r.list[-1] if not r.list.is_empty() else {}
		if last.is_empty() or (not last.done and (float(last.left) - float(last.age)) < float(last.out) + dt):
			if not last.is_empty():
				last.done = true
			_run_take(r, float(last.out) if not last.is_empty() else 0.03)
	for i in range(r.list.size() - 1, -1, -1):
		var v: Dictionary = r.list[i]
		var p: AudioStreamPlayer = v.player
		var f := 1.0
		if float(v.fade) > 0.0:
			f = clampf(float(v.age) / float(v.fade), 0.0, 1.0)
		f *= clampf((float(v.left) - float(v.age)) / float(v.out), 0.0, 1.0)
		v.db = maxf(r.gain + float(GRIND_AT.get(_cat_of(v), -21.0)) - float(v.take.get("lufs", -20.0)) + 10.0 * log(maxf(f, 1e-6)) / log(10.0), OFF)
		p.volume_db = at_ear(float(v.db), _far, RUN_MOST)
		p.pitch_scale = clampf(pitch * float(v.pitch), 0.5, 1.6)
		v.age = float(v.age) + dt * p.pitch_scale
		if float(v.age) > float(v.left) + 0.05 or (r.gain < -60.0 and float(v.age) > 0.05):
			p.queue_free()
			r.list.remove_at(i)


func _cat_of(v: Dictionary) -> String:
	return String(v.take.file).get_file().get_basename().rstrip("0123456789").trim_suffix("_")


## Heard again in the middle of it (a replay that was stopped, or begins there): the grind or the slide that this event began.
func go_on(e: Dictionary) -> void:
	match e.e:
		"lock":
			if _grinds.cat == "" and not e.get("stall", false):
				_grind_on(e)
		"slide", "revert":
			if _slides.list.is_empty() or _slide_gain <= OFF:
				_slide_start(e)


func _slide_start(e: Dictionary) -> void:
	if Buses.leaving:
		return
	_slides.cat = "powerslide"
	_slides.gain = -20.0
	_slide_gain = 0.0 if e.e == "slide" else -3.5
	_run_take(_slides, 0.0)


# ---- falls --------------------------------------------------------------------------------

## Where in a recording its blow is (s), if not at the beginning: a fall is heard when it lands.
const HIT_AT := {
	"bail_01.wav": 0.338, "bail_02.wav": 0.098, "bail_03.wav": 0.042, "bail_04.wav": 0.131, "bail_05.wav": 0.097, "bail_06.wav": 0.117,
	"board_tumble_03.wav": 0.282, "board_tumble_06.wav": 0.052, "board_tumble_08.wav": 0.134,
}
const LEAD := 0.012              # begun this long before it
const SOFT := ["grass", "leaves", "gravel"]
const SOFT_BY := 1.2             # m/s: on soft ground a knock is heard as one so much slower
const SLAM := 1.5                # m/s: slower than that it is not a slam
const TOUCH := 0.7               # ... or of a hand or a shoe, not heard
const UNREAL := 40.0             # m/s: eighty metres down; nothing falls so far here
const STALE := 0.30              # s: the same number to the last digit from the same part within that, for the third time on end, is an old blow told again (two can be real)
const DRAG := 5.0                # m/s2: how fast the ground stops what slides on it
const ALONE := -5.0              # dB: wheels with nobody on them
const AIR_LIFT := 6.2            # dB the place is louder while he is in the air (the hush is the place, not nothing), and ROLL_LIFT while he rolls; standing: not at all.
                                 # (5.5 and 2.25 gave a range of level of 16.5 dB on the ten moments the critics had, the aim is 15 to 16. Chosen on those ten AND on 17 other moments, over stems: these give 16.0 on the ten and 14.9 on the 17; 5.5 and 2.25 gave 15.6 there)
const ROLL_LIFT := 2.75
const WITH_MUSIC := 0.28         # ... of it with music on: the place would be 1.7 dB under the music (measured), with a third of it 5
const STAND_TURN := -12.0        # dB of a wheel that scrapes as he turns on the spot


## A recording of a fall at a skate spot holds the whole slam, so one goes a long way. The first hard knock of his hips, chest, a
## shoulder or a knee starts it, with its blow on that knock. Another one is heard if it is a good deal harder, or a real one well
## after. `part` below zero: no knock, he has begun to slide.
func on_thud(speed: float, at: Vector3, part: int) -> void:
	# (no part of him comes down at that: a wrong number is not heard)
	if _wrong(speed, part):
		return
	speed -= SOFT_BY if _ground in SOFT else 0.0
	if part < 0:
		# (it lasts as long as he slides: update)
		_slid = maxf(_slid, speed)
		return
	if part in [Fall.LLA, Fall.RLA, Fall.LFT, Fall.RFT]:
		_touch(speed, at, part)
		return
	# (of a head alone there is no recording)
	if part == Fall.HEAD or speed < SLAM:
		return
	if _slams > 0 and not (_slam_age > 0.10 and speed > _slam_was + 1.0) and not (_slam_age > 0.55 and speed > 2.2):
		return
	one("bail", clampf(-13.0 + speed * 3.2, -10.0, 2.0), at, clampf(1.10 - 0.03 * speed, 0.90, 1.08) * (0.94 if _slams > 0 else 1.0), "", "", true)
	one("thump", clampf(-14.0 + speed * 2.0, -12.0, -5.0), at, 0.94, "", "", true)
	_slams += 1
	_slam_age = 0.0
	_slam_was = speed


## A body that does not move any more tells its last blow over and over (Nov 27, the falls' bug in stepping off: every 0.1 s, the same to the last digit). What is taken for
## that is counted: 0 when the fall tells the truth.
func _wrong(speed: float, part: int) -> bool:
	var bad := speed > UNREAL
	if part >= 0 and not bad:
		var was: Array = _told.get(part, [-1.0, 99.0, 0])
		var again: int = int(was[2]) + 1 if speed == float(was[0]) and float(was[1]) < STALE and float(was[1]) > 0.03 else 0
		_told[part] = [speed, 0.0, again]
		bad = again >= 2
	if bad:
		swallowed += 1
		if swallowed == 1:
			push_warning("sound: a wrong number from the fall is not played: part %d at %.2f m/s" % [part, speed])
	return bad


## A shoe that comes to the ground, a hand that catches him: the sole of a shoe on the ground, as recorded when somebody pushes, higher for a palm. One at a
## time, and none of the one that was just heard.
func _touch(speed: float, at: Vector3, part: int) -> void:
	if speed < TOUCH or _since_touch < 0.07 or float(_touched.get(part, 99.0)) < 0.25:
		return
	var hand: bool = part in [Fall.LLA, Fall.RLA]
	one("push", clampf(-5.0 + 2.2 * (speed - TOUCH), -5.0, 3.0), at, 1.22 if hand else 0.92, "", "palm" if hand else "shoe")
	_since_touch = 0.0
	_touched[part] = 0.0


## dB of the scrape of a wheel that is turned round under him on the spot (`turn`: how fast, 0 to 1), nothing when he hardly turns.
static func turn_scrape(turn: float) -> float:
	return OFF if absf(turn) < 0.15 else STAND_TURN + 14.0 * log(absf(turn)) / log(10.0)


## A palm on the ground or on a wall while he rides: he comes down deep and a hand catches him. `v`: how fast it comes down, m/s. (Whoever makes the contact calls it or sends `hand_down`.)
func palm(at: Vector3, v: float) -> void:
	one("push", clampf(-7.0 + 1.6 * v, -7.0, 0.0), at, 1.22, "", "palm")


## Every part of him, and the board, as it comes down on something (fall.gd: contact, where it has one): on what, and how fast it goes along it. The knocks are
## on_thud's; he slides as long as one of him does.
func on_contact(e: Dictionary) -> void:
	if float(e.get("v", 0.0)) > UNREAL:
		return
	_ground = String(e.get("surf", ""))
	var part := int(e.get("part", 0))
	if part in [Fall.LFT, Fall.RFT] and _ground in ["wood", "bark"] and float(e.get("v", 0.0)) > 0.6:
		# the foot that comes down on the deck as he steps on to his board again
		one("board_tap", clampf(-8.0 + 3.0 * (float(e.v) - 0.6), -8.0, -3.0), e.get("at", Vector3.ZERO), 0.9)
		_ground = ""
	if part < Fall.N and part != Fall.HEAD and float(e.get("along", 0.0)) > 1.0:
		_slid = maxf(_slid, 0.9 * float(e.along))


func on_board_hit(speed: float, at: Vector3) -> void:
	one("board_tumble", clampf(-13.0 + speed * 2.2, -12.0, 1.0), at, 1.0, "", "", true)


# ---- continuous ---------------------------------------------------------------------------

## Once a drawn frame. The wheels, the grind and the slide follow the simulation.
func update(dt: float) -> void:
	if sim == null or Buses.leaving:
		return
	global_position = sim.pos + Vector3.UP * 0.05
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_eared = cam != null
	_ear = cam.global_position if _eared else Vector3.ZERO
	_far = hears(_ear.distance_to(global_position)) if _eared else 3.4
	Buses.pan(in_picture(cam, global_position) if _eared else 0.0, dt)
	_follow()
	Buses.bass(dt)
	var sp := sim.vel.length()
	var riding: bool = sim.state == SkaterSim.S.RIDE and sim.grounded
	var walling: bool = sim.state == SkaterSim.S.WALL
	_slam_age += dt
	_since_touch += dt
	# the place: more in the air, a little while he rolls, not when he stands (what it is: place_sound.gd)
	var standing: bool = sim.get("stands") == true
	var told := WITH_MUSIC if Buses.music_heard() else 1.0
	Buses.gust = clampf((sim.vel.length() - 2.0) / 7.0, 0.0, 1.0) if sim.state == SkaterSim.S.AIR else 0.0
	Buses.fell = sim.state == SkaterSim.S.BAIL
	Buses.place_lift = AIR_LIFT * told if sim.state == SkaterSim.S.AIR else ROLL_LIFT * told if sim.state in [SkaterSim.S.RIDE, SkaterSim.S.WALL] and not standing and sp > 0.5 else 0.0          # (not in a grind: the bed is not lifted under what is the loudest thing)
	for k: int in _touched:
		_touched[k] = float(_touched[k]) + dt
	for k: int in _told:
		_told[k][1] = float(_told[k][1]) + dt
	_wheels(dt, sp, riding, walling)
	_knocks(dt, sp, riding)
	_foot(dt)
	# grind
	if _grinds.cat != "" and sim.state == SkaterSim.S.GRIND:
		var gv := clampf(sim.grind_v, 0.4, 11.0)
		_edge_joints(gv)
		_chatter(dt, gv)
		# (6 dB less at half the speed made what is ridden at 2 to 3 m/s hardly heard: 4; and it swells and dies with the edge and his weight on it)
		var gd := 13.0 * log(gv / 6.0) / log(10.0) + clampf(absf(sim.bal) * 2.0, 0.0, 2.0) + clampf(wander * (1.3 * _sway + 1.1 * _grain), -3.5, 3.5)
		var gp := clampf(pow(gv / 6.0, 0.16), 0.75, 1.15)
		_run_on(_grinds, gd, gp, dt, SWELLS, DIES)
		_metal.cat = "grind_metal" if _grinds.cat in ["grind_concrete", "grind_coping", "slide_metal"] else ""
		_run_on(_metal, gd - METAL if _metal.cat != "" else OFF, gp * 0.96, dt, SWELLS, DIES)
	else:
		_grinds.cat = ""
		_metal.cat = ""
		_edge_cells.clear()
		_run_on(_grinds, OFF, _grinds.pitch, dt, SWELLS, DIES)
		_run_on(_metal, OFF, _metal.pitch, dt, SWELLS, DIES)
	# slide
	var sg := OFF
	if _slide_gain > OFF and sim.state == SkaterSim.S.RIDE and sim.slide_dir != 0:
		sg = _slide_gain + 14.0 * log(clampf(sp, 0.6, 10.0) / 6.0) / log(10.0)
	if sg <= OFF:
		_slides.cat = ""
	_run_on(_slides, sg, clampf(pow(clampf(sp, 1.0, 10.0) / 6.0, 0.12), 0.8, 1.1), dt, SWELLS, DIES)
	# cloth and shoes along the ground after a fall
	_slid = maxf(_slid - DRAG * dt, 0.0) if sim.state == SkaterSim.S.BAIL else 0.0
	_body.cat = "scrape" if _slid > 0.8 else ""
	_run_on(_body, 14.0 * log(_slid / 5.0) / log(10.0) + 2.0 if _slid > 0.8 else OFF, clampf(0.80 + 0.03 * _slid, 0.8, 1.0), dt, 0.02, 0.05)
	# the sole of the shoe that brakes
	var dg := OFF
	if standing:
		# he turns on the spot: the wheels scrape on the ground as he swings the board round
		dg = turn_scrape(float(sim.get("stand_turn")))
		_drag.cat = "scrape" if dg > OFF else ""
	elif riding and sim.braking > 0.25 and sp > 0.6 and sim.slide_dir == 0:
		_drag.cat = "scrape"
		dg = 12.0 * log(clampf(sp, 0.6, 9.0) / 5.0) / log(10.0) + 6.0 * (sim.braking - 1.0)
	else:
		_drag.cat = ""
	_run_on(_drag, dg, 0.85 if standing else clampf(pow(clampf(sp, 1.0, 9.0) / 5.0, 0.15), 0.8, 1.1), dt, 0.05, 0.05)
	# wheels that turn free
	var fg := OFF
	if sim.state == SkaterSim.S.AIR and _free >= 0.0:
		_free += dt
		if _free > 0.07:
			_spin.cat = "wheel_spin"
			fg = 14.0 * log(clampf(_spin_v, 1.0, 11.0) / 7.0) / log(10.0) - 1.5 * _free
	else:
		_free = -1.0
	if fg <= OFF:
		_spin.cat = ""
	_run_on(_spin, fg, clampf(pow(clampf(_spin_v, 1.0, 11.0) / 7.0, 0.3), 0.7, 1.15) * (1.0 - 0.05 * maxf(_free, 0.0)), dt, 0.16, 0.012)
	_give_back()
	rooms.update(dt)


## Grinds, slides and what drags along the ground, as the place gives them back.
func _give_back() -> void:
	var at := {}
	for q: Run in [_grinds, _metal, _slides, _drag, _body]:
		if q.cat != "" and q.gain > -60.0:
			var c: String = "grind_concrete" if q.cat == "grind_coping" else q.cat
			at[c] = maxf(float(at.get(c, OFF)), q.gain + float(GRIND_AT.get(q.cat, -21.0)))
	for c: String in LASTS:
		rooms.lasting(c, float(at.get(c, OFF)))


func _wheels(dt: float, sp: float, riding: bool, walling: bool) -> void:
	_lull = maxf(0.0, _lull - dt)
	# how hard the ground presses: its curve, seen in how fast the board's own up turns along the way
	var along := sim.vel / sp if sp > 0.5 else Vector3.ZERO
	var turn := clampf(-(sim.up - _up).dot(along) / maxf(dt, 1e-4), -6.0, 6.0) if riding else 0.0
	_up = sim.up
	_load = lerpf(_load, turn * sp, 1.0 - exp(-dt / 0.06))
	_knock = maxf(0.0, _knock - dt * 14.0)
	_drift_t -= dt
	if _drift_t <= 0.0:
		_drift_t = rng.randf_range(0.5, 1.4)
		_drift_to = rng.randf_range(-1.0, 1.0)
	_drift = lerpf(_drift, _drift_to, 1.0 - exp(-dt / 0.5))
	# the ground's grain and the way he rides: never one level for long
	# (two walks of one standard deviation each: quick with the ground, slow with the rider)
	_grain = _grain * exp(-dt / 0.07) + _roll_rng.randfn() * sqrt(1.0 - exp(-2.0 * dt / 0.07))
	_sway = _sway * exp(-dt / 0.8) + _roll_rng.randfn() * sqrt(1.0 - exp(-2.0 * dt / 0.8))
	var want := OFF
	var alone := _alone(dt) if sim.state == SkaterSim.S.BAIL else 0.0
	if alone > 0.4:
		want = speed_db(alone) + ALONE
		sp = alone
	if (riding or walling) and _lull <= 0.0 and sp > 0.25:
		want = speed_db(sp)
		want += clampf(absf(sim.lat_acc) * 0.34, 0.0, 3.0)
		want += clampf(wander * (0.9 * _sway + 0.9 * _grain * float(ROUGH.get(sim.surf, 1.0))), -3.5, 3.5)
		# (crouched before a pop the weight is on the tail and off the front wheels: quieter)
		if sim.loading:
			want -= 3.0 * clampf(sim.load_t / 0.2, 0.0, 1.0)
		# (how hard the curve presses them: in a transition wheels were 5 dB up right after the landing, which stood only 8 dB over them; in films of vert landings it is 20)
		want += clampf(6.0 * log(maxf(1.0 + _load / 9.8, 0.3)) / log(10.0), -4.0, 2.0)
		want += _knock
		if sim.manual != 0:
			want -= 4.0
		if walling:
			want -= 2.0
		if absf(sim.slide_yaw) > 20.0:
			want -= 7.0
	# (on a wall and off it wheels swell and go; from the ground they are there with the hit and gone with the pop)
	if walling:
		_off_wall = 0.15
	_off_wall = maxf(_off_wall - dt, 0.0)
	var soft := 0.030 if _off_wall > 0.0 else 0.0
	# (a landing settles into rolling, the wheels bite over 60 to 150 ms after the hit, and a pop leaves them to die away: not a switch)
	_bite = maxf(_bite - dt, 0.0)
	if _bite > BITE - ALONE_FOR:
		_roll_now = minf(_roll_now, want - 18.0)
	else:
		_roll_now = move_db(_roll_now, want, dt, maxf(0.042, soft) if want < _roll_now and want <= OFF and sim.state == SkaterSim.S.AIR else maxf(0.030, soft) if want < _roll_now else maxf(_bite_half if _bite > 0.0 else 0.007, soft))
	var of: Array = ROLL.get(sim.surf, ROLL.smooth)
	var at := float(ROLL_AT.get(sim.surf, ROLL_AT.smooth))
	# (two wheels are thinner than four, and a wall is hollow)
	var shade := speed_shade(sp) - 6.0 * clampf(_bite / BITE, 0.0, 1.0) - (3.5 if sim.manual != 0 else 0.0) - (4.0 if walling else 0.0)
	if sim.surf in ["grass", "leaves", "gravel"]:
		shade -= 8.0
	for c: String in _decks:
		var part := OFF
		for q: Array in of:
			if q[0] == c:
				part = q[1]
		_deck(_decks[c], (_roll_now + at + part) if part > OFF and _roll_now > -70.0 else OFF, sp, dt)
		rooms.lasting(c, _decks[c].gain if _decks[c].gain > -70.0 else OFF, speed_pitch(sp, c))
	if _roll_now > -60.0:
		Buses.shade(shade)


## How fast the board rolls on by itself after a fall, m/s (0: it lies, flies or slides). By where it is drawn, so that it is the same when it is seen again.
func _alone(dt: float) -> float:
	var up := get_parent()
	var anim: Variant = up.get("anim") if up != null else null
	var b: Variant = anim.get("board") if anim != null else null
	if not (b is Node3D) or dt <= 0.0:
		return 0.0
	var x: Transform3D = b.global_transform
	var v := (x.origin - _board_at) / dt
	_board_at = x.origin
	_board_ay = lerpf(_board_ay, clampf((v.y - _board_vy) / dt, -60.0, 60.0), 1.0 - exp(-dt / 0.05))
	_board_vy = v.y
	var along := absf(v.dot(x.basis.z.normalized()))
	var rolls := x.basis.y.normalized().y > 0.8 and along > 0.85 * v.length() and v.length() < 13.0 and absf(_board_ay) < 4.0
	_alone_t = _alone_t + dt if rolls else 0.0
	return along if _alone_t > 0.08 else 0.0


func _deck(d: Deck, level: float, sp: float, dt: float) -> void:
	# (the level is LUFS; what comes or goes with the ground does so over a few hundredths)
	d.gain = move_db(d.gain, level, dt, 0.010)
	if d.gain <= -75.0:
		for i in 2:
			_deck_off(d, i)
			d.mix[i] = 0.0
		d.left = 0.0
		return
	d.left -= dt
	if d.left <= 0.0 or not d.runs[d.on]:
		var fresh := not d.runs[d.on]
		var other := d.on if fresh else 1 - d.on
		var was: Dictionary = {} if fresh else d.take[d.on]
		var t := _loop(d, sp)
		var from := rng.randf_range(0.0, maxf(float(t.dur) - 0.1, 0.0))
		if was.get("file", "") == t.file:
			from = other_place(d.p[d.on].get_playback_position(), float(t.dur), rng.randf())
		d.take[other] = t
		d.p[other].stream = t.stream
		Buses.play(d.p[other], from)
		d.runs[other] = true
		d.mix[other] = 1.0 if fresh else 0.0
		d.on = other
		d.left = rng.randf_range(1.9, 3.6)
	var k := speed_pitch(sp, d.cat) * (1.0 + 0.012 * _drift)
	for i in 2:
		d.mix[i] = move_toward(d.mix[i], 1.0 if i == d.on else 0.0, dt / 0.35)
		var p := d.p[i]
		if d.mix[i] <= 0.0:
			if i != d.on:
				_deck_off(d, i)
			continue
		# wheels are wheels: a loop that was recorded hotter is no louder
		p.volume_db = at_ear(d.gain - float(d.take[i].get("lufs", -20.0)) + 0.8 * _drift + 10.0 * log(maxf(d.mix[i], 1e-5)) / log(10.0), _far, MOST)
		p.pitch_scale = k


func _deck_off(d: Deck, i: int) -> void:
	if d.runs[i]:
		d.p[i].stop()
		d.runs[i] = false


## Which loop for this speed: the duller recordings for slow wheels, the brighter ones for fast. It stays with one recording, for it is the
## same board: another comes only when the speed has become that one's by far. Of one recording never the take that plays now, if there is another.
func _loop(d: Deck, sp: float) -> Dictionary:
	var lo := INF
	var hi := -INF
	for s: String in d.recs:
		lo = minf(lo, d.recs[s])
		hi = maxf(hi, d.recs[s])
	var want := lerpf(lo, hi, clampf((sp - 1.5) / 7.0, 0.0, 1.0))
	var best := ""
	for s: String in d.recs:
		if best == "" or absf(d.recs[s] - want) < absf(d.recs[best] - want):
			best = s
	if not d.recs.has(d.fam) or absf(d.recs[d.fam] - want) > absf(d.recs[best] - want) + STAY:
		d.fam = best
	var of := d.takes.filter(func(t): return t.get("src", t.file) == d.fam)
	var other := of.filter(func(t): return t.file != d.take[d.on].get("file", ""))
	if not other.is_empty():
		of = other
	return of[rng.randi_range(0, of.size() - 1)]


## Where a loop of `dur` seconds goes on when it was at `now`: a quarter of it away or more, `f` 0..1 says where.
static func other_place(now: float, dur: float, f: float) -> float:
	return fmod(now + (0.25 + 0.5 * f) * dur, dur)


## Joints in the ground, the edge of one ground and the next, the coping: front wheels, then the back ones.
func _knocks(dt: float, sp: float, riding: bool) -> void:
	_coped = maxf(0.0, _coped - dt)
	for i in range(_soon.size() - 1, -1, -1):
		var q: Dictionary = _soon[i]
		q.left = float(q.left) - dt
		if float(q.left) <= 0.0:
			_soon.remove_at(i)
			if riding or not q.ground:
				one(q.cat, q.db, global_position, q.pitch, "", q.get("told", ""))
	_gritty(dt, sp, riding)
	_tick_along(dt, sp, riding)
	if riding and sp > 0.8:
		var along := Vector3(sim.vel.x, 0.0, sim.vel.z).normalized()
		_joints(dt, sp, along)
		if sim.surf != _was_surf and _was_surf != "" and sp > 1.2:
			_two("crack_wood" if sim.surf in ["wood", "bark"] or _was_surf in ["wood", "bark"] else "crack_one", clampf(-1.0 + 12.0 * log(sp / 5.5) / log(10.0), -8.0, 3.0), sp)
		_was_surf = sim.surf
		# over the coping
		if _coped <= 0.0 and (_was_up < 0.55 and sim.up.y > 0.9 or _was_up > 0.9 and sim.up.y < 0.55):
			one("coping_clack", clampf(-12.5 + sp, -10.5, -3.5), global_position)
	_was_up = sim.up.y if riding else _was_up


## Grit and little stones under the wheels, now and then and never evenly: knocks of wheels, short and soft (three judges: theirs has small irregular clicks all along its rolling, ours is a band of noise).
func _gritty(dt: float, sp: float, riding: bool) -> void:
	if not riding or sp < 1.2 or wander <= 0.0 or not GRIT.has(sim.surf):
		return
	_grit -= dt * sp
	if _grit > 0.0:
		return
	_grit = -log(maxf(_roll_rng.randf(), 1e-3)) * float(GRIT[sim.surf])
	one("crack_one", _roll_rng.randf_range(-9.0, 1.0) + clampf(10.0 * log(sp / 6.0) / log(10.0), -5.0, 1.5), global_position, _roll_rng.randf_range(1.05, 1.55), "", "grit")


## Pebbles, joints and cracks: short takes cut out of recordings of rolling, thrown by the ground's kind and the speed, uneven in size and time. They go with the wheels: as loud as they are, as dull as they are when they are slow.
func _tick_along(dt: float, sp: float, riding: bool) -> void:
	if not riding or sp < 0.6 or wander <= 0.0 or _roll_now < -60.0 or not TICK_EVERY.has(sim.surf) or lib.get("tick", []).is_empty():
		return
	_tick_m -= dt * sp * (0.6 if sim.manual != 0 else 1.0)
	for k in 2:
		if _tick_m > 0.0:
			return
		_tick_m += float(TICK_EVERY[sim.surf]) * (0.2 - 0.8 * log(maxf(_roll_rng.randf(), 1e-3)))
		_tick()
	_tick_m = maxf(_tick_m, 0.0)


func _tick() -> void:
	var of: Array = lib["tick"]
	var t: Dictionary = of[_roll_rng.randi_range(0, of.size() - 1)]
	for k in 6:
		if not _tick_last.has(t.file):
			break
		t = of[_roll_rng.randi_range(0, of.size() - 1)]
	_tick_last.append(t.file)
	if _tick_last.size() > mini(14, of.size() / 2):
		_tick_last.remove_at(0)
	var db := _roll_now + float(ROLL_AT.get(sim.surf, ROLL_AT.smooth)) + TICK + clampf(TICK_SD * _roll_rng.randfn(), -9.0, 9.0)
	var p := _tick_pool[_tick_next]
	_tick_next = (_tick_next + 1) % _tick_pool.size()
	var pitch := _roll_rng.randf_range(0.75, 1.30)
	p.stop()
	p.stream = t.stream
	p.volume_db = at_ear(db, _far, MOST)
	p.pitch_scale = pitch
	Buses.play(p)
	ticks.append({"t": sim.time, "db": db, "pitch": pitch, "file": t.file})
	if ticks.size() > 400:
		ticks = ticks.slice(200)


## Trucks chatter along an edge: knocks of them, uneven, growing as it goes on; on metal and stone some ring on. (A deck that slides on stone has no truck on it.)
func _chatter(dt: float, v: float) -> void:
	if wander <= 0.0 or _grinds.cat == "slide_ledge":
		return
	_chat_t += dt
	_chat -= dt * v
	if _chat > 0.0:
		return
	_chat = CHATTER * (0.3 - 0.7 * log(maxf(_roll_rng.randf(), 1e-3)))
	var steel := _edge_of == "steel"
	# (the rail rings under it, one rail at one pitch)
	if steel and lib.has("ring") and _roll_rng.randf() < 0.45:
		one("ring", lerpf(-19.0, -14.0, clampf(_chat_t / 0.9, 0.0, 1.0)) + _roll_rng.randf_range(-3.0, 2.0), global_position, _ring * _roll_rng.randf_range(0.985, 1.015), "", "chatter")
		return
	var cat := "lock_metal" if steel or _roll_rng.randf() < 0.3 else "coping_clack" if _grinds.cat == "grind_coping" else "lock_concrete"
	var db := lerpf(-20.0, -13.5, clampf(_chat_t / 0.9, 0.0, 1.0)) + _roll_rng.randf_range(-3.5, 2.5) + clampf(8.0 * log(v / 5.0) / log(10.0), -4.0, 2.0) - (3.0 if _grinds.cat.begins_with("slide_") else 0.0)
	var p := one(cat, db, global_position, _roll_rng.randf_range(0.82, 1.28), "", "chatter", true)
	if p != null and _roll_rng.randf() > 0.35:
		_fades.append({"p": p, "stream": p.stream, "left": _roll_rng.randf_range(0.015, 0.05), "over": 0.06, "db": _base[_pool.find(p)]})


func _two(cat: String, db: float, sp: float) -> void:
	one(cat, db, global_position)
	if sim.manual == 0:
		_later(2.0 * AXLE / maxf(sp, 0.8), cat, db - 1.0)


func _joints(dt: float, sp: float, along: Vector3) -> void:
	var of := sim.surf
	if of == "smooth":
		_zone_t -= dt
		if _zone_t <= 0.0:
			_zone_t = 0.4
			_zone = _zone_here()
		if _zone in SLABS:
			of = "slab"
	if not JOINTS.has(of) or sim.up.y < 0.9:
		_cells_of = ""
		return
	var pitch: Vector2 = JOINTS[of]
	var now: Array = []
	for s: float in [AXLE, -AXLE]:
		var p := sim.pos + along * s
		now.append(Vector2i(floori(p.x / pitch.x) if pitch.x > 0.0 else 0, floori(p.z / pitch.y) if pitch.y > 0.0 else 0))
	if _cells_of == of:
		var db := clampf(14.0 * log(sp / 5.5) / log(10.0), -9.0, 4.0)
		for i in 2:
			# (in a manual two wheels are up)
			if now[i] != _cells[i] and not (sim.manual == 1 and i == 0) and not (sim.manual == -1 and i == 1):
				one("crack_one", db - (0.0 if i == 0 else 1.0), global_position)
	_cells = now
	_cells_of = of


## The joints in a stone edge, under one truck and then the other; a board that slides has one of them.
func _edge_joints(v: float) -> void:
	var pitch := float(EDGE_JOINTS.get(_edge_of, 0.0))
	var along := Vector3(sim.vel.x, 0.0, sim.vel.z)
	if pitch <= 0.0 or along.length() < 0.5 or _grinds.cat.begins_with("slide_metal") or _grinds.cat == "grind_metal":
		_edge_cells.clear()
		return
	along = along.normalized()
	var now: Array = []
	for s: float in ([0.0] if _grinds.cat == "slide_ledge" else [AXLE, -AXLE]):
		var p := sim.pos + along * s
		now.append(floori((p.x if absf(along.x) > absf(along.z) else p.z) / pitch))
	if _edge_cells.size() == now.size():
		for i in now.size():
			if now[i] != _edge_cells[i]:
				one("crack_one", clampf(-3.5 + 14.0 * log(v / 5.5) / log(10.0), -10.0, 0.5) - float(i), global_position, 1.12, "", "edge_joint")
	_edge_cells = now


func _zone_here() -> String:
	var up := get_parent()
	var stage: Variant = up.get("stage") if up != null else null
	var level: Variant = stage.get("level") if stage != null else null
	return String(level.place_at(sim.pos).get("zone", "")) if level != null and level.has_method("place_at") else ""


## The pushing foot on the ground, and back on the board.
func _foot(dt: float) -> void:
	for i in range(_fades.size() - 1, -1, -1):
		var f: Dictionary = _fades[i]
		var p: AudioStreamPlayer = f.p
		var k := _pool.find(p)
		f.left = float(f.left) - dt
		if (Buses.real_mix and not p.playing) or p.stream != f.stream:
			_fades.remove_at(i)
		elif float(f.left) < 0.0:
			var x := 1.0 + float(f.left) / float(f.over)
			_base[k] = maxf(float(f.db) + linear_to_db(maxf(x, 1e-4)), OFF)
			p.volume_db = at_ear(_base[k], hears(_ear.distance_to(_where[k])) if _eared else _far)
			if x <= 0.0:
				p.stop()
				_fades.remove_at(i)
	if _push_wait >= 0.0:
		_push_wait -= dt
		if _push_wait < 0.0 and sim.push_t >= 0.0:
			# fast, the shoe is on the ground for a moment: shorter and sharper
			var k := lerpf(1.16, 0.97, clampf((_push_on - 0.14) / 0.22, 0.0, 1.0))
			var p := one("push", clampf(sim.vel.length() * 0.5 - 2.5, -2.0, 1.0), global_position, k)
			if p != null:
				_fades.append({"p": p, "stream": p.stream, "left": _push_on, "over": 0.07, "db": _base[_pool.find(p)]})
			_pushing = 0.0
	if _pushing >= 0.0 and _push_wait < 0.0:
		_pushing += dt
		# the push is over when the foot is over the bolts; it is down on the deck a little before
		if sim.push_t > _push_len - 0.07 or (sim.push_t < 0.0 and _pushing > 0.10):
			if sim.state == SkaterSim.S.RIDE:
				one("board_tap", 0.0, global_position, 0.92)
			_pushing = -1.0


func hush() -> void:
	_roll_now = OFF
	if rooms != null:
		rooms.hush()
	_grind_stop()
	_slide_gain = OFF
	_slides.cat = ""
	_push_wait = -1.0
	_pushing = -1.0
	_soon.clear()
	_fades.clear()
	_cells_of = ""
	for c: String in _decks:
		var d: Deck = _decks[c]
		d.gain = OFF
		d.left = 0.0
		for i in 2:
			d.mix[i] = 0.0
			_deck_off(d, i)
	_free = -1.0
	_slid = 0.0
	for r: Run in [_grinds, _metal, _slides, _drag, _spin, _body]:
		r.cat = ""
		r.gain = OFF
		for v: Dictionary in r.list:
			v.player.queue_free()
		r.list.clear()


## Moves a level towards a goal, in loudness, with a half-life; never clicks.
static func move_db(x: float, goal: float, dt: float, half: float) -> float:
	var a := db_to_linear(x)
	var b := db_to_linear(goal)
	var y := b + (a - b) * exp(-0.6931 * dt / half)
	return maxf(linear_to_db(maxf(y, 1e-5)), OFF) if y > 1.2e-4 else OFF
