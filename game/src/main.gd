extends Node3D
## The game: title, controls, a two-minute run, results; practice; pause; settings. Nothing else.

const Warm := preload("res://src/ui/warm.gd")
const Attract := preload("res://src/game/attract.gd")
const Keep := preload("res://src/core/keep.gd")
const Keepsakes := preload("res://src/game/keepsakes.gd")
const Still := preload("res://src/ui/still.gd")
const Splash := preload("res://src/ui/splash.gd")
const RUN_LEN := 120.0
const HOLD_RESTART := 0.35
const AHEAD := 2.0                # seconds before the horn from which on what is seen after it is got ready
const SEEN := 9.0                 # seconds a start that is being chosen is seen on the title
const SongPlate := preload("res://src/ui/song_plate.gd")
const FRONT := ["title", "howto", "settings", "keys", "credits", "place", "kept"]
const STAND := 4.0                # s: the first long piece waits so long for somebody to press something, and begins when he has been answered (the picture with it costs 2 to 3 s by itself,
                                  # and a title is read for a while before the first press; whoever has just been answered reads too)
const STEPS := 12.0               # of the line that fills
const QUIET := 0.3                # s after a key in which nothing long begins
const SHOWN := 0.7                # s for which the card says that all is there, before the run begins by itself
const LAST_WORD := 3.2            # seconds a district's name stands with what there is to do in it

var stage_name := ""
var save_scores := true
var waits := false               # played by hand: a run waits for who goes to another program
var _arrow_on := true

var mode := "boot"
var back_to := ""
var stage: Stage
var session: Session
var hud: Hud
var screens: Screens
var watch: WatchView
var ui: CanvasLayer
var coach := Coach.new()
var cut := Dissolve.new()        # the dark a line seen again comes out of and goes into
var practice := Practice.new()
var attract := Attract.new()     # who skates behind the title
var keepsakes := Keepsakes.new() # lines that were kept
var radio: Radio
var song_plate: Control
var warm: Node                   # what is made ready behind the loading screen (Warm)
var title_cam: Camera3D
var title_t := 0.0
var hold_r := 0.0
var end_wait := 0.0
var end_clip := {}               # the best line of the run that has just ended (or is about to), ready to be seen again
var end_sure := false            # ... and it is the one
var end_lines := -1              # how many lines there were when it was looked for
var first_run := false            # this run is the first
var end_kept := ""               # ... and what it is called if it was kept
var watch_from := "result"
var scores := {"best": 0, "best_line": 0, "gaps": {}, "spots": {}, "runs": 0, "known": {}, "falls": 0, "late": 0, "goals": {}, "zones": {}, "start": "start", "starts": {}, "card": 0, "away": {}, "stood": 0, "grinds": {}, "once": {}}
var settings: Dictionary = Options.DEFAULTS.duplicate(true)
var _last_why := ""               # why he last fell
var lock_at_air := false         # LOCK was down when he left the ground
var sure := false                # the best scores may go: it has been asked once
var been := {}                   # districts he has come into in this run
var in_zone := ""                # the one he is in, and for how long
var in_zone_t := 0.0
var gaps_before := {}            # what had been found when this run began
var noted := 0                   # lines of this run whose obstacles are ticked off
var seen_start := {}             # on the title: the start that is being chosen, which is seen ...
var seen_t := 0.0                # ... so long
var saves := 0
var pressed := false             # something has been pressed since the title came for the first time
var untouched := 99.0            # s since something was pressed, in the game's own time (a picture that took long is a long one)
var placed := true               # the place can be seen and skated in. (Not yet: it is being made, behind a picture of it)
var still: Still                 # that picture
var begun := false               # somebody has skated since the start of the program
var want := {}                   # what is to begin as soon as it is ready: {mode, at}
var shown := 0.0                 # ... s since it is
var long_ms := 9000              # so long after the start of the program nobody waits before the loading page any more
var splash: Node                 # what is seen first (Splash), as long as it is there
var splash_for_test := false
var hold_title := 0              # tests: so many pictures until the title comes
var fake := {}                   # tests: {ready, progress}, instead of a place that is being made


## The stage that is asked for in the command line; the test lot is none of a release (its scenes and scripts are not in the pack).
static func asked_stage(name_: String, debug: bool) -> String:
	return name_ if debug else ""


func _ready() -> void:
	process_priority = 10
	# (what a test has put there before stays)
	if Drive.opt("stage") != "":
		stage_name = asked_stage(Drive.opt("stage"), OS.is_debug_build())
	if Drive.opts.has("drive") or Drive.opts.has("replay") or Drive.opts.has("nosave"):
		save_scores = false
	keepsakes.dir = kept_dir(save_scores)
	keepsakes.rolls = keepsakes.dir != Keepsakes.DIR
	_load_files()
	Options.mend(settings)
	Bindings.install()
	Bindings.load_from(settings.get("keys", {}))
	coach.known = scores.known
	coach.away = scores.away
	coach.falls = int(scores.falls)
	coach.stood = int(scores.get("stood", 0))
	coach.late = int(scores.late)
	get_tree().auto_accept_quit = false
	_window()
	get_tree().root.size_changed.connect(_window)
	Buses.build()
	if Drive.opt("stems") != "":
		Buses.record()
	radio = Radio.new()
	radio.only = Drive.opt("track")
	add_child(radio)
	_songs()
	add_child(cut)
	add_child(practice)
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	hud.radio = radio
	hud.visible = false
	ui.add_child(hud)
	screens = Screens.new()
	ui.add_child(screens)
	screens.chosen.connect(_on_chosen)
	song_plate = SongPlate.new()
	song_plate.radio = radio
	ui.add_child(song_plate)
	screens.first = (DisplayServer.get_name() != "headless" or not fake.is_empty()) and Warm.is_first(settings)
	screens.open("boot")
	# (not where pictures are counted or none is drawn; a film can have it)
	var counted := Drive.opts.has("drive") or Drive.opts.has("replay") or Drive.opts.has("record") or Drive.opts.has("tape") or OS.has_feature("movie")
	if splash_for_test or Drive.opt("splash") == "1" or not counted and DisplayServer.get_name() != "headless" and get_tree().current_scene == self:
		Options.to_sound(settings)
		splash = Splash.new(self)
		add_child(splash)
	if screens.first:
		Still.ahead()
	watch = WatchView.new()
	ui.add_child(watch)
	screens.watch = watch
	waits = get_tree().current_scene == self and Drive.opts.is_empty() and DisplayServer.get_name() != "headless" and not OS.has_feature("movie")
	Input.joy_connection_changed.connect(_on_pad)
	_build.call_deferred()


