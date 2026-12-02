class_name MenuSound
extends Node
## The menus' own sounds, out of the same recordings of skateboards as everything else: a knock of a wheel as the cursor goes on, a tail set down for what is chosen,
## softer for the way back, a pop as a run begins. It looks at the pages (main.screens) and needs nothing of them.

const WHAT := {
	"move": {"cat": "crack_one", "db": -21.0, "pitch": 1.28, "n": 6},
	"choose": {"cat": "board_tap", "db": -16.0, "pitch": 1.0, "n": 4},
	"back": {"cat": "set_down", "db": -20.0, "pitch": 1.12, "n": 4},
	"go": {"cat": "pop_concrete", "db": -11.0, "pitch": 1.0, "n": 4},
}
const LEAST := 0.045              # s between two of them

var takes := {}                   # what -> [{stream, file, from}]
var played: Array = []
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _turn := {}
var _since := 9.0
var _of: Object
var _page := ""
var _sel := 0
var _chose := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = "Skate"
		add_child(p)
		_players.append(p)
	if not FileAccess.file_exists("res://audio/sfx_manifest.json"):
		return
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sfx_manifest.json"))
	for what: String in WHAT:
		takes[what] = []
	for f in m.get("files", []) if m is Dictionary else []:
		for what: String in WHAT:
			if f.category == WHAT[what].cat and bool(f.get("skating", false)) and takes[what].size() < int(WHAT[what].n) and ResourceLoader.exists(f.file):
				takes[what].append({"stream": load(f.file), "file": f.file, "from": float(f.get("sharp_at", 0.0))})
	if takes.values().all(func(v): return v.is_empty()):
		takes.clear()


func one(what: String) -> void:
	if Buses.leaving or takes.get(what, []).is_empty() or (what == "move" and _since < LEAST):
		return
	_since = 0.0
	var k := int(_turn.get(what, 0))
	_turn[what] = k + 1
	var t: Dictionary = takes[what][k % takes[what].size()]
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = t.stream
	p.volume_db = float(WHAT[what].db)
	p.pitch_scale = float(WHAT[what].pitch)
	Buses.play(p, float(t.from))
	played.append({"what": what, "file": t.file})
	if played.size() > 60:
		played = played.slice(30)


func _process(dt: float) -> void:
	if Buses.leaving:
		return
	_since += dt
	var up := get_parent()
	while up != null and up.get("screens") == null:
		up = up.get_parent()
	var s: Variant = up.get("screens") if up != null else null
	if not (s is Object) or s.get("page") == null:
		return
	if s != _of:
		_of = s
		_page = String(s.get("page"))
		_sel = int(s.get("sel"))
		if s.has_signal("chosen"):
			s.connect("chosen", func(id: String): _chose = id)
	var page := String(s.get("page"))
	var sel := int(s.get("sel"))
	if _chose != "":
		if page == "" and _page != "":
			one("go")
		elif _chose == "cancel" or _chose == "back":
			one("back")
		elif _chose.ends_with(":-") or _chose.ends_with(":+"):
			one("move")
		else:
			one("choose")
		_chose = ""
	elif page == "" and _page in ["title", "howto", "result", "place"]:
		one("go")
	elif page == _page and sel != _sel:
		one("move")
	_page = page
	_sel = sel
