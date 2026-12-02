extends SceneTree
## Headless: turn what the Python stages wrote into resources under game/art.
## godot --headless --path game -s ../tools/art/gd/build.gd -- meshes tex light sky [--only a,b]

const ArtWorld = preload("res://src/art/art_world.gd")
const ArtImages = preload("res://src/art/art_images.gd")
const ArtCells = preload("res://src/art/art_cells.gd")
const ArtPeople = preload("res://src/art/art_people.gd")
## ART_WORK: where the stages wrote (for a frozen copy of the game elsewhere, tools/snap.sh)
var work := OS.get_environment("ART_WORK") if OS.has_environment("ART_WORK") else ProjectSettings.globalize_path("res://").path_join("../work/art").simplify_path()


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var only := PackedStringArray()
	for i in a.size():
		if a[i] == "--only":
			only = a[i + 1].split(",")
	if a.has("meshes"):
		meshes()
	if a.has("casters"):
		casters()
	if a.has("props"):
		props()
	if a.has("leaves"):
		leaves()
	if a.has("far"):
		far()
	if a.has("air"):
		var m: Dictionary = read_json(work + "/out/height.json")
		var im := Image.create_from_data(int(m.w), int(m.h), false, Image.FORMAT_RH, FileAccess.get_file_as_bytes(work + "/out/height.bin"))
		var tx := ImageTexture.create_from_image(im)
		tx.set_meta("box", Vector4(m.x, m.z, m.sx, m.sz))
		ensure("res://art/light")
		print("height ", ResourceSaver.save(tx, "res://art/light/height.res", ResourceSaver.FLAG_COMPRESS))
	if a.has("traffic"):
		var q: Dictionary = read_json(work + "/out/traffic.json")
		var ti := Image.load_from_file(work + "/out/traffic.png")
		ti.convert(Image.FORMAT_R8)
		var tt := ImageTexture.create_from_image(ti)
		tt.set_meta("box", Vector4(q.x, q.z, q.sx, q.sz))
		ensure("res://art/light")
		print("traffic ", ResourceSaver.save(tt, "res://art/light/traffic.res", ResourceSaver.FLAG_COMPRESS))
	if a.has("wet"):
		wet()
	if a.has("people"):
		people()
	if a.has("shafts"):
		shafts()
	if a.has("tex"):
		textures(only)
	if a.has("light"):
		light()
	if a.has("sky"):
		sky()
	quit()


func read_json(p: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(p))


func ensure(d: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))


func meshes() -> void:
	ensure("res://art/world")
	var t := Time.get_ticks_msec()
	var man: Dictionary = read_json(work + "/out/world.json")
	var blob := FileAccess.get_file_as_bytes(work + "/out/world.bin")
	var by := {}
	for s in man.surfaces:
		if not by.has(s.mesh):
			by[s.mesh] = []
		by[s.mesh].append(s)
	var res := ArtWorld.new()
	res.source_hash = man.hash
	for nm in by:
		var am := ArrayMesh.new()
		for s in by[nm]:
			var o := int(s.off)
			var n := int(s.n)
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = blob.slice(o, o + n * 12).to_vector3_array()
			o += n * 12
			arr[Mesh.ARRAY_NORMAL] = blob.slice(o, o + n * 12).to_vector3_array()
			o += n * 12
			arr[Mesh.ARRAY_TANGENT] = blob.slice(o, o + n * 16).to_float32_array()
			o += n * 16
			arr[Mesh.ARRAY_COLOR] = blob.slice(o, o + n * 16).to_color_array()
			o += n * 16
			arr[Mesh.ARRAY_TEX_UV] = blob.slice(o, o + n * 8).to_vector2_array()
			o += n * 8
			arr[Mesh.ARRAY_TEX_UV2] = blob.slice(o, o + n * 8).to_vector2_array()
			o += n * 8
			arr[Mesh.ARRAY_INDEX] = blob.slice(o, o + int(s.t) * 12).to_int32_array()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_name(am.get_surface_count() - 1, s.slot + ("~thin" if s.thin else ""))
		res.meshes.append(am)
		res.names.append(nm)
		res.zones.append(by[nm][0].zone)
	print("meshes ", res.meshes.size(), " save ", ResourceSaver.save(res, "res://art/world/world.res", ResourceSaver.FLAG_COMPRESS), " ", Time.get_ticks_msec() - t, " ms")


