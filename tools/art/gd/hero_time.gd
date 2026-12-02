extends SceneTree
## Where the milliseconds of Hero.build() go, with a card.   godot --embedded ... --path game -s tools/art/gd/hero_time.gd


func _initialize() -> void:
	root.add_child((load("res://src/art/painter.gd") as GDScript).new())
	_go.call_deferred()


func _go() -> void:
	for i in 30:
		await process_frame
	for k in 2:
		var t := [Time.get_ticks_usec()]
		var lap := func(what: String) -> void:
			t.append(Time.get_ticks_usec())
			print("%d %-28s %7.1f ms" % [k, what, (t[-1] - t[-2]) / 1000.0])
		var ps: PackedScene = load(Hero.SCENE)
		lap.call("load")
		var n: Node = ps.instantiate()
		lap.call("instantiate")
		n.free()
		lap.call("free")
		var s: Skeleton3D = Hero.build()
		lap.call("build, all of it")
		var h: Hero = s.get_node("Dress")
		h._stop_cloth()
		lap.call("stop cloth")
		h.shaped = []
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			var u := Time.get_ticks_usec()
			m.mesh.surface_get_arrays(0)
			print("    %s arrays %.1f ms, %d shapes" % [m.name, (Time.get_ticks_usec() - u) / 1000.0, m.mesh.get_blend_shape_count()])
		lap.call("arrays of all")
		Hero.Face.make(s)
		lap.call("face")
		Hero.Shade.wear(s)
		lap.call("shade")
		s.free()
		for i in 10:
			await process_frame
	quit()
