extends SceneTree
## Film one play of tests/cases/t43_ledges.gd, seen close from the side, from behind and from ahead, as a contact sheet.
##
##   tools/film/ledge_film.sh SNAP OUT.jpg --edge ledge45 --grind board [--side 1] [--way 0] [--from -0.05] [--to 0.60] [--n 8]
##        [--views side,behind,ahead] [--tile 420x340] [--fov 26] [--dist 2.2] [--look 0.25] [--surf brick]
##   tools/film/ledge_film.sh SNAP OUT.jpg --edge level:46 --grind board [--side 1|-1: which way along it]      an edge of the real place, dressed
##
## Views: side in behind ahead low, seen close; game (what the game's camera sees, the part of its picture that has the board in the middle: --full says
## how large the picture is that this is cut out of, 1600x900 if not said), whole (all of that picture, made small).
## --at end: the times are from the end of the grind; --speed 3: come at with this many m/s.
## Several at once, with one start: --jobs /path/jobs.txt, a line of the above for each (first word: the picture).
## Times are seconds from the lock. The test's own places are plain shapes, so what is inside of what can be seen; --surf gives them another colour.

const T43 := preload("res://tests/cases/t43_ledges.gd")
const T54 := preload("res://tests/cases/t54_locks.gd")
const COL := {"granite": Color(0.60, 0.60, 0.62), "concrete": Color(0.46, 0.46, 0.47), "steel": Color(0.30, 0.33, 0.38), "brick": Color(0.52, 0.30, 0.23)}
var surf := ""                   # the colour asked for, for what is granite
var stage: LevelStage


func _initialize() -> void:
	_run()


func _opts(a: PackedStringArray) -> Dictionary:
	var o := {"edge": "ledge45", "grind": "board", "side": "1", "way": "0", "from": "-0.05", "to": "0.60", "n": "8", "views": "side,behind", "tile": "420x340", "fov": "26", "dist": "2.2", "look": "0.25"}
	var i := 0
	while i < a.size():
		if a[i].begins_with("--") and i + 1 < a.size():
			o[a[i].trim_prefix("--")] = a[i + 1]
			i += 1
		elif not o.has("out"):
			o["out"] = a[i]
		i += 1
	return o


func _run() -> void:
	var o := _opts(OS.get_cmdline_user_args())
	var jobs: Array = []
	if o.has("jobs"):
		for l in FileAccess.get_file_as_string(o.jobs).split("\n", false):
			if not l.begins_with("#"):
				jobs.append(_opts(l.split(" ", false)))
	else:
		jobs = [o]
	root.size = Vector2i(160, 90)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	root.add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.62, 0.67, 0.72)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.80, 0.86, 0.95)
	we.environment.ambient_light_energy = 0.75
	root.add_child(we)
	await process_frame
	surf = o.get("surf", "")
	var kinds: Array = []
	for j: Dictionary in jobs:
		if not j.edge in kinds:
			kinds.append(j.edge)
	if kinds.any(func(k: String) -> bool: return k.begins_with("level:")):
		sun.queue_free()
		we.queue_free()
		await _in_the_level(jobs.filter(func(j: Dictionary) -> bool: return String(j.edge).begins_with("level:")))
		quit()
		return
	for kind: String in kinds:
		var tc = T43.new()
		tc.tree = self
		tc.begin()
		var w: Dictionary = await tc._build([kind])
		var world: Node3D = w.get("kit").root if w.has("kit") else null
		_show(tc.holder)
		var an: RiderAnimator = T43.make(tc.holder, w.sim, true)
		for j: Dictionary in jobs:
			if j.edge == kind:
				await _film(w, an, j)
		tc.finish()
		await process_frame
	quit()


