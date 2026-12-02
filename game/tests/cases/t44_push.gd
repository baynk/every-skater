extends TestCase
## R1, Ryan: "when he pushes, the push doesn't really feel long enough, and his foot pushes behind him, and then his foot turns back to
## go back onto the board a little bit too quickly. If you view it frame by frame, you'll understand."
## Measured frame by frame (60 a second) on the drawn skeleton: foot off the board, on the ground, behind him, back, turned, on the board
## (tests/push.gd), and the same on 11 pushes of 8 tracked skaters, 1.5 to 5.4 m/s (tools/anim/push_parts.py; `--gd` prints these tables).
## The rule: what every push of his does lies inside what those people do, and what he does on average lies within one standard
## deviation of what they do on average. tests/push_audit.gd prints every push.

const PU := preload("res://tests/push.gd")
const F := Vector3(0, 0, -1)
# [least, most, mean, one standard deviation, pushes]
const PEOPLE := {
	"off_s": [0.09, 0.27, 0.17, 0.09, 4],            # off the board to the ground (s)
	"ground_s": [0.17, 0.36, 0.23, 0.05, 11],        # on the ground (s)
	"plant_x": [-0.39, 0.06, -0.17, 0.15, 11],       # touches the ground, ankle ahead of the board's middle (m)
	"back_tail": [-0.04, 0.49, 0.30, 0.17, 11],      # furthest behind the tail's end (m)
	"behind_s": [0.00, 0.37, 0.19, 0.09, 11],        # behind the tail's end for (s after the toes have left the ground)
	"high_heel": [0.32, 0.62, 0.45, 0.12, 11],       # highest, the heel over the ground (m)
	"high_low": [0.15, 0.44, 0.28, 0.12, 11],        # the lower end of the shoe (m)
	"high_s": [0.08, 0.24, 0.16, 0.04, 11],          # so long after the toes have left the ground (s)
	"pitch_back": [-83, -69, -75, 5, 11],            # the toes hang down behind, at most (deg)
	"air_s": [0.36, 0.57, 0.44, 0.08, 5],            # toes off the ground to foot on the board (s)
	"swing_s": [0.30, 0.50, 0.38, 0.09, 5],          # furthest behind to foot on the board (s)
	"turn_before_s": [0.06, 0.23, 0.12, 0.08, 4],    # half turned so long before it is on the board (s); two of them by eye
	"land_x": [-0.30, 0.22, -0.15, 0.21, 5],         # lands at (m from the middle)
	"knee_s_plant": [113, 154, 131, 12, 11],         # standing knee at the touch
	"knee_s_min": [79, 146, 109, 19, 11],            # least
	"knee_s_land": [128, 143, 134, 7, 5],            # when the foot is back
	"knee_p_off": [131, 173, 161, 14, 11],           # pushing knee, most at the toe-off
	"knee_p_min": [61, 127, 98, 18, 11],             # least in the swing back
	"trunk_plant": [10, 55, 34, 14, 11],             # trunk off upright at the touch
	"trunk_off": [12, 57, 35, 14, 11],               # at the toe-off
	"trunk_land": [2, 60, 25, 23, 5],                # when the foot is back
	"hip_plant": [0.82, 0.94, 0.87, 0.04, 11],       # hips (of standing) at the touch
	"hip_min": [0.66, 0.81, 0.76, 0.04, 11],         # least
	"hip_off": [0.67, 0.86, 0.78, 0.05, 11],         # at the toe-off
	"hip_land": [0.89, 0.97, 0.93, 0.03, 5],         # when the foot is back
	"pel_plant": [-0.34, 0.12, -0.14, 0.17, 11],     # hips ahead of the standing ankle at the touch (m)
	"pel_off": [-0.44, -0.06, -0.23, 0.13, 11],      # at the toe-off (m)
	"reach_p": [0.11, 0.36, 0.22, 0.09, 8],          # the pushing side's hand ahead of its shoulder at the toe-off (m)
	"drop_p": [0.11, 0.43, 0.30, 0.11, 8],           # under its shoulder (m)
	"elbow_p": [66, 167, 115, 36, 8],                # its elbow
	"reach_o": [-0.05, 0.34, 0.13, 0.16, 7],         # the other hand ahead of its shoulder at the toe-off (m)
	"drop_o": [0.18, 0.43, 0.36, 0.09, 7],           # under its shoulder (m)
	"elbow_o": [79, 130, 104, 19, 7],                # its elbow
	"reach_most": [0.12, 0.39, 0.25, 0.10, 8],       # furthest ahead of its shoulder that a hand is, touch to a quarter of a second after the toe-off (m)
}
# by the board's speed v (m/s): a + b v, and how far people lie from that line (one standard deviation); never more than the most of them
const LINE := {"ground_m": [0.164, 0.168, 0.133, 1.03], "off_x": [-0.372, -0.108, 0.142, -0.89], "back_x": [-0.387, -0.107, 0.126, -0.89]}
# what tracking cannot tell: 2 to 4 cm in the picture, half a frame of film, the angle of a knee
const ERR := {"_s": 0.02, "_x": 0.03, "_m": 0.03, "back_tail": 0.03, "high": 0.03, "hip": 0.02, "pel": 0.03, "knee": 5.0, "trunk": 5.0, "pitch": 5.0,
	# (arms: the wrist is tracked less surely than the feet, 5 cm in the picture, more in depth)
	"reach": 0.05, "drop": 0.05, "elbow": 10.0}
