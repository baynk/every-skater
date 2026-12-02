extends TestCase
## A tape is played once more under the provers' eyes (guard.gd, every tick): nothing broke, or what did.

const D6 := preload("res://tests/director/cases/d6_search.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Watched := preload("res://tests/director/lib/watched.gd")


func _park():
	var t := D6.new()
	t.tree = tree
	t.begin()
	return [t, await t._world()]


## Straight on from the start for so many ticks, with PUSH in between.
func _tape(n: int) -> PackedByteArray:
	var out := PackedByteArray()
	for k in n:
		out.append_array(PackedByteArray([128, 128, 64 if k % 120 < 20 else 0]))
	return out


func test_a_run_in_which_nothing_breaks() -> void:
	var q: Array = await _park()
	var pl := Places.new()
	pl.setup(q[1])
	var at := {"pos": [-9.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var r := Watched.play(q[1], at, 20.0, _tape(600), pl)
	check(r.broke.is_empty(), "nothing: %s" % [r.broke])
	check(int(r.ticks) == 600 and r.path.size() == 50, "every tick of it: %d, %d places" % [r.ticks, r.path.size()])
	check(float(r.lowest) > -0.1 and float(r.lowest) < 0.1, "how low he was: %.2f" % r.lowest)
	q[0].finish()


## (a simulation that lets him sink into the floor for a while)
class Slips extends SkaterSim:
	var eye = null

	func tick(i: SimInput, dt: float) -> void:
		eye.before()
		super.tick(i, dt)
		if pos.z > -16.0 and pos.z < -12.5:
			pos.y = -0.4
		eye.after()


func test_what_breaks_is_told() -> void:
	var q: Array = await _park()
	var pl := Places.new()
	pl.setup(q[1])
	var at := {"pos": [-9.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var r := Watched.play(q[1], at, 20.0, _tape(600), pl, Slips.new())
	check(not r.broke.is_empty(), "he was under the floor: %s" % [r.broke.map(func(e): return e.check)])
	check(float(r.lowest) < -0.3, "how low he was: %.2f" % r.lowest)
	q[0].finish()
