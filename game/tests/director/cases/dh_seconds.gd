extends TestCase
## What is on a tape, second by second: where he is, in what light, what is done and on what, how fast, how high.

const Yard := preload("res://tests/prove/lib/yard.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Seconds := preload("res://tests/director/lib/seconds.gd")


func _world():
	for c in holder.get_children():
		c.free()
	var w = Yard.make().world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func test_light() -> void:
	var w = await _world()
	var sun := Vector3(-1.0, 1.0, 0.0).normalized()      # (from minus x)
	check(Seconds.light_at(w, Vector3(0, 0, -20), sun) == "sun", "open ground: %s" % Seconds.light_at(w, Vector3(0, 0, -20), sun))
	# the wall stands from x 10 to 10.5, 2.2 m high: what is close behind it has its shade
	check(Seconds.light_at(w, Vector3(10.9, 0, 0), sun) == "shade", "behind the wall: %s" % Seconds.light_at(w, Vector3(10.9, 0, 0), sun))
	check(Seconds.light_at(w, Vector3(9.0, 0, 0), sun) == "sun", "before it")
	# the shelf is a roof from x -3 to 3, z 5 to 8, at 1.9 m
	check(Seconds.light_at(w, Vector3(0, 0, 6.5), sun) == "roof", "under the shelf: %s" % Seconds.light_at(w, Vector3(0, 0, 6.5), sun))
	# (a room the place has a name for has a roof, also where nothing of it can be ridden into: the hall's)
	w.meta.volumes = [{"name": "hall", "box": [[-20, -1, -22], [-10, 8, -12]]}]
	check(Seconds.light_at(w, Vector3(-15, 0, -17), sun) == "roof", "in a room: %s" % Seconds.light_at(w, Vector3(-15, 0, -17), sun))
	check(Seconds.light_at(w, Vector3(0, 0, -20), sun) == "sun", "and outside it as before")


## A tape that pushes, pops once and rolls on: it is told in whole seconds.
func test_a_second_has_what_is_done_in_it() -> void:
	var w = await _world()
	var r := DRig.new()
	r.setup(w)
	r.begin({"pos": [-20.0, 0.0, -12.0], "dir": [1.0, 0.0, 0.0], "speed": 5.0})
	for k in 480:
		r.want.push = k < 60
		r.want.pop = k > 130 and k < 170
		r.want.flip = k > 178 and k < 190
		r.want.x = 0.0
		r.step()
	var d := Seconds.play(w, r.start, 120.0, r.tape)
	check(d.sec.size() == 4, "four seconds: %d" % d.sec.size())
	check(int(d.falls) == 0, "nobody fell")
	var high := 0.0
	for q: Dictionary in d.sec:
		check(q.has("light") and q.has("v") and q.has("high") and q.has("zone") and q.has("doing"), "a second has its parts: %s" % [q.keys()])
		high = maxf(high, float(q.high))
	check(high > 0.4, "he was in the air: %.2f m" % high)
	check(d.sec[0].doing == "rolls", "in the first second he rolls: %s" % d.sec[0].doing)
	check(d.sec.any(func(q: Dictionary) -> bool: return q.doing == "air"), "in one of them he is in the air: %s" % [d.sec.map(func(q): return q.doing)])
	check(d.state == r.state_text(), "and it is the same run")
	info["tricks"] = d.tricks


## Where he fell is in it, and what is under the wheels has the name of its kind.
func test_a_fall_is_told() -> void:
	var w = await _world()
	var r := DRig.new()
	r.setup(w)
	r.begin({"pos": [2.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.0], "speed": 9.0})
	for k in 360:
		r.want.push = true
		r.step()
	var d := Seconds.play(w, r.start, 120.0, r.tape)
	if int(d.falls) > 0:
		check(d.fell.size() == int(d.falls), "when: %s" % [d.fell])
		check(d.sec.any(func(q: Dictionary) -> bool: return q.doing == "falls"), "in one second he falls: %s" % [d.sec.map(func(q): return q.doing)])
		var down := 0.0
		for q: Dictionary in d.sec:
			down += float(q.down)
			check((float(q.down) > 0.0) == (q.doing == "falls"), "for how long he is down is told where he falls: %.2f, %s" % [q.down, q.doing])
		check(absf(down - (3.0 - float(d.fell[0][0]))) < 0.03 or down < 3.0 - float(d.fell[0][0]), "and it is no longer than from the blow to the end: %.2f s" % down)
	else:
		check(d.fell.is_empty(), "nobody fell, and nothing is told")
	info["falls"] = d.falls


func test_kinds_of_obstacles() -> void:
	check(Seconds.kind_of("Kickflip", "air", "stairs") == ["flip", "stairs"], "%s" % [Seconds.kind_of("Kickflip", "air", "stairs")])
	check(Seconds.kind_of("Switch Frontside 360 Mute", "air", "quarter") == ["grab", "spin", "quarter"], "%s" % [Seconds.kind_of("Switch Frontside 360 Mute", "air", "quarter")])
	check(Seconds.kind_of("Hardflip to Frontside Smith Grind", "grind", "ledge") == ["grind", "flip", "ledge"], "%s" % [Seconds.kind_of("Hardflip to Frontside Smith Grind", "grind", "ledge")])
	check(Seconds.kind_of("Backside Crooked Grind", "grind", "rail") == ["grind", "rail"], "%s" % [Seconds.kind_of("Backside Crooked Grind", "grind", "rail")])
	check(Seconds.kind_of("Nose Manual", "manual", "pad") == ["manual", "pad"], "%s" % [Seconds.kind_of("Nose Manual", "manual", "pad")])
	check(Seconds.kind_of("Ollie", "air", "") == ["ollie"], "%s" % [Seconds.kind_of("Ollie", "air", "")])
	check(Seconds.kind_of("Frontside 180, Over the Weir", "air", "gap") == ["ollie", "gap"], "%s" % [Seconds.kind_of("Frontside 180, Over the Weir", "air", "gap")])
	check(Seconds.kind_of("Wallride", "wall", "wall") == ["wallride", "wall"], "%s" % [Seconds.kind_of("Wallride", "wall", "wall")])
	check(Seconds.kind_of("Backside 540 Tailgrab, Spout Gap", "air", "gap") == ["grab", "spin", "gap"], "%s" % [Seconds.kind_of("Backside 540 Tailgrab, Spout Gap", "air", "gap")])
	check(Seconds.kind_of("Inward Heelflip", "air", "") == ["flip"], "%s" % [Seconds.kind_of("Inward Heelflip", "air", "")])
	check(Seconds.kind_of("Pop Shove-It Method", "air", "quarter") == ["flip", "grab", "quarter"], "%s" % [Seconds.kind_of("Pop Shove-It Method", "air", "quarter")])


## Since m60 the game keeps beside a fall that he is put on his board there and stands until he pushes: the sixth number (session.gd, downs).
func test_after_a_fall_he_stands_where_the_tape_says_so() -> void:
	var w = await _world()
	for still: bool in [true, false]:
		var r := DRig.new()
		r.setup(w)
		r.sim.waits = true
		r.begin({"pos": [2.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.0], "speed": 9.0})
		r.sim.waits = true
		var tape := PackedByteArray()
		for k in 900:
			tape.append_array(PackedByteArray([128, 128, 0]))
		var down: Array = [400, 6000, 0, 0, 1571]
		if still:
			down.append(0)
		var d := Seconds.play(w, {"pos": [2.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.0], "speed": 9.0}, 120.0, tape, null, [down])
		check(int(d.falls) == 1, "he fell: %d" % d.falls)
		var last: Dictionary = d.sec[4]
		check((last.doing == "stands") == still, "%s: %s at %.1f m/s" % ["he stands" if still else "he rolls", last.doing, last.v])


## How often a foot pushes in a second, and by how much the way he rides turns on the ground (degrees, all turns added): for the pairs of round 7.
func test_pushes_and_turns_are_counted() -> void:
	var w = await _world()
	var r := DRig.new()
	r.setup(w)
	r.begin({"pos": [-20.0, 0.0, -16.0], "dir": [1.0, 0.0, 0.0], "speed": 2.0})
	var pushes := 0
	var turned := 0.0
	var was := Vector2.ZERO
	var t_was := -1.0
	for k in 600:
		r.want.push = k < 300
		r.want.x = 1.0 if k >= 330 and k < 450 else 0.0
		r.step()
		var s: SkaterSim = r.sim
		if s.push_t >= s.push_down and t_was >= 0.0 and t_was < s.push_down:
			pushes += 1
		t_was = s.push_t
		var v := Vector2(s.vel.x, s.vel.z)
		if s.state == SkaterSim.S.RIDE and v.length() > 1.0 and was.length() > 1.0:
			turned += rad_to_deg(absf(was.angle_to(v)))
		was = v if s.state == SkaterSim.S.RIDE else Vector2.ZERO
	var d := Seconds.play(w, r.start, 120.0, r.tape)
	var told := 0
	var sum := 0.0
	for q: Dictionary in d.sec:
		told += int(q.pushes)
		sum += float(q.turn)
	check(pushes >= 2, "he pushed: %d" % pushes)
	check(told == pushes, "every push whose foot came down is told: %d of %d" % [told, pushes])
	check(turned > 60.0, "he turned: %.0f degrees" % turned)
	check(absf(sum - turned) < 3.0, "and so is every turn: %.1f of %.1f degrees" % [sum, turned])
	check(float(d.sec[0].turn) < 3.0, "straight on is none: %.1f" % float(d.sec[0].turn))
	info["pushes"] = pushes
	info["turned"] = turned
