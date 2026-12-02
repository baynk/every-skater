extends SceneTree
## "The skater answers a button within two frames" (PROMPT.md): from the input event (a key of the keyboard, as it comes from the system) to the first drawn pose that is another than it would have
## been without it (any bone or the board by 1 mm or 0.2 degrees): the same seconds skated twice, with the press and without it, picture by picture. All seven controls, Grind help on and off, and the
## worst case: Space let go with L held beside an edge where the help holds the jump back.
##   godot --headless --fixed-fps 60 --path game -s res://tests/answer.gd -- --fps 60        (30, 60, 120: both the same)
var out := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var fps := int(_fps())
	for helped: bool in [true, false]:
		for c: Dictionary in cases():
			var r: Dictionary = await one(self, root, c, fps, helped)
			out["%s, help %s" % [c.name, "on" if helped else "off"]] = r
	var worst := 0
	for k: String in out:
		print("%3d a second  %-60s answer after %d pictures  (%s)" % [fps, k, out[k].n, out[k].what])
		worst = maxi(worst, int(out[k].n))
	print("the worst: %d pictures at %d a second" % [worst, fps])
	quit(0)


static func _fps() -> float:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--fps")
	return float(a[i + 1]) if i >= 0 else 60.0


## {name, at: where he begins, keys: [[s, key, down]] with and without, press: [s, key, down]}. `sp`: Space, as drive.gd names it.
static func cases() -> Array:
	var lot := {"pos": [-20.0, 0.0, 30.0], "dir": [0, 0, -1], "speed": 5.0}
	var up := [[0.5, "space", true], [0.95, "space", false]]
	return [
		{"name": "stick (A)", "at": lot, "keys": [], "press": [1.0, "a", true]},
		{"name": "push (Shift)", "at": lot, "keys": [], "press": [1.0, "shift", true]},
		{"name": "push (W)", "at": lot, "keys": [], "press": [1.0, "w", true]},
		{"name": "push (W, while a push is under way)", "at": {"pos": [-20.0, 0.0, 30.0], "dir": [0, 0, -1], "speed": 2.0}, "keys": [], "press": [0.45, "w", true]},
		{"name": "pop (Space down)", "at": lot, "keys": [], "press": [1.0, "space", true]},
		{"name": "pop (Space let go)", "at": lot, "keys": [[0.5, "space", true]], "press": [1.0, "space", false]},
		{"name": "flip (J, in the air)", "at": lot, "keys": up, "press": [1.1, "j", true]},
		{"name": "grab (K, in the air)", "at": lot, "keys": up, "press": [1.1, "k", true]},
		{"name": "lock (L, rolling)", "at": lot, "keys": [], "press": [1.0, "l", true]},
		{"name": "lock (L, crouched beside an edge)", "at": {"pos": [0.55, 0.0, -4.0], "dir": [0, 0, -1], "speed": 4.0}, "keys": [[0.3, "space", true]], "press": [0.7, "l", true]},
		{"name": "turn (E, rolling)", "at": lot, "keys": [], "press": [1.0, "e", true]},
		{"name": "turn (E, in the air)", "at": lot, "keys": up, "press": [1.1, "e", true]},
		{"name": "Space let go with L, too early for the ledge", "at": {"pos": [0.35, 0.0, 0.6], "dir": [0, 0, -1], "speed": 5.0}, "keys": [[0.4, "space", true], [0.5, "l", true]], "press": [1.0, "space", false]},
		{"name": "Space let go with L, straight at a block", "at": {"pos": [1.5, 0.0, -31.2], "dir": [0, 0, -1], "speed": 5.0}, "keys": [[0.4, "space", true], [0.5, "l", true]], "press": [1.0, "space", false]},
	]


## The pictures of it: every bone and the board, after the press.
static func _poses(tree: SceneTree, root_: Node, c: Dictionary, fps: int, helped: bool, pressed: bool) -> Array:
	var drive := root_.get_node_or_null("Drive")
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	root_.add_child(st)
	await st.build()
	var s := Session.new()
	root_.add_child(s)
	s.setup(st, Hero.build())
	s.aim_help = helped
	s.begin(c.at, 120.0)
	s.listening = true
	var keys: Array = (c.keys as Array).duplicate()
	if pressed: keys.append(c.press)
	var from := int(round(float(c.press[0]) * fps))
	var rows := []
	var held := {}
	var told := {"waits": 0, "state": 0}
	for n in from + int(0.5 * fps) + 2:
		await tree.process_frame
		# (what was drawn of the picture before)
		if n > from:
			rows.append(_pose(s))
			told.waits = maxi(told.waits, int(s.aim.waits))
		for k: Array in keys:
			if int(round(float(k[0]) * fps)) == n:
				drive.send_key(k[1], k[2])
				held[k[1]] = k[2]
	for k: String in held: if held[k]: drive.send_key(k, false)
	s.queue_free()
	st.queue_free()
	await tree.process_frame
	await tree.process_frame
	return [rows, told]


static func _pose(s: Session) -> Array:
	var rows := []
	var sk: Skeleton3D = s.anim.rig.skel
	for i in sk.get_bone_count(): rows.append(sk.global_transform * sk.get_bone_global_pose(i))
	for q: Node in s.anim.find_children("*", "Node3D", true, false):
		if not (q is Skeleton3D) and not (q is BoneAttachment3D): rows.append((q as Node3D).global_transform)
	return rows


## After how many pictures is one drawn that is another? (The key comes while the picture before is drawn: 1 is the first one that can know of it.)
static func one(tree: SceneTree, root_: Node, c: Dictionary, fps: int, helped: bool) -> Dictionary:
	var a: Array = await _poses(tree, root_, c, fps, helped, false)
	var b: Array = await _poses(tree, root_, c, fps, helped, true)
	var most := []
	for i: int in [int(0.05 * fps), int(0.1 * fps), int(0.2 * fps)]:
		var m := 0.0
		for k in mini(a[0][i].size(), b[0][i].size()): m = maxf(m, (a[0][i][k] as Transform3D).origin.distance_to((b[0][i][k] as Transform3D).origin))
		most.append(snappedf(m * 1000.0, 1.0))
	for i in mini(a[0].size(), b[0].size()):
		var far := 0.0
		var turned := 0.0
		for k in mini(a[0][i].size(), b[0][i].size()):
			var x: Transform3D = a[0][i][k]
			var y: Transform3D = b[0][i][k]
			far = maxf(far, x.origin.distance_to(y.origin))
			if x.basis.determinant() > 0.01 and y.basis.determinant() > 0.01:
				turned = maxf(turned, rad_to_deg(x.basis.get_rotation_quaternion().angle_to(y.basis.get_rotation_quaternion())))
		if far > 0.001 or turned > 0.2:
			return {"n": i, "what": "%.1f mm, %.1f degrees; after 0.05, 0.1, 0.2 s %s mm; held back %d ticks" % [far * 1000.0, turned, most, b[1].waits]}
	return {"n": 999, "what": "nothing in half a second; held back %d ticks" % b[1].waits}
