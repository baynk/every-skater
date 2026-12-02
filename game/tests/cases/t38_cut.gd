extends TestCase
## Getting up again is a straight cut, where it is one (who is put on his board near where he lies is drawn coming up on to it since round 6, t26u: three judges of three, "hard cut from
## lying on his face to riding between two frames"; the film knows it as a cut all the same): the next picture is the new place and nothing else. It never goes dark, however far off it is (the
## critic: "black cut and a jump of 5-20 m"; the pair critic of round 1: "the dip to black leaves him rolling metres away"), and nothing of
## the old picture lies over the new one (a judge with a filmer's eye, round 2: "double image while the run resets, ugly as a still"; until
## then one went over into the other in a quarter of a second). And he is seen where he gets up. Written before it.

var main: Node
var drive: Node


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _game() -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	await _f(10)
	main.go("run")
	await _f(60)


## What lies over the place in this picture: how dark it is, and pictures of anything else (of the last one, say): how many can be seen.
func _over() -> Dictionary:
	var dark := 0.0
	var old := 0
	var todo: Array = [tree.root]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is CanvasLayer and not (n as CanvasLayer).visible or n is CanvasItem and not (n as CanvasItem).visible:
			continue
		# (the plan's page has a picture of its own in it, and is no part of this)
		if n is TextureRect and (n as TextureRect).texture is ViewportTexture:
			old += 1
		if n is ColorRect and (n as ColorRect).size.x > 1000.0 and (n as ColorRect).size.y > 600.0 and (n as ColorRect).color.get_luminance() < 0.1:
			dark = maxf(dark, (n as ColorRect).color.a * (n as ColorRect).modulate.a)
		todo.append_array(n.get_children())
	return {"dark": dark, "old": old}


## How dark it is and how much of an old picture is there, picture by picture, from a fall until a second after he is up.
func _fall() -> Dictionary:
	var dark: Array = []
	var old: Array = []
	var up := -1
	var said: Array = []
	var hear := func(e: Dictionary) -> void:
		if e.e == "respawn":
			said.append(e.get("far"))
	main.session.happened.connect(hear)
	main.test_bail()
	for i in 60 * 6:
		await tree.process_frame
		var o := _over()
		dark.append(o.dark)
		old.append(o.old)
		if up < 0 and main.session.sim.state != SkaterSim.S.BAIL:
			up = i
		if up >= 0 and i > up + 60:
			break
	main.session.happened.disconnect(hear)
	return {"dark": dark, "old": old, "up": up, "far": said[0] if said.size() == 1 else null}


func test_near_is_a_straight_cut() -> void:
	await _game()
	var r := await _fall()
	check(r.up > 60, "he lay there and got up: picture %d" % r.up)
	check(r.far == false, "near where he fell: %s" % str(r.far))
	check((r.dark as Array).max() == 0.0, "never dark: %.2f" % (r.dark as Array).max())
	check((r.old as Array).max() == 0, "nothing of an old picture over it: %d" % (r.old as Array).max())


func test_far_is_one_too() -> void:
	await _game()
	main._on_event({"e": "respawn", "far": true})
	var most := 0.0
	var old := 0
	for i in 60:
		await tree.process_frame
		var o := _over()
		most = maxf(most, o.dark)
		old = maxi(old, o.old)
	check(most == 0.0, "never dark: %.2f" % most)
	check(old == 0, "and nothing over it: %d" % old)


## From the first picture after a fall on he is in it, not at its edge, and nothing stands between: on the flat, beside a wall, at the foot
## of one that goes up, on a ledge.
func test_he_is_seen_where_he_gets_up() -> void:
	await _game()
	var wq := WorldQuery.new((main as Node3D).get_world_3d())
	for at: Array in [[0.6, 0.0, 12.0, 0.0, 5.0], [-30.2, 0.0, 10.0, 0.0, 6.0], [30.2, 0.0, 0.0, 180.0, 6.0], [4.0, 0.0, -74.0, 0.0, 7.0], [1.3, 0.42, -9.0, 0.0, 3.0], [0.2, 0.0, -13.0, 20.0, 6.0]]:
		main.test_place(at[0], at[1], at[2], at[3], at[4])
		await _f(12)
		main.test_bail()
		# (on his feet within six seconds: he may still be on his way to his board then)
		var up := false
		for i in 60 * 8:
			await tree.process_frame
			up = up or i < 60 * 6 and (main.session.sim.state != SkaterSim.S.BAIL or main.session.fall.walk != null)
			if main.session.sim.state != SkaterSim.S.BAIL:
				break
		check(up and main.session.sim.state != SkaterSim.S.BAIL, "from %s: he gets up within six seconds" % str(at.slice(0, 3)))
		# (the tick has put him there, the picture is yet to be drawn)
		await tree.process_frame
		var bad: Array = []
		for i in 24:
			var s: Session = main.session
			var cam: FilmerCam = s.cam
			var chest: Vector3 = s.anim.global_transform * s.anim.rig.bone_global(RiderRig.CHEST).origin
			var p: Vector3 = cam.global_transform.affine_inverse() * chest
			var hh := tan(deg_to_rad(cam.fov) * 0.5)
			var u := Vector2(p.x / maxf(-p.z, 0.01) / (hh * 16.0 / 9.0), p.y / maxf(-p.z, 0.01) / hh)
			if p.z > -0.5 or absf(u.x) > 0.6 or absf(u.y) > 0.8 or wq.ray(cam.global_position, chest) or not s.anim.visible:
				bad.append([i, u.snapped(Vector2(0.01, 0.01)), snappedf(-p.z, 0.1)])
			await tree.process_frame
		check(bad.is_empty(), "from %s: he is seen: %s" % [str(at.slice(0, 3)), str(bad)])