func _build() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	# (told to leave before it has begun: then nothing is loaded)
	if Buses.leaving:
		return
	# (where pictures are counted, the loading takes as many as ever: a game that is stepped, a recording of keys by picture, a film)
	var counted := Drive.opts.has("drive") or Drive.opts.has("replay") or Drive.opts.has("record") or OS.has_feature("movie")
	stage = _make_stage()
	# (the place is dressed behind the title, if it has to be: what he skates on, he and the interface come first)
	placed = fake.is_empty() and (counted or not (stage is LevelStage and LevelStage.dressable()))
	if not placed:
		if stage is LevelStage:
			(stage as LevelStage).bare = true
		if fake.is_empty():
			Hero.ask()                               # (he is read beside all of this)
	# (a tape is skated when all is there)
	var must := Drive.opt("tape") != ""
	var early := not placed and screens.first and not must
	if early and fake.is_empty():
		ArtDirector.may_go = may_go
		# nothing of the third dimension before the title is there: its first picture alone can take seconds, and behind a picture that stands still nobody sees that one does
		get_tree().root.disable_3d = true
	if not counted:
		# the place is drawn as it is put together, behind the loading screen, and the graphics card makes what each piece needs as it comes. With
		# no camera until the end it made everything in one picture: the very first time that can take half a minute, in which nothing is heard,
		# not even that the window is to be closed. (How the picture is made comes first: changed later, everything is made twice)
		title_cam = _make_title_cam()
		title_cam.look_at_from_position(Vector3(-30, 7.2, -30), Vector3(0, 4.5, -40), Vector3.UP)
		title_cam.make_current()
		if stage is LevelStage and LevelStage.dressable():
			ArtDirector.setup_viewport(get_tree().root)
			ArtDirector.in_pieces = true
	add_child(stage)
	await stage.build()
	if Buses.leaving:
		return
	_picture()
	get_tree().root.size_changed.connect(_picture)
	if not placed and not early and fake.is_empty():
		await ArtDirector.prime(self)
		if Buses.leaving:
			return
	var body: Skeleton3D = null
	if placed:
		body = _make_body()
		if not counted:
			await get_tree().process_frame
			if Buses.leaving:
				body.free()
				return
	session = Session.new()
	add_child(session)
	session.know(stage)
	if placed:
		_embody(body)
	session.happened.connect(_on_event)
	coach.know(session.atlas.names(), session.sim.edges)
	coach.know_walls(stage.meta.get("spots", []))
	practice.session = session
	session.goals.got = scores.goals
	session.goals.done.connect(_on_goal)
	screens.place.setup(session.atlas, session.goals)
	screens.place.scores = scores
	screens.place.start_here.connect(_start_at)
	hud.session = session
	hud.coach = coach
	hud.once = scores.once
	hud.prompts.kept = scores.grinds
	hud.signs = Hud.read_signs(Hud.SIGNS) if stage is LevelStage else []
	watch.replay = session.replay
	watch.keep.connect(_keep_line)
	attract.setup(self)
	if DisplayServer.get_name() != "headless" or Drive.opt("title") == "1":
		attract.list = Attract.read(Attract.LIST)
	if title_cam == null:
		title_cam = _make_title_cam()
	_apply_settings()
	# what the renderer makes when it first draws a thing is made behind the loading screen
	if Drive.opt("warm") == "1" or (not counted and DisplayServer.get_name() != "headless" and Drive.opt("warm") != "0"):
		# (the interface's beside the world's)
		warm = Warm.new()
		add_child(warm)
		warm.begin(self)
	if Drive.opt("hud") == "0":
		hud.modulate.a = 0.0
	if early:
		# the very first time: the interface's first, then the title, and everything else behind it
		while warm != null and not warm.over:
			await get_tree().process_frame
			if Buses.leaving:
				return
		_title_there()
		for i in 3:
			await get_tree().process_frame
		if not Buses.leaving:
			_dress()
		return
	if not placed:
		_dress()
	while (warm != null and not warm.over) or not placed and (must or Time.get_ticks_msec() < long_ms):
		await get_tree().process_frame
		if Buses.leaving:
			return
	if placed:
		_all_known()
	for i in hold_title:
		await get_tree().process_frame
	_title_there()
	if must:
		play_tape(Drive.opt("tape"))


## How many lines the title will have.
func title_count() -> int:
	return 7 + int(not keepsakes.list().is_empty())


func _title_there() -> void:
	go("title")
	if splash != null:
		splash.title_came()
	if warm != null:
		warm.lift.call_deferred()


## He is put into the place.
func _embody(body: Skeleton3D, between := Callable()) -> void:
	await session.embody(body, between)
	if Buses.leaving or not is_inside_tree():
		return
	if _art() != null:
		_art().follow(session)
	Options.to_camera(settings, session.cam)
	session.begin(stage.spawn(), RUN_LEN)
	session.running = false
	session.listening = false


## Something that nobody can be answered in for a while may begin: not while somebody has just pressed something (he would not see that it has been taken), nor in the picture a page comes in.
func may_go() -> bool:
	return untouched > QUIET and screens.t > 0.05


## A picture, and then until it may; no longer than half a second (who keeps pressing is answered between).
func _breath() -> void:
	await get_tree().process_frame
	var t := 0.0
	while is_inside_tree() and not may_go() and t < 0.5:
		await get_tree().process_frame
		t += get_process_delta_time()


## The title has just come: whoever presses something first is answered before anything long begins. (Who does not is not kept waiting for ever.)
func _first_answer() -> void:
	pressed = false
	var t := 0.0
	while is_inside_tree() and t < STAND and not (pressed and may_go()):
		await get_tree().process_frame
		t += get_process_delta_time()


## He, the looks of the place, and what the graphics card has to make for them. The first time on a Mac that can take a minute.
func _dress() -> void:
	var body: Skeleton3D
	if fake.get("wait", fake.is_empty()):
		await _first_answer()
		if Buses.leaving or not is_inside_tree():
			return
	if fake.is_empty():
		get_tree().root.disable_3d = false
		await ArtDirector.prime(self)
		if Buses.leaving:
			return
		body = await Hero.built()
	else:
		while not fake.get("he", true) and is_inside_tree():
			await get_tree().process_frame
		body = _make_body()
	if Buses.leaving or not is_inside_tree():
		body.free()
		return
	await _embody(body, _breath)
	if Buses.leaving or not is_inside_tree():
		return
	if fake.is_empty():
		await (stage as LevelStage).dress()
		if Buses.leaving or _art() == null:
			return
		_picture()
		_art().follow(session)
		# (the ring of the marker is drawn with the place)
		get_tree().process_frame.connect(_ring)
		await _art().warm(session)
		get_tree().process_frame.disconnect(_ring)
		while not Buses.leaving and not ArtDirector.there:
			await get_tree().process_frame
	else:
		while not fake.ready:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			if int(fake.get("long", 0)) > 0:
				# (as if something took so many ms)
				await _breath()
				fake.began = Engine.get_process_frames()
				OS.delay_msec(int(fake.long))
				fake.long = 0
	if not Buses.leaving:
		_place_came()


func _ring() -> void:
	var c := get_viewport().get_camera_3d()
	practice.ring.visible = c != null
	if c != null:
		practice.ring.global_position = c.global_position - c.global_basis.z * 3.0


func _art() -> Node3D:
	return ArtDirector.current if ArtDirector.current != null and is_instance_valid(ArtDirector.current) else null


## How far the place is, 0..1.
func _place_so_far() -> float:
	if placed:
		return 1.0
	if not fake.is_empty():
		return float(fake.progress)
	return ArtDirector.progress


## It can be seen and skated in.
func _place_came() -> void:
	placed = true
	ArtDirector.may_go = Callable()
	practice.ring.visible = false
	_all_known()
	if mode == "boot":
		return
	if want.is_empty():
		_wake()


## The place comes instead of the picture of it, behind whatever page stands there; and then somebody skates.
func _wake() -> void:
	if still == null:
		return
	session.anim.visible = false
	Still.stand(title_cam, get_viewport().get_visible_rect().size)
	title_cam.make_current()
	still.go()


func _awake() -> void:
	still = null
	if placed and not begun and mode in FRONT and not attract.on and seen_start.is_empty():
		attract.begin()


func _all_known() -> void:
	if warm != null and Warm.is_first(settings):
		settings.ready = Warm.stamp()
		_save_files(true)


## What was asked for before the place was ready.
func _begin_wanted() -> void:
	var w := want
	want = {}
	screens.how_far = -1.0
	if w.get("mode", "run") == "practice":
		practice.from = w.get("at", {})
		go("practice")
	else:
		go("run")


## The controls stand there as long as the place is not ready; then it begins by itself.
func _wait_for_place(dt: float) -> void:
	if want.is_empty() or mode != "howto":
		screens.how_far = -1.0
		shown = 0.0
		return
	# (it goes on in steps and stands between them: what moved all the time would be seen to stop when a picture takes seconds, and look like a crash)
	screens.how_far = maxf(screens.how_far, floorf(_place_so_far() * STEPS) / STEPS)
	if not placed:
		shown = 0.0
		return
	screens.how_far = 1.0
	shown += dt
	if shown > SHOWN:
		scores.card = int(scores.card) + 1
		_begin_wanted()


## The window is another size: the edges of what is written are made for it.
func _window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var by := get_tree().root.get_final_transform().get_scale().x
	if absf(by - Ink.px) < 0.001:
		return
	Ink.px = by
	for c: Variant in [hud, screens, watch]:
		if c != null:
			c.redraw_all()


## How the picture is made for a window of this size.
func _picture() -> void:
	if _art() != null:
		ArtDirector.setup_viewport(get_tree().root)


func _make_stage() -> Stage:
	if stage_name == "lot":
		return (load("res://tests/stage_lot.gd") as GDScript).new()
	return LevelStage.new()


func _make_title_cam() -> Camera3D:
	var c := Camera3D.new()
	c.fov = 48.0
	c.far = 900.0
	add_child(c)
	return c


func _make_body() -> Skeleton3D:
	return Hero.build()


# ---- modes --------------------------------------------------------------------------------

