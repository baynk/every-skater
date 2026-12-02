class_name PlaceSound
extends Node
## What the place sounds like when nobody skates: two dams with falling water, the weir, the river, wind in the leaves, birds, the town, the hall, a train on the
## viaduct. The camera is the ear. Levels are LUFS on the bus, both sides put together (a wide recording is up to 6 dB quieter so than its two
## sides are; the skating is the same on both): three to eight decibels under the wheels, so that a jump is not a hole.

## name of a bed -> the recordings it may be (one of them at a time, another after it has been silent)
const BEDS := {
	"weir": ["river_01"], "river": ["river_03", "river_01"], "shore": ["river_03"], "wind_trees": ["wind_trees_02", "wind_trees_01"], "leaves": ["wind_trees_01"],
	"autumn_birds": ["autumn_birds_01", "autumn_birds_02", "autumn_birds_03"], "gulls": ["gulls_01", "gulls_02"],
	"city_hum": ["city_hum_01"], "street": ["city_hum_02"], "hall_tone": ["hall_tone_01"], "pipe_tone": ["hall_tone_02"], "viaduct": ["viaduct_01"],
	"drips": ["drips_01", "drips_02", "drips_03"],
	"falls": ["falls_01"], "falls_by": ["falls_02"], "roar": ["roar_02"], "roar_far": ["roar_01"],
}
## how loud each bed is in each kind of place, LUFS
const MIX := {
	# (three judges: sun, shade, hall and street hardly differ. In the sun wind and birds; the street has the town; the bowl is sheltered, nearly only leaves; the hall is dark and still; under the viaduct it hums)
	"open": {"wind_trees": -37.5, "autumn_birds": -43.5, "river": -47.5, "city_hum": -47.5},
	"yard": {"city_hum": -40.5, "street": -40.0, "autumn_birds": -46.5, "wind_trees": -47.5},
	"river": {"river": -38.5, "wind_trees": -43.5, "gulls": -53.0, "autumn_birds": -51.5},
	"hall": {"hall_tone": -40.5, "drips": -49.5, "wind_trees": -55.5},
	"bowl": {"leaves": -41.5, "autumn_birds": -45.5, "city_hum": -50.5, "river": -52.5},
	"channel": {"river": -38.5, "leaves": -45.5, "gulls": -52.0, "autumn_birds": -49.5},
	"tunnel": {"viaduct": -36.5, "drips": -45.5, "river": -47.5, "wind_trees": -55.5},
	"pipe": {"pipe_tone": -38.5, "drips": -44.5},
}
## water that is somewhere: LUFS at so many metres, and how fast it goes with twice the distance (dB)
const WEIR := {"a": Vector2(-75, 37), "b": Vector2(-75, 95), "at": -36.5, "m": 22.0, "least": 10.0}
const SHORE := {"a": Vector2(-75, 37), "b": Vector2(90, 37), "at": -42.0, "m": 6.0, "least": 3.0}
## the dams (tools/art/dam.py: the share of the crest that spills, where its water comes down): by the gates, and across the river. What is near has its hiss (it is
## lost on the way: softer by more than the distance), what is far only its roar
const INTAKE := {"a": Vector2(96, -110), "b": Vector2(117, -56)}
const UPPER := {"a": Vector2(87, 256), "b": Vector2(10, 380)}
const DAMS := {
	"falls": {"of": INTAKE, "at": -39.0, "m": 50.0, "least": 22.0, "fall": 34.0, "walls": 1.6},
	"falls_by": {"of": INTAKE, "at": -43.0, "m": 50.0, "least": 22.0, "fall": 20.0, "walls": 1.2},
	"roar": {"of": INTAKE, "at": -42.0, "m": 50.0, "least": 22.0, "fall": 15.0, "walls": 0.75},
	"roar_far": {"of": UPPER, "at": -44.0, "m": 250.0, "least": 60.0, "fall": 18.0, "walls": 0.75},
}
const BACK := 0.8                      # dB given back for what the high-pass of the bus takes (range of level of the ten: 16.4 dB with none of it, 14.1 with 1.6)
const RAILS_Z := 20.5                  # the viaduct runs along here
const TRAIN_AT := -33.5                # LUFS of a train right overhead
const WALLS := {"hall": 13.0, "pipe": 16.0, "tunnel": 4.0}     # dB that walls take from what is outside

