class_name Dissolve
extends CanvasLayer
## The dark that a line which is seen again comes out of and goes into (`also`). Where the picture goes from one place to another it is a
## straight cut, with nothing of the last picture over the next one and nothing dark between them.

var also := 0.0:                 # how dark: the beginning and the end of a line seen again
	set(v):
		also = v
		_black.visible = v > 0.004
		_black.color.a = v
var _black := ColorRect.new()


func _init() -> void:
	layer = 0                    # below the words on the screen


func _ready() -> void:
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.color = Color(0.012, 0.010, 0.009, 0.0)
	_black.visible = false
	add_child(_black)


## Nothing of it any more.
func still() -> void:
	also = 0.0


func darkness() -> float:
	return also
