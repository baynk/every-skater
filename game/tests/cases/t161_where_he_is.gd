extends TestCase
## Falls found (Nov 29): for a picture or two hips, spine and chest at the height of the world's zero while head and feet were in place. Two things in one: in the first picture of a start in the air the
## hips' spring went on from the place he had been at before (RiderAnimator._arc_at read the hips of the picture before), and a touch (_touched) left the trunk of that spring in the rig's table,
## which is what a fall begins from. Hips, spine and chest are where they are drawn, and the hips 0.35 to 1.4 m over the middle of the board, in every picture.

const TRUNK := [RiderRig.HIPS, RiderRig.SPINE, RiderRig.CHEST, RiderRig.UCHEST]


func _rider(sim: SkaterSim) -> RiderAnimator:
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	return an


## How far the table (what a fall begins from) is from what is drawn.
func _off(an: RiderAnimator) -> float:
	var d := 0.0
	for b: int in TRUNK:
		d = maxf(d, (an.rig.g[b] as Transform3D).origin.distance_to(an.skel.get_bone_global_pose(an.rig.idx[b]).origin))
	return d


func _up(an: RiderAnimator, of: Vector3) -> float:
	return (of - an.board.global_position).dot(an.global_transform.basis.y)


## A bough 8 m up, another beside it, and the starts of the two falls of falls' trace (work/falls2/z/dbg69.out, 13 and 14) over it, after he had been at the world's zero.
func test_a_start_in_the_air_forgets_where_he_was() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("wood", Vector3(-3, 7.6, -0.12), Vector3(3, 7.8, 0.12), false)
	k.box("wood", Vector3(-3, 7.8, 0.34), Vector3(3, 8.7, 0.50), false)
	var sim := await make_sim(k)
	var pictures := 0
	var lowest := 9.0
	var highest := -9.0
	var spring := 9.0
	var worst := 0.0
	for v: Vector3 in [Vector3(0.9, 0.8, 0.1), Vector3(-0.5, -1.5, 0.4), Vector3(2.5, -0.5, 0.9), Vector3(4.0, 1.2, 0.0)]:
		var me := SkaterSim.new()
		me.setup(sim.wq, sim.edges)
		me.reset(Vector3(10, 0, 10), Vector3.RIGHT, 0.0)
		var an := _rider(me)
		var inp := SimInput.new()
		for f in 6:
			for i in 2:
				me.tick(inp, 1.0 / 120.0)
				an.record_tick()
				me.events.clear()
			an.update(1.0 / 60.0, 1.0)
		# (put there as prove/lib/wild.gd puts him)
		me.reset(Vector3(-1.0, 8.1, 0.0), Vector3.RIGHT, 0.0, 7)
		me.pos = Vector3(-1.0, 8.1, 0.0)
		me.up = Vector3.UP
		me.fwd = Vector3(v.x, 0, v.z).normalized()
		me.vel = v
		me.surf = "concrete"
		me._in = inp
		me._to_air("pop")
		me.pop_v = SkaterSim.POP_V_MIN
		me.events.clear()
		an.teleport()
		for f in 24:
			for i in 2:
				me.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e: Dictionary in me.events:
					an.on_event(e)
				me.events.clear()
			if me.state == SkaterSim.S.BAIL:
				worst = maxf(worst, _off(an))
				break
			an.update(1.0 / 60.0, 1.0)
			pictures += 1
			# (something touches him in every picture: wood all about him)
			an.on_event({"e": "brush", "n": Vector3(0, 0, -1), "dv": 0.8, "part": "shoulder"})
			worst = maxf(worst, _off(an))
			var at := _up(an, an.global_transform * (an.rig.g[RiderRig.HIPS] as Transform3D).origin)
			lowest = minf(lowest, at)
			highest = maxf(highest, at)
			spring = minf(spring, an.h.y)
		an.queue_free()
	info["pictures"] = pictures
	info["hips"] = "%.2f to %.2f m over the board; the spring they hang in at %.2f at the lowest; the table %.3f m from what is drawn at the most" % [lowest, highest, spring, worst]
	check(pictures > 40, "%d pictures" % pictures)
	check(lowest >= 0.35 and highest <= 1.4, "the hips are %.2f to %.2f m over the board's middle" % [lowest, highest])
	check(spring > 0.2, "the hips' spring is at %.2f m: it hangs where he was before" % spring)
	check(worst < 0.001, "the rig's table is %.3f m from what is drawn" % worst)


## On the flat, at speed, in the middle of a landing and of a push: a touch leaves the table as it was drawn.
func test_a_touch_leaves_the_table_as_it_is_drawn() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	var worst := 0.0
	var would := 0.0
	for script: Array in [[], [[0.3, "pop", true], [0.6, "pop", false]], [[0.2, "y", 1.0]]]:
		var me := SkaterSim.new()
		me.setup(sim.wq, sim.edges)
		me.reset(Vector3(0, 0, 40), Vector3(0, 0, -1), 5.0, 7)
		var an := _rider(me)
		var inp := SimInput.new()
		var at := 0
		for f in 110:
			while at < script.size() and float(script[at][0]) <= f / 60.0:
				inp.set(script[at][1], script[at][2])
				at += 1
			for i in 2:
				me.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e: Dictionary in me.events:
					an.on_event(e)
				me.events.clear()
			an.update(1.0 / 60.0, 1.0)
			if f % 3 == 0:
				would = maxf(would, (an.hd_end - an.h).length())
				an.on_event({"e": ["brush", "knock"][f % 2], "n": Vector3(1, 0, 0), "dv": 0.8, "part": "shoulder"})
				worst = maxf(worst, _off(an))
		an.queue_free()
	info["table"] = "%.4f m from what is drawn at the most after a touch (the spring it was made of is up to %.2f m from the hips that are drawn)" % [worst, would]
	check(worst < 0.001, "after a touch the rig's table is %.3f m from what is drawn" % worst)
