extends TestCase
## The works' tram goes over the viaduct and away into the trees, waits there and comes back; it stands on the deck and nothing of it hangs over its sides.

const T := preload("res://src/art/trolley.gd")


func test_it_goes_and_comes_back() -> void:
	var k := T.new()
	holder.add_child(k)
	var last := k.at
	var turns := 0
	var waited := 0.0
	var dir := k.dir
	for i in 60 * 420:
		k.step(1.0 / 60.0)
		if k.dir != dir:
			dir = k.dir
			turns += 1
			last = k.at if absf(k.at.x - last.x) > 1.0 else last
		if not k.rolls:
			waited += 1.0 / 60.0
		check(absf(k.at.x - last.x) < 0.2, "it jumped %.2f m" % absf(k.at.x - last.x))
		check(absf(k.at.y - T.DECK) < 1e-3 and absf(k.at.z - T.Z) < 1e-3, "it left the deck at %s" % k.at)
		last = k.at
	check(turns >= 2, "it turned round %d times in seven minutes" % turns)
	check(waited > T.WAIT, "it waited %.0f s" % waited)


func test_it_is_on_the_deck() -> void:
	var box := T.train().get_aabb()
	check(box.position.y > -0.01, "in the deck by %.2f" % -box.position.y)
	check(box.size.y > 2.4 and box.size.y < 3.6, "%.1f m high" % box.size.y)
	check(absf(box.position.z) < 1.3 and box.end.z < 1.3, "over the side: %s" % box)
	check(absf(box.size.x - T.LONG) < 1.5, "%.1f m long" % box.size.x)


func test_a_run_sees_it_soon() -> void:
	var k := T.new()
	holder.add_child(k)
	var s := 0.0
	while absf(k.at.x) > 60.0 and s < 60.0:
		k.step(0.1)
		s += 0.1
	check(s < 25.0, "in sight after %.0f s" % s)
