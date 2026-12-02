extends "res://tests/cloth_tape.gd"
## What the cloth's shaders are given, frame by frame, without a window: so that tools/char/cloth_cpu can work the cloth out on the processor.
##   godot --headless --fixed-fps 60 --path game -s res://tests/cloth_frames.gd -- --out ABS.bin [--part moves|falls|tapes] [--only "NAME;NAME"] [--every 6]
##       [--tapes "ABS.json;ABS.json"] [--random 4] [--seed 3] [--seconds 20] [--bodies ABS.bin]
## --part moves: what motion_audit plays (--only: as cloth_audit has it); falls: its falls; tapes: critics' tapes and random play (--art=0 as ever).
## Then  tools/char/cloth_cpu/kernels.py game --frames ABS.bin --out DIR  (once, after a change of cloth_kernels.gd, cloth_sim.gd or cloth.bin) and
##   DIR/cloth_cpu DIR/cloth.bin ABS.bin DRAWN.bin     (what is in DRAWN.bin: at the head of cloth_cpu.cpp)
## Every frame is written; of those the every-th of a play is marked as wanted. After what the shaders get (`fr`) a record has the number of steps, which
## half of the texture, which knees are in the chest, and the skeleton's place (the columns of its basis, its origin): 15 floats.
## --bodies: what else there is of him, for tools/char/cloth_cpu/seen.py: every mesh once, and for every wanted frame where all bones and things are.

var _file: FileAccess
var _plays: Array = []
var _n := 0
var _now: Array = []
var _bones: Array = []
var _meshes := {}
var _body_file: FileAccess
var _body_head := {}
var _body_an: RiderAnimator
var _things: Array[MeshInstance3D] = []
var _bodies := 0


class Tap extends ClothSim:
	var sink: Callable

	func _make(_all: PackedByteArray, _at: int, ok: Array) -> void:
		ok[0] = true

	func _dispatch(b: PackedByteArray, n: int, half: int, knees := 0) -> void:
		sink.call(b, n, half, knees)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		if a[i] == "--out":
			_file = FileAccess.open(a[i + 1] + ".part", FileAccess.WRITE)
			set_meta("out", a[i + 1])
		elif a[i] == "--bodies":
			_body_file = FileAccess.open(a[i + 1] + ".part", FileAccess.WRITE)
			set_meta("bodies", a[i + 1])
	super._initialize()


## The cloth of one who was built without a rendering device, with nothing behind it.
func tap(sk: Skeleton3D) -> Tap:
	var h: Hero = sk.get_node("Dress")
	var c := Tap.new()
	var ms := {}
	for e: Array in h.shaped:
		ms[String((e[0] as MeshInstance3D).name)] = e[0]
	assert(h.cloth == null, "run it with --headless")
	assert(c._setup(sk, null, ms), "cloth.bin is missing or of another hero.glb")
	h.cloth = c
	if _meshes.is_empty():
		for nm: String in c.head.mesh_at:
			_meshes[nm] = Array((ms[nm] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX])
	c.sink = func(b: PackedByteArray, n: int, half: int, knees: int) -> void:
		var x := sk.global_transform
		_file.store_buffer(b)
		_file.store_buffer(PackedFloat32Array([n, half, knees, x.basis.x.x, x.basis.x.y, x.basis.x.z, x.basis.y.x, x.basis.y.y, x.basis.y.z, x.basis.z.x, x.basis.z.y, x.basis.z.z, x.origin.x, x.origin.y, x.origin.z]).to_byte_array())
		_now[2] += 1
		_n += 1
	return c


func _begin(nm: String) -> void:
	_now = [nm, _n, 0, [], []]
	_plays.append(_now)


func _mark(f: int, wanted: bool) -> void:
	# (a frame in which no time passed is not worked out)
	while (_now[3] as Array).size() < int(_now[2]):
		_now[3].append(int(wanted))
		_now[4].append(f)
		if wanted and _body_file != null and is_instance_valid(_body_an):
			_body()


