extends TestCase
## The body on an edge. The rehearsal's player: "legs and hips do not change for 30 frames on end, only the arms do".
## People (tools/anim/edges_people.py, seven cuts long enough of 13, in windows of 0.4 s): both knees together change by 10 to 82 degrees at the least and
## 12 to 82 in the middle (along an edge 34, 38, 44, 44, 82; long boardslides 12, 15); hips go 15 to 213 mm up and down at the least, 39 to 221 in the middle.

const A := preload("res://tests/air_audit.gd")
const GRINDS := [["5050", 0, 0], ["5-0", 0, -1], ["nose", 0, 1], ["smith", 1, -1], ["crook", -1, 1], ["board", 1, 0], ["lip", -1, 0], ["noseslide", 1, 1], ["tailslide", -1, -1]]
const ACROSS := ["board", "lip", "noseslide", "tailslide"]
const WIN := 24                        # pictures: 0.4 s


func _place() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.box("granite", Vector3(20.0, 0, -26), Vector3(20.6, 0.42, 1), true)
	k.rail("steel", PackedVector3Array([Vector3(40.0, 0.42, 1), Vector3(40.0, 0.42, -26)]))
	return await make_sim(k)


func _grinds(sim: SkaterSim, bar: bool) -> Dictionary:
	var out := {}
	var n := 0
	for g: Array in GRINDS:
		var goofy := (n % 2 == 1) != bar
		n += 1
		var sc: Array = [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.02, "x", float(g[1])], [1.02, "y", float(g[2])], [1.51, "x", 0.0], [1.51, "y", 0.0], [3.4, "lock", false]]
		var from := A.start_for(sim.wq, sim.edges, Vector3(39.35 if bar else 19.35, 0, 9.0), 4.0, 6.5, sc, String(g[0]).replace("5-0", "50"), goofy)
		var r := A.play(holder, sim.wq, sim.edges, from, 4.0, 6.5, 3.3, sc, goofy, false, Callable(), A.no_push)
		var fr: Array = r.frames.filter(func(f): return f.st == SkaterSim.S.GRIND)
		# (from 0.13 s after the lock to 0.07 s before the end)
		out["%s%s%s" % [g[0], " on a bar" if bar else "", " goofy" if goofy else ""]] = [g[0], fr.slice(8, fr.size() - 4)]
	return out


func test_his_legs_work_in_every_grind() -> void:
	var sim := await _place()
	for bar: bool in [false, true]:
		var all := _grinds(sim, bar)
		for nm: String in all:
			var type: String = all[nm][0]
			var fr: Array = all[nm][1]
			check(fr.size() > 60, "%s: only %d pictures of it" % [nm, fr.size()])
			if fr.size() < 40:
				continue
			var rk: Array = []
			var rh: Array = []
			for i in fr.size() - WIN:
				var w: Array = fr.slice(i, i + WIN + 1)
				rk.append(A.most(w, "knee_f") - A.least(w, "knee_f") + A.most(w, "knee_b") - A.least(w, "knee_b"))
				rh.append((A.most(w, "hip") - A.least(w, "hip")) * 1000.0)
			rk.sort()
			rh.sort()
			info[nm] = "%.2f s: knees %.0f and %.0f deg in 0.4 s, hips %.0f and %.0f mm" % [fr.size() / 60.0, rk[0], rk[rk.size() / 2], rh[0], rh[rh.size() / 2]]
			check(rk[0] >= 10.0, "%s: knees change by %.0f degrees in 0.4 s" % [nm, rk[0]])
			check(rk[rk.size() / 2] >= (18.0 if type in ACROSS else 26.0), "%s: knees change by %.0f degrees in the middle 0.4 s" % [nm, rk[rk.size() / 2]])
			check(rh[0] >= 15.0, "%s: hips go %.0f mm up and down in 0.4 s" % [nm, rh[0]])
			check(rh[rh.size() / 2] >= 40.0, "%s: hips go %.0f mm up and down in the middle 0.4 s" % [nm, rh[rh.size() / 2]])


