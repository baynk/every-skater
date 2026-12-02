extends TestCase
## The book of what is known of a place.

const Book := preload("res://tests/director/lib/book.gd")


func _e() -> Dictionary:
	return {"how": "grind", "at": Vector3(1.0, 0.4, 2.0), "d": Vector3(0, 0, 1)}


func test_written_and_read_it_is_the_same_book() -> void:
	var b := Book.new()
	var k := Book.key_of(_e(), "Ledge")
	b.add(k, 2.0, 1.0, 3.0, {"flip": 1, "grab": -1, "load": 0.3})
	b.add(k, 3.0, 0.67, 3.0, {"flip": 2, "grab": -1, "load": 0.3})
	var p := "user://director_book_test.bin"
	b.save(p)
	var c := Book.new()
	check(c.read(p), "it is read")
	check(str(c.recs) == str(b.recs), "the same")
	DirAccess.remove_absolute(p)


func test_the_best_are_kept_and_the_same_is_kept_once() -> void:
	var b := Book.new()
	var k := Book.key_of(_e(), "Ledge")
	for i in 12:
		b.add(k, float(i), 1.0, 1.0, {"flip": i, "grab": -1})
	check(b.recs[k].size() == Book.MOST, "%d kept" % b.recs[k].size())
	check(float(b.recs[k][0][0]) == 11.0, "the best first")
	b.add(k, 20.0, 1.0, 1.0, {"flip": 11, "grab": -1})
	check(b.recs[k].size() == Book.MOST and float(b.recs[k][0][0]) == 20.0, "the same trick, better done, takes the place of the other")
	check(is_equal_approx(b.best(k), Book.worth(b.recs[k][0])), "what the best is worth")


func test_a_place_is_known_by_what_it_is() -> void:
	var a := _e()
	var b := _e()
	b.at += Vector3(0.05, 0.0, 0.02)
	check(Book.key_of(a, "Ledge") == Book.key_of(b, "Ledge"), "a few centimetres make no other place")
	b.at += Vector3(2.0, 0.0, 0.0)
	check(Book.key_of(a, "Ledge") != Book.key_of(b, "Ledge"), "two metres do")


## What has been done here can be done two metres on, along the same edge, the same way round.
func test_what_is_known_next_to_it() -> void:
	var b := Book.new()
	var k := Book.key_of(_e(), "Ledge")
	b.add(k, 3.0, 1.0, 1.0, {"flip": 1, "grab": -1})
	check(b.nearest(_e(), "Ledge") == k, "its own")
	var e := _e()
	e.at += Vector3(0, 0, 2.0)
	check(b.nearest(e, "Ledge") == k, "two metres on")
	check(b.nearest(e, "Other ledge") == "" , "another ledge is another ledge")
	e.d = Vector3(0, 0, -1)
	check(b.nearest(e, "Ledge") == "", "the other way round")
	e.d = Vector3(0, 0, 1)
	e.how = "pad"
	check(b.nearest(e, "Ledge") == "", "another way onto it")
	e.how = "grind"
	e.at += Vector3(0, 0, 30.0)
	check(b.nearest(e, "Ledge") == "", "thirty metres on")
	# (the nearest of two, and what came later is known as well)
	var f := _e()
	f.at += Vector3(0, 0, 4.0)
	b.add(Book.key_of(f, "Ledge"), 9.0, 1.0, 1.0, {"flip": 2, "grab": -1})
	e.at = Vector3(1.0, 0.4, 5.5)
	check(b.nearest(e, "Ledge") == Book.key_of(f, "Ledge"), "the nearer one")


func test_something_is_picked() -> void:
	var b := Book.new()
	var k := Book.key_of(_e(), "Ledge")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261128      # (a new generator draws otherwise every time: 100 of 100 came once in some hundred runs, Nov 28 20:16)
	check(b.pick(k, rng).is_empty(), "nothing is known yet")
	b.add(k, 8.0, 1.0, 1.0, {"flip": 1, "grab": -1})
	b.add(k, 0.5, 1.0, 1.0, {"flip": 2, "grab": -1})
	var n := 0
	for i in 100:
		n += int(int(b.pick(k, rng)[3].flip) == 1)
	check(n > 70 and n < 100, "the better more often: %d of 100" % n)
