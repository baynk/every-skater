extends TestCase
## The pairs of round 2 (rounds/02/pairs/verdict.md): "an upper body that works on rails and ledges: the pose on a rail must change at least every second (arms up, down, twist, knees),
## instead of 3-4 s of one shape (ours p03 3.6-7.3)". In every second of a grind the trunk goes through 12 degrees at the least (people within 0.4 s, tools/anim/edges_people.py: 14, 14, 14,
## 32 along an edge, 4 to 8 at the least and 10 to 19 in the middle of long boardslides), the line of the shoulders tips through 12, and a hand goes 0.15 m up or down against its shoulder.

const A := preload("res://tests/air_audit.gd")
const GRINDS := [["5050", 0, 0], ["5-0", 0, -1], ["smith", 1, -1], ["crook", -1, 1], ["board", 1, 0], ["lip", -1, 0], ["noseslide", 1, 1], ["tailslide", -1, -1]]


func test_the_upper_body_works_on_an_edge() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.rail("steel", PackedVector3Array([Vector3(40.0, 0.42, 1), Vector3(40.0, 0.42, -40)]))
	var sim := await make_sim(k)
	var n := 0
	for g: Array in GRINDS:
		for from: float in [0.0, 1.3]:
			var goofy := n % 2 == 1
			n += 1
			var sc: Array = [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.02, "x", float(g[1])], [1.02, "y", float(g[2])], [1.51, "x", 0.0], [1.51, "y", 0.0], [6.4, "lock", false]]
			var at := A.start_for(sim.wq, sim.edges, Vector3(39.35, 0, 9.0 + from), 4.0, 6.5, sc, String(g[0]).replace("5-0", "50"), goofy)
			var r := A.play(holder, sim.wq, sim.edges, at, 4.0, 6.5, 5.6, sc, goofy, false, Callable(), A.no_push)
			var fr: Array = r.frames.filter(func(f): return f.st == SkaterSim.S.GRIND).slice(24)
			var nm := "%s%s" % [g[0], " goofy" if goofy else ""]
			if fr.size() < 90:
				info[nm + " short"] = fr.size()
				continue
			var tr: Array = []
			var sh: Array = []
			var ha: Array = []
			for i in range(0, fr.size() - 60, 3):
				var w: Array = fr.slice(i, i + 61)
				var most := 0.0
				for a in range(0, 61, 4):
					for b in range(a + 4, 61, 4):
						most = maxf(most, rad_to_deg((w[a].trunk as Vector3).angle_to(w[b].trunk)))
				tr.append(most)
				sh.append(A.most(w, "chest_out") - A.least(w, "chest_out"))
				ha.append(maxf(A.most(w, "whs_f") - A.least(w, "whs_f"), A.most(w, "whs_b") - A.least(w, "whs_b")))
			tr.sort()
			sh.sort()
			ha.sort()
			info["%s %.1f" % [nm, from]] = "%.1f s: in a second the trunk %.0f (least) %.0f, shoulders tip %.0f %.0f, a hand %.2f %.2f m" % [fr.size() / 60.0, tr[0], tr[tr.size() / 2], sh[0], sh[sh.size() / 2], ha[0], ha[ha.size() / 2]]
			check(tr[0] >= 12.0, "%s: the trunk goes through %.0f degrees in one second of it" % [nm, tr[0]])
			check(sh[0] >= 12.0, "%s: the shoulders tip through %.0f degrees in one second of it" % [nm, sh[0]])
			check(ha[0] >= 0.15, "%s: no hand moves more than %.2f m in one second of it" % [nm, ha[0]])
