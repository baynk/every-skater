extends SceneTree
## What each part of the picture costs the card, in the real game at places of saved tapes (as gputime.gd measures): each part is switched off in turn, with the whole before and after it, round and round,
## so that what else goes on on the machine falls on all of them alike. The difference of the quarter-fastest pictures is what the part costs.
## godot --embedded -d --ignore-error-breaks --fixed-fps 60 --resolution 3024x1964 --path game -s ABS/tools/art/gd/gpuparts.gd -- --nosave=1 --warm=0 --places=ABS.json --tapes_at=DIR --times=OUT.json [--parts=a,b] [--rounds=3] [--draws=10]

var places: Array = []
var dir := ""
var out := ""
var draws := 10
var rounds := 3
var parts := PackedStringArray()
var counts := false                    ## only count: draws and triangles seen and cast (a few small pictures; nothing is timed)
var rows: Array = []
var i := -1
var waited := 0
var tape := ""
var art: Node3D
var _kept: Array = []
var _was := {}

const ALL := ["people", "trolley", "pigeons", "leaves", "wind", "props", "far", "river", "wet", "paint", "wear", "dress", "shafts", "motes", "noshadow", "two_splits", "far100", "far80", "noblend", "hard", "vlow", "aniso8", "aniso4", "glow", "fog", "grade", "sharp", "hero", "probes", "reflect",
	"hud", "casters", "spatial", "bilinear", "flat"]
const SETTLE := ["spatial", "bilinear", "two_splits", "far100", "far80"]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--places="):
			places = JSON.parse_string(FileAccess.get_file_as_string(a.substr(9)))
		elif a.begins_with("--tapes_at="):
			dir = a.substr(11)
		elif a.begins_with("--times="):
			out = a.substr(8)
		elif a.begins_with("--draws="):
			draws = int(a.substr(8))
		elif a.begins_with("--rounds="):
			rounds = int(a.substr(9))
		elif a == "--count":
			counts = true
		elif a.begins_with("--parts="):
			parts = a.substr(8).split(",")
	if parts.is_empty():
		parts = PackedStringArray(ALL)
	places.sort_custom(func(a, b): return a.get("tape", "") < b.get("tape", "") or a.get("tape", "") == b.get("tape", "") and a.get("t", 0.0) < b.get("t", 0.0))
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _process(_dt: float) -> bool:
	var m := current_scene
	waited += 1
	if waited > 60 * 400:
		print("gave up waiting")
		return _done()
	if m == null or m.get("session") == null or m.session == null or m.mode == "load":
		return false
	if i < 0:
		i = 0
		var l := root.find_children("Art", "Node3D", true, false)
		art = l[0] if not l.is_empty() else null
	if i >= places.size():
		return _done()
	var q: Dictionary = places[i]
	if q.has("at"):
		return _ride(q, m)
	if tape != q.tape:
		if m.mode != "title" and tape == "":
			return false
		tape = q.tape
		waited = 0
		m.play_tape(dir.path_join(tape + ".json"))
		return false
	if m.mode != "run":
		return false
	var left: int = int(round(q.t * 60.0)) - int(m.session.play_i / 6)
	RenderingServer.render_loop_enabled = left < 24
	if left > 0:
		return false
	_measure(q, m)
	i += 1
	waited = 0
	return false


const RIDE := 240                      ## pictures of a ride that are timed
var _n := -1
var _last := 0
var _times := PackedFloat32Array()
var rides := {}


## A place with "at" [x, y, z, degrees, speed]: he rolls from there, every picture of four seconds is timed as it comes (what the processor has to do is in it), then everything stands still and the parts are measured.
func _ride(q: Dictionary, m: Node) -> bool:
	if m.mode == "boot" or m.mode == "load":
		return false
	if _n < 0:
		if m.mode != "practice":
			m.go("practice")
			return false
		m.test_place(q.at[0], q.at[1], q.at[2], q.at[3], q.at[4])
		_n = 0
		_times.clear()
		return false
	var now := Time.get_ticks_usec()
	if _n > 40:
		_times.append((now - _last) / 1000.0)
	_last = now
	_n += 1
	if _n < 40 + RIDE:
		return false
	_times.sort()
	var at := func(f: float) -> float: return snappedf(_times[mini(int(_times.size() * f), _times.size() - 1)], 0.01)
	var ride := {"median": at.call(0.5), "p95": at.call(0.95), "p99": at.call(0.99), "most": at.call(1.0)}
	if not counts:
		print("ride ", q.name, " all ", ride)
	_measure(q, m)
	rows[-1]["ride"] = ride
	_n = -1
	i += 1
	waited = 0
	return false


func _draw(n: int, skip: int) -> PackedFloat32Array:
	var ms := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	for k in n + skip:
		RenderingServer.force_draw(false, 1.0 / 60.0)
		var now := Time.get_ticks_usec()
		if k >= skip:
			ms.append((now - last) / 1000.0)
		last = now
	return ms


func _info() -> PackedInt32Array:
	_draw(1, 4)
	var rid := root.get_viewport_rid()
	var f := func(t: int, w: int) -> int: return RenderingServer.viewport_get_render_info(rid, t, w)
	return PackedInt32Array([f.call(0, 1), f.call(1, 1), f.call(0, 2) + f.call(1, 2)])


func _count(q: Dictionary, m: Node) -> void:
	_draw(1, 12)
	var b := _info()
	var row := {"name": q.name, "all": [b[0], b[1], b[2]]}
	for p in parts:
		_turn(p, true, m)
		var c := _info()
		_turn(p, false, m)
		row[p] = [b[0] - c[0], b[1] - c[1], b[2] - c[2]]
	rows.append(row)
	print(q.name, " all ", b)


