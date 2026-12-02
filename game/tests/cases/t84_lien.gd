extends TestCase
## The ninth grab: front hand, heel side, before the front foot (a lien; plain right and GRAB, which play adds to the simulation: until then an indy is called one here).

const A := preload("res://tests/air_audit.gd")
const TOUCH := preload("res://tests/touch_audit.gd")


func test_the_hand_holds_the_board_and_he_lives() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	A.pipe_kit(k)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for v: float in [7.0, 8.5]:
			var who := A.Piper.new()
			who.grab = "indy"
			var brain := func(s: SkaterSim, inp: SimInput) -> void:
				who.tick(s, inp)
				if s.grab_id == "indy":
					s.grab_id = "lien"
			var r := A.play(holder, sim.wq, sim.edges, A.PIPE + Vector3(0, 0, 2.5), 0.0, v, 4.6, [], goofy, false, Callable(), brain)
			var o := A.big_air_of(r, 0.5)
			var nm := "lien %.1f%s" % [v, " goofy" if goofy else ""]
			check(not o.is_empty(), "%s: no big air" % nm)
			if o.is_empty():
				continue
			var from := -1.0
			var worst := 0.0
			# (the free hand stays in the picture as an arm, not a post beside his head: film of Nov 27, 0.35 s with the hand at the height of the hat)
			var run := 0
			var at_head := 0
			var sum := 0.0
			var n := 0
			var was := 0.0
			for f: Dictionary in A.span(r, o.ta, o.tl):
				if not f.has("gap"):
					continue
				if from < 0.0:
					from = f.t
				if float(f.gw) < was - 0.004:
					break
				was = f.gw
				if float(f.t) < from + 0.10:
					continue
				worst = maxf(worst, float(f.gap))
				sum += float(f.gap)
				n += 1
				run = run + 1 if float(f.get("over_b", -9.0)) > -0.12 else 0
				at_head = maxi(at_head, run)
			info[nm + ", free hand"] = "at the height of the head for %.2f s at once" % (at_head / 60.0)
			check(at_head <= 13, "%s: the free hand is beside the head for %.2f s" % [nm, at_head / 60.0])
			var d := A.dull(A.air_frames(r, o.ta))
			info[nm] = "held for %.2f s, %.1f cm off it on average, %.1f at the most; still for %.2f s; chest %s" % [n / 60.0, sum / maxi(n, 1) * 100.0, worst * 100.0, d[0], o.get("tuck", 0.0)]
			check(n > 20, "%s: held for %.2f s only" % [nm, n / 60.0])
			check(worst <= 0.05, "%s: the hand is up to %.1f cm from the board it holds" % [nm, worst * 100.0])
			check(sum / maxi(n, 1) <= 0.02, "%s: the hand is %.1f cm from the board on average" % [nm, sum / maxi(n, 1) * 100.0])
			check(float(d[0]) <= 0.101, "%s: stands still for %.2f s" % [nm, d[0]])
			check(float(o.press) > 0.3, "%s: comes down on it" % nm)
