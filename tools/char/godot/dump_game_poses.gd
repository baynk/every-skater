extends "res://tests/motion_audit.gd"
## Skinning matrices and shape weights of the hero in the game's own moves, for tools/char/hero/cloth_data.py and for measuring.
##   godot --headless --fixed-fps 60 --path game -s ABS/tools/char/godot/dump_game_poses.gd -- --out ABS.bin [--every 6] [--only NAME]
## One record per kept frame: time, skeleton global transform (12 floats, rows), shape weights, then 12 floats (rows) per skin bind:
## bone pose x bind pose, in skeleton space.

var out_file := ""
var every := 6
var recs := PackedFloat32Array()
var index: Array = []
var binds: Array = []
var bind_pose: Array[Transform3D] = []
var bone_ids := PackedInt32Array()
var shape_names: Array = []
var n_rec := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		match a[i]:
			"--out":
				out_file = a[i + 1]
				i += 1
			"--every":
				every = int(a[i + 1])
				i += 1
			"--only":
				only = a[i + 1]
				i += 1
		i += 1
	_run.call_deferred()


func _learn(sk: Skeleton3D) -> void:
	if not binds.is_empty():
		return
	var mi: MeshInstance3D = sk.find_child("TrousersMesh", true, false)
	for k in mi.skin.get_bind_count():
		var nm := String(mi.skin.get_bind_name(k))
		binds.append(nm)
		bone_ids.append(sk.find_bone(nm))
		bind_pose.append(mi.skin.get_bind_pose(k))
	var w: Dictionary = (sk.get_node("Dress") as Hero).weights()
	shape_names = w.keys()
	shape_names.sort()


func _put(x: Transform3D) -> void:
	var b := x.basis
	recs.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, x.origin.x, b.x.y, b.y.y, b.z.y, x.origin.y, b.x.z, b.y.z, b.z.z, x.origin.z]))


func _keep(sk: Skeleton3D, t: float) -> void:
	_learn(sk)
	recs.append(t)
	_put(sk.global_transform)
	var w: Dictionary = (sk.get_node("Dress") as Hero).weights()
	for k in shape_names:
		recs.append(float(w[k]))
	for k in bone_ids.size():
		_put(sk.get_bone_global_pose(bone_ids[k]) * bind_pose[k])
	n_rec += 1


func _run() -> void:
	await process_frame
	build()
	await physics_frame
	await physics_frame
	var kit_edges: Array = last_edges
	var es := EdgeSet.new()
	for e in kit_edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	for goofy: bool in [false, true]:
		for sc: Array in scenarios():
			if goofy and not (sc[0] in ["ollie full", "kickflip", "ledge crook", "manual", "roll and push", "grab indy", "quarter pipe", "360 left"]):
				continue
			if only != "" and not String(sc[0]).contains(only):
				continue
			var n0 := n_rec
			_play(sc, goofy, wq, es)
			index.append([sc[0] + (" (goofy)" if goofy else ""), n0, n_rec - n0])
	print(n_rec, " frames from ", index.size(), " moves")
	await _falls()
	var f := FileAccess.open(out_file, FileAccess.WRITE)
	var head := JSON.stringify({"binds": binds, "shapes": shape_names, "index": index, "stride": recs.size() / maxi(n_rec, 1), "frames": n_rec}).to_utf8_buffer()
	f.store_32(head.size())
	f.store_buffer(head)
	f.store_buffer(recs.to_byte_array())
	f.close()
	print("wrote ", out_file, " ", n_rec)
	quit()


var last_edges: Array = []


func build() -> TestKit:
	var kit := super.build()
	last_edges = kit.edges
	return kit


func _play(sc: Array, goofy: bool, wq: WorldQuery, es: EdgeSet) -> void:
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	sim.goofy = goofy
	var dir := Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2])))
	sim.reset(sc[1], dir, sc[3], 7)
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var script: Array = sc[5].duplicate()
	script.sort_custom(func(a, b): return a[0] < b[0])
	var k := 0
	for f in int(float(sc[4]) * FPS):
		var t := f / float(FPS)
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / FPS, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		if f > 6 and f % every == 0:
			_keep(an.skel, t)
	an.free()


func _falls() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	root.add_child(st)
	await st.build()
	var s := Session.new()
	root.add_child(s)
	s.setup(st, Hero.build())
	var fwd := Vector3(0, 0, -1)
	for c: Array in [["flat 6", Vector3(20, 0, 20), fwd, 6.0, 0.4], ["flat 9", Vector3(20, 0, 20), fwd, 9.0, 0.4], ["into ledge 7", Vector3(-11.7, 0, -1.0), fwd, 7.0, -1.0], ["into wall 8", Vector3(26, 0, 0), Vector3(1, 0, 0), 8.0, -1.0], ["in the air", Vector3(20, 0, 20), fwd, 7.0, 0.45]]:
		if only != "" and not String(c[0]).contains(only):
			continue
		s.begin({"pos": [c[1].x, c[1].y, c[1].z], "dir": [c[2].x, c[2].y, c[2].z], "speed": c[3]}, 999.0)
		s.listening = false
		s.inp.pop = c[0] == "in the air"
		var n0 := n_rec
		var t := 0.0
		for f in 60 * 5:
			await process_frame
			t += 1.0 / 60.0
			if c[4] >= 0.0 and t >= float(c[4]) and s.sim.state != SkaterSim.S.BAIL and t < float(c[4]) + 0.1:
				s.sim._bail("Test")
			if f % every == 0:
				_keep(s.anim.skel, t)
		index.append(["fall " + String(c[0]), n0, n_rec - n0])