func _measure(q: Dictionary, m: Node) -> void:
	if counts:
		_count(q, m)
		return
	var t := {"all": PackedFloat32Array()}
	_draw(1, 24)
	for r in rounds:
		for p in parts:
			if not t.has(p):
				t[p] = PackedFloat32Array()
			t.all.append_array(_draw(4, 5))
			_turn(p, true, m)
			t[p].append_array(_draw(draws, 24 if SETTLE.has(p) else 6))
			_turn(p, false, m)
			if SETTLE.has(p):
				_draw(1, 24)
	var f := func(a: PackedFloat32Array) -> float:
		a.sort()
		return a[int(a.size() * 0.25)]
	var base: float = f.call(t.all)
	var row := {"name": q.name, "all": snappedf(base, 0.01)}
	var s := "%s all %.2f" % [q.name, base]
	for p in parts:
		row[p] = snappedf(base - f.call(t[p]), 0.01)
		s += "  %s %.2f" % [p, row[p]]
	rows.append(row)
	print(s)


func _hide(nodes: Array) -> void:
	for n in nodes:
		if n != null and n.visible:
			n.visible = false
			_kept.append(n)


func _named(root_: Node, words: Array) -> Array:
	return root_.find_children("*", "", true, false).filter(func(n): return (n is Node3D or n is CanvasItem) and words.any(func(w): return String(n.name).begins_with(w)))


## What of the placed models has such a name.
func _kind(word: String) -> Array:
	var name_of := {}
	var w: Resource = load("res://art/props/props.res")
	for k in w.meshes.size():
		name_of[w.meshes[k]] = String(w.names[k])
	var top := art.get_node_or_null(^"Props")
	return top.get_children().filter(func(n: Node) -> bool: return String(name_of.get((n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D else (n as MeshInstance3D).mesh, "")).contains(word)) if top != null else []


func _turn(p: String, off: bool, m: Node) -> void:
	if not off:
		for n in _kept:
			if is_instance_valid(n):
				n.visible = true
		_kept.clear()
	var env: Environment = art.env
	match p:
		"people", "trolley", "pigeons", "leaves", "props", "far", "casters":
			if off:
				_hide([art.get_node_or_null({"people": "People", "trolley": "Trolley", "pigeons": "Pigeons", "leaves": "Leaves", "props": "Props", "far": "Far", "casters": "Casters"}[p])])
		"wind":
			if off:
				_hide(_named(art, ["Wind leaves", "Birds", "Gulls"]))
		"river", "wet", "paint", "wear", "dress", "ivy":
			if off:
				_hide(_named(art, {"river": ["x_skin_river", "x_river", "x_flow"], "wet": ["x_skin_wet", "x_wet"], "paint": ["x_skin_paint", "x_paint"], "wear": ["x_skin_wear", "x_wear"], "dress": ["x_dress", "x_skin_dress", "x_extra"], "ivy": ["x_skin_ivy"]}[p]))
		"shafts":
			if off:
				_hide(_named(art, ["Shaft"]))
		"motes":
			if off:
				_hide(_named(art, ["Motes"]))
		"noshadow": art.sun.shadow_enabled = not off
		"two_splits": art.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if off else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		"far100": art.sun.directional_shadow_max_distance = 100.0 if off else 130.0
		"far80": art.sun.directional_shadow_max_distance = 80.0 if off else 130.0
		"noblend": art.sun.directional_shadow_blend_splits = not off
		"hard": RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD if off else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		"vlow": RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if off else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		"medium": RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if off else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		"high": RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if off else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		"spruces", "trees", "shrubs", "lamps", "shades":
			if off:
				_hide(_kind({"spruces": "spruce_", "trees": "tree_", "shrubs": "shrub_", "lamps": "lamp", "shades": "card_"}[p]))
		"rectifier":
			if off:
				_hide([art.get_node_or_null(^"Rectifier")])
		"aniso8": root.anisotropic_filtering_level = Viewport.ANISOTROPY_8X if off else Viewport.ANISOTROPY_16X
		"aniso4": root.anisotropic_filtering_level = Viewport.ANISOTROPY_4X if off else Viewport.ANISOTROPY_16X
		"glow": env.glow_enabled = not off
		"fog": env.fog_enabled = not off
		"grade": env.adjustment_enabled = not off
		"sharp":
			var l := root.get_node_or_null(^"Sharp")
			if l != null:
				l.visible = not off
		"hero":
			if off and m.session.anim != null:
				_hide([m.session.anim.skel, m.session.anim.board])
		"probes":
			if off:
				_hide(art.find_children("*", "ReflectionProbe", true, false))
		"reflect": env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if off else Environment.REFLECTION_SOURCE_SKY
		"hud":
			for c in root.find_children("*", "CanvasLayer", true, false):
				if String(c.name) != "Sharp":
					if off and c.visible:
						c.visible = false
						_was[c] = true
					elif not off and _was.has(c):
						c.visible = true
						_was.erase(c)
		"spatial":
			if off:
				_was.mode = root.scaling_3d_mode
				root.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL
				root.use_taa = true
			else:
				root.use_taa = false
				root.scaling_3d_mode = _was.mode
		"bilinear":
			if off:
				_was.mode = root.scaling_3d_mode
				root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			else:
				root.scaling_3d_mode = _was.mode
		"flat":
			var pl := StandardMaterial3D.new()
			for n in art.mesh_nodes:
				n.material_override = pl if off else null


func _done() -> bool:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, " "))
	f.close()
	quit()
	return true