func go(m: String) -> void:
	var was := mode
	mode = m
	if not m in ["title", "howto"]:
		attract.end()
	Drive.mark(m)
	hold_r = 0.0
	cut.still()
	if not m in ["practice", "pause"]:
		practice.end()
	Rumble.stop()
	radio.low = m in ["pause", "settings", "keys", "credits", "howto", "place"]
	if m == "title":
		radio.play("title")
	elif m in ["run", "practice", "result", "watch"]:
		radio.play("run")
	elif m != "boot":
		radio.play()
	match m:
		"title":
			hud.visible = false
			want = {}
			title_t = 0.0
			seen_start = {}
			if not placed:
				if still == null:
					still = Still.new()
					add_child(still)
					still.gone.connect(_awake)
			else:
				if still == null:
					title_cam.make_current()
				# (a page that was opened from the title comes back to what goes on there)
				if not attract.on and still == null:
					attract.begin()
			practice.from = {}
			screens.scores = scores
			screens.open("title", title_items())
		"howto":
			screens.before_run = from == "run"
			screens.open("howto")
		"run":
			practice.from = {}
			coach.on = settings.lessons == "On" and int(scores.runs) == 0
			coach.leaves = Coach.NOT_FIRST
			coach.run = true
			first_run = int(scores.runs) == 0
			_start(_for_newcomer(start_at()), RUN_LEN)
			hud.practice = false
			hud.show_clock = true
			hud.best = int(scores.best)
		"practice":
			coach.on = settings.lessons == "On"
			coach.leaves = []
			coach.run = false
			first_run = false
			_start(practice.from if not practice.from.is_empty() else _for_newcomer(start_at()), 1.0e9)
			practice.begin(practice.from)
			hud.practice = true
			hud.show_clock = false
			hud.best = 0
		"pause":
			session.hold(true)
			_note_found()
			screens.about = _about()
			screens.open("pause", pause_items())
			back_to = was
		"result":
			_finish_run()
			session.replay.aside_to = 1.0
			_play(end_clip)
			_open_result()


func title_items() -> Array:
	var of := session.goals.count()
	var b := int(best_from(String(start_at().get("id", ""))).get("run", 0))
	return [
		_from_where({"id": "run", "text": "Two-minute run", "note": "best %s" % Ink.commas(int(scores.best)) if int(scores.best) > 0 and starts().size() < 2 else ("best from here %s" % Ink.commas(b) if b > 0 else "")}),
		{"id": "practice", "text": "Practice"},
		{"id": "place", "text": "Goals and places", "note": "%d of %d" % of}] + ([{"id": "kept", "text": "Kept lines", "note": str(keepsakes.list().size())}] if not keepsakes.list().is_empty() else []) + [{"id": "controls", "text": "Controls"},
		{"id": "settings", "text": "Settings"}, {"id": "credits", "text": "Sources"}, {"id": "quit", "text": "Quit"}]


const LESSONS_FOR := 60.0         # s of a timed run in which a lesson comes
const EARLY := 30.0               # s of the first run of all in which a lesson may stand over a small line (Hud.early)
const NOT_KEPT := "this run is not kept"


func pause_items() -> Array:
	# (a fifth fresh person left a run of 10,747 by the pause: it counted for nothing, and nobody had said so)
	var gone := NOT_KEPT if not hud.practice and session != null and session.score.total > 0 else ""
	return _pause_list().map(func(x: Dictionary) -> Dictionary:
		if gone != "" and x.id in ["restart", "title"]:
			x["note"] = gone
		return x)


func _pause_list() -> Array:
	return [
		{"id": "resume", "text": "Carry on"}, {"id": "restart", "text": "Start again"}, {"id": "last", "text": "The last 20 seconds"}, {"id": "controls", "text": "Controls"},
		{"id": "place", "text": "Goals and places"}, {"id": "settings", "text": "Settings"}, {"id": "title", "text": "Title"}]


func result_items(line: bool, lost: bool) -> Array:
	var list := [_from_where({"id": "run", "text": "Again"}), {"id": "practice", "text": "Practice"}, {"id": "title", "text": "Title"}]
	if lost:
		list.insert(1, {"id": "lost", "text": "Watch the one you lost"})
	if line:
		list.insert(1, {"id": "watch", "text": "Watch the line", "keeps": true})
	return list


func _open_result() -> void:
	screens.replay = session.replay
	screens.can_keep = session.replay.on and not end_clip.is_empty() and end_kept == "" and not keepsakes.full()
	screens.kept = end_kept != ""
	screens.open("result", result_items(session.replay.on, not session.run_log.best_lost().is_empty()))


# ---- where a run begins ---------------------------------------------------------------------

## (the first of the place's is there once more under its own name)
func starts() -> Array:
	var all: Array = stage.meta.get("spawns", []) if stage != null else []
	return all.filter(func(s: Dictionary) -> bool: return s.get("id", "") != "start" or all.filter(func(q: Dictionary) -> bool: return q.pos == s.pos).size() == 1)


static func start_name(s: Dictionary) -> String:
	return String(s.get("name", s.get("id", "")))


## The start that was chosen last, or the place's own.
func start_at() -> Dictionary:
	for s: Dictionary in starts():
		if String(s.get("id", "")) == String(scores.start):
			return s
	return starts()[0] if not starts().is_empty() else stage.spawn()


## Whoever has never ground the first edge of the first start begins where what the lesson of the edge teaches takes it: beside the weighbridge, and not touched by its end. Leaning
## a fifth of a second before he lets go takes the Guide Wall from 30 (half a jump) or 29 (whole) of 36 moments, tapping the lean from 20 and 20, not leaning at all from 5 and 5
## (tests/first_grind.gd; nobody is moved to an edge who does not lean). Six centimetres nearer the weighbridge (-0.54) its end moves him aside ("Brushed the block"): 8, 11, 24, 27, 17, 18.
## (Not -0.58: then the side of his board is 0.7 mm inside the limit that was there first, -37.4: t76. Counted at both, Nov 30: the same.)
const PROMPT_WAITS := 12.0       # s of a first run
const NEARER := {"Headworks": {"edge": "Guide Wall", "by": Vector3(0.0, 0.0, -0.5808)}}


func _for_newcomer(at: Dictionary) -> Dictionary:
	var n: Dictionary = NEARER.get(start_name(at), {})
	if n.is_empty() or not coach.on or scores.known.has(n.edge) or scores.known.has("lock"):
		return at
	var o := at.duplicate()
	o.pos = [float(at.pos[0]) + n.by.x, float(at.pos[1]) + n.by.y, float(at.pos[2]) + n.by.z]
	return o


## The edge within reach is shown: to who plays for the first time, or to who asked for it.
func _shows_reach() -> void:
	# (with the line at the edge, which says it with its keys, the name with a key in a box is one too many: "a key to press, or a letter?")
	hud.reach_on = settings.edges == "On"


## What has been done from a start: {run, line, spots}.
func best_from(id: String) -> Dictionary:
	var d: Variant = (scores.starts as Dictionary).get(id, {})
	return d if d is Dictionary else {}


## A line of a page, with the start in it.
func _from_where(item: Dictionary) -> Dictionary:
	if starts().size() > 1:
		item["value"] = start_name(start_at())
	return item


func _choose_start(d: int) -> void:
	var l := starts()
	if l.size() < 2:
		return
	scores.start = String(l[posmod(l.find(start_at()) + d, l.size())].get("id", ""))
	_save_files(true)
	if mode == "title":
		if placed:
			attract.end()
			session.anim.visible = false
			seen_start = start_at()
			seen_t = 0.0
			if still != null:
				still.cut()
		screens.items = title_items()
	elif mode == "result":
		screens.items = result_items(session.replay.on, not session.run_log.best_lost().is_empty())


## The place as he would see it from there, right of the words.
func _see_start(dt: float) -> void:
	seen_t += dt
	if seen_t > SEEN:
		seen_start = {}
		attract.begin()
		return
	var d := _v(seen_start.dir).normalized()
	var eye := _v(seen_start.pos) + Vector3.UP * 1.75
	var back := 3.2
	while back > 0.3 and session.sim.wq.sweep(eye, -d * (back + 0.3), 0.25) < 0.999:
		back -= 0.4
	title_cam.fov = 58.0
	title_cam.global_position = eye - d * (maxf(back, 0.0) - 0.06 * seen_t)
	title_cam.look_at(title_cam.global_position + d * 10.0 + Vector3.DOWN * 0.9)
	var r := get_viewport().get_visible_rect().size
	title_cam.rotate_object_local(Vector3.UP, atan(Attract.TURN * tan(deg_to_rad(title_cam.fov) * 0.5) * r.x / maxf(r.y, 1.0)))