var players := {}
var going := {}                  # bed -> whether it is heard
var lufs := {}                   # bed -> how loud its take is by itself
var takes := {}                  # bed -> [{stream, lufs, file}]
var kind := "open"
var river := 0.0                 # 0..1, how near the water
var train: AudioStreamPlayer
var train_left := 0.0            # s
var trains: Array = []           # {stream, lufs, file, dur}
var train_lufs := -18.0
var next_train := 30.0
var rng := RandomNumberGenerator.new()
var sleeping := false
var ear := Vector3(0, 0, -30)
var _last_train := ""
var _walls := 0.0
const WIND := ["wind_trees", "leaves"]          # what is heard as the wind of a fast air (Buses.gust)
const FOLK := {"lufs": -40.0, "m": 4.0, "least": 2.0, "far": 40.0, "call": -27.5, "call_m": 8.0}          # people who look on: their murmur at so many metres (LUFS), how far it is heard, and a call at so many metres
var folk_of := Callable()               # what is known of them: () -> [{at, glad}] (tests; else: the place's people)
var calls := 0                         # how often somebody called out
var _voice_at := -9.0
var _called: Array = []
var _callers: Array = []
var breathe := 1.0                # how much a bed wanders by itself (0: not at all; tests)
var _t := 0.0
var _gust := 0.0
var _hiss := 0.0
var _puff := {}
var _lift := 0.0                  # dB of Buses.place_lift that is there already: it rises by 6 dB a second and falls by 3



func _ready() -> void:
	rng.seed = maxi(1, int(Time.get_unix_time_from_system() * 1000.0) % 1000003) if Buses.real_mix else 11          # (with somebody listening no bed begins where it did the last time)
	_t = rng.randf_range(0.0, 200.0) if Buses.real_mix else 0.0
	var m := {}
	if FileAccess.file_exists("res://audio/sfx_manifest.json"):
		m = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sfx_manifest.json"))
	var files := {}
	for f in m.get("files", []):
		if f.kind != "bed" or not ResourceLoader.exists(f.file):
			continue
		var st: AudioStream = load(f.file)
		if st == null:
			push_error("no such recording: " + f.file)
			continue
		var t := {"stream": st, "lufs": float(f.get("lufs_mono", f.get("lufs", -20.0))), "file": f.file, "dur": float(f.duration)}
		if f.category == "train_viaduct":
			trains.append(t)
			continue
		if st is AudioStreamOggVorbis:
			st.loop = true
		files[String(f.file).get_file().get_basename()] = t
	for b: String in BEDS:
		var of: Array = []
		for n: String in BEDS[b]:
			if files.has(n):
				of.append(files[n])
		if of.is_empty():
			continue
		takes[b] = of
		var p := AudioStreamPlayer.new()
		p.bus = "Place"
		p.volume_db = -80.0
		p.stream = of[0].stream
		lufs[b] = of[0].lufs
		add_child(p)
		players[b] = p
	# the people who look on: their murmur goes round, and somebody calls now and then
	var m2: Array = m.get("files", [])
	var mur: Array = m2.filter(func(f): return f.category == "murmur" and ResourceLoader.exists(f.file))
	if not mur.is_empty():
		var of: Array = []
		for f in mur:
			var st: AudioStream = load(f.file)
			if st is AudioStreamWAV:
				st.loop_mode = AudioStreamWAV.LOOP_FORWARD
				st.loop_begin = int(f.get("loop", {}).get("begin", 0)) if f.get("loop") != null else 0
				st.loop_end = int(f.get("loop", {}).get("end", 0)) if f.get("loop") != null else 0
			of.append({"stream": st, "lufs": float(f.get("lufs_mono", f.get("lufs", -20.0))), "file": f.file, "dur": float(f.duration)})
		takes["murmur"] = of
		lufs["murmur"] = of[0].lufs
		var mp := AudioStreamPlayer.new()
		mp.bus = "Place"
		mp.volume_db = -80.0
		mp.stream = of[0].stream
		add_child(mp)
		players["murmur"] = mp
	for c: String in ["cheer", "ohh"]:
		for f in m2.filter(func(x): return x.category == c and ResourceLoader.exists(x.file)):
			_called.append({"stream": load(f.file), "lufs": float(f.get("lufs_match", f.get("lufs", -18.0))), "file": f.file, "kind": c})
	for i in 2:
		var cp := AudioStreamPlayer.new()
		cp.bus = "Place"
		add_child(cp)
		_callers.append(cp)
	train = AudioStreamPlayer.new()
	train.bus = "Place"
	add_child(train)
	next_train = rng.randf_range(14.0, 50.0)


