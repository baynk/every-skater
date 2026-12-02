extends CanvasLayer
## What is seen first: the word EVERY on black without the letter that is written by hand; wheels roll in and it is written, in one stroke; a pop, and cut to the place at low sun with him in the air, the game's name beside
## him, where the title has it; and on into the title. (Ryan, Nov 29: "we could have a cool splash screen as well".) It stands over the loading and adds nothing to it: when the title is there it is there, and what is left of the
## film goes on behind its words. Any key, button or click ends it. It is seen once, at the start of the program, and not where pictures are counted or none is drawn.
## The film is of our own engine (tools/ui/splash_film.py), without sound; the sounds are recordings of skateboards as everywhere.

const FILM := "res://src/ui/splash.ogv"
const FILM_SIZE := Vector2(1920, 1200)
const LONG := 3.3                # s of it, at the most
const STROKE_FROM := 0.12        # s: the E is written from here ...
const STROKE_TO := 1.02          # ... to here
const POP := 1.50                # the pop, and the cut
const FILM_LONG := 1.7           # s of film
const CATCHES := 0.45
const LANDS := 0.91              # s after the pop
const STEP := 0.05               # s: a picture that took long is not a leap in what is written
const WIDE := 755.0              # the logo, of a picture 1920 wide
const ROLL := "res://audio/sfx/roll_smooth_01.wav"
const POPS := "res://audio/sfx/pop_concrete_05.wav"
const CAUGHT := "res://audio/sfx/catch_01.wav"
const LANDING := "res://audio/sfx/land_heavy_02.wav"
const ROLL_DB := [-40.0, -9.0]
const POP_DB := -5.0
const CATCH_DB := -13.0
const LAND_DB := -7.0
const OVER := 110                # over the pages that are made ready behind the loading (Warm)
const UNDER := -3                # ... and then over the place and the picture of it, under all that is written

var t := 0.0
var far := 0.0                   # how much of the E is written
var told := {}                   # what has been heard: "roll", "pop", "land"
var skipped := false

var _main: Node
var _black := ColorRect.new()
var _logo := TextureRect.new()
var _film: VideoStreamPlayer
var _still := TextureRect.new()
var _words: Piece
var _since := -1.0               # s since the pop, -1: not yet
var _roll := AudioStreamPlayer.new()
var _hit := AudioStreamPlayer.new()
var _film_gone := false          # the film is over: what is left is the picture of the place, until the title is there


## Where the logo stands: in the middle, as in the picture that the engine itself shows before (icon/boot.png).
static func logo_rect(size: Vector2) -> Rect2:
	var s := Vector2(WIDE, WIDE * Ink.LOGO_HIGH / Ink.LOGO_WIDE)
	return Rect2((size - s) * 0.5, s)


## A picture over all of the window, and no more of it than has to be beside it.
static func cover(pic: Vector2, size: Vector2) -> Rect2:
	var s := pic * maxf(size.x / pic.x, size.y / pic.y)
	return Rect2((size - s) * 0.5, s)


func _init(m: Node) -> void:
	_main = m
	layer = OVER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	Ink.load_fonts()
	# (read beside the loading)
	for f: String in [ROLL, POPS, CAUGHT, LANDING]:
		if ResourceLoader.exists(f):
			ResourceLoader.load_threaded_request(f)
	_black.color = Color(Ink.DARK, 1.0)
	for c: Control in [_still, _black, _logo]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_still.visible = false
	add_child(_still)
	# (who has set the camera steady wants little movement: the word whole, and a picture instead of the film)
	var little: bool = String(_main.settings.get("sway", "")) == "Steady"
	if little:
		far = 1.0
	if ResourceLoader.exists(FILM) and not little:
		_film = VideoStreamPlayer.new()
		_film.stream = load(FILM)
		_film.expand = true
		_film.volume_db = -80.0
		_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_film.visible = false
		add_child(_film)
	add_child(_black)
	_logo.texture = Ink.logo
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_SCALE
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.modulate = Ink.WARM
	var sm := ShaderMaterial.new()
	sm.shader = load("res://src/ui/splash.gdshader")
	sm.set_shader_parameter("stroke", load("res://src/ui/every_stroke.res"))
	_logo.material = sm
	add_child(_logo)
	_words = Piece.new(_draw_words)
	add_child(_words)
	for p: AudioStreamPlayer in [_roll, _hit]:
		p.bus = "Skate"
		add_child(p)
	_place()
	get_viewport().size_changed.connect(_place)
	_write()


func redraw_all() -> void:
	_words.queue_redraw()


func _place() -> void:
	var size := get_viewport().get_visible_rect().size
	_black.position = Vector2.ZERO
	_black.size = size
	_still.position = Vector2.ZERO
	_still.size = size
	var r := logo_rect(size)
	_logo.position = r.position
	_logo.size = r.size
	if _film != null:
		var c := cover(FILM_SIZE, size)
		_film.position = c.position
		_film.size = c.size
	_words.position = Vector2.ZERO
	_words.size = size


