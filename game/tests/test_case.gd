class_name TestCase
extends RefCounted

var tree: SceneTree
var holder: Node3D
var failures: Array[String] = []
var info := {}


func begin() -> void:
	holder = Node3D.new()
	tree.root.add_child(holder)


func finish() -> void:
	holder.queue_free()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func near(a: float, b: float, tol: float, msg: String) -> void:
	check(absf(a - b) <= tol, "%s: got %.4f want %.4f +- %.4f" % [msg, a, b, tol])


func between(a: float, lo: float, hi: float, msg: String) -> void:
	check(a >= lo and a <= hi, "%s: got %.4f want %.4f..%.4f" % [msg, a, lo, hi])


## Build a world from a TestKit, wait for the physics space, return a sim on it.
func make_sim(kit: TestKit) -> SkaterSim:
	kit.commit()
	await tree.physics_frame
	await tree.physics_frame
	var es := EdgeSet.new()
	for e in kit.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width, false, "", e.get("group", 0))
	es.build()
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), es)
	return sim


## Run `seconds` at `fps` rendered frames a second. `script` is a list of
## [time, action, value] with action in x,y,pop,flip,grab,lock,left,right,push.
## Input is sampled once per rendered frame, physics at 120 Hz, like the game.
func run(sim: SkaterSim, seconds: float, script: Array = [], fps := 60, each: Callable = Callable()) -> void:
	var inp := SimInput.new()
	var tick := 1.0 / 120.0
	var per := int(round(120.0 / fps))
	var frames := int(round(seconds * fps))
	var k := 0
	script.sort_custom(func(a, b): return a[0] < b[0])
	for f in frames:
		var t := f / float(fps)
		while k < script.size() and script[k][0] <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in per:
			sim.tick(inp, tick)
			if each.is_valid():
				each.call(sim)