## A mesh of places and triangles with levels of detail: the engine takes the one that is off by less than a dot where it stands, also when it draws shadows.
func with_lods(arr: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	im.generate_lods(60.0, -1.0, [])
	return im.get_mesh()


func _lod_size(m: ArrayMesh, k: int) -> int:
	var d: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), 0)
	var n := int(d.index_count)
	var wide := 2 if int(d.vertex_count) <= 65535 else 4
	var l: Array = d.get("lods", [])
	for i in mini(k, l.size()):
		n = (l[i].index_data as PackedByteArray).size() / wide
	return n / 3


func casters() -> void:
	var man: Array = read_json(work + "/out/casters.json")
	var blob := FileAccess.get_file_as_bytes(work + "/out/casters.bin")
	var res := ArtWorld.new()
	var fewer := [0, 0, 0, 0]
	for s in man:
		var o := int(s.off)
		var n := int(s.n)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = blob.slice(o, o + n * 12).to_vector3_array()
		o += n * 12
		arr[Mesh.ARRAY_INDEX] = blob.slice(o, o + int(s.t) * 12).to_int32_array()
		var am := with_lods(arr)
		for k in 4:
			fewer[k] += _lod_size(am, k)
		res.meshes.append(am)
		res.names.append(s.kind)
		res.zones.append("")
	print("casters' triangles, levels 0 to 3: ", fewer)
	print("casters ", res.meshes.size(), " save ", ResourceSaver.save(res, "res://art/world/casters.res", ResourceSaver.FLAG_COMPRESS))


func props() -> void:
	ensure("res://art/props")
	var man: Dictionary = read_json(work + "/out/props.json")
	var blob := FileAccess.get_file_as_bytes(work + "/out/props.bin")
	var res := ArtWorld.new()
	for m in man.meshes:
		var am := ArrayMesh.new()
		for s in m.surfaces:
			var o := int(s.off)
			var n := int(s.n)
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = blob.slice(o, o + n * 12).to_vector3_array()
			o += n * 12
			arr[Mesh.ARRAY_NORMAL] = blob.slice(o, o + n * 12).to_vector3_array()
			o += n * 12
			if s.tan:
				arr[Mesh.ARRAY_TANGENT] = blob.slice(o, o + n * 16).to_float32_array()
				o += n * 16
			arr[Mesh.ARRAY_COLOR] = blob.slice(o, o + n * 16).to_color_array()
			o += n * 16
			arr[Mesh.ARRAY_TEX_UV] = blob.slice(o, o + n * 8).to_vector2_array()
			o += n * 8
			if s.uv2:
				arr[Mesh.ARRAY_TEX_UV2] = blob.slice(o, o + n * 8).to_vector2_array()
				o += n * 8
			arr[Mesh.ARRAY_INDEX] = blob.slice(o, o + int(s.t) * 12).to_int32_array()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_name(am.get_surface_count() - 1, s.slot)
		res.meshes.append(am)
		res.names.append(m.name)
		res.zones.append("props")
	res.set_meta("groups", read_json(work + "/out/place.json"))
	print("props ", res.meshes.size(), " save ", ResourceSaver.save(res, "res://art/props/props.res", ResourceSaver.FLAG_COMPRESS))


func shafts() -> void:
	ensure("res://art/light")
	var man: Array = read_json(work + "/out/shafts.json")
	for i in man.size():
		var m: Dictionary = man[i]
		var im := Image.create_from_data(int(m.w), int(m.h), false, Image.FORMAT_RGH, FileAccess.get_file_as_bytes(work + "/out/shaft_%d.bin" % i))
		im.generate_mipmaps()
		var tx := ImageTexture.create_from_image(im)
		tx.set_meta("info", m)
		print("shaft ", m.name, " ", ResourceSaver.save(tx, "res://art/light/shaft_%d.res" % i, ResourceSaver.FLAG_COMPRESS))


func leaves() -> void:
	ensure("res://art/props")
	var man: Dictionary = read_json(work + "/out/leaves.json")
	var f := FileAccess.get_file_as_bytes(work + "/out/leaves.bin").to_float32_array()
	var r := ArtCells.new()
	for c in man.cells:
		var b := f.slice(int(c.start) * 16, (int(c.start) + int(c.count)) * 16)
		var m := Vector3.ZERO
		var n := int(c.count)
		for i in n:
			m += Vector3(b[i * 16 + 3], b[i * 16 + 7], b[i * 16 + 11])
		m /= n
		for i in n:
			b[i * 16 + 3] -= m.x
			b[i * 16 + 7] -= m.y
			b[i * 16 + 11] -= m.z
		r.buffers.append(b)
		r.centers.append(m)
	print("leaves ", man.n, " save ", ResourceSaver.save(r, "res://art/props/leaves.res", ResourceSaver.FLAG_COMPRESS))