## The real place, dressed as it is: he is put into the air a hand over an edge of it, as the test does.
func _in_the_level(jobs: Array) -> void:
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	for i in 8:
		await process_frame
	var sim := SkaterSim.new()
	var wq := WorldQuery.new(stage.get_world_3d() if stage is Node3D else root.world_3d)
	sim.setup(wq, stage.edges)
	var an: RiderAnimator = T43.make(stage, sim, true)
	for j: Dictionary in jobs:
		var P: EdgeSet.Poly = stage.edges.polys[int(String(j.edge).get_slice(":", 1))]
		var d := float(j.side)
		var x := clampf(P.length * 0.5 - d * minf(1.2, P.length * 0.3), 0.25, P.length - 0.25)
		if j.has("x"):
			x = float(j.x)
		var e: Vector3 = T43._on(P, x)
		var t: Vector3 = (T43._on(P, minf(x + 0.05, P.length)) - T43._on(P, maxf(x - 0.05, 0.0))).normalized() * d
		var r := t.cross(Vector3.UP).normalized()
		var out := P.out_at(x)
		var s := 1.0
		if out != Vector3.ZERO:
			s = 1.0 if out.dot(r) < 0.0 else -1.0
		var off := -r * s
		var pl := {"at": e + Vector3(0, 0.34, 0) + off * 0.10, "dir": rad_to_deg(atan2(t.x, -t.z)), "v": 0.0, "drop": t * 4.4 + Vector3(0, -0.5, 0) - off * 0.25, "pop": -1.0, "lock": 0.03, "stick": 0.0, "wq": wq, "poly": P, "cx": e.x, "most": 0.9}
		await _film_at(sim, an, pl, s, T43.WAYS[0] if not j.has("way") else T43.WAYS[int(j.way)], j)


## The kit's triangles, to be looked at: taken from what it made for the rays.
func _show(h: Node) -> void:
	for b: Node in h.find_children("*", "StaticBody3D", true, false):
		var of: String = b.get_meta("surf", "concrete")
		if of == "granite" and surf != "":
			of = surf
		for c: Node in b.get_children():
			var cs := c as CollisionShape3D
			if cs == null or not cs.shape is ConcavePolygonShape3D:
				continue
			var f := (cs.shape as ConcavePolygonShape3D).get_faces()
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(0, f.size(), 3):
				var n := (f[i + 2] - f[i]).cross(f[i + 1] - f[i]).normalized()       # (the kit turns them round for the rays)
				for k in 3:
					st.set_normal(n)
					st.add_vertex(f[i + k])
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			var m := StandardMaterial3D.new()
			m.albedo_color = COL.get(of, Color(0.5, 0.5, 0.5))
			m.roughness = 0.9
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = m
			h.add_child(mi)
			mi.global_transform = cs.global_transform


func _film(w: Dictionary, an: RiderAnimator, o: Dictionary) -> void:
	var s := float(o.side)
	var pl: Dictionary = w.places["%s%+d" % [o.edge, int(s)]]
	if o.has("speed"):
		pl = T54.faster(pl, float(o.speed))
	await _film_at(w.sim, an, pl, s, T43.WAYS[int(o.way)] if not o.has("out_by") else [T43.WAYS[int(o.way)][0], T43.WAYS[int(o.way)][1], o.out_by], o)