## A piece of the film begins, out of the dark.
func _play(c: Dictionary) -> bool:
	if not session.replay.start(c):
		return false
	cut.still()
	cut.also = session.replay.dark
	return true


## A piece of what was skated, by itself, with its keys.
func _watch(c: Dictionary, back: String) -> void:
	var rp := session.replay
	var aside := rp.aside_to
	rp.aside_to = 0.0
	if not _play(c):
		rp.aside_to = aside
		return
	watch_from = back
	watch.kept = back == "result" and c == end_clip and end_kept != ""
	watch.can_keep = back != "kept" and (watch.kept or not keepsakes.full())
	mode = "watch"
	radio.low = false
	hud.visible = false
	watch.wake()
	screens.open("watch")


func _leave_watch() -> void:
	var rp := session.replay
	rp.camera = 0
	rp.by_hand = false
	screens.keep = true
	if watch_from == "pause":
		rp.stop()
		hud.visible = hud.on
		mode = back_to
		go("pause")
		return
	if watch_from == "kept":
		rp.stop()
		session.film.clear()
		session.anim.visible = false
		_open_kept()
		return
	mode = "result"
	rp.aside_to = 1.0
	if not _play(end_clip):
		rp.stop()
		cut.still()
	_open_result()


# ---- lines that are kept --------------------------------------------------------------------

## (a game that is driven from outside leaves the player's own alone)
func kept_dir(save: bool) -> String:
	return Keepsakes.DIR + ("" if save else "_not_saved")


func _keep_line() -> void:
	var id := _keep(session.replay.clip)
	watch.kept = id != ""
	if watch_from == "result" and session.replay.clip == end_clip:
		end_kept = id


func _keep(c: Dictionary) -> String:
	return keepsakes.keep(session.film, c, {"start": start_name(session.start_info.at) if session.start_info.at.has("id") else ""})


## The best line of the run, where it ends: one key.
func _keep_best() -> void:
	if not screens.can_keep or end_kept != "":
		return
	end_kept = _keep(end_clip)
	screens.can_keep = false
	screens.kept = end_kept != ""
	screens.redraw_all()


func _open_kept() -> void:
	mode = "kept"
	screens.open("kept", kept_items())


func kept_items() -> Array:
	return keepsakes.list().map(func(e: Dictionary) -> Dictionary:
		var t: String = ("%s   %s × %d" % [Ink.commas(int(e.value)), Ink.commas(int(e.base)), int(e.mult)] if int(e.mult) > 1 else Ink.commas(int(e.value))) if int(e.value) > 0 else String(e.title)
		var about := WatchView.counted(int(e.tricks), int(e.places))
		if e.get("lost", false):
			about += ", lost"
		return {"id": "kept " + String(e.id), "text": t, "note": ", ".join([about, "from " + String(e.start) if String(e.start) != "" else "", "%d s" % int(round(float(e.secs)))].filter(func(x): return x != ""))})


func _kept_key(id: String) -> void:
	var which := id.trim_prefix("kept ")
	if id == "cancel":
		from = "title"
		_back()
	elif id.begins_with("kept ") and not id.contains(":"):
		if not placed:
			screens.said = "The place is still being made ready."
			screens.redraw_all()
			return
		attract.end()
		var c := keepsakes.bring(which, session.film)
		if c.is_empty():
			screens.said = "It was made by another version of the game and cannot be shown."
			screens.redraw_all()
			return
		session.anim.visible = true
		_watch(c, "kept")
		if mode != "watch":
			session.anim.visible = false


func _start(at: Dictionary, seconds: float) -> void:
	_keep_tape()
	screens.open("")
	begun = true
	if still != null:
		still.cut()
	hud.clear()
	hud.keys = []
	hud.extra = []
	hud.visible = hud.on
	session.anim.visible = true
	Controls.forget_taps()
	_note_found()
	gaps_before = (scores.gaps as Dictionary).duplicate()
	hud.known_gaps = gaps_before
	noted = 0
	been = {}
	in_zone = ""
	session.begin(at, seconds)
	_pushes()
	kept_this = false
	session.cam.make_current()
	end_wait = 0.0
	end_clip = {}
	end_sure = false
	end_lines = -1
	end_kept = ""
	coach.begin()
	hud.prompts.begin()
	_shows_reach()


## From a place chosen on the plan: a run, which begins there from then on, or practice.
func _start_at(at: Dictionary, what := "practice") -> void:
	if what == "run":
		scores.start = String(at.get("id", ""))
	if not placed:
		_wants(what, at)
		return
	if what == "run":
		go("run")
		return
	practice.from = at
	go("practice")


func _resume() -> void:
	mode = back_to
	radio.low = false
	screens.open("")
	hud.visible = hud.on
	session.hold(false)
	Controls.forget_taps()


func _on_chosen(id: String) -> void:
	if mode in ["title", "result"] and id in ["run:+", "run:-"]:
		_choose_start(1 if id.ends_with("+") else -1)
	elif mode == "title":
		match id:
			"run":
				# (the controls are shown before the first one, and then on a key)
				if not placed:
					_wants("run")
					return
				from = "run"
				go("howto" if int(scores.card) == 0 else "run")
			"practice":
				if not placed:
					_wants("practice")
					return
				go("practice")
			"controls":
				from = "title"
				mode = "howto"
				screens.before_run = false
				screens.open("howto")
			"place":
				_open_place("title")
			"kept":
				_open_kept()
			"settings":
				_open_settings("title")
			"credits":
				from = "title"
				mode = "credits"
				screens.credits = credit_lines()
				screens.credits_scroll = 0.0
				screens.open("credits")
			"quit":
				Buses.leave(get_tree())
	elif mode == "howto":
		if id in ["accept"]:
			if from == "play":
				_resume()
			elif not want.is_empty():
				pass                 # (it begins by itself)
			elif from == "run":
				scores.card = int(scores.card) + 1
				go("run")
			else:
				_back()
		elif id == "whole":
			# (the short one, how to do it, the tricks, the short one)
			if screens.whole and screens.leaf == 0:
				screens.leaf = 1
			else:
				screens.whole = not screens.whole
				screens.leaf = 0
			screens.redraw_all()
		elif id == "cancel" and from == "play":
			_resume()
		elif id == "cancel":
			if from == "run":
				from = "title"
				want = {}
				if placed:
					_wake()
			_back()
	elif mode == "pause":
		match id:
			"resume", "cancel":
				_resume()
			"restart":
				go(back_to)
			"last":
				_watch(session.replay.last_clip(20.0), "pause")
			"controls":
				from = "pause"
				mode = "howto"
				screens.before_run = false
				screens.open("howto")
			"place":
				_open_place("pause")
			"settings":
				_open_settings("pause")
			"title":
				_note_found()
				_save_files()
				go("title")
	elif mode == "result":
		match id:
			"run":
				go("run")
			"watch":
				_watch(end_clip, "result")
			"lost":
				_watch(session.replay.lost_clip(), "result")
			"practice":
				go("practice")
			"keep":
				_keep_best()
			"title", "cancel":
				session.replay.stop()
				go("title")
	elif mode == "watch":
		if id == "accept":
			session.replay.toggle()
		elif id == "cancel":
			_leave_watch()
	elif mode == "kept":
		_kept_key(id)
	elif mode == "settings":
		_settings_key(id)
	elif mode == "keys":
		if id == "bound":
			settings.keys = Bindings.save()
			_save_files()
		elif id == "cancel":
			mode = "settings"
			screens.keep = true
			screens.open("settings", settings_items())
	elif mode in ["credits", "place"]:
		if id in ["accept", "cancel"]:
			_back()


## The controls, in the middle of it: the game waits as it does for the pause, and goes on where it was (what is held is forgotten, as there).
func _help() -> void:
	back_to = mode
	session.hold(true)
	_note_found()
	Rumble.stop()
	from = "play"
	mode = "howto"
	radio.low = true
	screens.before_run = false
	screens.open("howto")


## Somebody wants to skate before the place is ready: he sees the controls meanwhile.
func _wants(what: String, at := {}) -> void:
	want = {"mode": what, "at": at}
	from = "run"
	go("howto")


## From a page back to the one it was opened from, with the cursor where it was.
func _back() -> void:
	screens.keep = true
	if from == "pause":
		mode = back_to
	go(from)