func far() -> void:
	ensure("res://art/props")
	var man: Dictionary = read_json(work + "/out/far.json")
	var f := FileAccess.get_file_as_bytes(work + "/out/far.bin").to_float32_array()
	var r := ArtCells.new()
	var begin := PackedFloat32Array()
	for c in man.cells:
		var b := f.slice(int(c.start) * 16, (int(c.start) + int(c.count)) * 16)
		var m := Vector3.ZERO
		var n := int(c.count)
		for i in n:
			m += Vector3(b[i * 16 + 3], b[i * 16 + 7], b[i * 16 + 11])
		m /= n
		for i in n:
			b[i * 16 + 3] -= m.x
			b[i * 16 + 7] -= m.y
			b[i * 16 + 11] -= m.z
		r.buffers.append(b)
		r.centers.append(m)
		begin.append(float(c.begin))
	r.set_meta("begin", begin)
	print("far ", man.n, " save ", ResourceSaver.save(r, "res://art/props/far.res", ResourceSaver.FLAG_COMPRESS))


func textures(only: PackedStringArray) -> void:
	ensure("res://art/tex")
	var d := DirAccess.open(work + "/tex")
	var info: Dictionary = read_json(work + "/tex/tex.json")
	for f in d.get_files():
		if not f.ends_with(".png"):
			continue
		var b := f.get_basename()
		var stem := b.trim_suffix("_a").trim_suffix("_n")
		if only.size() > 0 and not only.has(stem):
			continue
		var out := "res://art/tex/" + b + ".res"
		var gp := ProjectSettings.globalize_path(out)
		if only.is_empty() and FileAccess.file_exists(gp) and FileAccess.get_modified_time(gp) >= FileAccess.get_modified_time(work + "/tex/" + f):
			continue
		var t := Time.get_ticks_msec()
		var im := Image.load_from_file(work + "/tex/" + f)
		if FileAccess.file_exists(work + "/tex/" + b + ".mips.bin"):
			im = Image.create_from_data(im.get_width(), im.get_height(), true, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(work + "/tex/" + b + ".mips.bin"))
		elif b.ends_with("_n"):
			im.generate_mipmaps(false)
		else:
			if im.get_format() == Image.FORMAT_RGBA8 or im.get_format() == Image.FORMAT_RGB8:
				im.generate_mipmaps(false)
		var err := im.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
		var tx := ImageTexture.create_from_image(im)
		if info.has(stem) and info[stem].has("tile"):
			tx.set_meta("tile", float(info[stem].tile))
		print(b, " ", im.get_size(), " fmt ", im.get_format(), " err ", err, " save ", ResourceSaver.save(tx, out), " ", Time.get_ticks_msec() - t, " ms")


func people() -> void:
	ensure("res://art/props")
	var man: Dictionary = read_json(work + "/out/people.json")
	var blob := FileAccess.get_file_as_bytes(work + "/out/people.bin")
	var res := ArtPeople.new()
	res.fps = man.fps
	res.bones = Image.create_from_data(int(man.width), int(man.rows), false, Image.FORMAT_RGBAH, FileAccess.get_file_as_bytes(work + "/out/people_bones.bin"))
	for e: Dictionary in man.people:
		var o := int(e.off)
		var n := int(e.n)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = blob.slice(o, o + n * 12).to_vector3_array()
		o += n * 12
		arr[Mesh.ARRAY_NORMAL] = blob.slice(o, o + n * 12).to_vector3_array()
		o += n * 12
		arr[Mesh.ARRAY_TEX_UV] = blob.slice(o, o + n * 8).to_vector2_array()
		o += n * 8
		arr[Mesh.ARRAY_TANGENT] = blob.slice(o, o + n * 16).to_float32_array()
		o += n * 16
		arr[Mesh.ARRAY_CUSTOM0] = blob.slice(o, o + n * 4)
		o += n * 4
		arr[Mesh.ARRAY_CUSTOM1] = blob.slice(o, o + n * 4)
		o += n * 4
		var col := PackedColorArray()
		col.resize(n)
		for i in n:
			col[i] = Color(blob[o + i * 4] / 255.0, 0, 0)
		o += n * 4
		arr[Mesh.ARRAY_COLOR] = col
		var am := ArrayMesh.new()
		for part in 2:
			var t := int(e.parts[part])
			if t == 0:
				continue
			arr[Mesh.ARRAY_INDEX] = blob.slice(o, o + t * 12).to_int32_array()
			o += t * 12
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
			am.surface_set_name(am.get_surface_count() - 1, "cards" if part == 1 else "body")
		res.meshes.append(am)
		res.info.append(e)
		for k in 2:
			var im := Image.load_from_file(work + "/out/people_%s_%s.png" % [e.id, "an"[k]])
			im.generate_mipmaps()
			im.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
			(res.colours if k == 0 else res.bumps).append(im)
	print("people ", res.meshes.size(), " save ", ResourceSaver.save(res, "res://art/props/people.res", ResourceSaver.FLAG_COMPRESS))


