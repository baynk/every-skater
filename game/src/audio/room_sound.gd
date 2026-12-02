class_name RoomSound
extends Node
## What the place gives back of the skating: tails of hits, and wheels and grinds as a room has them, out of recorded impulse responses of real places run over
## the game's own recordings (tools/audio/rooms.py). Nothing here is an effect of the engine.
## A tail is as loud as its hit (how strong the place is against it is in the file); it does not get quieter with the distance of the camera, for what comes
## back from everywhere is as loud everywhere. Where no room is named it is out of doors.

const VOICES := 16
const OFF := -80.0
const IN := 0.12                  # s in which wheels come into a room's sound when it is the room he is in now
const OUT_ := 0.45                # ... and leave it
## hits that have no tail of their own, and what stands for them
const AS := {"crack": "crack_one", "crack_wood": "crack_one", "off_metal": "lock_metal", "off_concrete": "lock_concrete", "off_coping": "coping_clack"}

## dB that a place gives back more of a hit than its impulse response says: what is heard from 3 m beside the board is nearly all board, and three judges saw no echo in the hall, the pool and the dark place
const MORE := {"hall": 4.0, "bowl": 4.5, "tunnel": 4.5, "pipe": 3.5, "channel": 2.5, "yard": 1.5}

var tails := {}                   # kind of place -> category -> [stream]
var loops := {}                   # kind of place -> category -> {stream, lufs}
var played: Array = []            # {cat, room, db}: for tests
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _turn := {}                   # kind of place + category -> which tail comes next
var _wet := {}                    # kind of place + category -> {p, gain, want, lufs}
var _weight := {}                 # kind of place -> 0..1: how much he is in it


static func read_rooms() -> Dictionary:
	var out := {"tails": {}, "loops": {}}
	if not FileAccess.file_exists("res://audio/room_manifest.json"):
		return out
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://audio/room_manifest.json"))
	for f in m.get("files", []) if m is Dictionary else []:
		if not ResourceLoader.exists(f.file):
			continue
		var st: AudioStream = load(f.file)
		if st == null:
			continue
		if f.kind == "tail":
			if not out.tails.has(f.room):
				out.tails[f.room] = {}
			if not out.tails[f.room].has(f.category):
				out.tails[f.room][f.category] = []
			out.tails[f.room][f.category].append(st)
		else:
			if st is AudioStreamOggVorbis:
				st.loop = true
			if not out.loops.has(f.room):
				out.loops[f.room] = {}
			out.loops[f.room][f.category] = {"stream": st, "lufs": float(f.get("lufs", -23.0))}
	return out


func _ready() -> void:
	if tails.is_empty() and loops.is_empty():
		var r := read_rooms()
		tails = r.tails
		loops = r.loops
	for i in VOICES:
		_pool.append(_player())


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Room"
	p.volume_db = OFF
	add_child(p)
	return p


## The place gives a hit back: `db` as loud as the hit was played.
func hit(cat: String, db: float, pitch := 1.0) -> void:
	if Buses.leaving:
		return
	var kind := String(Buses.place)
	var c: String = AS.get(cat, cat)
	var of: Array = tails.get(kind, tails.get("open", {})).get(c, [])
	if of.is_empty():
		return
	var key := kind + " " + c
	var k := int(_turn.get(key, 0))
	_turn[key] = k + 1
	var p := _pool[_next]
	for i in VOICES:
		if not _pool[(_next + i) % VOICES].playing:
			p = _pool[(_next + i) % VOICES]
			_next = (_next + i + 1) % VOICES
			break
	p.stop()
	p.stream = of[k % of.size()]
	p.volume_db = db + float(MORE.get(kind if tails.has(kind) else "open", 0.0))
	p.pitch_scale = clampf(pitch, 0.85, 1.15)
	Buses.play(p)
	played.append({"cat": c, "room": kind, "db": db})
	if played.size() > 200:
		played = played.slice(100)


## Something that lasts is at `lufs` now (OFF: it is not there). Called every frame by what plays it.
func lasting(cat: String, lufs: float, pitch := 1.0) -> void:
	for kind: String in loops:
		if not loops[kind].has(cat):
			continue
		var key := kind + " " + cat
		var w := float(_weight.get(kind, 0.0))
		if lufs <= -70.0 or w < 0.002:
			if _wet.has(key):
				_wet[key].want = OFF
			continue
		if not _wet.has(key):
			_wet[key] = {"p": _player(), "gain": OFF, "lufs": loops[kind][cat].lufs, "stream": loops[kind][cat].stream, "pitch": 1.0}
		_wet[key].want = lufs + linear_to_db(w)
		_wet[key].pitch = clampf(pow(pitch, 0.5), 0.8, 1.2)


func update(dt: float) -> void:
	if Buses.leaving:
		return
	var here := String(Buses.place)
	for kind: String in loops:
		var w := float(_weight.get(kind, 0.0))
		_weight[kind] = move_toward(w, 1.0 if kind == here else 0.0, dt / (IN if kind == here else OUT_))
	for key: String in _wet:
		var q: Dictionary = _wet[key]
		var p: AudioStreamPlayer = q.p
		q.gain = SkateSound.move_db(float(q.gain), float(q.want), dt, 0.02 if float(q.want) > float(q.gain) else 0.09)
		if float(q.gain) > -62.0:
			p.volume_db = float(q.gain) - float(q.lufs)
			p.pitch_scale = float(q.pitch)
			if not bool(q.get("on", false)):
				q.on = true
				p.stream = q.stream
				Buses.play(p, randf() * maxf(q.stream.get_length() - 0.2, 0.0))
		elif bool(q.get("on", false)):
			q.on = false
			p.stop()


func heard(kind: String, cat: String) -> float:
	var q: Dictionary = _wet.get(kind + " " + cat, {})
	return float(q.get("gain", OFF))


func hush() -> void:
	for p in _pool:
		p.stop()
	for key: String in _wet:
		_wet[key].want = OFF
		_wet[key].gain = OFF
		_wet[key].on = false
		_wet[key].p.stop()