## POP twice cuts it short: the same.
func test_straight_back_on() -> void:
	await _game()
	main.test_bail()
	await _f(50)
	check(main.session.sim.respawn_ready, "he may get up")
	# (once, and he makes haste; the second time he is put on his board)
	drive.send_key("space", true)
	var most := 0.0
	var old := 0
	for i in 52:
		await tree.process_frame
		var o := _over()
		most = maxf(most, o.dark)
		old = maxi(old, o.old)
		if i == 4 or i == 16:
			drive.send_key("space", false)
		if i == 9:
			check(main.session.sim.state == SkaterSim.S.BAIL and main.session.sim.hurried >= 0.0, "he makes haste")
		if i == 12:
			drive.send_key("space", true)
	check(main.session.sim.state == SkaterSim.S.RIDE, "he rolls")
	check(most == 0.0 and old == 0, "a cut: %.2f %d" % [most, old])


## A start, a new start and the way back to a marker are cuts too.
func test_other_cuts() -> void:
	await _game()
	await _f(60)
	main.go("run")
	var most := 0.0
	var old := 0
	for i in 30:
		await tree.process_frame
		var o := _over()
		most = maxf(most, o.dark)
		old = maxi(old, o.old)
	check(most == 0.0 and old == 0, "a new start: %.2f %d" % [most, old])
	main.go("practice")
	await _f(90)
	drive.send_key("r", true)
	await _f(4)
	drive.send_key("r", false)
	most = 0.0
	old = 0
	for i in 30:
		await tree.process_frame
		var o := _over()
		most = maxf(most, o.dark)
		old = maxi(old, o.old)
	check(most == 0.0 and old == 0, "back to the marker: %.2f %d" % [most, old])
	main.go("pause")
	await _f(3)
	check(main.cut.darkness() == 0.0, "over a page there is nothing of it")


## Seen again it is the same: a cut, and not through the dark.
func test_seen_again() -> void:
	await _game()
	var fl: Film = main.session.film
	main.test_bail()
	await _f(50)
	for k in 2:
		drive.send_key("space", true)
		await _f(4)
		drive.send_key("space", false)
		await _f(4)
	await _f(60)
	# (a far one, as far as the film knows)
	fl.cut()
	main.session.since_cut = 0.0
	await _f(60)
	var rp: Replay = main.session.replay
	var c: Dictionary = rp.last_clip(20.0)
	var cuts := fl.cuts(c.t0, c.t1)
	check(cuts.size() == 2, "two cuts in it: %s" % str(cuts))
	if cuts.size() < 2:
		return
	main.go("pause")
	main._watch(c, "pause")
	for at: float in cuts:
		rp.seek(at - 0.12)
		var most := 0.0
		var old := 0
		for i in 20:
			await tree.process_frame
			var o := _over()
			most = maxf(most, maxf(rp.dark, o.dark))
			old = maxi(old, o.old)
		check(rp.now > at and most == 0.0, "gone by without dark: %.2f" % most)
		check(old == 0, "nothing over it: %d" % old)


## A line that is seen again comes out of the dark at its beginning: no picture of it stands there bright before that.
func test_out_of_the_dark() -> void:
	await _game()
	await _f(120)
	main.go("pause")
	main._watch(main.session.replay.last_clip(20.0), "pause")
	check(main.cut.darkness() > 0.9, "at once: %.2f" % main.cut.darkness())
	var d: Array = []
	for i in 20:
		await tree.process_frame
		d.append(main.cut.darkness())
	check(d[0] > 0.8 and d[19] == 0.0, "and then out of it: %s" % str(d.map(func(x): return snappedf(x, 0.01))))
	for i in range(1, 20):
		check(d[i] <= d[i - 1] + 0.001, "never darker again (%d: %.2f after %.2f)" % [i, d[i], d[i - 1]])