# the film of people ends at 5.4 m/s: on the ground no shorter than their quickest, or than the longest way of theirs takes at that speed
const QUICK := 0.17
const FAR := 1.03

static var _done: Array = []


static func err(k: String) -> float:
	for e: String in ERR:
		if k.begins_with(e) or k.ends_with(e):
			return ERR[e]
	return 0.0


## Every push there is, each: {name, part...}
func _pushes() -> Array:
	if not _done.is_empty():
		return _done
	var k := TestKit.new(holder)
	k.plane("concrete", -120, -260, 120, 60)
	var sim := await make_sim(k)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	for who: Array in [["regular", false, false], ["switch", false, true], ["goofy", true, false]]:
		for v: float in [0.0, 3.0, 5.0, 6.0, 7.0]:
			_ride(sim, an, "%s %s" % [who[0], "standing" if v == 0.0 else "%.0f m/s" % v], who[1], who[2], v, true, 3.6 if v == 0.0 else 1.9)
		_ride(sim, an, "%s by himself" % who[0], who[1], who[2], 2.0, false, 4.0)
	an.queue_free()
	return _done


func _ride(sim: SkaterSim, an: RiderAnimator, name: String, goofy: bool, switched: bool, speed: float, held: bool, secs: float) -> void:
	sim.goofy = goofy
	sim.reset(Vector3(0, 0, 40), F, speed, 7)
	sim.switched = switched
	an.teleport()
	var inp := SimInput.new()
	var L: Array = []
	for f in int((secs + 0.5) * 60.0):
		var t := f / 60.0 - 0.5
		inp.push = held and t >= 0.0
		if t < 0.0:
			# he rolls at that speed until PUSH is pressed
			sim.push_rest = maxf(sim.push_rest, 0.02) if held else sim.push_rest
			if speed > 0.0:
				sim.vel = sim.vel.normalized() * speed
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		L.append(PU.take(an, sim, t))
	var n := 0
	for ev: Array in PU.find(L):
		var p := PU.parts(L, ev)
		n += 1
		p.name = "%s, push %d" % [name, n]
		p.frames = L.slice(maxi(int(ev[0]) - 2, 0), int(ev[3]) + 2)
		p.ev = [2, int(ev[1]) - int(ev[0]) + 2, int(ev[2]) - int(ev[0]) + 2, int(ev[3]) - int(ev[0]) + 2]
		p.after = L.slice(int(ev[3]), mini(int(ev[3]) + 13, L.size()))
		_done.append(p)


func test_every_part_of_every_push_is_a_persons() -> void:
	var P := await _pushes()
	check(P.size() >= 18, "only %d pushes" % P.size())
	for k: String in PEOPLE:
		var lo: float = PEOPLE[k][0] - err(k)
		var hi: float = PEOPLE[k][1] + err(k)
		var got_lo := 1e9
		var got_hi := -1e9
		for p: Dictionary in P:
			var x: float = p.get(k, NAN)
			var l := lo
			if k == "ground_s":
				l = minf(QUICK, FAR / maxf(float(p.speed), 0.1)) - err(k)
			got_lo = minf(got_lo, x)
			got_hi = maxf(got_hi, x)
			check(x >= l - 1e-6 and x <= hi + 1e-6, "%s: %s is %.2f, people %.2f to %.2f" % [p.name, k, x, PEOPLE[k][0], PEOPLE[k][1]])
		info[k] = "%.2f to %.2f (people %.2f to %.2f)" % [got_lo, got_hi, PEOPLE[k][0], PEOPLE[k][1]]


func test_it_goes_as_far_as_theirs_at_that_speed() -> void:
	for k: String in LINE:
		var s := ""
		for p: Dictionary in await _pushes():
			var v: float = p.ground_m / maxf(p.ground_s, 0.01)      # (measured the same way on them)
			var want: float = LINE[k][0] + LINE[k][1] * v
			want = minf(want, LINE[k][3]) if float(LINE[k][3]) > 0.0 else maxf(want, LINE[k][3])
			var d: float = float(p[k]) - want
			check(absf(d) <= 2.0 * float(LINE[k][2]), "%s: %s is %.2f at %.1f m/s, people %.2f (+- %.2f, twice that may be)" % [p.name, k, p[k], v, want, LINE[k][2]])
			if p.name.begins_with("regular"):
				s += "%.1f: %.2f/%.2f  " % [v, p[k], want]
		info[k] = s


