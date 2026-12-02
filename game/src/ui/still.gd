extends CanvasLayer
## A picture of the place, over the place: it stands behind the title while what the graphics card has never drawn before is made (the very first start), and makes
## room for the place when that is ready, seen from where the picture was taken: it begins to live. It does not move. tools/ui/still.py takes it with the game's own
## camera (from EYE).

const FILE := "res://src/ui/still.res"
const EYE := Vector3(-31.0, 7.4, -28.5)
const AT := Vector3(-8.0, 6.0, -43.0)
const FOV := 50.0
const SHIFT := 8.5               # degrees further to the left: what it is about stands beside the words
const WIDE := 1.6                # as wide as it is high
const SOFT := 1.4                # s in which it makes room behind the title

signal gone

var _box := TextureRect.new()
var _left := -1.0                # s until it has gone
var _in := 1.0


## It is read beside the loading.
static func ahead() -> void:
	if ResourceLoader.exists(FILE):
		ResourceLoader.load_threaded_request(FILE)


func _init() -> void:
	layer = -4                   # over the place and its sharpener, under all that is written
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_box)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(FILE):
		_box.texture = ResourceLoader.load_threaded_get(FILE) if ResourceLoader.load_threaded_get_status(FILE) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(FILE)


func picture() -> Texture2D:
	return _box.texture


func box() -> Control:
	return _box


func alpha() -> float:
	return _box.modulate.a


## The camera stands where it was taken, and sees as much of it as is seen of it in a window so wide.
static func stand(cam: Camera3D, window: Vector2) -> void:
	cam.look_at_from_position(EYE, AT, Vector3.UP)
	cam.rotate_object_local(Vector3.UP, deg_to_rad(SHIFT))
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV) * 0.5) * minf(1.0, WIDE / (window.x / maxf(window.y, 1.0)))))


## The place comes instead of it. It goes even when the game stands still, and goes away by itself.
func go(secs := SOFT) -> void:
	if _left < 0.0 or secs < _left:
		_left = secs * alpha()
		_in = secs


## The picture goes to another place: a straight cut, as everywhere.
func cut() -> void:
	visible = false
	set_process(false)
	gone.emit()
	queue_free()


func _process(dt: float) -> void:
	if _left < 0.0:
		return
	# (a picture that took long is not a leap)
	_left = maxf(0.0, _left - minf(dt, 1.0 / 30.0))
	var u := _left / _in
	_box.modulate.a = minf(_box.modulate.a, u * u * (3.0 - 2.0 * u))
	if _left <= 0.0:
		gone.emit()
		queue_free()