func _write() -> void:
	(_logo.material as ShaderMaterial).set_shader_parameter("far", lerpf(-0.02, 1.02, far))


## There is something of the place to be seen.
func shows_place() -> bool:
	return _since >= 0.0 and (_still.visible or _film != null and _film.visible)


func under_the_words() -> bool:
	return layer == UNDER


## The title is there: its words are over this from now on, and what is left of it goes on behind them.
func title_came() -> void:
	layer = UNDER
	if not _film_gone:
		_shade(Screens.SHADE_FILM)
	_still.visible = false
	_words.put(null)
	if _since < 0.0:
		_cut()


func _input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo() or not (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton):
		return
	skipped = true
	if _since < 0.0:
		_cut(false)
	_film_over()
	_roll.stop()


## The pop, and the place.
func _cut(heard := true) -> void:
	far = 1.0
	_since = 0.0
	_black.visible = false
	_logo.visible = false
	if _film != null and not skipped:
		_film.visible = true
		_film.paused = false
		if not _film.is_playing():
			_film.play()
	else:
		_film_gone = true
		_picture()
	if heard:
		_sound(_hit, POPS, POP_DB)
		told["pop"] = true
	_roll.volume_db = -14.0
	if not under_the_words():
		_words.put([1])


## The picture of the place that stands behind the title until the place is there.
func _picture() -> void:
	if _still.texture == null and ResourceLoader.exists("res://src/ui/still.res"):
		_still.texture = load("res://src/ui/still.res")
	_still.visible = _still.texture != null and not under_the_words()


func _film_over() -> void:
	_film_gone = true
	_shade(Screens.SHADE)
	if _film != null:
		_film.stop()
		_film.visible = false
	if under_the_words():
		_end()
	else:
		_picture()


## How dark the left of the picture is behind the title's words.
func _shade(k: float) -> void:
	if Screens.shade != k:
		Screens.shade = k
		_main.screens.redraw_all()


func _end() -> void:
	_shade(Screens.SHADE)
	if _main.splash == self:
		_main.splash = null
	queue_free()


func _sound(p: AudioStreamPlayer, file: String, db: float) -> void:
	if not ResourceLoader.exists(file):
		return
	p.stream = ResourceLoader.load_threaded_get(file) if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_LOADED else load(file)
	p.volume_db = db
	Buses.play(p)


func _process(dt: float) -> void:
	t += minf(dt, STEP)
	if _since < 0.0:
		if not told.has("roll") and t >= STROKE_FROM * 0.5:
			told["roll"] = true
			_sound(_roll, ROLL, ROLL_DB[0])
		_roll.volume_db = lerpf(ROLL_DB[0], ROLL_DB[1], pow(clampf(t / POP, 0.0, 1.0), 0.5))
		_roll.pitch_scale = lerpf(0.86, 1.04, clampf(t / POP, 0.0, 1.0))
		far = maxf(far, smoothstep(0.0, 1.0, clampf((t - STROKE_FROM) / (STROKE_TO - STROKE_FROM), 0.0, 1.0)))
		_write()
		# (the film stands at its first picture when the cut comes)
		if _film != null and not _film.is_playing() and t > STROKE_TO:
			_film.play()
			_film.paused = true
		if t >= POP:
			_cut()
		return
	_since += dt
	if not told.has("catch") and _since >= CATCHES and not skipped:
		told["catch"] = true
		_sound(_hit, CAUGHT, CATCH_DB)
	if not told.has("land") and _since >= LANDS and not skipped:
		told["land"] = true
		_sound(_hit, LANDING, LAND_DB)
	_roll.volume_db = -80.0 if _since < LANDS else lerpf(-16.0, -60.0, clampf((_since - LANDS) / 1.2, 0.0, 1.0))
	if _film_gone:
		if under_the_words():
			_end()
			return
	elif _since >= FILM_LONG or _film != null and _since > 0.5 and not _film.is_playing():
		_film_over()
	if not under_the_words():
		_words.put([int(_main.screens.progress * 260.0), _words.size])


## The name where the title has it, and, when the loading goes on after it, how far that is.
func _draw_words(ci: Control) -> void:
	var at: Vector2 = _main.screens.lockup_at(_main.title_count())
	if not _film_gone:
		Screens.shade = Screens.SHADE_FILM
	Screens.shade_left(ci, ci.size)
	Ink.lockup(ci, at, _main.screens.title_cap(), Ink.WARM, true)
	if _since > FILM_LONG or skipped:
		ci.draw_rect(Rect2(at.x + 4.0, ci.size.y - 86.0, 520.0, 3.0), Color(Ink.CREAM, 0.25))
		ci.draw_rect(Rect2(at.x + 4.0, ci.size.y - 86.0, 520.0 * clampf(_main.screens.progress, 0.0, 1.0), 3.0), Ink.CREAM)