## Every mesh of him and of his board as it is built: its arrays, its skin, what its shader is given.
func _built(an: RiderAnimator) -> void:
	_body_an = an
	if _body_file == null or not _body_head.is_empty():
		return
	var sk := an.skel
	var list: Array = []
	var raw := PackedByteArray()
	for n in an.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		for k in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(k)
			if not (mat is ShaderMaterial):
				continue
			var a := mi.mesh.surface_get_arrays(k)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var e := {"name": String(mi.name), "surface": k, "under": sk.is_ancestor_of(mi), "vertices": vs.size(), "skin": mi.skin != null and not mi.skeleton.is_empty(), "set": {}}
			for u: String in ["lift", "lift_low", "inside", "sink", "fore", "lining"]:
				var w: Variant = (mat as ShaderMaterial).get_shader_parameter(u)
				if w != null:
					e.set[u] = float(w)
			var parts := {"v": vs.to_byte_array(), "n": (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array(), "f": (a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array()}
			if a[Mesh.ARRAY_COLOR] != null and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() == vs.size():
				parts.c = (a[Mesh.ARRAY_COLOR] as PackedColorArray).to_byte_array()
			if e.skin:
				e.per = (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / vs.size()
				parts.b = (a[Mesh.ARRAY_BONES] as PackedInt32Array).to_byte_array()
				parts.w = (a[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).to_byte_array()
				e.binds = []
				e.names = []
				for q in mi.skin.get_bind_count():
					var nm := String(mi.skin.get_bind_name(q))
					var b := sk.find_bone(nm) if nm != "" else mi.skin.get_bind_bone(q)
					var t := mi.skin.get_bind_pose(q)
					e.names.append(sk.get_bone_name(b))
					e.binds.append([b, t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z])
			else:
				e.thing = _things.size()
				_things.append(mi)
			for q: String in parts:
				e[q] = [raw.size(), (parts[q] as PackedByteArray).size()]
				raw.append_array(parts[q])
			list.append(e)
	var bones: Array = []
	for b in sk.get_bone_count():
		bones.append(sk.get_bone_name(b))
	_body_head = {"meshes": list, "bones": bones, "raw": raw.size()}
	_body_file.store_buffer(raw)


func _put12(o: PackedFloat32Array, t: Transform3D) -> void:
	for v: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
		o.append(v.x)
		o.append(v.y)
		o.append(v.z)


## Where he is now: the skeleton's place, every bone in it, every thing that has no skin.
func _body() -> void:
	var sk := _body_an.skel
	var o := PackedFloat32Array()
	_put12(o, sk.global_transform)
	for b in sk.get_bone_count():
		_put12(o, sk.get_bone_global_pose(b))
	for k in _things.size():
		var mi: MeshInstance3D = _things[k] if is_instance_valid(_things[k]) and _body_an.is_ancestor_of(_things[k]) else null
		if mi == null:
			# (another one of him: his things are in the same order)
			mi = _find_thing(k)
		_put12(o, mi.global_transform if mi != null and mi.is_visible_in_tree() else Transform3D(Basis(), Vector3(0, -1000, 0)))
	_body_file.store_buffer(o.to_byte_array())
	_bodies += 1


func _find_thing(k: int) -> MeshInstance3D:
	var i := 0
	for n in _body_an.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		for q in mi.mesh.get_surface_count():
			if not (mi.get_active_material(q) is ShaderMaterial) or (mi.skin != null and not mi.skeleton.is_empty()):
				continue
			if i == k:
				_things[k] = mi
				return mi
			i += 1
	return null


func _run() -> void:
	await process_frame
	var c: ClothSim
	if part in ["", "moves"]:
		build()
		await physics_frame
		await physics_frame
		var es := EdgeSet.new()
		for e in last_edges:
			es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
		es.build()
		var wq := WorldQuery.new(root.get_world_3d())
		for goofy: bool in [false, true]:
			for sc: Array in scenarios():
				var nm: String = sc[0] + (" (goofy)" if goofy else "")
				if only.contains(";") and not (nm in only.split(";")) or not only.contains(";") and only != "" and not nm.contains(only):
					continue
				if goofy and only == "" and not (sc[0] in ["ollie full", "kickflip", "treflip", "ledge crook", "manual", "revert left", "roll and push", "grab indy", "quarter pipe"]):
					continue
				c = _one(sc, nm, goofy, wq, es)
	if part == "falls":
		var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
		root.add_child(st)
		await st.build()
		var s := Session.new()
		root.add_child(s)
		s.setup(st, Hero.build())
		c = tap(s.anim.skel)
		_built(s.anim)
		var fwd := Vector3(0, 0, -1)
		for cs: Array in [["flat 6", Vector3(20, 0, 20), fwd, 6.0, 0.4], ["flat 9", Vector3(20, 0, 20), fwd, 9.0, 0.4], ["into ledge 7", Vector3(-11.7, 0, -1.0), fwd, 7.0, -1.0], ["into wall 8", Vector3(26, 0, 0), Vector3(1, 0, 0), 8.0, -1.0], ["in the air", Vector3(20, 0, 20), fwd, 7.0, 0.45]]:
			s.begin({"pos": [cs[1].x, cs[1].y, cs[1].z], "dir": [cs[2].x, cs[2].y, cs[2].z], "speed": cs[3]}, 999.0)
			s.listening = false
			s.inp.pop = cs[0] == "in the air"
			_begin("fall " + String(cs[0]))
			var t := 0.0
			for f in 60 * 5:
				await process_frame
				t += 1.0 / 60.0
				if cs[4] >= 0.0 and t >= float(cs[4]) and t < float(cs[4]) + 0.1 and s.sim.state != SkaterSim.S.BAIL:
					s.sim._bail("Test")
				c.run()
				_mark(f, f > 6 and f % every == 0)
	if part == "tapes":
		var st := LevelStage.new()
		root.add_child(st)
		await st.build()
		var s := Session.new()
		root.add_child(s)
		s.setup(st, Hero.build())
		c = tap(s.anim.skel)
		_built(s.anim)
		for t in tapes:
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(t))
			s.ext = Callable()
			s.begin(d.at, float(d.seconds))
			s.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
			_begin(t.get_file().get_basename())
			for f in int(s.playing.size() / 3 / 2):
				await process_frame
				c.run()
				_mark(f, f >= 30 and f % every == 0)
		var rng := RandomNumberGenerator.new()
		var spawns: Array = st.meta.spawns
		for k in random_n:
			rng.seed = seed1 * 1000 + k
			var script := random_script(rng, seconds)
			script.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			var sp: Dictionary = spawns[k % spawns.size()].duplicate()
			s.begin({"pos": sp.pos, "dir": sp.dir, "speed": 5.0, "seed": 1}, 1.0e7)
			s.sim.goofy = k % 4 == 3
			var m := {"t": 0.0, "k": 0}
			s.ext = func(inp: SimInput, dt: float) -> void:
				while m.k < script.size() and float(script[m.k][0]) <= m.t + 1e-6:
					inp.set(script[m.k][1], script[m.k][2])
					m.k += 1
				m.t += dt
			_begin("random %d" % (seed1 * 1000 + k))
			for f in int(seconds * 60.0):
				await process_frame
				c.run()
				_mark(f, f >= 30 and f % every == 0)
	if _body_file != null:
		_body_file.close()
		_body_head.bodies = _bodies
		_body_head.floats = 12 * (1 + (_body_head.bones as Array).size() + _things.size())
		_body_head.plays = _plays.map(func(p: Array) -> Array: return [p[0], range((p[3] as Array).size()).filter(func(i: int) -> bool: return int(p[3][i]) == 1).map(func(i: int) -> int: return int(p[4][i]))])
		var bh := JSON.stringify(_body_head).to_utf8_buffer()
		while bh.size() % 4 != 0:
			bh.append(32)
		var bt: String = get_meta("bodies")
		var bf := FileAccess.open(bt, FileAccess.WRITE)
		bf.store_32(bh.size())
		bf.store_buffer(bh)
		bf.store_buffer(FileAccess.get_file_as_bytes(bt + ".part"))
		bf.close()
		DirAccess.remove_absolute(bt + ".part")
	_file.close()
	var h := JSON.stringify({"plays": _plays, "records": _n, "fr": c._fr.size(), "bones": c.head.bones, "evening": c.evening, "smooth": c.smooth, "covering": c.covering, "mending": c.mending, "solves": ClothSim.SOLVES, "triangles": _meshes,
		"more": Array(c.get("_more") if c.get("_more") != null else PackedInt32Array()), "more_at": {"bunch": c.head.idx_at.get("bunch", 0), "member": c.head.idx_at.get("member", 0)}}).to_utf8_buffer()
	while h.size() % 4 != 0:
		h.append(32)
	var to: String = get_meta("out")
	var fa := FileAccess.open(to, FileAccess.WRITE)
	fa.store_32(h.size())
	fa.store_buffer(h)
	fa.store_buffer(FileAccess.get_file_as_bytes(to + ".part"))
	fa.close()
	DirAccess.remove_absolute(to + ".part")
	print("%d plays, %d frames in %s" % [_plays.size(), _n, to])
	quit(0)


func _one(sc: Array, nm: String, goofy: bool, wq: WorldQuery, es: EdgeSet) -> ClothSim:
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	sim.goofy = goofy
	sim.reset(sc[1], Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2]))), sc[3], 7)
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var c := tap(an.skel)
	_built(an)
	for k: String in tune:
		c.set(k, tune[k])
	var inp := SimInput.new()
	var script: Array = sc[5].duplicate()
	script.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var k := 0
	_begin(nm)
	for f in int(float(sc[4]) * 60):
		var t := f / 60.0
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		c.run()
		_mark(f, (f > 6 or every == 1) and f % every == 0)
	an.free()
	return c
