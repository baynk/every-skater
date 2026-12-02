class_name SimInput
extends RefCounted
## One frame of intent. x right, y forward, both -1..1.

var x := 0.0
var y := 0.0
var pop := false
var flip := false
var grab := false
var lock := false
var left := false
var right := false
var push := false


func copy_from(o: SimInput) -> void:
	x = o.x
	y = o.y
	pop = o.pop
	flip = o.flip
	grab = o.grab
	lock = o.lock
	left = o.left
	right = o.right
	push = o.push


func bits() -> int:
	return int(pop) | int(flip) << 1 | int(grab) << 2 | int(lock) << 3 | int(left) << 4 | int(right) << 5 | int(push) << 6


func set_bits(b: int) -> void:
	pop = b & 1 != 0
	flip = b & 2 != 0
	grab = b & 4 != 0
	lock = b & 8 != 0
	left = b & 16 != 0
	right = b & 32 != 0
	push = b & 64 != 0


func clear() -> void:
	x = 0.0
	y = 0.0
	set_bits(0)