## How loud something spread along a line is here, LUFS.
static func along(of: Dictionary, p: Vector3) -> float:
	var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), of.a, of.b)
	var d := maxf(q.distance_to(Vector2(p.x, p.z)), of.least)
	return float(of.at) - float(of.get("fall", 20.0)) * log(d / float(of.m)) / log(10.0)


## What every bed should be at here, LUFS.
func wanted(place: String, near_water: float) -> Dictionary:
	var out: Dictionary = MIX[place if MIX.has(place) else "open"].duplicate()
	if near_water > 0.0:
		out["river"] = maxf(float(out.get("river", -99.0)), lerpf(-60.0, -42.5, near_water))
	var w := float(WALLS.get(place, 0.0))
	out["weir"] = along(WEIR, ear) - w
	out["shore"] = along(SHORE, ear) - w
	for c: String in DAMS:
		var of: Dictionary = DAMS[c].duplicate()
		of.merge(of.of)
		out[c] = along(of, ear) - w * float(of.walls)
	return out


## Who looks on: [{at, glad}] (glad: below 0 nothing; from 0 on he is pleased with what he saw).
func _folk() -> Array:
	if folk_of.is_valid():
		return folk_of.call()
	var out: Array = []
	if not is_instance_valid(ArtDirector.current):
		return out
	var pl: Variant = ArtDirector.current.get("people")
	if not is_instance_valid(pl):
		return out
	for b: Dictionary in pl.all:
		if is_instance_valid(b.node):
			out.append({"at": (b.node as Node3D).global_position + Vector3(0, 1.6, 0), "glad": float(b.get("glad", -1.0))})
	return out


var _glad_was: Dictionary = {}
var _fell_was := false
var _last_call := ""


## How loud the people's murmur is at the ear, LUFS (-99: nobody near), and whoever has just become glad calls out.
func people_at(p: Vector3) -> float:
	var near_ := 999.0
	for q: Dictionary in _folk():
		near_ = minf(near_, p.distance_to(q.at))
	return -99.0 if near_ > FOLK.far else FOLK.lufs - 16.0 * log(maxf(near_, FOLK.least) / float(FOLK.m)) / log(10.0)


func _people_call() -> void:
	var i := 0
	# (a fall near somebody: "ohh")
	var falls := Buses.fell and not _fell_was
	_fell_was = Buses.fell
	if falls:
		var near_ := {}
		for q: Dictionary in _folk():
			if near_.is_empty() or ear.distance_to(q.at) < ear.distance_to(near_.at):
				near_ = q
		if not near_.is_empty() and ear.distance_to(near_.at) < 30.0:
			_call(near_.at, "ohh")
	for q: Dictionary in _folk():
		var was := float(_glad_was.get(i, -1.0))
		_glad_was[i] = q.glad
		i += 1
		if q.glad >= 0.0 and was < 0.0 and not _called.is_empty():
			if ear.distance_to(q.at) <= 45.0:
				_call(q.at, "cheer" if rng.randf() < 0.6 else "ohh")


## Somebody who stands there calls out; never the take that was heard last.
func _call(at: Vector3, what: String) -> void:
	var of: Array = _called.filter(func(t): return t.kind == what and t.file != _last_call)
	if of.is_empty():
		return
	var t: Dictionary = of[rng.randi() % of.size()]
	_last_call = t.file
	var p: AudioStreamPlayer = _callers[0] if not _callers[0].playing else _callers[1]
	p.stream = t.stream
	p.volume_db = FOLK.call - 20.0 * log(maxf(ear.distance_to(at), FOLK.call_m) / float(FOLK.call_m)) / log(10.0) - float(t.lufs)
	Buses.play(p)
	calls += 1


