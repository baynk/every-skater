class_name Lit
extends RefCounted
## Materials for things that move. In the dressed place they take the baked light round them; anywhere else they are
## ordinary materials under an ordinary sky.

static var made: Array[ShaderMaterial] = []


static func make(tex: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/anim/figure.gdshader")
	for k in [["tex_a", ".png"], ["tex_n", "_n.png"], ["tex_orm", "_orm.png"]]:
		var path: String = tex + k[1]
		if tex != "" and ResourceLoader.exists(path):
			m.set_shader_parameter(k[0], load(path))
			if k[0] == "tex_orm":
				m.set_shader_parameter("use_orm", true)
				m.set_shader_parameter("metal", 1.0)
	for k in p:
		m.set_shader_parameter(k, p[k])
	place(m)
	made.append(m)
	return m


## The same thing as an engine material, under the baked light.
static func from_standard(b: BaseMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/anim/figure.gdshader")
	if b.albedo_texture != null:
		m.set_shader_parameter("tex_a", b.albedo_texture)
	m.set_shader_parameter("tint", b.albedo_color)
	if b.normal_enabled and b.normal_texture != null:
		m.set_shader_parameter("tex_n", b.normal_texture)
		m.set_shader_parameter("n_amount", b.normal_scale)
	m.set_shader_parameter("rough", b.roughness)
	m.set_shader_parameter("metal", b.metallic)
	m.set_shader_parameter("spec", b.metallic_specular)
	place(m)
	made.append(m)
	return m


static func place(m: ShaderMaterial) -> void:
	if ArtDirector.current != null and is_instance_valid(ArtDirector.current):
		ArtDirector.bind_ambient(m)
		m.set_shader_parameter("baked", true)


## The place was dressed after something was made.
static func place_all() -> void:
	for m in made:
		place(m)


static func convert(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.material_override is BaseMaterial3D:
			mi.material_override = from_standard(mi.material_override)
		elif mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var b := mi.get_active_material(s)
				if b is BaseMaterial3D:
					mi.set_surface_override_material(s, from_standard(b))