var from := "title"


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		untouched = 0.0
		pressed = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var other := _song_dir(event)
	if other != 0:
		_song(other)
		get_viewport().set_input_as_handled()
		return
	if mode == "title" and screens.t > 0.12 and event.is_pressed() and (event is InputEventKey and (event.is_action_pressed("hints") or event.is_action_pressed("help")) or event is InputEventJoypadButton and event.is_action_pressed("lock")):
		_on_chosen("controls")
	elif mode == "howto" and screens.before_run and screens.t > 0.12 and event.is_pressed() and (event is InputEventKey and (event.is_action_pressed("hints") or event.is_action_pressed("help")) or event is InputEventJoypadButton and event.is_action_pressed("lock")):
		_on_chosen("whole")
	elif mode == "result" and screens.t > 0.6 and event.is_pressed() and (event is InputEventKey and event.is_action_pressed("mark") or event is InputEventJoypadButton and event.is_action_pressed("flip")):
		# (not with the button of a flip that was still meant for the run)
		_keep_best()
	elif mode == "howto" and not screens.before_run and screens.t > 0.12 and event.is_action_pressed("help"):
		# (how to do it, then the tricks, then back)
		if screens.leaf == 0:
			screens.leaf = 1
			screens.redraw_all()
		elif from == "play":
			_resume()
		else:
			_on_chosen("cancel")
		get_viewport().set_input_as_handled()
	elif mode == "pause" and event.is_action_pressed("help") and screens.t > 0.12:
		_on_chosen("controls")
		get_viewport().set_input_as_handled()
	elif mode in ["run", "practice"]:
		if event.is_action_pressed("pause"):
			go("pause")
		elif event.is_action_pressed("help"):
			_help()
		elif event.is_action_pressed("camera"):
			settings.camera = "High" if settings.camera == "Close" else "Close"
			_apply_settings()
			_save_files(true)
			hud.say("Camera: %s" % settings.camera)
		elif event.is_action_pressed("hints"):
			if not coach.skip() and mode == "practice":
				settings.list = ("Always" if practice.always else "On") if practice.turn() else "Off"
				_save_files(true)
		elif mode == "practice" and event.is_action_pressed("mark"):
			hud.say(practice.mark())
		elif mode == "practice" and event.is_action_released("restart") and hold_r < HOLD_RESTART and hold_r >= 0.0:
			practice.back(start_at())
			# (what was said of what was before, and where it was, goes)
			hud.put_back()
			in_zone = ""
	elif mode == "kept" and screens.t > 0.12 and event.is_pressed() and (event is InputEventKey and event.is_action_pressed("mark") or event is InputEventJoypadButton and event.is_action_pressed("flip")):
		# (let go of: it is asked once)
		if screens.sel < screens.items.size():
			if screens.said == "":
				screens.said = "Once more, and it is gone for good."
			else:
				keepsakes.drop(String(screens.items[screens.sel].id).trim_prefix("kept "))
				screens.said = ""
				screens.items = kept_items()
				screens.sel = clampi(screens.sel, 0, maxi(0, screens.items.size() - 1))
			screens.redraw_all()
	elif mode == "pause" and event.is_action_pressed("pause") and screens.t > 0.12:
		_resume()
		get_viewport().set_input_as_handled()


