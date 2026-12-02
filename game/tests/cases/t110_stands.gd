extends TestCase
## He stands (the player, Nov 28: "he must be able to stop and stand; whenever I stop him, he just auto-skates again"). Braked to a stop he puts the pushing foot down on the ground beside
## the board and stands on it, the other foot on the board; he looks about and goes from one leg to the other; he pushes off that foot and takes it up to pop; on the spot he swings the
## board round on its rear wheels. Feet on the ground and not in it, the foot that is down stays where it is (2 cm), nothing of him jumps, at 30, 60 and 120 pictures a second, whichever
## foot is in front.

const F := Vector3(0, 0, -1)
var heard: Array = []
const JUMP := 0.040                    # m: further than it would have gone, in a sixtieth of a second


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -300, 200, 80)
	return k


## One ride: `plan` (sim, inp, t, since he stands). Every picture: what is drawn.
func _ride(sim: SkaterSim, goofy: bool, fps: int, secs: float, plan: Callable, speed := 4.0, at := Vector3(0, 0, 20), dir := F, switch := false) -> Array:
	sim.goofy = goofy
	sim.reset(at, dir, speed, 7)
	if switch:
		sim.switched = true
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	heard = []
	an.touched.connect(func(e: Dictionary): heard.append(e))
	var inp := SimInput.new()
	var out: Array = []
	var ticks := 0.0
	var ts := -1.0
	for f in int(secs * fps):
		var t := f / float(fps)
		if sim.stands and ts < 0.0:
			ts = t
		plan.call(sim, inp, t, t - ts if ts >= 0.0 else -1.0)
		ticks += 120.0 / fps
		while ticks >= 1.0:
			ticks -= 1.0
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / fps, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		var back := 1 if an.facing > 0.0 else 0
		var gx := an.global_transform
		var ps: Array = []
		for k in RiderRig.CORE.size():
			ps.append(gx * (an.rig.g[k] as Transform3D).origin)
		var foot: Transform3D = gx * (an.rig.g[RiderRig.LF if back == 0 else RiderRig.RF] as Transform3D)
		var toe: Transform3D = gx * (an.rig.g[RiderRig.LT if back == 0 else RiderRig.RT] as Transform3D)
		out.append({"t": t, "stands": sim.stands, "since": t - ts if ts >= 0.0 else -1.0, "p": ps, "job": an.off_job[back], "down": an.off_job[back] == "stand" and an.planted, "w": an.stand_w,
			"foot": foot.origin, "toe": toe.origin, "low": _low(an, back), "gap": _gap(an, sim, back), "att": an.ft_att[back], "v": sim.vel.length(), "push": sim.push_t, "load": sim.loading, "tip": _tip(an, back), "mine": [RiderRig.LLL, RiderRig.LF, RiderRig.LT] if back == 0 else [RiderRig.RLL, RiderRig.RF, RiderRig.RT], "air": sim.state == SkaterSim.S.AIR,
			"board": an.board.global_transform if an.board != null else Transform3D(), "fwd": sim.fwd, "other": an.ft_att[1 - back], "psi": an.kt_psi, "nose": an.kt_up,
			"hips": gx * (an.rig.g[RiderRig.HIPS] as Transform3D).origin})
	holder.remove_child(an)
	an.free()
	return out


## The end of the shoe.
func _tip(an: RiderAnimator, i: int) -> Vector3:
	var q := (an.global_transform.basis * an.C.basis * Basis(an.foot_q_now[i])).orthonormalized()
	return an.global_transform * (an.C * (an.foot_now[i] as Vector3)) + q * Vector3(0, 0, an.toe_j.z + RiderAnimator.TOE_TIP.x)


## How low the sole is, heel and ball of it (world).
func _low(an: RiderAnimator, i: int) -> Vector2:
	var at: Vector3 = an.global_transform * (an.C * (an.foot_now[i] as Vector3))
	var q := (an.global_transform.basis * an.C.basis * Basis(an.foot_q_now[i])).orthonormalized()
	return Vector2((at + q * Vector3(0, 0, -0.06)).y, (at + q * Vector3(0, 0, 0.09)).y)


## How far heel and ball of it are over the ground under them, along its normal (m).
func _gap(an: RiderAnimator, sim: SkaterSim, i: int) -> Vector2:
	var q := (an.global_transform.basis * an.C.basis * Basis(an.foot_q_now[i])).orthonormalized()
	var at: Vector3 = an.global_transform * (an.C * (an.foot_now[i] as Vector3))
	var out := Vector2.ZERO
	for k in 2:
		var p := at + q * Vector3(0, 0, [-0.06, 0.09][k])
		out[k] = (p - sim.wq.hit_pos).dot(sim.wq.hit_n) if sim.wq.ray(p + sim.up * 0.25, p - sim.up * 0.4) else 9.0
	return out


