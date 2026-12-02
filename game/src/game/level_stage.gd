class_name LevelStage
extends Stage
## Morrow Weir Light & Water: the real place, read from game/level.

var level: Level
var progress := 0.1
var sun: DirectionalLight3D
var env: Environment
var dressed := false                   ## the place as it is meant to look; off in headless runs and with --art=0
var bare := false                      ## it is dressed later, by whoever asks for it (main.gd: the title does not wait for it)


## Is it going to be dressed?
static func dressable() -> bool:
	return DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--art=0") and ResourceLoader.exists("res://art/world/world.res")


func build() -> void:
	level = Level.new()
	level.auto_load = false
	dressed = dressable()
	level.visuals = not dressed
	add_child(level)
	await get_tree().process_frame
	if Buses.leaving:
		return
	level.load_level()
	progress = 0.5
	edges = level.edges
	meta = level.meta
	_spawns()
	if not dressed:
		_light()
	elif not bare:
		await dress()
	if not bare:
		progress = 0.9
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not bare:
		progress = 1.0


## The looks (what it is skated on is there before).
func dress() -> void:
	await ArtDirector.dress(self)
	if bare and not Buses.leaving:
		progress = 1.0


func _spawns() -> void:
	var list: Array = []
	for s in meta.get("spawns", []):
		list.append({"id": s.name, "pos": s.pos, "dir": s.dir, "speed": 4.6, "zone": s.zone})
	for s in list:
		if s.id == "Headworks":
			var d: Dictionary = s.duplicate()
			d.id = "start"
			list.push_front(d)
			break
	meta.spawns = list
	if not meta.has("title_cams"):
		meta.title_cams = [
			{"pos": [-30, 7.2, -30], "to": [-22, 6.6, -29], "look": [0, 4.5, -40], "look_to": [4, 4.5, -42], "secs": 12.0},
			{"pos": [12, 3.6, -34], "to": [17, 3.9, -33], "look": [34, 3.0, -46], "secs": 12.0},
			{"pos": [2, 4.2, 1.5], "to": [6, 4.2, 1.0], "look": [30, 4.0, -10], "secs": 12.0},
			{"pos": [-20, 1.8, 16], "to": [-14, 1.8, 17], "look": [20, 2.0, 20], "secs": 12.0},
		]


func zone_at(p: Vector3) -> Dictionary:
	return {"name": level.zone_at(p)} if level != null else {}


func room_at(p: Vector3) -> String:
	var d := level.place_at(p)
	return d.get("reverb", "open")


func tube_at(p: Vector3) -> Vector3:
	for v in meta.get("volumes", []):
		if v.get("reverb", "") != "pipe":
			continue
		var a := Vector3(v.box[0][0], v.box[0][1], v.box[0][2])
		var b := Vector3(v.box[1][0], v.box[1][1], v.box[1][2])
		if AABB(a, b - a).has_point(p):
			return Vector3(0, 0, 1) if absf(b.z - a.z) > absf(b.x - a.x) else Vector3(1, 0, 0)
	return Vector3.ZERO


func near_water(p: Vector3) -> float:
	var best := 999.0
	for w in meta.get("water", []):
		var q := Vector2(clampf(p.x, w.min[0], w.max[0]), clampf(p.z, w.min[1], w.max[1]))
		best = minf(best, Vector3(q.x, w.level, q.y).distance_to(p))
	return clampf(1.0 - best / 45.0, 0.0, 1.0)


static func sun_dir(az: float, el: float) -> Vector3:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))


func _light() -> void:
	var sd: Dictionary = meta.get("sun", {"azimuth": 232.0, "elevation": 23.0})
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -sun_dir(sd.azimuth, sd.elevation), Vector3.UP)
	sun.light_energy = 2.2
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.30, 0.42, 0.60)
	pm.sky_horizon_color = Color(0.80, 0.78, 0.74)
	pm.ground_horizon_color = Color(0.6, 0.56, 0.5)
	pm.ground_bottom_color = Color(0.2, 0.18, 0.16)
	sky.sky_material = pm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	we.environment = env
	add_child(we)
