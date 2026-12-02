extends Node3D
## Empty lot: one ledge, one rail, flat ground. Where the first ollie, grind and landing are made right.

var sim: SkaterSim
var anim: RiderAnimator
var cam: FilmerCam
var inp := SimInput.new()
var log_lines: Array = []


func _ready() -> void:
	var kit := TestKit.new(self)
	kit.plane("concrete", -60, -60, 60, 60)
	kit.box("granite", Vector3(1.0, 0, -16), Vector3(1.6, 0.42, -6), true)
	kit.rail("steel", PackedVector3Array([Vector3(-3, 0.38, -6), Vector3(-3, 0.38, -13)]))
	kit.quarter("concrete", Vector3(0, 0, -34), Vector3(0, 0, -1), 24, 2.4, 86.0, 3.0)
	kit.bank("concrete", Vector3(-9, 0, -20), Vector3(0, 0, -1), 5, 0.9, 22.0, 4.0)
	kit.commit()
	_visuals(kit)
	await get_tree().physics_frame
	var es := EdgeSet.new()
	for e in kit.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	sim = SkaterSim.new()
	sim.setup(WorldQuery.new(get_world_3d()), es)
	sim.reset(Vector3(0.65, 0, 8), Vector3(0, 0, -1), 5.5)
	anim = RiderAnimator.new()
	add_child(anim)
	anim.setup(sim, Hero.build())
	anim.teleport()
	cam = FilmerCam.new()
	cam.sim = sim
	add_child(cam)
	cam.make_current()


func _visuals(kit: TestKit) -> void:
	var cols := {"concrete": Color(0.46, 0.45, 0.43), "granite": Color(0.36, 0.36, 0.37), "steel": Color(0.25, 0.25, 0.27)}
	for s in kit.tris:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in kit.tris[s]:
			st.set_uv(Vector2(v.x, v.z) * 0.5)
			st.add_vertex(v)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = cols.get(s, Color.GRAY)
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if s == "concrete":
			var tex := NoiseTexture2D.new()
			tex.seamless = true
			var n := FastNoiseLite.new()
			n.frequency = 0.02
			tex.noise = n
			var ramp := Gradient.new()
			ramp.set_color(0, Color(0.38, 0.37, 0.35))
			ramp.set_color(1, Color(0.52, 0.51, 0.49))
			tex.color_ramp = ramp
			m.albedo_color = Color.WHITE
			m.albedo_texture = tex
		mi.material_override = m
		add_child(mi)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 52, 0)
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
	env.ssao_enabled = true
	we.environment = env
	add_child(we)


func _physics_process(dt: float) -> void:
	if sim == null or cam == null:
		return
	Controls.read(inp)
	sim.tick(inp, dt)
	anim.record_tick()
	for e in sim.events:
		anim.on_event(e)
		log_lines.append(e.duplicate())
	sim.events.clear()


func _process(dt: float) -> void:
	if sim == null or cam == null:
		return
	anim.update(dt, Engine.get_physics_interpolation_fraction())
	cam.update(dt, anim.frame_pos, sim.up)


func drive_state() -> Dictionary:
	return {"bp": [anim.bp.x, anim.bp.y, anim.bp.z], "b_off": [anim.b_off.x, anim.b_off.y, anim.b_off.z], "comp": anim.comp, "comp_v": anim.comp_v, "manual": sim.manual, "pop_wait": sim.pop_wait, "land_t": sim.land_t, "air_t": sim.air_t, "up": [sim.up.x, sim.up.y, sim.up.z], "state": sim.state, "pos": [sim.pos.x, sim.pos.y, sim.pos.z], "vel": [sim.vel.x, sim.vel.y, sim.vel.z], "speed": sim.vel.length(), "events": log_lines}


func set_cam(x: float, y: float, z: float, lx: float, ly: float, lz: float) -> void:
	cam.set_process(false)
	var c := Camera3D.new()
	add_child(c)
	c.global_position = Vector3(x, y, z)
	c.look_at(Vector3(lx, ly, lz))
	c.make_current()


func side_cam(d: float, hgt: float) -> void:
	var c := SideCam.new()
	c.anim = anim
	c.d = d
	c.hgt = hgt
	add_child(c)
	c.make_current()


## Camera on a circle round the skater, fixed in direction: 0 behind (+Z), 90 right, 180 in front, 270 left.
func orbit(deg: float, d: float, hgt: float, look_h: float, fv: float) -> void:
	var c := SideCam.new()
	c.anim = anim
	c.ang = deg
	c.d = d
	c.hgt = hgt
	c.look_h = look_h
	c.fv = fv
	add_child(c)
	c.make_current()


func place(x: float, z: float, speed: float) -> void:
	sim.reset(Vector3(x, 0, z), Vector3(0, 0, -1), speed)
	anim.teleport()
	cam.snap()


func place_dir(x: float, z: float, deg: float, speed: float) -> void:
	sim.reset(Vector3(x, 0, z), Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), speed)
	anim.teleport()
	cam.snap()


func game_cam() -> void:
	cam.make_current()


class SideCam:
	extends Camera3D
	var anim: RiderAnimator
	var d := 3.5
	var hgt := 0.9
	var ang := 90.0
	var look_h := 0.75
	var fv := 45.0
	func _process(_dt: float) -> void:
		fov = fv
		var a := deg_to_rad(ang)
		global_position = anim.frame_pos + Vector3(sin(a) * d, hgt, cos(a) * d)
		look_at(anim.frame_pos + Vector3(0, look_h, 0))