## Somebody wants another song: 1 the next, -1 the one before. The keys are for it wherever he is. Of a gamepad the buttons are while he skates and in the pause; on the pages, where the D-pad moves about, LB and RB are.
func _song_dir(event: InputEvent) -> int:
	if mode == "boot" or not event.is_pressed():
		return 0
	var dir := int(event.is_action_pressed("song_next")) - int(event.is_action_pressed("song_prev"))
	if event is InputEventKey:
		return dir
	if mode in ["run", "practice"]:
		return dir
	if not event is InputEventJoypadButton:
		return 0
	if mode == "pause" and dir != 0:
		return dir
	# (a replay is wound with them; a button that was meant for the run is none of the page's)
	if mode == "watch" or screens.t < 0.6:
		return 0
	return int((event as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_SHOULDER) - int((event as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_SHOULDER)


## With one chosen the key goes on through the list, and that one is chosen; else through what is shuffled.
func _song(dir: int) -> void:
	if Options.song_file(settings) == "":
		radio.turn(dir)
		return
	Options.step(settings, "song", dir)
	if Options.song_file(settings) == "":
		Options.step(settings, "song", dir)
	_songs()
	radio.tell(Options.song_file(settings))
	_save_files(true)
	if mode == "settings":
		screens.items = settings_items()
		screens.redraw_all()


func _songs() -> void:
	radio.set_sort(String(settings.order))
	radio.choose(Options.song_file(settings))


## How far it has got: the place first, then what is made ready before anybody sees it.
func _loaded() -> float:
	var of := float(stage.get("progress") if stage != null and stage.get("progress") != null else 0.1)
	var own: float = warm.done if warm != null else 1.0
	if stage is LevelStage and (stage as LevelStage).bare or not fake.is_empty():
		if session == null:
			return 0.3 * minf(of, 0.5) / 0.5
		return 0.3 + 0.7 * (own if screens.first else 0.2 * own + 0.8 * _place_so_far())
	if session == null:
		return 0.75 * of
	return 0.75 + 0.25 * (minf(own, _art().warmed) if warm != null and _art() != null else own)


func _process(dt: float) -> void:
	untouched += dt
	if mode == "boot" and screens != null:
		screens.progress = maxf(screens.progress, _loaded())
	elif screens != null and (not placed or not want.is_empty() or screens.how_far >= 0.0):
		_wait_for_place(dt)
	if session == null or not session.embodied:
		if screens != null:
			screens.tick(dt)
			_arrow(screens.arrow_seen())
			song_plate.tick(true)
		return
	if mode in ["run", "practice"]:
		if Input.is_action_pressed("restart"):
			if hold_r >= 0.0:
				hold_r += dt
				if hold_r >= HOLD_RESTART:
					go(mode)
					hold_r = -1.0
		else:
			hold_r = 0.0
		hud.feed(session.score, stage)
		if session.score.lines.size() > noted and _note_found():
			_save_files(true)
		if mode == "practice":
			practice.tick(dt)
			practice.lesson = coach.stands()
			hud.keys_a = practice.list_a()
			hud.keys = practice.keys() if hud.keys_a > 0.0 else []
			hud.extra_a = practice.extra_a()
			hud.extra = practice.extra()
		coach.grind_too = mode == "run" and hud.prompts.made() == 0
		coach.on_places(session.score.mult if session.score.open else 0)
		# (the first thing anybody is told is how to jump: the edge waits for that, but not for ever)
		hud.prompts.waits = coach.on and not coach.known.has("pop") and session.sim.time < PROMPT_WAITS
		hud.prompts.tick(dt, session.sim, coach.a < 0.05 and hud.prompt_free())
		# (when he has made them all the line at the edge goes for good: that is said, once)
		if hud.says_once and hud.prompts.on and not scores.once.has("edges") and hud.prompts.all_done():
			scores.once["edges"] = true
			hud.won("Every grind done", "nothing more is said at edges")
		hud.early = mode == "run" and first_run and RUN_LEN - session.score.time_left < EARLY
		coach.early = hud.early
		# (in a timed run lessons are for its first minute, and the first run of all: the rest of what there is to learn is in practice)
		coach.closed = mode == "run" and RUN_LEN - session.score.time_left >= LESSONS_FOR
		coach.edge_near = hud.prompts.at_edge_t < 0.5
		coach.tick(dt, session.sim, hud.lesson_fits() and not hud.prompts.wants)
		_where(dt)
		hud.tick(dt)
		Rumble.tick(session.sim, dt)
		if hud.hint != "" and hud.hint_t > 2.5:
			hud.hint = ""
		if mode == "run" and session.score.over:
			end_wait += dt
			if end_wait > 1.1:
				go("result")
		if mode == "run" and (session.score.over or session.score.time_left < AHEAD):
			_ready_the_end()
	elif mode == "title" and not seen_start.is_empty():
		_see_start(dt)
	elif attract.on:
		attract.tick(dt)
		if attract.playing < 0:
			_title_camera(dt)
	elif mode == "title":
		if still == null:
			_title_camera(dt)
	elif mode in ["result", "watch"]:
		cut.also = session.replay.dark
		if mode == "watch":
			watch.keys(dt)
	if tape_wait > 0.0 and (mode == "result" or (mode == "run" and session.play_i + 3 > session.playing.size() and Drive.opt("tape_stop") != "")):
		tape_wait -= dt
		if tape_wait <= 0.0:
			_write_log()
			if Drive.opt("stems") != "":
				Buses.write_stems(Drive.opt("stems"))
			Buses.leave(get_tree())
	hud.key_line = settings.keyline == "On" and mode in ["run", "practice"] and not OS.has_feature("movie") and not Drive.opts.has("replay") and session.replay != null and not session.replay.on
	var played: bool = mode in ["run", "practice"] and not OS.has_feature("movie") and not Drive.opts.has("replay") and session.replay != null and not session.replay.on
	hud.prompts.on = settings.prompts == "On" and played
	hud.says_once = coach.may and played
	if not mode in ["run", "practice"]:
		hud.key_line_tick()
	watch.alone = mode == "watch"
	practice.seen = mode != "watch" and hud.on and hud.modulate.a > 0.0
	watch.tick()
	screens.tick(dt)
	song_plate.tick(not (mode in ["run", "practice"] and hud.visible))
	_arrow(screens.arrow_seen())


## The best line of the run is got ready to be seen beside the page of its end: from two seconds before the horn on, one thing in a picture and
## little of it, so that no picture is late for it (it was all in one of them, and six were). What was the best then need not be in the end.
func _ready_the_end() -> void:
	var rp := session.replay
	var l: Dictionary = session.run_log.best()
	if l.is_empty():
		return
	# as much of it as will be seen has been filmed
	var all: bool = session.score.over and (end_wait > 0.55 or session.film.last_t() >= float(l.items[-1].at if not l.items.is_empty() else l.begin) + Replay.TAIL + 0.1)
	if end_lines != session.run_log.lines.size() or all and not end_sure:
		end_sure = all
		end_lines = session.run_log.lines.size()
		var c := rp.best_clip()
		if c.hash() != end_clip.hash():
			end_clip = c
	elif not rp.prepared(end_clip):
		rp.prepare_some(end_clip)
	else:
		rp.plan(Replay.AHEAD_LOOKS)


func _title_camera(dt: float) -> void:
	title_t += dt
	var cams: Array = stage.meta.get("title_cams", [])
	if cams.is_empty():
		return
	var total := 0.0
	for c in cams:
		total += float(c.get("secs", 10.0))
	var tt := fmod(title_t, total)
	for c in cams:
		var s := float(c.get("secs", 10.0))
		if tt < s:
			var u := tt / s
			var a := _v(c.pos)
			var b := _v(c.get("to", c.pos))
			title_cam.global_position = a.lerp(b, u)
			title_cam.fov = float(c.get("fov", 48.0))
			title_cam.look_at(_v(c.look).lerp(_v(c.get("look_to", c.look)), u))
			return
		tt -= s


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## With --log=PATH every event is kept with the number of the picture it happened in (the films made by --write-movie have
## the same numbers), so moments can be found in a film.
func _on_event(e: Dictionary) -> void:
	# (somebody who skates behind the title is nobody's business)
	if attract.on:
		return
	coach.on_event(e)
	# (what was missing to what he was asked for)
	if coach.answer != "":
		hud.tell_him(coach.answer)
		coach.answer = ""
	hud.prompts.on_event(e, session.inp.lock)
	hud.edge_event(e, session.inp.lock)
	if hud.prompts.just_missed:
		hud.prompts.just_missed = false
		if hud.tell.is_empty():
			hud.tell_miss()
	Rumble.on_event(e)
	# (in the river: where he is put back is said: "I was put back far away")
	if e.e == "bail":
		_last_why = String(e.get("why", ""))
	if e.e == "respawn" and _last_why.begins_with("In the") and mode == "run":
		var z := session.atlas.district_at(session.sim.pos)
		hud.notice("Back at %s" % session.atlas.zone(z).get("name", "the start") if z != "" else "Back at the start", "", 2.4)
	if e.e in ["brush", "stumble", "bump", "clip"]:
		hud.rubs_t = 0.0
	if e.e == "air":
		lock_at_air = session.inp.lock
	if e.e == "missed":
		hud.missed = {"off": float(e.get("off", -1.0)), "leaned": absf(session.sim.pop_lean) > 0.35, "held": lock_at_air}
	if mode == "practice":
		practice.on_event(e)
	if Drive.opt("log") == "":
		return
	var d := {"frame": Engine.get_process_frames(), "t": snappedf(session.sim.time, 0.001)}
	for k in e:
		d[k] = e[k] if not (e[k] is Vector3) else [e[k].x, e[k].y, e[k].z]
	# (what stood on the screen then: whoever counts how often what was said came)
	d["said"] = {"prompt": String(hud.prompts.say.get("id", "")) if hud.prompts.a > 0.3 else "", "now": snappedf(hud.prompts._takes_t, 0.01), "lesson": coach.asking if coach.a > 0.2 or coach.asking != "" and coach._on else "", "known": coach.known.size(), "lock": session.inp.lock}
	event_log.append(d)


func _write_log() -> void:
	if Drive.opt("log") == "" or event_log.is_empty():
		return
	var f := FileAccess.open(Drive.opt("log"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"total": session.score.total, "events": event_log,
			"lines": session.score.lines.map(func(l): return {"value": l.value, "mult": l.mult, "t": l.get("t", -1.0), "items": l.items.map(func(i): return i.name)})}))
		f.close()


var event_log: Array = []


# ---- tapes: every tick's input of a run, which is the whole run again --------------------------

var kept := 0
var kept_this := false           # the run that goes on, or has just ended, is kept


## --tapes=DIR: every run, finished or not, is kept as its buttons (for films of what a critic played).
func _keep_tape() -> void:
	if Drive.opt("tapes") == "" or session == null or session.tape.size() < 3 * 240 or session.playing.size() > 0 or kept_this:
		return
	kept += 1
	kept_this = true
	save_tape("%s/run_%02d.json" % [Drive.opt("tapes"), kept])


func save_tape(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({
		"at": session.start_info.at, "seconds": session.start_info.seconds, "total": session.score.total,
		"lines": session.score.lines.map(func(l): return {"value": l.value, "mult": l.mult, "items": l.items.map(func(i): return i.name)}),
		"downs": session.downs, "rides_fast": session.sim.fast, "tape": Marshalls.raw_to_base64(session.tape)}))
	f.close()
	return true


## Plays a saved run from its first tick to the results, then leaves if asked to.
func play_tape(path: String) -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		push_error("no tape at " + path)
		return
	go("run")
	session.begin(d.at, float(d.seconds))
	session.play(Marshalls.base64_to_raw(d.tape), d.get("downs"), d.get("rides_fast") == true)
	tape_wait = float(Drive.opt("tape_tail")) if Drive.opt("tape_tail") != "" else 4.0


var tape_wait := -1.0


# ---- results and files ----------------------------------------------------------------------

func _finish_run() -> void:
	_keep_tape()
	var sc := session.score
	var before := int(scores.best)
	var mult := 1
	for l in sc.lines:
		mult = maxi(mult, int(l.mult))
	_note_found()
	var here: Dictionary = session.start_info.at
	var old := best_from(String(here.get("id", "")))
	var fresh: Array = []
	for g in sc.gaps_banked:
		if not gaps_before.has(g):
			fresh.append(g)
	screens.result = {
		"new_gaps": fresh, "gaps_lost": sc.gaps_landed.filter(func(g): return not sc.gaps_banked.has(g) and not scores.gaps.has(g)),
		"total": sc.total, "best_before": before, "lines": sc.lines.size(), "longest": sc.longest, "mult": mult,
		"falls": sc.falls, "lost": sc.lost, "best_line": sc.best, "gaps_total": _gap_names().size(), "gaps_found": scores.gaps.size(),
		"spots_total": (stage.meta.get("groups", {}) as Dictionary).size(), "spots_found": scores.spots.size(),
		"best_spots": (sc.best.get("spots", []) as Array).map(func(x): return hud.spot_name(sc, int(x))),
		"start": start_name(here) if here.has("id") else "", "start_before": int(old.get("run", 0)),
		"air": session.run_log.air, "air_on": hud.spot_name(sc, session.run_log.air_on),
		"goals": _aims(3, session.atlas.zone_of_line(sc.best.get("spots", [])) if not sc.best.is_empty() else session.atlas.district_at(session.sim.pos)), "goals_got": session.goals.count()[0], "goals_total": session.goals.count()[1],
	}
	hud.visible = false
	session.listening = false
	session.film.closed = true
	scores.runs = int(scores.runs) + 1
	scores.best = maxi(before, sc.total)
	scores.best_line = maxi(int(scores.best_line), int(sc.best.get("value", 0)))
	if here.has("id"):
		var mine := {"run": maxi(int(old.get("run", 0)), sc.total), "line": int(old.get("line", 0)), "spots": old.get("spots", [])}
		if int(sc.best.get("value", 0)) > int(mine.line):
			mine.line = int(sc.best.value)
			mine.spots = screens.result.best_spots.filter(func(n): return n != "")
		scores.starts[String(here.id)] = mine
	_save_files(true)


## Gaps and obstacles of the lines banked so far are ticked off, in runs and in practice. True if there was anything new.
func _note_found() -> bool:
	if session == null or attract.on:
		return false
	var sc := session.score
	var new := false
	for g in sc.gaps_banked:
		new = new or not scores.gaps.has(g)
		scores.gaps[g] = true
	while noted < sc.lines.size():
		var l: Dictionary = sc.lines[noted]
		for s in l.spots:
			if int(s) < 10000:
				new = new or not scores.spots.has(str(int(s)))
				scores.spots[str(int(s))] = true
		var z := session.atlas.zone_of_line(l.spots)
		if z != "" and int(l.value) > int(scores.zones.get(z, 0)):
			new = true
			scores.zones[z] = int(l.value)
		noted += 1
	return new


func _gap_names() -> Array:
	var out: Array = []
	for g in stage.meta.get("gaps", []):
		if not out.has(g.name):
			out.append(g.name)
	return out


func _open_place(back: String) -> void:
	_note_found()
	from = back
	mode = "place"
	var p := screens.place
	p.starts = back == "title" or back_to == "practice"
	p.runs = back == "title"
	p.him = {}
	var z := ""
	if back == "pause":
		var f := Vector2(session.sim.fwd.x, session.sim.fwd.z)
		p.him = {"at": Vector2(session.sim.pos.x, session.sim.pos.z), "dir": f.normalized() if f.length() > 0.05 else Vector2.UP}
		z = session.atlas.district_at(session.sim.pos)
	screens.open("place")
	p.open(z)


# ---- what there is to aim for ---------------------------------------------------------------

func _on_goal(g: Dictionary) -> void:
	if g.get("line", false):
		hud.won("Line found", g.text)
	else:
		hud.won("Goal done", g.text)
	_save_files(true)


## Goals to show: first what this run has done, then what is open: in a district, then anywhere.
const GOALS_MOST := 5

func _aims(most: int, zone: String) -> Array:
	var gs := session.goals
	var out: Array = []
	for id: String in gs.fresh:
		out.append({"id": id, "text": gs.text_of(id), "done": true})
	out.reverse()
	# (what has been done in this run is there, all of it: the eighth fresh person did four and saw two)
	most = maxi(most, mini(out.size() + 1, GOALS_MOST))
	out = out.slice(0, maxi(most - 1, mini(out.size(), GOALS_MOST - 1)))
	if zone != "":
		out.append_array(gs.open_of(zone))
	out.append_array(gs.open_of(""))
	return out.slice(0, most)


## The district he is in, for the pause.
func _about() -> Dictionary:
	var a := session.atlas
	var gs := session.goals
	var z := a.district_at(session.sim.pos)
	if z == "":
		z = in_zone
	var more: Array = gs.of_zone("").filter(func(g): return gs.fresh.has(g.id))
	more = more.slice(0, 3) + gs.open_of("")
	var b := int(scores.zones.get(z, 0))
	return {"name": a.zone(z).get("name", "") if z != "" else "", "best": ("Best line here %s" % Ink.commas(b) if b > 0 else "No line here yet") if z != "" else "", "goals": gs.of_zone(z) if z != "" else [],
		"more": more.slice(0, 7 if z == "" else 4), "count": "%d of %d goals" % gs.count()}


## Coming into a district for the first time in a run, between two lines: its name, and one thing to do in it.
func _where(dt: float) -> void:
	var sim := session.sim
	var z := session.atlas.district_at(sim.pos) if session.ticks % 30 < 2 or in_zone == "" else in_zone
	if z != in_zone:
		in_zone = z
		in_zone_t = 0.0
	in_zone_t += dt
	# (how far it is and which way, as he rides)
	for n: Dictionary in hud.notices:
		if n.has("goal") and session.ticks % 12 < 2:
			n.sub = "%s: %s" % [n.says, _way_to(n.goal)]
	# (one thing at a time: not while somebody reads a lesson. The arrow to the first grind, which stands for whoever has never ground, in any run, is no reading: it keeps nothing back)
	# (in the first thirty seconds of somebody new what he can do is said, and no names: one of them stood for two seconds between two lessons, and the first jump came at 8.5 s)
	if hud.early and coach.on:
		return
	if z == "" or been.has(z) or in_zone_t < 0.5 or coach.reads() or session.score.open or sim.state != SkaterSim.S.RIDE or not hud.notices.is_empty() or session.score.horn:
		return
	been[z] = true
	# (in a run its name and no more: what there is to do there stands under Goals and places and in the pause. "Names I had never seen on anything, metres without an arrow. I ignored all of them", the fresh player of
	# round 3. In practice it says how far and which way, once for each)
	if mode == "run":
		hud.notice(session.atlas.zone(z).name, "", 2.4)
		# ("Penstocks is named after I had left it": it waits for its turn, and is not said any more when he has gone on)
		if not hud.notices.is_empty():
			hud.notices[-1]["here"] = _still_in.bind(z)
		return
	var left := session.goals.open_of(z)
	if not left.is_empty():
		var g: Dictionary = left[int(scores.runs) % left.size()]
		var says: String = g.text
		if not scores.once.has("goal " + String(g.id)):
			var way := _way_to(String(g.id))
			if way != "":
				says += ": " + way
				scores.once["goal " + String(g.id)] = true
		hud.notice(session.atlas.zone(z).name, says, LAST_WORD)
		if says != g.text and not hud.notices.is_empty():
			hud.notices[-1]["goal"] = String(g.id)
			hud.notices[-1]["says"] = String(g.text)


func _still_in(z: String) -> bool:
	if session.atlas.district_at(session.sim.pos) == z:
		return true
	been.erase(z)
	return false


const CLOSE_BY := 10.0           # m: nearer than that the direction goes to and fro

## How far the nearest is that a goal can be done on, and in which direction of the picture; "" where it has no place of its own.
func _way_to(id: String) -> String:
	var at := Vector3.INF
	var names: Array = []
	for g: Dictionary in session.goals.list:
		if g.id == id:
			names = (g.need.get("on", []) as Array).duplicate()
			if g.need.has("name"):
				names.append(g.need.name)
	for nm: String in names:
		for q: Vector3 in _places_of(nm):
			if q != Vector3.ZERO and q.distance_to(session.sim.pos) < at.distance_to(session.sim.pos):
				at = q
	if at == Vector3.INF or session.cam == null:
		return ""
	var d := Vector2(at.x - session.sim.pos.x, at.z - session.sim.pos.z)
	if d.length() < CLOSE_BY:
		return "close by"
	var f := -session.cam.global_basis.z
	var turn := rad_to_deg(Vector2(f.x, f.z).angle_to(d))
	var side := "ahead" if absf(turn) < 40.0 else ("behind you" if absf(turn) > 140.0 else ("to the right" if turn > 0.0 else "to the left"))
	return "%d m %s" % [maxi(1, int(round(d.length()))), side]


func _places_of(nm: String) -> Array:
	var o: Array = []
	for id in session.atlas.spots_named(nm):
		if session.atlas.groups.has(id):
			o.append(session.atlas.groups[id].at)
	var g := session.atlas.gap(nm)
	if not g.is_empty():
		o.append(g.ways[0][0])
	return o


## The window is closed in the middle of it: what has been found stays found.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and session != null:
		_note_found()
		_save_files()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_away()
	elif what == NOTIFICATION_EXIT_TREE:
		_arrow(true)
		ArtDirector.may_go = Callable()


## He has gone to another program: the run waits for him.
func _away() -> void:
	if not waits or session == null:
		return
	if mode in ["run", "practice"]:
		go("pause")
	elif mode == "watch" and not session.replay.paused:
		session.replay.toggle()


func _on_pad(_device: int, there: bool) -> void:
	if not there and Controls.last_device_pad:
		_away()


## The arrow of the mouse over the game, or none there.
func _arrow(on: bool) -> void:
	if on == _arrow_on or DisplayServer.get_name() in ["headless", "embedded"]:
		return
	_arrow_on = on
	# (a picture of nothing: hidden, it would be gone outside the window too)
	Input.set_custom_mouse_cursor(null if on else ImageTexture.create_from_image(Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)))


