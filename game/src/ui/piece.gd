class_name Piece
extends Control
## A piece of the screen that is drawn again only when what it shows has changed, and otherwise only faded.

static var draws := 0            # for tests: how often any of them was drawn

var how: Callable
var key: Variant = null


func _init(f: Callable) -> void:
	how = f
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## What it shows now (null: nothing), and how much of it is there.
func put(k: Variant, a := 1.0) -> void:
	visible = k != null and a > 0.004
	if absf(modulate.a - a) > 0.004:
		modulate.a = a
	if visible and (key == null or k != key):
		key = k
		queue_redraw()


func _draw() -> void:
	if key != null:
		draws += 1
		how.call(self)
