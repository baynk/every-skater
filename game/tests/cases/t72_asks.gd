extends TestCase
## What a picture of him may ask of the place (cam's timing, Nov 28: near the hip of the basin, one body of 14,000 triangles, `_shy_of` took 6 to 10 ms in one picture: balls of
## 1.45 m asked what touches them). A ray costs two thousandths of a millisecond; a shape costs what lies inside it. So: no shape wider than 0.6 m, no more than five shapes and no
## more than ninety questions a picture, whatever he does.


class Counted extends WorldQuery:
	var shapes := 0
	var widest := 0.0

	func _init(world: World3D) -> void:
		super(world)

	func touch(center: Vector3, r: float) -> bool:
		shapes += 1
		widest = maxf(widest, r)
		return super(center, r)

	func touch_capsule(a: Vector3, b: Vector3, r: float) -> bool:
		shapes += 1
		widest = maxf(widest, r)
		return super(a, b, r)

	func sweep(center: Vector3, motion: Vector3, r: float) -> float:
		shapes += 1
		widest = maxf(widest, r)
		return super(center, motion, r)

	func sweep_capsule(a: Vector3, b: Vector3, motion: Vector3, r: float) -> float:
		shapes += 1
		widest = maxf(widest, r)
		return super(a, b, motion, r)


func test_a_picture_asks_little() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -120, 60, 60)
	k.quarter("smooth", Vector3(0, 0, -20), Vector3(0, 0, -1), 16.0, 2.2, 84.0, 4.0, 0.0)
	k.box("granite", Vector3(20, 0, -40), Vector3(24, 3.0, 40), false)
	k.box("granite", Vector3(34, 0, -40), Vector3(38, 0.4, 40), false)
	var n := 48
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := Vector3(-30.0 + 1.5 * sin(a), 1.5 - 1.5 * cos(a), 0)
		var q := Vector3(-30.0 + 1.5 * sin(b), 1.5 - 1.5 * cos(b), 0)
		k.quad("concrete", p + Vector3(0, 0, 30), q + Vector3(0, 0, 30), q + Vector3(0, 0, -30), p + Vector3(0, 0, -30))
	var sim := await make_sim(k)
	for q: Array in [["rolling", Vector3(8, 0, 20), Vector3(0, 0, -1), 6.0, []], ["an ollie", Vector3(8, 0, 20), Vector3(0, 0, -1), 6.0, [[0.3, "pop", true], [0.7, "pop", false]]],
			["off the quarter pipe", Vector3(0, 0, 0), Vector3(0, 0, -1), 8.5, [[1.4, "pop", true], [1.9, "pop", false]]], ["along a wall", Vector3(19.5, 0, 20), Vector3(0, 0, -1), 5.0, [[0.6, "pop", true], [1.0, "pop", false]]],
			["into a wall", Vector3(14, 0, 0), Vector3(1, 0, 0), 5.0, []], ["in a pipe", Vector3(-30, 0, 8), Vector3(0.88, 0, -0.47), 6.0, [[0.34, "pop", true], [0.54, "pop", false]]]]:
		var me := SkaterSim.new()
		me.setup(sim.wq, sim.edges)
		me.reset(q[1], q[2], q[3], 7)
		var wq := Counted.new(holder.get_world_3d())
		var an := RiderAnimator.new()
		holder.add_child(an)
		an.setup(me, Hero.build())
		an.teleport()
		var inp := SimInput.new()
		var c := 0
		var most := 0
		var shapes := 0
		var wide := 0.0
		for f in 200:
			while c < q[4].size() and float(q[4][c][0]) <= f / 60.0:
				inp.set(q[4][c][1], q[4][c][2])
				c += 1
			for i in 2:
				me.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e in me.events:
					an.on_event(e)
				me.events.clear()
			if me.state == SkaterSim.S.BAIL:
				break
			var was := me.wq
			me.wq = wq
			wq.queries = 0
			wq.shapes = 0
			wq.widest = 0.0
			an.update(1.0 / 60.0, 1.0)
			me.wq = was
			most = maxi(most, wq.queries)
			shapes = maxi(shapes, wq.shapes)
			wide = maxf(wide, wq.widest)
		holder.remove_child(an)
		an.free()
		info[q[0]] = "%d questions a picture at the most, %d of them shapes, the widest %.2f m" % [most, shapes, wide]
		check(most <= 90, "%s: %d questions in a picture" % [q[0], most])
		check(shapes <= 5, "%s: %d shapes in a picture" % [q[0], shapes])
		check(wide <= 0.60, "%s: a shape of %.2f m" % [q[0], wide])