func half_image(path: String, w: int, h: int) -> Image:
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBH, FileAccess.get_file_as_bytes(path))


func light() -> void:
	ensure("res://art/light")
	var man: Dictionary = read_json(work + "/light/light.json")
	var r := int(man.res)
	var list: Array[Image] = []
	for p in int(man.pages):
		var im := half_image(work + "/light/lm_%d.bin" % p, r, r)
		im.convert(Image.FORMAT_RGBE9995)
		list.append(im)
	var ta := ArtImages.new()
	ta.layers = list
	print("lightmap ", list.size(), " save ", ResourceSaver.save(ta, "res://art/light/lightmap.res", ResourceSaver.FLAG_COMPRESS))
	if FileAccess.file_exists(work + "/light/vol.json"):
		var v: Dictionary = read_json(work + "/light/vol.json")
		var raw := FileAccess.get_file_as_bytes(work + "/light/vol.bin")
		var n := int(v.w) * int(v.h) * 8
		for c in 4:
			var vi := ArtImages.new()
			for z in int(v.d):
				var o := (c * int(v.d) + z) * n
				vi.layers.append(Image.create_from_data(int(v.w), int(v.h), false, Image.FORMAT_RGBAH, raw.slice(o, o + n)))
			vi.set_meta("grids", v.grids)
			print("volume ", c, " ", ResourceSaver.save(vi, "res://art/light/vol_%s.res" % "rgbl"[c], ResourceSaver.FLAG_COMPRESS))
	if FileAccess.file_exists(work + "/light/mask_0.png"):
		var ml: Array[Image] = []
		for p in int(man.pages):
			var im := Image.load_from_file(work + "/light/mask_%d.png" % p)
			im.generate_mipmaps()
			im.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
			ml.append(im)
		var tb := ArtImages.new()
		tb.layers = ml
		print("masks ", ml.size(), " save ", ResourceSaver.save(tb, "res://art/light/masks.res", ResourceSaver.FLAG_COMPRESS))


## What the wet patches mirror, one square each.
func wet() -> void:
	ensure("res://art/light")
	var man: Dictionary = read_json(work + "/out/wet.json")
	var n := int(man.size)
	var raw := FileAccess.get_file_as_bytes(work + "/out/wet.bin")
	var ta := ArtImages.new()
	for k in int(man.n):
		var im := Image.create_from_data(n, n, false, Image.FORMAT_RGBF, raw.slice(k * n * n * 12, (k + 1) * n * n * 12))
		im.generate_mipmaps()
		im.convert(Image.FORMAT_RGBE9995)
		ta.layers.append(im)
	print("wet ", ta.layers.size(), " save ", ResourceSaver.save(ta, "res://art/light/wet.res", ResourceSaver.FLAG_COMPRESS))


func sky() -> void:
	ensure("res://art/sky")
	var man: Dictionary = read_json(work + "/sky/sky_out.json")
	var im := half_image(work + "/sky/sky.bin", int(man.w), int(man.h))
	im.generate_mipmaps()
	im.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
	var tx := ImageTexture.create_from_image(im)
	print("sky fmt ", im.get_format(), " ", ResourceSaver.save(tx, "res://art/sky/sky.res"))
	var st := half_image(work + "/sky/strip.bin", int(man.sw), int(man.sh))
	st.generate_mipmaps()
	st.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC, Image.ASTC_FORMAT_4x4)
	print("strip ", ResourceSaver.save(ImageTexture.create_from_image(st), "res://art/sky/strip.res"))
