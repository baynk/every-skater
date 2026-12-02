extends Control
## The song somebody has asked for, on a page: title and artist on a small plate for two seconds, high up and left of the name of the game, where no page has writing. (While he skates it stands in the display: hud.gd.)

const SHOW := 2.0                # s
const IN := 0.12
const OUT := 0.3
const TITLE := 38
const ARTIST := 30
const RIGHT := 0.74              # of the width: its right edge (the name of the game stands from 0.79 on)
const TOP := 44.0

var radio: Radio = null
var _key: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	resized.connect(queue_redraw)


## How much of it is there, so many seconds after somebody asked.
static func there(told: float) -> float:
	return clampf(told / IN, 0.0, 1.0) * clampf((SHOW + OUT - told) / OUT, 0.0, 1.0)


## `here`: this is where it is to be told.
func tick(here: bool) -> void:
	var a := there(radio.told) if here and radio != null and radio.asked_for.has("title") else 0.0
	visible = a > 0.0
	if not visible:
		return
	modulate.a = a
	var k := [radio.asked_for.title, radio.asked_for.artist]
	if k != _key:
		_key = k
		queue_redraw()


func rect() -> Rect2:
	var w := maxf(Ink.width(String(radio.asked_for.title), TITLE, Ink.cond), Ink.width(String(radio.asked_for.artist), ARTIST, Ink.cond)) + 48.0
	return Rect2(size.x * RIGHT - w, TOP, w, 104.0)


func _draw() -> void:
	if radio == null or not radio.asked_for.has("title"):
		return
	var r := rect()
	Ink.plate(self, r)
	Ink.on_plate(self, String(radio.asked_for.title), Vector2(r.end.x - 24.0, r.position.y + 46.0), TITLE, Ink.CREAM, Ink.cond, 2)
	Ink.on_plate(self, String(radio.asked_for.artist), Vector2(r.end.x - 24.0, r.position.y + 86.0), ARTIST, Ink.CREAM, Ink.cond, 2)
