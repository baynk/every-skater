extends SceneTree
## What the filmer's questions to the place cost, where they cost much (falls' timing of a tape, Nov 28: 8 to 25 ms a picture in FilmerCam.update at the hip of the basin).
##   godot --headless --fixed-fps 60 --path game -s res://tests/cam_cost.gd -- [--at "x,y,z;x,y,z"] [--n 200]
## Round every place: rays, spheres swept and spheres laid (0.12, 0.15, 0.5 m), how long each takes, and which bodies lie there with how many triangles.
## (How long a picture of the filmer takes over recorded plays: cam_see.gd --cost MS.)

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _time(what: String, n: int, f: Callable) -> void:
	var all: PackedFloat32Array = []
	for i in n:
		var t := Time.get_ticks_usec()
		f.call()
		all.append(Time.get_ticks_usec() - t)
	all.sort()
	var sum := 0.0
	for x: float in all:
		sum += x
	print("   %-26s middle %7.0f us, nine of ten under %7.0f, worst %7.0f, mean %7.0f" % [what, all[n / 2], all[int(n * 0.9)], all[n - 1], sum / n])


func _run() -> void:
	await process_frame
	var stage := LevelStage.new()
	root.add_child(stage)
	await stage.build()
	await physics_frame
	await physics_frame
	var wq := WorldQuery.new(root.get_world_3d())
	var n := int(_arg("--n", "200"))
	var bodies := {}
	for b: Node in root.find_children("*", "CollisionShape3D", true, false):
		var s: Shape3D = (b as CollisionShape3D).shape
		if s is ConcavePolygonShape3D:
			var fs: PackedVector3Array = (s as ConcavePolygonShape3D).get_faces()
			bodies[b] = [fs, (b as CollisionShape3D).global_transform]
	print("%d bodies of triangles" % bodies.size())
	for place in _arg("--at", "13.0,2.4,-33.3;9.1,5.0,-34.1;16.9,3.8,-44.2;12.0,2.8,-33.8;0.6,5.0,-36.0").split(";"):
		var q := place.split(",")
		var p := Vector3(float(q[0]), float(q[1]) + 1.0, float(q[2]))
		print("at ", p)
		rng.seed = 7
		var at := func(r: float) -> Vector3:
			return p + Vector3(rng.randf_range(-r, r), rng.randf_range(-0.4, 0.8), rng.randf_range(-r, r))
		_time("ray 2.7 m", n, func(): wq.ray(p, p + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * 2.7))
		_time("sweep 2.7 m, r 0.15", n, func(): wq.sweep(p, Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * 2.7 + Vector3.UP * 0.2, 0.15))
		_time("sweep 2.7 m, r 0.15, down", n, func(): wq.sweep(p, Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * 2.7 + Vector3.DOWN * 0.6, 0.15))
		for r: float in [0.12, 0.15, 0.5]:
			_time("touch r %.2f" % r, n, func(): wq.touch(at.call(2.7), r))
		var near: Array = []
		for b: CollisionShape3D in bodies:
			var fs: PackedVector3Array = bodies[b][0]
			var x: Transform3D = (bodies[b][1] as Transform3D).affine_inverse()
			var l := x * p
			var inside := 0
			var close := 0
			for i in range(0, fs.size(), 3):
				var mn := fs[i].min(fs[i + 1]).min(fs[i + 2])
				var mx := fs[i].max(fs[i + 1]).max(fs[i + 2])
				var d := l.clamp(mn, mx).distance_to(l)
				inside += int(d < 2.7)
				close += int(d < 1.0)
			if inside > 0:
				near.append([inside, close, fs.size() / 3, String(b.get_parent().name), str(b.get_parent().get_meta("group", 0)), str(b.get_parent().get_meta("surf", ""))])
		near.sort_custom(func(a, b): return a[0] > b[0])
		for v: Array in near.slice(0, 8):
			print("   %5d triangles within 2.7 m (%d within 1 m) of %d: %s, obstacle %s, %s" % v)
	quit(0)