func _film_at(sim: SkaterSim, an: RiderAnimator, pl: Dictionary, s: float, way: Array, o: Dictionary) -> void:
	var tile := Vector2i(int(String(o.tile).get_slice("x", 0)), int(String(o.tile).get_slice("x", 1)))
	var views: Array = String(o.views).split(",")
	var n := int(o.n)
	# once without the body, for when he is on it
	var bare := T43.make(an.get_parent(), sim)
	var r: Dictionary = T43.play(sim, bare, pl, o.edge, s, o.grind, [false, false, "end"] if pl.has("poly") else way)
	bare.queue_free()
	var from_end: bool = o.get("at", "lock") == "end"
	if r.lock_t < 0.0 or from_end and r.end_t < 0.0:
		print("no lock: ", o)
		return
	var want: Array = []
	for i in n:
		want.append(roundi(((r.end_t if from_end else r.lock_t) + lerpf(float(o.from), float(o.to), i / maxf(n - 1.0, 1.0))) * 60.0))
	var full := Vector2i(int(String(o.get("full", "1600x900")).get_slice("x", 0)), int(String(o.get("full", "1600x900")).get_slice("x", 1)))
	var cams: Array = []
	var ports: Array = []
	for v: String in views:
		var vp := SubViewport.new()
		vp.size = full if v in ["game", "whole"] else tile
		vp.msaa_3d = Viewport.MSAA_4X
		vp.world_3d = root.world_3d
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = float(o.fov)
		cam.near = 0.05
		vp.add_child(cam)
		cams.append(cam)
		ports.append(vp)
	var sheet := Image.create(tile.x * n, (tile.y + 2) * views.size(), false, Image.FORMAT_RGB8)
	# the game's own camera, in a picture of its own that is never drawn: where it is, the ones that are drawn go
	var game: FilmerCam = null
	var dark: SubViewport = null
	T43.put(sim, an, pl, way)
	if "game" in views or "whole" in views:
		dark = SubViewport.new()
		dark.size = Vector2i(64, 36)
		dark.world_3d = root.world_3d
		dark.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(dark)
		game = FilmerCam.new()
		game.sim = sim
		dark.add_child(game)
		game.snap()
	var inp := SimInput.new()
	var lock_t := -1.0
	var end_t := -1.0
	for f: int in int(want[-1]) + 1:
		var t := f / 60.0
		T43.ask(inp, sim, pl, s, o.grind, way, t, lock_t, end_t)
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				if e.e == "lock" and lock_t < 0.0:
					lock_t = t
				elif e.e == "grind_end" and end_t < 0.0:
					end_t = t
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if game != null:
			var gx := an.global_transform
			game.update(1.0 / 60.0, an.frame_pos, sim.up, gx * an.rig.bone_global(RiderRig.HEAD).origin, gx * an.rig.bone_global(RiderRig.CHEST).origin)
		if not f in want:
			if f % 4 == 0:
				await process_frame
			continue
		var b := an.board.global_transform
		var at := b.origin + Vector3(0, float(o.look), 0)
		var fw := Vector3(sim.vel.x, 0, sim.vel.z).normalized()
		if fw == Vector3.ZERO:
			fw = Vector3(0, 0, -1)
		var rt := fw.cross(Vector3.UP)
		for k in views.size():
			if views[k] in ["game", "whole"]:
				cams[k].global_transform = game.global_transform
				cams[k].fov = game.fov
				cams[k].near = game.near
				ports[k].render_target_update_mode = SubViewport.UPDATE_ONCE
				continue
			var d: Vector3 = {"side": rt * -s + Vector3(0, 0.22, 0), "in": rt * s + Vector3(0, 0.30, 0), "behind": -fw + Vector3(0, 0.16, 0) - rt * s * 0.10, "ahead": fw + Vector3(0, 0.16, 0) - rt * s * 0.10, "low": rt * -s - Vector3(0, 0.02, 0)}[views[k]]
			cams[k].global_position = at + d.normalized() * float(o.dist)
			cams[k].look_at(at)
			ports[k].render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		for k in views.size():
			ports[k].render_target_update_mode = SubViewport.UPDATE_ONCE
		RenderingServer.force_draw(false, 1.0 / 60.0)
		await process_frame
		for k in views.size():
			var im: Image = ports[k].get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var part := Rect2i(Vector2i.ZERO, tile)
			if views[k] == "game":
				part.position = Vector2i(cams[k].unproject_position(b.origin + Vector3(0, float(o.look), 0))) - tile / 2
				part.position = part.position.clamp(Vector2i.ZERO, full - tile)
			elif views[k] == "whole":
				im.resize(tile.x, tile.x * full.y / full.x, Image.INTERPOLATE_LANCZOS)
				part.size.y = mini(tile.y, im.get_height())
			sheet.blit_rect(im, part, Vector2i(tile.x * want.find(f), (tile.y + 2) * k))
	for vp: SubViewport in ports:
		vp.queue_free()
	if dark != null:
		dark.queue_free()
	DirAccess.make_dir_recursive_absolute(String(o.out).get_base_dir())
	sheet.save_jpg(o.out, 0.90)
	print("saved ", o.out, "  lock %.2f end %.2f  got %s" % [r.lock_t, r.end_t, r.got])