## A kinked rail ("turns him 40 degrees in 8 to 12 pictures: too fast for a body"): the board goes round the corner in a tenth of a second, as it has to; whoever
## stands on it sees it coming, turns head and shoulders into it and follows with the hips. The hips: at most 170 degrees a
## second (over four pictures; 187 to 246 before), the shoulders no more than they do on the straight part; the face begins before the board.
func test_a_kink_turns_the_board_first_looked_at_then_him() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	for s: float in [-1.0, 1.0]:
		var x := 10.0 * s
		var d := Vector3(sin(deg_to_rad(35.0 * s)), 0, -cos(deg_to_rad(35.0 * s)))
		k.rail("steel", PackedVector3Array([Vector3(x, 0.45, 2), Vector3(x, 0.45, -5), Vector3(x, 0.45, -5) + d * 7.0]), 0.025, false)
	var sim := await make_sim(k)
	for s: float in [-1.0, 1.0]:
		for lock: Array in [["5050", 0, 0]]:
			for goofy: bool in [false, true]:
				var nm := "%s, %s%s" % [lock[0], "left" if s < 0.0 else "right", ", goofy" if goofy else ""]
				var me := SkaterSim.new()
				me.setup(sim.wq, sim.edges)
				me.goofy = goofy
				me.reset(Vector3(10.0 * s, 0, 1.8), Vector3(0, 0, -1), 4.6)
				me.pos = Vector3(10.0 * s, 0.53, 1.8)
				me.state = SkaterSim.S.AIR
				me.vel = Vector3(0, -0.5, -4.6)
				me.air_t = 0.3
				me.takeoff_kind = "roll"
				me.takeoff_pos = me.pos
				var an := RiderAnimator.new()
				holder.add_child(an)
				an.setup(me, Hero.build())
				an.teleport()
				var inp := SimInput.new()
				inp.set("lock", true)
				inp.set("x", float(lock[1]))
				inp.set("y", float(lock[2]))
				var rows: Array = []
				for f in 170:
					if f == 14:
						inp.set("x", 0.0)
						inp.set("y", 0.0)
					for i in 2:
						me.tick(inp, 1.0 / 120.0)
						an.record_tick()
						for e in me.events:
							an.on_event(e)
						me.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if me.state != SkaterSim.S.GRIND:
						if rows.size() > 20:
							break
						continue
					var G := an.global_transform
					var hips := G.basis * (an.rig.g[RiderRig.LUL].origin - an.rig.g[RiderRig.RUL].origin)
					var sho := G.basis * (an.rig.g[RiderRig.LUA].origin - an.rig.g[RiderRig.RUA].origin)
					var face: Vector3 = G.basis * ((an.rig.g[RiderRig.HEAD] as Transform3D).basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse() * Vector3.BACK)
					rows.append([me.pos.z, rad_to_deg(atan2(hips.x, hips.z)), rad_to_deg(atan2(sho.x, sho.z)), rad_to_deg(atan2(face.x, -face.z)), rad_to_deg(atan2(me.fwd.x, -me.fwd.z))])
				holder.remove_child(an)
				an.free()
				var corner := -1
				for i in rows.size():
					if float(rows[i][0]) < -5.0 and corner < 0:
						corner = i
				check(corner > 30 and rows.size() > corner + 35, "%s: no long grind round the corner (%d, %d)" % [nm, corner, rows.size()])
				if corner < 30 or rows.size() < corner + 30:
					continue
				for c: Array in [["hips", 1, 170.0], ["chest", 2, 170.0]]:
					# (what the corner does to him, less what he does anyway: the turn of it, smoothed over four pictures)
					var a: Array = [0.0]
					for i in range(1, rows.size()):
						a.append(float(a[-1]) + wrapf(float(rows[i][c[1]]) - float(rows[i - 1][c[1]]), -180.0, 180.0))
					var fast := 0.0
					for i in range(corner - 24, mini(corner + 30, rows.size() - 4)):
						fast = maxf(fast, absf(float(a[i + 4]) - float(a[i])) * 15.0)
					var plain := 0.0
					for i in range(12, corner - 34):
						plain = maxf(plain, absf(float(a[i + 4]) - float(a[i])) * 15.0)
					info["%s %s" % [nm, c[0]]] = [snappedf(fast, 1.0), snappedf(plain, 1.0)]
					# (the shoulders work for the balance on the straight part as well, up to 204: the corner adds nothing to that)
					check(fast <= maxf(float(c[2]), 1.10 * plain if c[0] == "chest" else 0.0), "%s: the %s turn %.0f degrees a second" % [nm, c[0], fast])
				var b: Array = [0.0]
				var h: Array = [0.0]
				for i in range(1, rows.size()):
					b.append(float(b[-1]) + wrapf(float(rows[i][4]) - float(rows[i - 1][4]), -180.0, 180.0))
					h.append(float(h[-1]) + wrapf(float(rows[i][3]) - float(rows[i - 1][3]), -180.0, 180.0))
				# (which way: to the same side as the board has turned a third of a second later)
				var to := signf(float(b[corner + 20]) - float(b[corner - 10]))
				var early := (float(h[corner]) - float(h[corner - 20])) * to
				info["%s face" % nm] = "%.0f degrees into it as the board gets there" % early
				check(early > 6.0, "%s: the face has turned %.0f degrees into it as the board gets to the corner" % [nm, early])