func update(dt: float, place: String, near_water: float) -> void:
	if Buses.leaving:
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		ear = cam.global_position
	kind = place if MIX.has(place) else "open"
	river = near_water
	var mix := wanted(kind, near_water)
	_t += dt
	_gust += clampf(Buses.gust - _gust, -0.8 * dt, 2.5 * dt)
	# (its hiss comes and goes with gusts and lulls, never flat)
	_hiss = _hiss * exp(-dt / 0.7) + rng.randfn() * sqrt(1.0 - exp(-2.0 * dt / 0.7))
	Buses.hiss(breathe * 2.6 * clampf(_hiss, -2.2, 2.2))
	mix["murmur"] = people_at(ear)
	_people_call()
	var to_lift := Buses.place_lift - _lift
	_lift += clampf(to_lift, -3.0 * dt, 6.0 * dt)
	for b: String in players:
		var p: AudioStreamPlayer = players[b]
		var want := float(mix.get(b, -99.0)) + _lift + (BACK if b != "murmur" else 0.0)
		if breathe > 0.0:
			# (a bed wanders by itself, each at its own pace, slowly: a place is never one flat line)
			var w0 := 5.0 + 1.7 * float(absi(hash(b)) % 7)
			want += breathe * (2.2 * sin(TAU * _t / (w0 * 0.19) + float(absi(hash(b)) % 61)) * sin(TAU * _t / (w0 * 0.71) + float(absi(hash(b)) % 47)) + 1.3 * sin(TAU * _t / w0 + float(absi(hash(b)) % 100)) + 0.8 * sin(TAU * _t / (w0 * 0.43) + float(absi(hash(b)) % 33)))
			# (and it comes in puffs: the wind most)
			_puff[b] = float(_puff.get(b, 0.0)) * exp(-dt / 0.45) + rng.randfn() * sqrt(1.0 - exp(-2.0 * dt / 0.45))
			want += breathe * (4.2 if b in WIND else 2.4) * clampf(float(_puff[b]), -2.2, 2.2)
		if b in WIND:
			want += 11.0 * _gust
		# (a bed at the edge of being heard does not flicker on and off as it breathes)
		var on := want > (-66.0 if going.get(b, false) else -62.0)
		var goal := minf(want - float(lufs[b]), 6.0) if on else -80.0
		p.volume_db = SkateSound.move_db(p.volume_db, goal, dt, 0.20 if on and absf(p.volume_db - goal) < 5.0 else 0.45)
		if p.volume_db > -70.0 and not going.get(b, false):
			_begin(b, p)
		elif p.volume_db <= -79.0 and going.get(b, false):
			p.stop()
			going[b] = false
	_trains(dt)


func _begin(b: String, p: AudioStreamPlayer) -> void:
	var of: Array = takes[b]
	var t: Dictionary = of[rng.randi() % of.size()]
	p.stream = t.stream
	lufs[b] = t.lufs
	going[b] = true
	Buses.play(p, rng.randf_range(0.0, maxf(float(t.dur) - 1.0, 0.0)))


func train_want() -> float:
	var d := Vector2(maxf(absf(ear.z - RAILS_Z) - 3.0, 0.0), 9.0 - clampf(ear.y, -3.0, 6.0)).length()
	return TRAIN_AT - 16.0 * log(maxf(d, 8.0) / 8.0) / log(10.0) - _walls


func _trains(dt: float) -> void:
	_walls = lerpf(_walls, float(WALLS.get(kind, 0.0)), 1.0 - exp(-dt / 0.5))
	if train_left > 0.0:
		train_left -= dt
		train.volume_db = train_want() - train_lufs
	next_train -= dt
	if next_train > 0.0 or trains.is_empty():
		return
	next_train = rng.randf_range(80.0, 150.0)
	var of := trains.filter(func(t): return t.file != _last_train)
	var t: Dictionary = (of if not of.is_empty() else trains)[rng.randi() % maxi(of.size(), 1)]
	_last_train = t.file
	train_lufs = t.lufs
	train.stream = t.stream
	train.volume_db = train_want() - train_lufs
	train_left = float(t.dur)
	Buses.play(train)