func _load_files() -> void:
	if not save_scores:
		return
	for p in [["user://scores.json", scores], ["user://settings.json", settings]]:
		Options.take(p[1], Keep.read(p[0]))


## `soon`: in the middle of it, where no picture is to wait for a file.
func _save_files(soon := false) -> void:
	saves += 1
	scores.falls = coach.falls
	scores.stood = coach.stood
	scores.late = coach.late
	if not save_scores:
		return
	Keep.write([["user://scores.json", JSON.stringify(scores)], ["user://settings.json", JSON.stringify(settings)]], soon)


func credit_lines() -> Array:
	var out: Array = []
	if FileAccess.file_exists("res://CREDITS.txt"):
		for l in FileAccess.get_file_as_string("res://CREDITS.txt").split("\n"):
			out.append(l)
	return out


# ---- settings -----------------------------------------------------------------------------

func _open_settings(back: String) -> void:
	from = back
	mode = "settings"
	screens.open("settings", settings_items())


func settings_items() -> Array:
	return Options.items(settings, session.cam if session != null else null, sure)


func _settings_key(id: String) -> void:
	var key := id.get_slice(":", 0)
	var asked := sure
	sure = false
	match key:
		"done", "cancel":
			if id.contains(":"):
				return
			_save_files()
			_back()
			return
		"keys":
			if not id.contains(":"):
				mode = "keys"
				screens.open("keys")
				return
		"clear":
			if not id.contains(":"):
				if asked:
					_clear_scores()
				sure = not asked
		_:
			if Options.step(settings, key, -1 if id.ends_with(":-") else 1) and key == "lessons" and settings.lessons == "On":
				coach.forget()
				hud.prompts.kept.clear()
				hud.once.clear()
	_apply_settings()
	screens.items = settings_items()


