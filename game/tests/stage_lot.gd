extends Stage
## A plain lot with a bit of everything, for tests that need a place before the real one is built.

func build() -> void:
	var k := TestKit.new(self)
	k.plane("concrete", -70, -120, 70, 60)
	k.group = 1
	k.box("granite", Vector3(1.0, 0, -18), Vector3(1.6, 0.42, -8), true)
	k.group = 2
	k.rail("steel", PackedVector3Array([Vector3(-3, 0.38, -22), Vector3(-3, 0.38, -32)]))
	k.group = 3
	k.box("concrete", Vector3(0.0, 0, -50), Vector3(3.0, 0.22, -40), true)
	k.group = 4
	k.quarter("concrete", Vector3(0, 0, -80), Vector3(0, 0, -1), 40, 2.4, 86.0, 4.0)
	k.group = 5
	k.bank("brick", Vector3(-9, 0, -36), Vector3(0, 0, -1), 6, 1.0, 24.0, 4.0)
	k.group = 6
	k.box("granite", Vector3(-12.0, 0, -18), Vector3(-11.4, 0.36, -6), true)
	k.group = 7
	k.quarter("concrete", Vector3(0, 0, 40), Vector3(0, 0, 1), 40, 2.0, 80.0, 4.0)
	k.group = 0
	k.box("brick", Vector3(-32, 0, -70), Vector3(-31, 4, 40), false)
	k.box("brick", Vector3(31, 0, -70), Vector3(32, 4, 40), false)
	k.commit()
	for e in k.edges:
		edges.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width, false, "", e.group)
	edges.build()
	meta = {
		"spawns": [{"id": "start", "pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}],
		"groups": {"1": {"name": "Long ledge"}, "2": {"name": "Bar"}, "3": {"name": "Pad"}, "4": {"name": "North wall"}, "5": {"name": "Bank"}, "6": {"name": "Low ledge"}, "7": {"name": "South wall"}},
		"gaps": [], "zones": [],
		"title_cams": [{"pos": [9, 2.2, 4], "look": [0, 0.6, -14], "to": [5, 2.0, -2], "secs": 14.0}],
	}
	_visuals(k)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _visuals(k: TestKit) -> void:
	var cols := {"concrete": Color(0.46, 0.45, 0.43), "granite": Color(0.36, 0.36, 0.37), "steel": Color(0.25, 0.25, 0.27), "brick": Color(0.38, 0.22, 0.17)}
	for s in k.tris:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in k.tris[s]:
			st.set_uv(Vector2(v.x, v.z) * 0.5)
			st.add_vertex(v)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = cols.get(s, Color.GRAY)
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		add_child(mi)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 52, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = env
	add_child(we)