func _brakes(_s: SkaterSim, inp: SimInput, t: float, since: float) -> void:
	inp.y = -1.0 if t > 0.5 and since < 0.2 else 0.0


## (A foot that is put down or kicked off stops and starts as feet do: that leg's is judged by 0.09.)
func _jumps(who: String, fr: Array, from: int, fps: int, to := 99999) -> void:
	var worst := 0.0
	var tell := ""
	for i in range(maxi(from, 2), mini(fr.size(), to)):
		if fr[i].air or fr[i - 1].air or fr[i - 2].air:
			continue
		for k in RiderRig.CORE.size():
			var a: Vector3 = fr[i - 2].p[k]
			var b: Vector3 = fr[i - 1].p[k]
			var c: Vector3 = fr[i].p[k]
			var d := (c - (b * 2.0 - a)).length() * fps / 60.0 * (0.44 if k in fr[i].mine else 1.0)
			if d > worst:
				worst = d
				tell = "%s at %.2f (stands since %.2f)" % [RiderRig.CORE[k], fr[i].t, fr[i].since]
	info[who + ", furthest from where it was going"] = "%.0f mm, %s" % [worst * 1000.0, tell]
	check(worst <= JUMP, "%s: %s jumps %.0f mm" % [who, tell, worst * 1000.0])


func test_he_stops_and_stands() -> void:
	var sim := await make_sim(_floor())
	for fps: int in [30, 60, 120]:
		for goofy: bool in [false, true]:
			var who := "%s, %d pictures a second" % ["goofy" if goofy else "regular", fps]
			var fr := _ride(sim, goofy, fps, 9.0, _brakes)
			var st := fr.filter(func(f): return f.stands)
			check(st.size() > 4 * fps, "%s: stands for %.1f s" % [who, st.size() / float(fps)])
			if st.size() <= 4 * fps:
				continue
			var down := st.filter(func(f): return f.down)
			check(down.size() > 0 and float(down[0].since) < 0.5, "%s: the foot is down after %.2f s" % [who, down[0].since if not down.is_empty() else -1.0])
			if down.is_empty():
				continue
			var a: Vector3 = down[0].toe
			var far := 0.0
			var deep := 0.0
			var high := 0.0
			for f: Dictionary in down:
				far = maxf(far, (f.toe as Vector3).distance_to(a))
				deep = minf(deep, minf(f.low.x, f.low.y))
				high = maxf(high, maxf(f.low.x, f.low.y))
			info[who] = "the foot is down after %.2f s; goes %.1f mm in %.1f s, %.1f mm in the ground, %.1f over it" % [down[0].since, far * 1000.0, down.size() / float(fps), -deep * 1000.0, high * 1000.0]
			check(far <= 0.02, "%s: the foot that is down goes %.0f mm" % [who, far * 1000.0])
			check(deep >= -0.008 and high <= 0.025, "%s: the sole is %.0f mm in the ground, %.0f over it" % [who, -deep * 1000.0, high * 1000.0])
			check(st.all(func(f): return f.other > 0.9), "%s: the other foot is off the board" % who)
			# (what dragged is down already; what comes down from the board is heard once)
			check(heard.filter(func(e): return e.e == "foot_down").size() <= 1, "%s: a foot comes down %d times" % [who, heard.size()])
			check(heard.filter(func(e): return e.e == "hand_down").is_empty(), "%s: a hand is told to come down" % who)
			# he is no post: the hips go to and fro, and the head
			var xs: Array = st.slice(fps).map(func(f): return f.hips.x)
			check(xs.max() - xs.min() >= 0.05, "%s: his hips go %.0f mm in %.1f s" % [who, 1000.0 * (xs.max() - xs.min()), st.size() / float(fps)])
			_jumps(who, fr, fr.find(st[0]) - fps / 2, fps)


