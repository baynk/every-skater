extends SceneTree
## How many triangles a picture has, seen and cast, from many places and in four directions; and what each kind of thing has of them where it is worst. Nothing is timed. (What he himself has comes on top: he is not there.)
## godot --embedded -d --ignore-error-breaks --path game --resolution 1280x720 -s ABS/tools/art/gd/budget.gd -- --points=ABS.json --out=ABS.json [--worst=6]

var points: Array = []
var out := ""
var worst := 6
var cam: Camera3D
var art: Node3D
var stage: Node3D
var ready_ := false
var i := -1
var wait := 0
var rows: Array = []
var views: Array = []                  ## [name, from, to]
var kinds := {}                        ## kind -> its nodes
var deep: Array = []                   ## what is still to be counted: [row, kind]
var base := {}
var kept: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--points="):
			points = JSON.parse_string(FileAccess.get_file_as_string(a.substr(9)))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--worst="):
			worst = int(a.substr(8))
	get_root().add_child.call_deferred((load("res://src/art/painter.gd") as GDScript).new())
	_go.call_deferred()


func _go() -> void:
	stage = Node3D.new()
	get_root().add_child(stage)
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 900.0
	cam.fov = 62
	stage.add_child(cam)
	cam.current = true
	var A: GDScript = load("res://src/art/art_director.gd")
	art = await A.dress(stage)
	A.setup_viewport(get_root())
	for p: Dictionary in points:
		var at := Vector3(p.pos[0], p.pos[1], p.pos[2])
		for y: float in (p.yaws if p.has("yaws") else [0.0, 90.0, 180.0, 270.0]):
			var d := Vector3(sin(deg_to_rad(y)), 0, -cos(deg_to_rad(y)))
			views.append(["%s %d" % [p.name, int(y)], at - d * 2.9 + Vector3(0, 1.55, 0), at + d * 2.0 + Vector3(0, 0.75, 0)])
	_sort()
	ready_ = true


func _sort() -> void:
	var name_of := {}
	if ResourceLoader.exists("res://art/props/props.res"):
		var w: Resource = load("res://art/props/props.res")
		for k in w.meshes.size():
			name_of[w.meshes[k]] = String(w.names[k])
	for n: Node in art.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var kind := ""
		var m: Mesh = (g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D else (g as MeshInstance3D).mesh if g is MeshInstance3D else null
		var top := g.get_parent().name if g.get_parent() != null else &""
		if name_of.has(m):
			var r := String(name_of[m])
			kind = "prop " + r.rstrip("0123456789_l").get_slice("_0", 0)
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				kind += " (shadow)"
			for q in ["tree", "spruce", "shrub", "grass", "weed", "dandelion", "fern", "nettle"]:
				if r.begins_with(q):
					kind = "prop " + q + (" (shadow)" if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else "")
		elif top == &"World":
			var r := String(g.name)
			kind = "world"
			for q in ["x_skin_paint", "x_skin_ivynear", "x_skin_ivyfar", "x_skin_ivystem", "x_skin_wear", "x_skin_wet", "x_skin_drifts", "x_skin_tiles", "x_skin_land", "x_skin_far", "x_skin_ridge", "x_skin_dam", "x_skin_river", "x_dress", "x_things", "x_grille", "x_"]:
				if r.begins_with(q):
					kind = q
					break
		else:
			kind = String(top) if String(top) in ["Leaves", "Far", "Casters", "People", "Props"] else String(g.name)
			if top == &"Casters":
				kind = "Casters " + ("fine" if g.visibility_range_end > 0.0 else "big")
		if not kinds.has(kind):
			kinds[kind] = []
		kinds[kind].append(g)


func _count() -> Dictionary:
	var vp := get_root().get_viewport_rid()
	var f := func(t: int, k: int) -> int: return RenderingServer.viewport_get_render_info(vp, t, k)
	return {"seen": f.call(0, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), "draws": f.call(0, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"cast": f.call(1, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), "cast_draws": f.call(1, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)}


func _look(v: Array) -> void:
	cam.look_at_from_position(v[1], v[2], Vector3.UP)


func _process(_dt: float) -> bool:
	if not ready_:
		return false
	if wait > 0:
		wait -= 1
		return false
	if i < views.size():
		if i >= 0:
			var c := _count()
			c.name = views[i][0]
			c.view = i
			rows.append(c)
		i += 1
		if i < views.size():
			_look(views[i])
			wait = 4
			return false
		# the worst ones, each place once
		var by := rows.duplicate()
		by.sort_custom(func(a, b): return a.seen + a.cast > b.seen + b.cast)
		var had := {}
		for r: Dictionary in by:
			var place := String(r.name).get_slice(" ", 0)
			if had.has(place) or had.size() >= worst:
				continue
			had[place] = true
			r.kinds = {}
			deep.append([r, ""])
			for k: String in kinds:
				deep.append([r, k])
			deep.append([r, ""])
		base = {}
		wait = 1
		_next()
		return false
	var d: Array = deep[0]
	var c := _count()
	if d[1] == "":
		base = c
	else:
		d[0].kinds[d[1]] = [base.seen - c.seen, base.cast - c.cast, base.draws - c.draws, base.cast_draws - c.cast_draws]
	for n in kept:
		n.visible = true
	kept.clear()
	deep.pop_front()
	if deep.is_empty():
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows, " "))
		f.close()
		quit()
		return true
	_next()
	return false


func _next() -> void:
	var d: Array = deep[0]
	_look(views[d[0].view])
	wait = 4
	if d[1] != "":
		for n: GeometryInstance3D in kinds[d[1]]:
			if n.visible:
				n.visible = false
				kept.append(n)
