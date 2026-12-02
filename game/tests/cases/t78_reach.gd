extends TestCase
## The edge that is within reach is known before the jump, and is the one he gets: what is shown as taken is taken, what is shown as taken with a
## lean is taken with it and not without, and where nothing is shown nothing is taken. How it is shown: by its name, with the key that leans to it as long as he has to
## lean, on the first run only if nobody has set it otherwise; and not over him. (The fresh critic of round 2: "nothing on the screen shows BEFORE the jump how near,
## how square or how fast is right".) Written before it.

const DT := 1.0 / 120.0
const Reach := preload("res://src/game/reach.gd")

var main: Node


func finish() -> void:
	Controls.last_device_pad = false
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _stage() -> Stage:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	return st


## He rolls at it, crouches for so long, lets go of POP with LOCK held (leaning or not): [what was shown at the last moment, the obstacle he got or 0].
func _try(sim: SkaterSim, p: Vector3, d: Vector3, sp: float, load: float, lean: int, to := 0.0) -> Array:
	sim.reset(p, d, sp, 3)
	var inp := SimInput.new()
	var shown := {}
	for i in int(1.7 / DT):
		var t := i * DT
		inp.clear()
		inp.pop = t >= 0.1 and t < 0.1 + load
		inp.lock = t >= 0.1 + load - 0.1
		if not shown.is_empty() and inp.pop == false and lean != 0 and t < 0.1 + load + 0.25:
			inp.x = float(shown.get("hand", 0)) * lean
		if t >= 0.1 + load - DT * 1.5 and shown.is_empty() and inp.pop:
			shown = Reach.find(sim)
			shown["asked"] = true
		# (the hand leans with the last of the crouch, as a hand does)
		if lean != 0 and not shown.is_empty() and shown.has("hand"):
			inp.x = float(shown.hand) * lean if t < 0.1 + load + 0.25 else 0.0
		# (or to a side that nothing has told him of)
		if to != 0.0 and not shown.is_empty():
			inp.x = to if t < 0.1 + load + 0.25 else 0.0
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "lock" and e.get("kind", "") != "coping":
				var g := int(e.get("group", 0))
				sim.events.clear()
				return [shown, g]
		sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			break
	return [shown, 0]


func test_what_is_shown_is_what_comes() -> void:
	var st := await _stage()
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), st.edges)
	var c := {"own": [0, 0], "lean": [0, 0], "lean not done": [0, 0], "nothing": [0, 0], "nothing, leaned": [0, 0]}
	# along every ledge and bar of the lot, from both sides, so far beside it, at three angles, three speeds and two jumps
	for P: EdgeSet.Poly in st.edges.polys:
		if P.kind == "coping" or P.length < 4.0:
			continue
		var m: Array = st.edges.at(P.id, P.length * 0.5)
		var t: Vector3 = Vector3(m[1].x, 0, m[1].z).normalized()
		var out := P.out_at(P.length * 0.5)
		if out == Vector3.ZERO:
			out = t.cross(Vector3.UP)
		for side: float in [0.0, 0.05, 0.1, 0.25, 0.45, 0.65, 0.9, 1.3]:
			for deg: float in [0.0, 12.0, 25.0]:
				for sp: float in [4.0, 5.5, 7.0]:
					for load: float in [0.25, 0.5]:
						# (so that he comes down at the middle of it)
						var way := t.rotated(Vector3.UP, deg_to_rad(deg) * signf(t.cross(Vector3.UP).dot(out)))
						if way.dot(-out) < -0.01:
							way = t.rotated(Vector3.UP, -deg_to_rad(deg) * signf(t.cross(Vector3.UP).dot(out)))
						var down: Vector3 = m[0] + out * side
						var p := down - way * sp * (0.1 + load + 0.55)
						p.y = 0.0
						if not _floor(sim, p):
							continue
						var a := _try(sim, p, way, sp, load, 1)
						var s: Dictionary = a[0]
						if not s.has("poly"):
							c.nothing[0] += 1
							c.nothing[1] += int(a[1] != 0)
							# (and leaning to where the edge is does not get it either)
							var b := _try(sim, p, way, sp, load, 0, signf((-out).dot(way.cross(Vector3.UP))))
							c["nothing, leaned"][0] += 1
							c["nothing, leaned"][1] += int(b[1] != 0)
							continue
						var right_one := int(a[1]) == int(st.edges.polys[s.poly].group)
						if s.own:
							c.own[0] += 1
							c.own[1] += int(right_one)
						else:
							c.lean[0] += 1
							c.lean[1] += int(right_one)
							var b := _try(sim, p, way, sp, load, 0)
							c["lean not done"][0] += 1
							c["lean not done"][1] += int(b[1] != 0)
	var r := {}
	for k: String in c:
		r[k] = "%d of %d" % [c[k][1], c[k][0]]
	info["taken"] = r
	var f := func(k: String) -> float: return float(c[k][1]) / maxf(1.0, float(c[k][0]))
	check(int(c.own[0]) > 40 and int(c.lean[0]) > 40 and int(c.nothing[0]) > 40, "there were enough of each: %s" % str(r))
	check(f.call("own") >= 0.90, "shown as taken: %s" % r.own)
	check(f.call("lean") >= 0.85, "shown as taken with a lean, and leaned: %s" % r.lean)
	check(f.call("nothing") <= 0.15, "nothing shown: %s" % r.nothing)
	check(f.call("nothing, leaned") <= 0.15, "nothing shown, and leaned to it all the same: %s" % r["nothing, leaned"])
	# (without the lean it is the game's law whether it comes: told, and checked where nobody is pulled to an edge)
	if SkaterSim.LEAN_DV < 1.5:
		check(f.call("lean not done") <= 0.20, "shown as taken with a lean, and not leaned: %s" % r["lean not done"])


