extends TestCase
## LOCK held while riding on a slope beside a wall: what is counted.

const Yard := preload("res://tests/prove/lib/yard.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const LockWall := preload("res://tests/director/lib/lock_wall.gd")


func _world():
	for c in holder.get_children():
		c.free()
	var w = Yard.make().world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func test_beside_a_wall() -> void:
	var w = await _world()
	check(LockWall.beside(w, Vector3(9.7, 0, 0), Vector3.UP), "0.3 m from it")
	check(not LockWall.beside(w, Vector3(8.0, 0, 0), Vector3.UP), "2 m from it")


func test_lock_on_flat_ground_is_no_slope() -> void:
	var w = await _world()
	var tape := PackedByteArray()
	for k in 240:
		tape.append_array(PackedByteArray([128, 128, 8]))
	var q := LockWall.of(w, {"pos": [-10.0, 0.0, -12.0], "dir": [1.0, 0.0, 0.0], "speed": 4.0}, 120.0, tape)
	check(int(q.lock) > 100 and int(q.slope) == 0 and q.wall.is_empty(), "%s" % [q])


## Up the yard's ramp (x 16 to 19) with LOCK: a slope, and nothing upright beside it but at its end.
func test_lock_on_a_slope_is_counted() -> void:
	var w = await _world()
	var tape := PackedByteArray()
	for k in 240:
		tape.append_array(PackedByteArray([128, 128, 8]))
	var q := LockWall.of(w, {"pos": [12.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.0], "speed": 6.0}, 120.0, tape)
	check(int(q.slope) > 0, "%s" % [q])