func test_he_pushes_off_it() -> void:
	var sim := await make_sim(_floor())
	for fps: int in [30, 60, 120]:
		for goofy: bool in [false, true]:
			var who := "%s, %d pictures a second, pushes" % ["goofy" if goofy else "regular", fps]
			var fr := _ride(sim, goofy, fps, 6.5, func(s: SkaterSim, inp: SimInput, t: float, since: float):
				_brakes(s, inp, t, since)
				inp.push = since > 1.5)
			var go := -1
			for i in fr.size():
				if fr[i].since > 1.0 and fr[i].push >= 0.0:
					go = i
					break
			check(go > 0, who + ": no push")
			if go < 0:
				continue
			# the foot that was down stays there until it has pushed
			var a: Vector3 = fr[go - 1].tip
			var far := 0.0
			var n := 0
			for i in range(go, mini(fr.size(), go + int(0.6 * fps))):
				if fr[i].push < 0.0 or fr[i].push > 0.20:
					break
				far = maxf(far, Vector2(fr[i].tip.x - a.x, fr[i].tip.z - a.z).length())
				n += 1
			info[who] = "the toes go %.0f mm in the first %.2f s of it" % [far * 1000.0, n / float(fps)]
			check(far <= 0.02, "%s: the toes go %.0f mm before they push" % [who, far * 1000.0])
			check(fr[-1].v > 1.2, "%s: %.1f m/s in the end" % [who, fr[-1].v])
			_jumps(who, fr, go - 3, fps, go + fps * 2 / 3)


func test_he_takes_it_up_to_pop() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		var who := "%s, pops" % ["goofy" if goofy else "regular"]
		var fr := _ride(sim, goofy, 60, 5.5, func(s: SkaterSim, inp: SimInput, t: float, since: float):
			_brakes(s, inp, t, since)
			inp.pop = since > 1.5 and since < 1.8)
		var go := -1
		var on := -1
		for i in fr.size():
			if go < 0 and fr[i].load:
				go = i
			if go >= 0 and on < 0 and fr[i].att > 0.95:
				on = i
		check(go > 0 and on > 0, who + ": no crouch, or no foot on the board")
		if go > 0 and on > 0:
			info[who] = "on the board %.2f s after the press" % ((on - go) / 60.0)
			check((on - go) / 60.0 <= 0.20, "%s: the foot is on the board %.2f s after the press" % [who, (on - go) / 60.0])
			_jumps(who, fr, go - 3, 60, go + 18)


func test_he_turns_on_the_spot_in_swings() -> void:
	var sim := await make_sim(_floor())
	for dir: float in [-1.0, 1.0]:
		for goofy: bool in [false, true]:
			var who := "%s, round to the %s" % ["goofy" if goofy else "regular", "left" if dir < 0.0 else "right"]
			var fr := _ride(sim, goofy, 60, 7.5, func(s: SkaterSim, inp: SimInput, t: float, since: float):
				_brakes(s, inp, t, since)
				inp.x = dir if since > 1.5 and since < 2.8 else 0.0)
			var tn := fr.filter(func(f): return f.since > 1.5 and f.since < 3.4)
			check(tn.size() > 60, who + ": does not stand")
			if tn.size() <= 60:
				continue
			# in strides: up and down with the nose, two to four of them in the 180 degrees
			var ups := 0
			for i in range(1, tn.size()):
				if tn[i].nose > 0.5 and tn[i - 1].nose <= 0.5:
					ups += 1
			var off := 0.0
			var lag := 0.0
			for f: Dictionary in tn:
				lag = maxf(lag, absf(rad_to_deg(f.psi)))
				off = maxf(off, ((f.board as Transform3D).origin - (tn[0].board as Transform3D).origin).length())
			info[who] = "%d swings, the board up to %.0f degrees from where it is, its middle %.2f m away; the foot down again %.2f s after" % [ups, lag, off, _first_down(fr, 2.8)]
			check(ups >= 2 and ups <= 4, "%s: %d swings" % [who, ups])
			check(lag <= 45.0, "%s: the board is %.0f degrees from where it is" % [who, lag])
			check(off <= 0.30, "%s: the board's middle goes %.2f m away" % [who, off])
			var feet := heard.filter(func(e): return e.e == "foot_down")
			check(feet.size() >= 1 and feet.size() <= 2 and float(feet[-1].v) >= 0.2 and float(feet[-1].v) < 2.5, "%s: after the turn a foot comes down %d times (%s)" % [who, feet.size(), feet])
			check(_first_down(fr, 2.8) < 1.2, "%s: the foot is not down again after %.2f s" % [who, _first_down(fr, 2.8)])
			_jumps(who, fr, 120, 60)


func _first_down(fr: Array, from: float) -> float:
	for f: Dictionary in fr:
		if f.since > from and f.down:
			return f.since - from
	return 99.0