## Nothing has been done yet (what he has been taught he still knows).
func _clear_scores() -> void:
	scores.best = 0
	scores.best_line = 0
	for k: String in ["gaps", "spots", "goals", "zones", "starts"]:
		(scores[k] as Dictionary).clear()
	session.goals.fresh = []
	# (nor do the gaps of this run, or of the last, come back by themselves)
	session.score.gaps_banked.clear()
	gaps_before = {}
	hud.known_gaps = gaps_before
	hud.best = 0
	_save_files()


func _apply_settings() -> void:
	AimHelp.quick = Options.turns_quickly(settings, Drive.opt("turn"))
	if session != null:
		session.fast = Options.goes_fast(settings, Drive.opt("speed"))
		if session.playing.is_empty():
			session.sim.fast = session.fast
	Options.to_sound(settings, attract.back())
	_songs()
	Options.to_camera(settings, session.cam if session != null else null)
	Options.to_window(settings)
	hud.on = settings.words == "On"
	Rumble.on = settings.shake == "On"
	coach.may = settings.lessons == "On"
	if not coach.may:
		coach.on = false
	practice.show = settings.list != "Off"
	practice.always = settings.list == "Always"
	_shows_reach()
	hud.prompts.on = settings.prompts == "On"
	_pushes()


## Does he push by himself? (The session hands it to the simulation with every tick and keeps it with the tape, so a tape is the same whatever the setting is then.)
func _pushes() -> void:
	if session != null and "own_push" in session:
		session.set("own_push", settings.pushes != "When I push")
	if session != null and "aim_help" in session:
		session.set("aim_help", settings.grindhelp == "On")


# ---- tests ---------------------------------------------------------------------------------

func drive_state() -> Dictionary:
	if session == null:
		return {"mode": mode}
	var s := session.sim
	var sc := session.score
	return {
		"mode": mode, "clock": sc.time_left, "total": sc.total, "tricks": sc.tricks_landed, "value": sc.value(), "mult": sc.mult, "falls": sc.falls,
		"state": ["ride", "air", "grind", "wall", "bail"][s.state], "pos": [s.pos.x, s.pos.y, s.pos.z], "vel": [s.vel.x, s.vel.y, s.vel.z],
		"speed": s.vel.length(), "sel": screens.sel, "page": screens.page,
		"item": String(screens.items[screens.sel].id) if screens.sel < screens.items.size() else "",
		"asks": coach.asking if coach.a > 0.2 else "", "known": coach.known.keys(),
		"prompt": String(hud.prompts.say.get("id", "")) if hud.prompts.a > 0.2 else "", "grinds": scores.grinds,
	}


func test_bail() -> void:
	session.sim._bail("Test")


## What has been ground so far, for the prompts.
func test_grinds(d: Dictionary) -> void:
	scores.grinds.clear()
	for k: String in d:
		scores.grinds[k] = int(d[k])


func test_place(x: float, y: float, z: float, deg: float, speed: float) -> void:
	var a := deg_to_rad(deg)
	session.place_at({"pos": [x, y, z], "dir": [sin(a), 0, -cos(a)], "speed": speed})


func test_answer(on: bool) -> Array:
	session.anim.answers = on
	return [session.anim.answer, session.anim.answer_push, session.anim.held_back, session.aim.waits, session.sim.loading, session.anim.rig.bone_global(RiderRig.HIPS).origin.y, session.anim.rig.bone_global(RiderRig.HEAD).origin.y, session.anim.rig.bone_global(RiderRig.LH).origin]


## As if he had ground an obstacle; the goal of the list; the line banked; what the cursor is on in Goals and places.
func test_grind(g: int) -> void:
	session.score.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": session.sim.pos, "t": 0.0})
	session.score.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": g})


func test_goal(i: int) -> void:
	_on_goal(session.goals.list[i])


func test_bank() -> void:
	session.score.bank()
	session._tell()


func test_row() -> String:
	var p := screens.place
	return String(p.rows[p.at].k) if p.inside and p.at < p.rows.size() else ""


## tools/ui/name_look.py: the name set otherwise, and the left of the title so dark.
func test_name(as_: int, shade: float) -> void:
	Ink.lock_as = as_
	if shade >= 0.0:
		Screens.shade = shade
	screens.redraw_all()


func test_size() -> Array:
	return [screens.size.x, screens.size.y]


func test_clock(t: float) -> void:
	session.score.time_left = t


## What is written on the screen and where: begun, drawn once more, asked for. [words, x, y, w, h, how much of it is there, size]
func test_texts(begin := false) -> Array:
	if begin:
		Ink.spy = []
		if mode in ["run", "practice"]:
			hud.redraw_all()
		watch.redraw_all()
		screens.redraw_all()
		return []
	var out: Array = []
	for e: Array in (Ink.spy if Ink.spy != null else []):
		var r: Rect2 = e[1]
		out.append([e[0], r.position.x, r.position.y, r.size.x, r.size.y, e[2], e[3]])
	Ink.spy = null
	return out


## As if the score had said it.
func test_feed(f: Dictionary) -> void:
	session.score.feed.append(f)


## As if the simulation had told the score of it; as if the line were worth so much; as if that stood at an edge.
func test_score(e: Dictionary) -> void:
	session.score.on_event(e)


func test_line(worth: float) -> void:
	session.score.base = worth
	session.score.patience = LineScore.PATIENCE


func test_prompt(say: Dictionary, lit: bool) -> void:
	hud.prompts.for_test = not say.is_empty()
	hud.prompts.say = say
	hud.prompts.a = float(not say.is_empty())
	hud.prompts._hold = 99.0 * hud.prompts.a
	hud.lit_for_test = lit if not say.is_empty() else null


## As if it had happened; `so often`.
func test_event(e: Dictionary, n := 1) -> void:
	for i in n:
		session.happened.emit(e)


## As if everything had been done but this, which is asked next.
func test_lesson(id: String) -> void:
	coach.forget()
	for l: Array in Coach.LESSONS:
		if l[0] != id:
			coach.known[l[0]] = true
	coach.begin()


## As if it had been set so.
func test_settings(d: Dictionary) -> void:
	settings.merge(d, true)
	_apply_settings()


## As if it were played with a gamepad; as if this had been done already.
func test_pad(on: bool) -> void:
	Controls.last_device_pad = on


func test_scores(d: Dictionary) -> void:
	for k: String in d:
		if scores.get(k) is Dictionary:
			(scores[k] as Dictionary).merge(d[k], true)
		else:
			scores[k] = d[k]
