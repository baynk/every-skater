extends SceneTree
## His figure and his board without the materials of their files: they wear others (Hero._material, Board._dress), and the engine makes pipelines for those of the file as it reads
## them (three seconds on a first start). What they say (names, textures) is kept beside each mesh as "looks".
##   godot --headless --path game -s tools/art/gd/bare.gd        writes res://char/hero/hero_bare.scn and res://assets/board/board_bare.scn


func _initialize() -> void:
	var bad := 0
	for q: Array in [[Hero.SCENE, Hero.BARE], [Board.SCENE, Board.BARE]]:
		bad += int(_bare(q[0], q[1]) != OK)
	quit(bad)


func _bare(src: String, dst: String) -> int:
	var root_: Node = (load(src) as PackedScene).instantiate()
	for m: MeshInstance3D in root_.find_children("*", "MeshInstance3D", true, false):
		if m.mesh.has_meta("looks"):
			continue
		var looks: Array = []
		for i in m.mesh.get_surface_count():
			looks.append(m.get_active_material(i))
			m.mesh.surface_set_material(i, null)
			m.set_surface_override_material(i, null)
		m.mesh.set_meta("looks", looks)
	root_.set_meta("of", FileAccess.get_md5(src))
	for n in root_.find_children("*", "", true, false):
		n.owner = root_
	var ps := PackedScene.new()
	var e := ps.pack(root_)
	if e == OK:
		e = ResourceSaver.save(ps, dst, ResourceSaver.FLAG_COMPRESS)
	print("bare ", dst, " ", error_string(e), " ", FileAccess.get_file_as_bytes(dst).size())
	return e
