extends SceneTree
## The hero's meshes as the engine keeps them (vertex order, bones, shapes), for tools/char/hero/cloth_data.py.
##   godot --headless --path game -s ../tools/char/godot/dump_engine.gd -- OUT_DIR
## The importer reorders vertices; a vertex shader's VERTEX_ID counts in that order.


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var root: Node = (load("res://char/hero/hero.glb") as PackedScene).instantiate()
	var info := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var a := mi.mesh.surface_get_arrays(0)
		var d := {"verts": (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "binds": []}
		_put(out, mi.name + ".v", (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
		_put(out, mi.name + ".n", (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
		_put(out, mi.name + ".uv", (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
		_put(out, mi.name + ".tan", (a[Mesh.ARRAY_TANGENT] as PackedFloat32Array).to_byte_array())
		_put(out, mi.name + ".idx", (a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
		_put(out, mi.name + ".bones", (a[Mesh.ARRAY_BONES] as PackedInt32Array).to_byte_array())
		_put(out, mi.name + ".w", (a[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).to_byte_array())
		for k in mi.skin.get_bind_count():
			d.binds.append(String(mi.skin.get_bind_name(k)))
		info[String(mi.name)] = d
	var f := FileAccess.open(out + "/info.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	f.close()
	root.free()
	quit()


func _put(out: String, name_: String, b: PackedByteArray) -> void:
	var f := FileAccess.open(out + "/" + name_, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()