func _floor(sim: SkaterSim, p: Vector3) -> bool:
	return sim.wq.ray(p + Vector3.UP * 0.5, p - Vector3.UP * 0.5) and sim.wq.hit_n.y > 0.98 and absf(sim.wq.hit_pos.y - p.y) < 0.05


# ---- how it is shown ---------------------------------------------------------------------------------

func _game() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	await _f(10)


## It is there for who asked for it, in every run and in practice, and for nobody else. (It was "First run", "Always" or "Off" until round 4, and "First run", as it came, did nothing while the prompts were on, which they
## are: a fresh reader.) What an older game has kept is understood.
func test_when_it_is_shown() -> void:
	await _game()
	check(main.settings.edges == "Off", "as it comes: %s" % main.settings.edges)
	for k: Array in [["First run", "Off"], ["Always", "On"], ["Off", "Off"], ["On", "On"], [7, "Off"]]:
		var s := {"edges": k[0]}
		Options.mend(s)
		check(s.edges == k[1], "'%s' was kept: '%s'" % [str(k[0]), s.edges])
	for k: Array in [["Off", 0, "run", false], ["Off", 3, "run", false], ["Off", 0, "practice", false], ["On", 0, "run", true], ["On", 3, "run", true], ["On", 3, "practice", true]]:
		main.settings.edges = k[0]
		main._apply_settings()
		main.scores.runs = k[1]
		main.go(k[2])
		await _f(3)
		check(main.hud.reach_on == k[3], "%s, %d runs, %s: %s" % [k[0], k[1], k[2], main.hud.reach_on])
	main.settings.edges = "Off"
	main._apply_settings()


func test_it_is_named_and_not_over_him() -> void:
	await _game()
	main.settings.edges = "On"
	main._apply_settings()
	main.go("practice")
	main.coach.on = false
	# at the low ledge of the lot, not far beside where he would come down on it
	var inp_pop := [false]
	main.session.ext = func(inp: SimInput, _dt: float) -> void:
		inp.clear()
		inp.pop = inp_pop[0]
	var low: EdgeSet.Poly = null
	for P: EdgeSet.Poly in main.session.sim.edges.polys:
		if P.group == 6 and (low == null or absf(P.pts[0].x) < absf(low.pts[0].x)):
			low = P
	var x: float = low.pts[0].x + signf(low.out_at(0.5).x) * 0.4
	main.test_place(x, 0.0, maxf(low.pts[0].z, low.pts[-1].z) + 9.0, 0.0, 5.0)
	inp_pop[0] = true
	var named := 0
	for i in 110:
		await tree.process_frame
		var w: Piece = main.hud._piece("within")
		if w.visible and w.modulate.a > 0.5:
			named += int(String(w.key[0]) == "Low ledge")
			check(String(w.key[1]) in ["A", "D"] if not bool(w.key[2]) else String(w.key[1]) == "", "with the key that leans to it, as long as he has to: %s" % str(w.key))
			check(not main.hud._within_rect().intersects(main.hud.him), "not over him")
	check(named > 10, "which it is: %d pictures" % named)
	inp_pop[0] = false
	await _f(40)
	check(not main.hud._piece("within").visible, "and gone when he does not crouch")


# ---- still holding the board -------------------------------------------------------------------------

## Who would come down so hard that a hand on the board is a fall is told so in time to let go, with the key that is in his hands, and feels it;
## who would not is told nothing.
func test_let_go_of_it() -> void:
	await _game()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(10)
	var sim: SkaterSim = main.session.sim
	var h: Hud = main.hud
	main.session.hold(true)
	# [what, how fast he falls, s to the ground, holds it, told]
	for k: Array in [["from high", -3.0, 0.45, "indy", true], ["not yet", -3.0, 0.9, "indy", false], ["a hop", 1.5, 0.45, "indy", false], ["nothing in the hand", -3.0, 0.45, "", false]]:
		for pad: bool in [false, true]:
			Controls.last_device_pad = pad
			h.tell = {}
			h._held_t = 9.0
			Rumble.last = []
			sim.state = SkaterSim.S.AIR
			sim.grab_id = k[3]
			sim.land_known = true
			sim.land_n = Vector3.UP
			sim.land_t = k[2]
			sim.legs_t = -1.0
			sim.vel = Vector3(4.0, k[1], 0.0)
			h._tick_hold(sim)
			check((String(h.tell.get("text", "")) == "Let go of %s" % ("B" if pad else "K")) == k[4], "%s, pad %s: %s" % [k[0], pad, str(h.tell)])
			check((not Rumble.last.is_empty()) == (k[4] and pad), "%s, pad %s: felt %s" % [k[0], pad, str(Rumble.last)])
	Controls.last_device_pad = false
	sim.grab_id = ""
	sim.state = SkaterSim.S.RIDE
