extends TestCase
## Three blind judges of the final pairs of round 4 (rounds/05/briefs/judges_on_our_movement.md) on our long grinds and manuals: "the same arm loop about every 0.9 s", "a hand over the face about every 0.9 s: 1.2, 1.8,
## 2.7, 3.2", "the same stand-and-crouch cycle about once a second, reads as a loop", "legs frozen in the same stance". What he does on an edge and on two wheels is laid against itself so many tenths of a second later: hands
## under the shoulders, hips over the board, knees, the tip of the shoulders, all of them together. Nothing that is fought for comes back like that: the likeness stays under LIKE at every shift from 0.55 to 1.7 s.
## (Likeness: the mean over the channels, each less its mean and over its deviation, of their correlation. A sine is 1; what comes back with half of its width the same is 0.5.)

const A := preload("res://tests/air_audit.gd")
const GRINDS := [["5050", 0, 0], ["5-0", 0, -1], ["smith", 1, -1], ["crook", -1, 1], ["board", 1, 0], ["lip", -1, 0], ["noseslide", 1, 1], ["tailslide", -1, -1]]
const LIKE := 0.30                      # (0.32 to 0.51 at 0.75 to 0.82 s in the eight grinds when the judges saw them: under the least of those; nothing that goes to and fro about once a second is under 0.2 in seven seconds)
const CH := ["whs_f", "whs_b", "hip", "knee_f", "knee_b", "chest_out"]


static func likeness(ch: Dictionary) -> Array:
	var best := -1.0
	var at := 0.0
	for lag in range(33, 103, 2):
		var sum := 0.0
		for k: String in ch:
			var v: Array = ch[k]
			var m := 0.0
			for x in v:
				m += x
			m /= v.size()
			var d := 0.0
			for x in v:
				d += (x - m) * (x - m)
			d /= v.size()
			var c := 0.0
			for i in v.size() - lag:
				c += (v[i] - m) * (v[i + lag] - m)
			sum += c / (v.size() - lag) / maxf(d, 1e-9)
		sum /= ch.size()
		if sum > best:
			best = sum
			at = lag / 60.0
	return [best, at]


func test_a_long_grind_is_no_loop() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.rail("steel", PackedVector3Array([Vector3(40.0, 0.42, 1), Vector3(40.0, 0.42, -78)]))
	var sim := await make_sim(k)
	var n := 0
	for g: Array in GRINDS:
		var goofy := n % 2 == 1
		n += 1
		var sc: Array = [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.02, "x", float(g[1])], [1.02, "y", float(g[2])], [1.51, "x", 0.0], [1.51, "y", 0.0], [11.0, "lock", false]]
		var at := A.start_for(sim.wq, sim.edges, Vector3(39.35, 0, 9.0), 4.0, 6.5, sc, String(g[0]).replace("5-0", "50"), goofy)
		# (a player who sees it lean a tenth of a second ago and holds against it)
		var past: Array = []
		var brain := func(s: SkaterSim, inp: SimInput) -> void:
			s.push_rest = 9.0
			if s.state == SkaterSim.S.GRIND and s.grind_t > 0.5:
				past.append(s.bal + 0.30 * s.bal_v)
				var q: float = past[maxi(0, past.size() - 13)]
				inp.x = 0.0 if absf(q) < 0.10 else -signf(q)
		var r := A.play(holder, sim.wq, sim.edges, at, 4.0, 6.5, 9.0, sc, goofy, false, Callable(), brain)
		var fr: Array = r.frames.filter(func(f): return f.st == SkaterSim.S.GRIND).slice(54)
		var nm := "%s%s" % [g[0], " goofy" if goofy else ""]
		check(fr.size() > 240, "%s: only %d pictures of it" % [nm, fr.size()])
		if fr.size() < 200:
			continue
		var ch := {}
		for c: String in CH:
			var v: Array = []
			for f: Dictionary in fr:
				v.append(float(f[c]))
			ch[c] = v
		var l := likeness(ch)
		info[nm] = "%.1f s: like itself by %.2f at the most, %.2f s later" % [fr.size() / 60.0, l[0], l[1]]
		check(float(l[0]) <= LIKE, "%s: what he does comes back: like itself by %.2f, %.2f s later (%.2f)" % [nm, l[0], l[1], LIKE])


func test_a_long_manual_is_no_loop() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for nose: bool in [false, true]:
			var me := SkaterSim.new()
			me.setup(sim.wq, sim.edges)
			me.goofy = goofy
			me.reset(Vector3(0, 0, 40), Vector3(0, 0, -1), 7.0, 7)
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(me, Hero.build())
			an.teleport()
			var inp := SimInput.new()
			var past: Array = []
			var ch := {}
			for c: String in ["hl", "hr", "hip", "tip", "side", "fore"]:
				ch[c] = []
			for f in 560:
				if f == 30:
					inp.y = 1.0 if nose else 0.0
				if f == 31:
					inp.lock = true
				if f == 36:
					inp.y = 0.0
				if me.manual != 0 and me.manual_t > 0.12:
					past.append(me.bal + 0.30 * me.bal_v)
					var q: float = past[maxi(0, past.size() - 7)]
					inp.y = (0.0 if absf(q) < 0.10 else signf(q)) * float(me.manual)
				for i in 2:
					me.push_rest = 9.0
					me.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in me.events:
						an.on_event(e)
					me.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if me.manual == 0 or me.manual_t < 0.9:
					continue
				var gx := an.global_transform
				var P := func(j: int) -> Vector3: return gx * (an.rig.g[j] as Transform3D).origin
				var sh: Vector3 = 0.5 * (P.call(RiderRig.LUA) + P.call(RiderRig.RUA))
				var ank: Vector3 = 0.5 * (P.call(RiderRig.LF) + P.call(RiderRig.RF))
				var put := {"hl": (P.call(RiderRig.LH) as Vector3).y - sh.y, "hr": (P.call(RiderRig.RH) as Vector3).y - sh.y, "hip": (P.call(RiderRig.HIPS) as Vector3).y - ank.y, "tip": (P.call(RiderRig.LUA) as Vector3).y - (P.call(RiderRig.RUA) as Vector3).y,
					"side": ((P.call(RiderRig.HIPS) as Vector3) - ank).x, "fore": ((P.call(RiderRig.HIPS) as Vector3) - ank).z}
				for c: String in put:
					(ch[c] as Array).append(float(put[c]))
			an.queue_free()
			var nm := ("nose manual" if nose else "manual") + (" goofy" if goofy else "")
			var sz: int = (ch.hl as Array).size()
			check(sz > 240, "%s: only %d pictures of it" % [nm, sz])
			if sz < 200:
				continue
			var l := likeness(ch)
			info[nm] = "%.1f s: like itself by %.2f at the most, %.2f s later" % [sz / 60.0, l[0], l[1]]
			check(float(l[0]) <= LIKE, "%s: what he does comes back: like itself by %.2f, %.2f s later (%.2f)" % [nm, l[0], l[1], LIKE])
