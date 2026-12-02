extends TestCase
## What is seen after the horn is made before it, a little in every picture: the best line is found, the way he goes in it worked out, places to film
## it from looked for. (In the run measured on Nov 28 the only late pictures of two minutes were the six or seven round the horn and the page.)
## How long a picture takes is measured with tests/horn_cpu.gd in the release template; here it is counted. Written before the change.

const PIECE := 800               # rays and spheres in a picture (1.2 us each; of 400 and 560 it was when a sphere was sent all the way at once, 5.3 us each) ...
const MOST := PIECE + 800        # ... and what the place that was begun takes over that: 2 ms

var main: Node
var drive: Node
var n := 0


func _bot(inp: SimInput, _dt: float) -> void:
	n += 1
	var k := fmod(n / 120.0, 3.1)
	inp.clear()
	inp.pop = k > 0.4 and k < 0.8
	inp.flip = k > 0.86 and k < 1.0
	inp.lock = k > 1.0 and k < 1.9
	inp.x = 0.55 * sin(n / 120.0 * 0.8)


func _session() -> Session:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	n = 0
	s.ext = _bot
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	return s


func _game(file := "lot") -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", file)
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	for i in 10:
		await tree.process_frame


func _all_of(rp: Replay) -> Array:
	return [rp._path, rp._body, rp._look, rp._roll, rp._kind, rp._cuts, rp.shots.map(func(s): return [s.from, s.to, s.kind, s.get("pos"), s.get("off"), s.get("fov"), s.get("seen"), s.get("key")])]


func test_a_piece_at_a_time_is_the_same() -> void:
	var s := await _session()
	for i in 60 * 16:
		await tree.process_frame
	s.hold(true)
	var rp := s.replay
	var c := rp.last_clip(15.0)
	check(rp.prepare(c), "there is something to see")
	while not rp.plan(1 << 30):
		pass
	var want := _all_of(rp)
	check(want[6].any(func(x): return x[2] != "skated"), "(and somebody films it: %s)" % str(want[6].map(func(x): return x[2])))
	rp.clear()
	var k := 0
	var at := {}
	while not rp.prepare_some(c) and k < 500:
		k += 1
		check(not rp.prepared(c), "not ready after %d pieces" % k)
	info["pieces"] = k + 1
	check(k >= 5, "the way he goes is a matter of pieces: %d" % (k + 1))
	check(rp.prepared(c), "then it is ready")
	var most := 0
	var pics := 0
	for i in 5000:
		var had := rp._wq.queries
		pics += 1
		var done := rp.plan(PIECE)
		var took := rp._wq.queries - had
		most = maxi(most, took)
		at[took / 200] = int(at.get(took / 200, 0)) + 1
		if done:
			break
	info["pictures"] = pics
	info["most"] = most
	info["by_200"] = at
	check(most <= MOST, "never more than %d at once: %d" % [MOST, most])
	check(_all_of(rp) == want, "and it is the same to the last place")
	# begun again with another, in the middle of the first
	var d := rp.last_clip(9.0)
	rp.clear()
	rp.prepare_some(c, 40)
	rp.prepare_some(d, 40)
	while not rp.prepare_some(d):
		pass
	check(rp.prepared(d) and not rp.prepared(c) and is_equal_approx(rp.t0, float(d.t0)), "what is asked for last is what is got ready")
	check(rp.prepare(c) and rp.prepared(c), "(and at once, where there is no time)")
	rp.prepare_some(d, 40)
	check(rp.start(c) and is_equal_approx(rp.t0, float(c.t0)) and rp._path.size() == want[0].size() and rp._path == want[0], "what was begun and not ended does no harm")
	rp.stop()


## From two seconds before the horn: what is seen beside the page is ready when the page comes, and no picture before that does two things.
func test_it_is_ready_when_the_page_comes() -> void:
	await _game()
	main.go("run")
	n = 0
	main.session.ext = _bot
	main.test_clock(22.0)
	var rp: Replay = main.session.replay
	var before := false
	var planned := 0
	var worst := 0
	var two: Array = []
	var last := rp._wq.queries
	for i in 60 * 30:
		var path: int = rp._path.size()
		var was_ready: bool = rp.prepared(main.end_clip)
		last = rp._wq.queries
		await tree.process_frame
		if main.mode == "result":
			break
		var looked: int = rp._wq.queries - last
		worst = maxi(worst, looked)
		if main.session.score.time_left < 1.9 or main.session.score.over:
			if looked > 0 and not was_ready:
				two.append([i, looked, path])
			if not main.session.score.over and rp.prepared(main.end_clip):
				before = true
				planned = maxi(planned, rp._planned)
	check(main.mode == "result", "the page comes: %s" % main.mode)
	check(before, "what was the best line until then was got ready before the horn")
	check(two.is_empty(), "and nothing is looked for in the picture in which the way was worked out: %s" % str(two.slice(0, 4)))
	check(worst <= MOST, "never more than %d rays and spheres in a picture: %d" % [MOST, worst])
	info["worst"] = worst
	check(rp.on and rp.clip == main.end_clip and rp.prepared(main.end_clip), "it is on beside the page")
	check(main.end_clip.line == main.session.run_log.best(), "and it is the best of the run")
	check(rp._planned >= 1, "and where the first of it is filmed from is known: %d of %d" % [rp._planned, rp.shots.size()])
	check(rp._wait < 0.0, "so it does not wait in the dark")


## A line that is still open when the horn goes may be the best: it is that one that is seen.
func test_what_is_banked_after_the_horn() -> void:
	await _game()
	main.go("run")
	n = 0
	main.session.ext = _bot
	main.test_clock(22.0)
	for i in 60 * 30:
		await tree.process_frame
		if main.session.score.over:
			break
	check(main.session.score.over, "the horn")
	# (as if it had come down just after)
	for i in 6:
		await tree.process_frame
	var best: Dictionary = main.session.run_log.best().duplicate(true)
	check(not best.is_empty(), "(there is a line)")
	best.value = int(best.value) * 3
	main.session.run_log.lines.append(best)
	for i in 120:
		await tree.process_frame
		if main.mode == "result":
			break
	check(main.mode == "result" and main.end_clip.line.value == best.value and main.session.replay.clip == main.end_clip, "the line that was banked last is the one that is seen")