## A rail that goes down and flat again (critic of round 2: "on the kinked rail he goes over every kink without a knee"). Over eight starts of his own legs' clock, which go up and down by
## themselves through 42 degrees and come out in the mean: how far the knees give where it comes up flat. Nobody was tracked on a kink, so the limit is not a person's: it stands between what
## it was (19 degrees at 6 m/s, both stances) and what it is (27), and only keeps that. Where the rail drops away nothing is judged: the legs let the board go as they did (hips 7 to 8 cm).
func test_the_knees_answer_a_kink() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 1.30, 5), Vector3(0, 1.30, -3), Vector3(0, 0.30, -6), Vector3(0, 0.30, -14)]), 0.025, false)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for v: float in [6.0, 7.5]:
			var nm := "%.1f m/s%s" % [v, " goofy" if goofy else ""]
			# (his legs go up and down on their own, 42 degrees: over eight starts of their clock that comes out, what the kink does stays)
			var sums := {}                  # place on the rail (z, in tenths): [hips over the board, knees, count]
			for n in 8:
				var me := SkaterSim.new()
				me.setup(sim.wq, sim.edges)
				me.goofy = goofy
				me.reset(Vector3(0, 0, 4.9), Vector3(0, 0, -1), v)
				me.pos = Vector3(0, 1.38, 4.9)
				me.state = SkaterSim.S.AIR
				me.vel = Vector3(0, -0.5, -v)
				me.air_t = 0.3
				me.takeoff_kind = "roll"
				me.takeoff_pos = me.pos
				var an := RiderAnimator.new()
				holder.add_child(an)
				an.setup(me, Hero.build())
				an.teleport()
				an.t = 0.37 * n
				var inp := SimInput.new()
				inp.set("lock", true)
				for f in 170:
					for i in 2:
						me.push_rest = 9.0
						me.tick(inp, 1.0 / 120.0)
						an.record_tick()
						for e in me.events:
							an.on_event(e)
						me.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if me.state != SkaterSim.S.GRIND:
						if f > 40:
							break
						continue
					var hip: float = (an.global_transform * ((an.rig.g[RiderRig.LUL] as Transform3D).origin + (an.rig.g[RiderRig.RUL] as Transform3D).origin) * 0.5).y - me.pos.y
					var kn := 0.0
					for s: int in 2:
						var a := an.rig.g[RiderRig.LUL if s == 0 else RiderRig.RUL].origin
						var b := an.rig.g[RiderRig.LLL if s == 0 else RiderRig.RLL].origin
						var c := an.rig.g[RiderRig.LF if s == 0 else RiderRig.RF].origin
						kn += rad_to_deg((a - b).angle_to(c - b)) * 0.5
					var key := roundi(me.pos.z * 10.0)
					if not sums.has(key):
						sums[key] = [0.0, 0.0, 0]
					sums[key][0] += hip
					sums[key][1] += kn
					sums[key][2] += 1
				holder.remove_child(an)
				an.free()
			var mean := func(z0: float, z1: float, what: int) -> float:
				var sum := 0.0
				var cnt := 0
				for key: int in sums:
					var z := key * 0.1
					if z <= z0 and z >= z1:
						sum += float(sums[key][what])
						cnt += int(sums[key][2])
				return sum / maxf(cnt, 1)
			check(sums.size() > 100, "%s: the rail is hardly ridden (%d places)" % [nm, sums.size()])
			# (before a kink, at it, after it: the hips over the board)
			var plain := [mean.call(1.2, -0.4, 0), mean.call(1.2, -0.4, 1)]
			var drop := [mean.call(-2.6, -2.9, 0), mean.call(-3.25, -4.4, 0), mean.call(-2.6, -2.9, 1), mean.call(-3.25, -4.4, 1)]
			var out_ := [mean.call(-5.6, -5.9, 0), mean.call(-6.2, -7.4, 0), mean.call(-5.6, -5.9, 1), mean.call(-6.2, -7.4, 1)]
			info[nm] = "hips over the board: before a kink down %.3f, after it %.3f m (plain %.3f); before a kink up %.3f, after it %.3f m; knees %.0f to %.0f, %.0f to %.0f (plain %.0f)" % [drop[0], drop[1], plain[0], out_[0], out_[1], drop[2], drop[3], out_[2], out_[3], plain[1]]
			if v < 7.0:
				check(float(out_[2]) - float(out_[3]) >= 22.0, "%s: the knees give %.0f degrees where the rail comes up flat (19 before, 27 now)" % [nm, out_[2] - out_[3]])