## Elsewhere than on the flat with room about him: on a slope, switch, before and beside a wall, beside a kerb, with a truck out over an edge.
func test_he_stands_elsewhere() -> void:
	var k := _floor()
	for i in 2:
		k.bank("concrete", Vector3(60 + 40 * i, 0, 0), F, 16.0, [1.0, 2.0][i], [3.0, 6.0][i], 0.0)
	k.box("granite", Vector3(-70, 0, -2), Vector3(-50, 3, 0), false)
	k.box("granite", Vector3(-99.6, 0, -40), Vector3(-97, 3, 20), false)
	k.box("granite", Vector3(-139.7, 0, -40), Vector3(-137, 0.14, 20), false)
	k.box("granite", Vector3(-170, 0, -40), Vector3(-160, 0.2, 0), false)
	var sim := await make_sim(k)
	var R := Vector3(1, 0, 0)
	for c: Array in [["3 degrees, up it", Vector3(60, 0, 6), F, 4.2, false, true], ["6 degrees, up it", Vector3(100, 0, 6), F, 5.0, false, true], ["6 degrees, across", Vector3(93, 0.9, -8.6), R, 2.6, false, true], ["switch", Vector3(0, 0, 20), F, 4.0, true, true],
			["before a wall", Vector3(-60, 0, 5.0), F, 3.4, false, true], ["a wall beside his toes", Vector3(-100, 0, 14), F, 4.0, false, false], ["a kerb beside his toes", Vector3(-140, 0, 14), F, 4.0, false, false],
			["over an edge", Vector3(-165, 0.2, -8), -F, 2.4, false, true]]:
		for goofy: bool in [false, true]:
			if goofy and String(c[0]).contains("toes"):
				continue
			var who := "%s, %s" % [c[0], "goofy" if goofy else "regular"]
			var fr := _ride(sim, goofy, 60, 7.0, func(_s: SkaterSim, inp: SimInput, t: float, since: float):
				inp.y = -1.0 if t > 0.15 and since < 0.2 else 0.0, c[3], c[1], c[2], c[4])
			var st := fr.filter(func(f): return f.stands)
			check(st.size() > 120, "%s: stands for %.1f s" % [who, st.size() / 60.0])
			if st.size() <= 120:
				continue
			var down := st.filter(func(f): return f.down)
			info[who] = "stands %.1f s, the foot down %.1f s" % [st.size() / 60.0, down.size() / 60.0]
			if c[5]:
				check(down.size() > 60, "%s: the foot is down for %.1f s" % [who, down.size() / 60.0])
			else:
				check(down.is_empty(), "%s: the foot is down where there is no room for it" % who)
				check(st.slice(60).all(func(f): return f.att > 0.9), "%s: the foot is not on the board" % who)
			var far := 0.0
			var deep := 0.0
			var high := 0.0
			for i in range(1, fr.size()):
				if not (fr[i].down and fr[i - 1].down):
					continue
				far = maxf(far, (fr[i].toe as Vector3).distance_to(fr[i - 1].toe))
				deep = minf(deep, minf(fr[i].gap.x, fr[i].gap.y))
				high = maxf(high, maxf(fr[i].gap.x, fr[i].gap.y))
			if not down.is_empty():
				info[who] += "; %.1f mm in a picture, %.1f mm in the ground, %.1f over it" % [far * 1000.0, -deep * 1000.0, high * 1000.0]
				check(far <= 0.004, "%s: the foot that is down goes %.0f mm in a picture" % [who, far * 1000.0])
				check(deep >= -0.012 and high <= 0.03, "%s: the sole is %.0f mm in the ground, %.0f over it" % [who, -deep * 1000.0, high * 1000.0])
			_jumps(who, fr, fr.find(st[0]) - 20, 60)


## A hand that meets a wall is told to the sound, once each time; rolling, pushing, carving and popping on open ground none is.
func test_a_hand_that_comes_down_is_told() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -300, 200, 80)
	k.box("granite", Vector3(-5, 0, -6), Vector3(5, 2.5, -5), false)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for sp: float in [3.4, 4.4]:
			_ride(sim, goofy, 60, 3.2, func(s: SkaterSim, _i: SimInput, _t: float, _q: float): s.push_rest = 9.0, sp, Vector3.ZERO)
			var told := heard.filter(func(e): return e.e == "hand_down")
			var who := "%s, %.1f m/s into a wall" % ["goofy" if goofy else "regular", sp]
			info[who] = "%d: %s" % [told.size(), told.map(func(e): return snappedf(e.v, 0.01))]
			check(told.size() >= 1 and told.size() <= 3, "%s: a hand is told %d times" % [who, told.size()])
		_ride(sim, goofy, 60, 9.0, func(_s: SkaterSim, inp: SimInput, t: float, _q: float):
			inp.x = 1.0 if t > 2.0 and t < 3.0 else (-1.0 if t > 3.0 and t < 4.0 else 0.0)
			inp.pop = t > 5.0 and t < 5.4 or t > 7.0 and t < 7.1, 4.0, Vector3(60, 0, 40))
		check(heard.filter(func(e): return e.e == "hand_down").is_empty(), "%s: a hand is told on open ground: %s" % ["goofy" if goofy else "regular", heard])
