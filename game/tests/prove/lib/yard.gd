extends RefCounted
## A made-up place with everything there is to ride into, over, under and through (for the tests of the watcher).

const Synth := preload("res://tests/prove/lib/synth.gd")


static func make() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-24.5, -24.5, 24.5, 24.5)
	s.part("fence")
	for q: Array in [[Vector3(24, 0, -24.5), Vector3(24.5, 5, 24.5)], [Vector3(-24.5, 0, -24.5), Vector3(-24, 5, 24.5)], [Vector3(-24, 0, 24), Vector3(24, 5, 24.5)], [Vector3(-24, 0, -24.5), Vector3(24, 5, -24)]]:
		s.box(q[0], q[1])
	s.part("wall")
	s.box(Vector3(10, 0, -6), Vector3(10.5, 2.2, 6))
	s.part("vault")
	s.box(Vector3(-12, 0, -2), Vector3(-9, 2, 2))
	s.part("low")
	s.box(Vector3(-6, 0, -10), Vector3(6, 0.45, -8))
	s.box_edges(Vector3(-6, 0, -10), Vector3(6, 0.45, -8), "low ledge")
	# (a ramp and a deck one cannot get under)
	s.part("ramp")
	s.slope_x(16, 19, -4, 4, 0.0, 1.2)
	s.part("deck")
	s.box(Vector3(19, 0, -4), Vector3(24, 1.2, 4))
	s.part("step")
	for i in 4:
		s.box(Vector3(-4, 0.16 * i, 14 + 0.5 * i), Vector3(4, 0.16 * (i + 1), 14 + 0.5 * (i + 1)))
	s.part("shelf")
	s.box(Vector3(-3, 1.9, 5), Vector3(3, 2.05, 8))
	s.part("rail")
	s.bar(Vector3(-4, 0.5, -16), Vector3(4, 0.5, -16), 0.03)
	s.meta.zones = [{"name": "yard", "area": [[-24, -24], [24, -24], [24, 24], [-24, 24]]}]
	s.meta.spawns = [{"name": "start", "zone": "yard", "pos": [0, 0, 0], "dir": [1, 0, 0], "speed": 4.6}]
	return s