## His arms. Tracked people have them up on an edge (tools/anim/arms_on_edges.py, ten short cuts: wrists half a metre over the hips), and until Nov 27 this test held ours up there. Ryan, who
## played it: "him riding around with his arms floating up just looks awkward. I just don't think that people really skate like that." So what is asked of them now is that they are low, at
## the waist, under the shoulders by a hand's length and more, and that they work; none of it is held out.
func test_his_arms_are_low_and_work_on_an_edge() -> void:
	var sim := await _place()
	var all := _grinds(sim, false)
	# (from where he gets on; filmed bodies hold them out there)
	var bars := _grinds(sim, true)
	bars.merge(all)
	for nm: String in bars:
		for k: String in ["f", "b"]:
			var run := 0
			var most := 0
			for o: Dictionary in bars[nm][1]:
				run = run + 1 if float(o["elb_" + k]) > 148.0 and absf(float(o["uaw_" + k])) < 22.0 and absf((o["wri_" + k] as Vector3).y - float(o.hipw) - 0.52) < 0.14 else 0
				most = maxi(most, run)
			if most > 5:
				info["out %s %s" % [nm, k]] = most
			# (and none of them stands still: people's wrists go 0.16 to 0.66 m up and down in any 0.4 s of it, in the middle 0.33; their elbows change by 22 to 117 degrees)
			var rw: Array = []
			var re: Array = []
			var fs: Array = bars[nm][1]
			for i in fs.size() - WIN:
				var ws: Array = fs.slice(i, i + WIN + 1).map(func(o): return (o["wri_" + k] as Vector3).y - float(o.hipw))
				rw.append(float(ws.max()) - float(ws.min()))
				re.append(A.most(fs.slice(i, i + WIN + 1), "elb_" + k) - A.least(fs.slice(i, i + WIN + 1), "elb_" + k))
			rw.sort()
			re.sort()
			info["moves %s %s" % [nm, k]] = "wrist %.2f %.2f elbow %.0f" % [rw[0], rw[rw.size() / 2], re[re.size() / 2]]
			check(rw[0] >= 0.06, "%s: the %s hand goes %.2f m up and down in 0.4 s" % [nm, k, rw[0]])
			check(rw[rw.size() / 2] >= 0.20, "%s: the %s hand goes %.2f m up and down in the middle 0.4 s" % [nm, k, rw[rw.size() / 2]])
			check(re[re.size() / 2] >= 20.0, "%s: the %s elbow changes by %.0f degrees in the middle 0.4 s" % [nm, k, re[re.size() / 2]])
			check(most <= 9, "%s: the %s arm straight out at the shoulder for %.2f s" % [nm, "front" if k == "f" else "back", most / 60.0])
	for nm: String in all:
		var fr: Array = (all[nm][1] as Array).slice(14)
		if fr.size() < 40:
			continue
		var mid := func(f: Callable) -> float:
			var v: Array = fr.map(f)
			v.sort()
			return v[v.size() / 2]
		var txt := ""
		for k: String in ["f", "b"]:
			var up: float = mid.call(func(o): return o["uaw_" + k])
			var wr: float = mid.call(func(o): return (o["wri_" + k] as Vector3).y - float(o.hipw))
			var el: float = mid.call(func(o): return o["elb_" + k])
			var flat := fr.filter(func(o): return float(o["elb_" + k]) > 158.0 and absf(float(o["uaw_" + k])) < 20.0).size() / float(fr.size())
			txt += "%s: upper %.0f wrist %.2f elbow %.0f level %.0f %%  " % [k, up, wr, el, flat * 100.0]
			var high := fr.filter(func(o): return float(o["uaw_" + k]) > -14.0).size() / float(fr.size())
			var hand: Array = fr.map(func(o): return float(o["whs_" + k]))
			hand.sort()
			txt += "hand %.2f under the shoulder (%.2f in the highest tenth)  " % [-hand[hand.size() / 2], -hand[int(0.9 * (hand.size() - 1))]]
			check(up <= -28.0, "%s: the %s upper arm is held out (%.0f degrees over the level)" % [nm, "front" if k == "f" else "back", up])
			check(high <= 0.12, "%s: the %s upper arm is up for %.0f %% of it" % [nm, "front" if k == "f" else "back", high * 100.0])
			check(float(hand[hand.size() / 2]) <= -0.18, "%s: the %s hand is %.2f m under its shoulder" % [nm, "front" if k == "f" else "back", -hand[hand.size() / 2]])
			check(wr >= -0.12, "%s: the %s arm hangs like a rope: the hand %.2f m over the hips" % [nm, "front" if k == "f" else "back", wr])
			check(flat < 0.12, "%s: the %s arm is straight and level for %.0f %% of it" % [nm, "front" if k == "f" else "back", flat * 100.0])
		# (whoever looks from behind has to see which it is: people's boards are tipped 11 to 37 degrees in a 5-0, 24 in a nosegrind, 24 and 33 in a crook)
		if all[nm][0] in ["5-0", "nose", "crook"]:
			var tip: float = mid.call(func(o): return rad_to_deg(acos(clampf(float(o.board_up), -1.0, 1.0))))
			txt += "board %.0f  " % tip
			check(tip >= 17.0, "%s: the board is tipped %.0f degrees" % [nm, tip])
		info[nm] = txt + "chest %.0f %.0f" % [mid.call(func(o): return o.chest_out), mid.call(func(o): return o.chest_fwd)]