func test_on_average_he_pushes_as_they_do() -> void:
	var all: Array = await _pushes()
	var P := all.filter(func(p): return p.speed >= 1.5 and p.speed <= 5.6)
	check(P.size() >= 8, "only %d pushes at their speeds" % P.size())
	for k: String in PEOPLE:
		var s := 0.0
		for p: Dictionary in P:
			s += float(p.get(k, NAN))
		s /= maxf(P.size(), 1)
		var sd: float = maxf(float(PEOPLE[k][3]), err(k))
		check(absf(s - float(PEOPLE[k][2])) <= sd + 1e-6, "%s is %.2f on average, people %.2f (+- %.2f)" % [k, s, PEOPLE[k][2], sd])
		info[k] = "%.2f, people %.2f +- %.2f" % [s, PEOPLE[k][2], PEOPLE[k][3]]


## "It doesn't really feel long enough": the foot stays down for all of the time the push has (the sim's push_on, set by what people do), to
## within two frames, unless it would be further behind him by then than any of theirs.
func test_the_foot_stays_down_to_the_end_of_the_push() -> void:
	var s := ""
	for p: Dictionary in await _pushes():
		var v: float = p.ground_m / maxf(p.ground_s, 0.01)
		var want: float = minf(p.push_on, FAR / maxf(v, 0.1))
		check(p.ground_s >= want - 2.0 / 60.0 - 1e-6, "%s: %.2f s on the ground of %.2f s" % [p.name, p.ground_s, want])
		if p.name.begins_with("regular"):
			s += "%.2f/%.2f  " % [p.ground_s, want]
	info["on the ground (s), is/has"] = s


## Back on the board it is there: it is not put down twice. (From the first picture in which the sole is within a finger of the deck to a fifth
## of a second later, or to the next push.)
func test_it_comes_down_on_the_board_once() -> void:
	var most := 0.0
	for p: Dictionary in await _pushes():
		var down := false
		for f: Dictionary in p.after:
			var y: float = (f.sole_bp as Vector3).y
			if f.push_t >= 0.0 and f.push_t < 0.3:
				break
			if down:
				most = maxf(most, y)
				check(y <= 0.015, "%s: put down and up again by %.3f m" % [p.name, y])
			down = down or y < 0.012
	info["up again at most (m)"] = snappedf(most, 0.001)


## The tip of the shoe stays where it has been put, and nothing of the shoe goes into the ground.
func test_the_foot_stands_where_it_is_put() -> void:
	var slip := 0.0
	var sink := 0.0
	for p: Dictionary in await _pushes():
		var first := Vector3.INF
		for i in range(int(p.ev[1]) + 2, int(p.ev[2]) - 1):
			var f: Dictionary = p.frames[i]
			var at := Vector3((f.tip_p as Vector3).x + f.along, 0.0, (f.tip_p as Vector3).z)
			if first == Vector3.INF:
				first = at
			slip = maxf(slip, at.distance_to(first))
			check(at.distance_to(first) <= 0.02, "%s: the tip of the shoe has slipped %.3f m" % [p.name, at.distance_to(first)])
		for f: Dictionary in p.frames:
			sink = minf(sink, f.low)
			check(f.low >= -0.012, "%s: the shoe is %.3f m in the ground" % [p.name, -f.low])
	info["slips at most (m)"] = snappedf(slip, 0.001)
	info["in the ground at most (m)"] = snappedf(-sink, 0.001)


## A trick pressed in the middle of a push is the one thing that brings the foot back in a hurry: it is over its bolts when he pops.
func test_a_trick_brings_it_back_at_once() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -120, -260, 120, 60)
	var sim := await make_sim(k)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	var worst := 0.0
	for goofy: bool in [false, true]:
		for v: float in [1.0, 4.0, 6.5]:
			for at: float in [0.06, 0.14, 0.22, 0.30, 0.40, 0.55, 0.70]:
				sim.goofy = goofy
				sim.reset(Vector3(0, 0, 40), F, v, 7)
				an.teleport()
				var inp := SimInput.new()
				inp.push = true
				var held := 0.0
				var popped := false
				for f in 180:
					if sim.push_t >= at:
						inp.push = false
						inp.pop = true
					if inp.pop:
						held += 1.0 / 60.0
						if held > 0.10:
							inp.pop = false
							held = 99.0
					if held > 50.0:
						inp.pop = false
					for i in 2:
						sim.tick(inp, 1.0 / 120.0)
						an.record_tick()
						for e in sim.events:
							an.on_event(e)
							if e.e == "pop":
								popped = true
						sim.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if popped:
						var at_b: Vector3 = PU.take(an, sim, 0.0).sole_bp
						var away := Vector3(maxf(absf(at_b.x) - 0.06, 0.0), at_b.y, maxf(absf(at_b.z - 0.22) - 0.08, 0.0)).length()
						worst = maxf(worst, away)
						check(away < 0.06, "%s %.1f m/s, %.2f s into a push: when he pops the foot is at %s on the board, %.2f m from where it should be" % ["goofy" if goofy else "regular", v, at, at_b, away])
						break
				check(popped, "%.1f m/s, %.2f s into a push: no pop" % [v, at])
	an.queue_free()
