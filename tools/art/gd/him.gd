extends SceneTree
## Which of his triangles his shadow needs: godot --headless --path game -s ABS/tools/art/gd/him.gd [-- --list]        writes game/art/props/him_shade.res
## The engine's own simplification, in the pose his meshes are made in; of its levels the coarsest that is off by no more than the mesh may be (millimetres here).

const Shade := preload("res://src/art/him_shade.gd")
const OFF := {"ShoesMesh": 8.5, "ArmsMesh": 5.0, "": 10.6}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	Shade.off = true
	var skel: Skeleton3D = Hero.build()
	root.add_child(skel)
	await process_frame
	var out := {}
	var all := [0, 0]
	for n: Node in skel.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or mi.mesh.get_surface_count() != 1:
			print("not: ", mi.name, " surfaces ", mi.mesh.get_surface_count() if mi.mesh != null else 0)
			continue
		var a := mi.mesh.surface_get_arrays(0)
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
			b[k] = a[k]
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, b)
		im.generate_lods(60.0, -1.0, [])
		var full := (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var most: float = OFF.get(String(mi.name), OFF[""]) / 1000.0
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var s := ""
		for k in im.get_surface_lod_count(0):
			var i := im.get_surface_lod_indices(0, k)
			s += " %d (%.1f mm)" % [i.size() / 3, im.get_surface_lod_size(0, k) * 1000.0]
			if im.get_surface_lod_size(0, k) <= most and i.size() < index.size():
				index = i
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var top := 0
		for i in index:
			top = maxi(top, i)
		print("%-16s %6d points %6d triangles, shapes %d:%s -> %d" % [mi.name, v.size(), full, mi.mesh.get_blend_shape_count(), s, index.size() / 3])
		if top >= v.size():
			print("  it makes points of its own: left as it is")
			continue
		out[String(mi.name)] = {"points": v.size(), "mark": Shade.mark(v), "index": index, "full": full}
		all[0] += full
		all[1] += index.size() / 3
	print("all ", all)
	if not OS.get_cmdline_user_args().has("--list"):
		var r := Resource.new()
		r.set_meta("meshes", out)
		print("save ", ResourceSaver.save(r, "res://art/props/him_shade.res", ResourceSaver.FLAG_COMPRESS))
	quit()
