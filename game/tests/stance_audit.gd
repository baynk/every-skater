extends SceneTree
## The body between the tricks: whole runs on the real level with the real animator, 60 pictures a second, measured on the drawn
## skeleton (tests/stance.gd).
##   godot --headless --path game -s res://tests/stance_audit.gd -- --tapes ABS_DIR|A.json,B.json@12-22 [--json ABS.json] [--secs 120]
## @a-b: only those seconds of the run are measured (it is played from its start). Tapes of bots:
## tools/film/bot_tape.py. A tape of an older simulation goes its own way and is as good as any other play.
## tools/anim/stance_people.py gives the same numbers for tracked skaters, tests/cases/t24_stance.gd holds the limits.

const ST := preload("res://tests/stance.gd")
const ROLL := ["roll", "carve", "push", "brake", "land"]

var secs := 120.0
var out := {}


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var lv := Level.new()
	lv.auto_load = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	secs = float(_arg("--secs", "120"))
	var list: Array = []
	for q in _arg("--tapes", "").split(",", false):
		if DirAccess.dir_exists_absolute(q):
			var fs := Array(DirAccess.get_files_at(q))
			fs.sort()
			for f: String in fs:
				if f.ends_with(".json"):
					list.append(q.path_join(f))
		else:
			list.append(q)
	var runs: Array = []
	for q: String in list:
		var t0 := Time.get_ticks_msec()
		var r := play(lv, q)
		runs.append(r)
		print("%s: %d pictures, %d landings, %.0f s" % [q.get_file(), r.frames.size(), r.lands.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	report(runs)
	var js := _arg("--json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, "\t"))
		fa.close()
	quit(0)


func play(lv: Level, what: String) -> Dictionary:
	var path := what.get_slice("@", 0)
	var t0 := 0.0
	var t1 := secs
	if what.contains("@"):
		t0 = float(what.get_slice("@", 1).get_slice("-", 0))
		t1 = float(what.get_slice("@", 1).get_slice("-", 1))
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var buf := Marshalls.base64_to_raw(d.tape)
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var at: Dictionary = d.at
	sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]).normalized(), float(at.get("speed", 4.5)), int(at.get("seed", 1)))
	sim.events.clear()
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	var inp := SimInput.new()
	var r := {"name": path.get_file().get_basename(), "frames": [], "lands": [], "ev": {}}
	var n := buf.size() / 6
	for f in n:
		var t := f / ST.FPS
		if t > t1:
			break
		for i in 2:
			Session.unpack(buf, 3 * (2 * f + i), inp)
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				r.ev[e.e] = int(r.ev.get(e.e, 0)) + 1
				if e.e == "land" and t >= t0:
					r.lands.append(r.frames.size())
				if e.e == "respawn":
					an.teleport()
			sim.events.clear()
		an.update(1.0 / ST.FPS, 1.0)
		if t >= t0:
			r.frames.append(ST.take(an, sim, t))
	an.queue_free()
	return r


static func rolls(f: Dictionary) -> bool:
	return f.kind in ROLL and f.speed > 2.0


func _med(v: Array) -> float:
	if v.is_empty():
		return NAN
	v.sort()
	return v[v.size() / 2]


## The longest spells of something: where to look.
func _where(what: String, runs: Array, yes: Callable, n: int) -> void:
	var all: Array = []
	for r: Dictionary in runs:
		for sp: Array in ST.spells(r.frames, yes):
			var f: Dictionary = r.frames[(int(sp[0]) + int(sp[1])) / 2]
			all.append([(sp[1] - sp[0] + 1) / ST.FPS, r.name, r.frames[sp[0]].t, f])
	all.sort_custom(func(a, b): return a[0] > b[0])
	for q: Array in all.slice(0, n):
		var f: Dictionary = q[3]
		print("   %s %.2f s: %s from %.2f s, %s, up.y %.2f, %.1f m/s, hip %.2f trunk %.0f knees %.0f %.0f hands %.2f %.2f off %.2f %.2f ahead %.0f %.0f" % [what, q[0], q[1], q[2], f.kind, f.up_y, f.speed, f.hip, f.trunk, f.knee_l, f.knee_r, f.hand_l, f.hand_r, f.off_l, f.off_r, f.ahead_l, f.ahead_r])


func report(runs: Array) -> void:
	var all: Array = []                  # all rolling pictures
	var secs_of := {}
	out = {"runs": {}, "roll": {}, "held": {}, "alive": {}, "over": {}, "hook": {}, "ahead": {}, "knees": {}, "sleep": {}, "reach": {}}
	# ---- rolling
	var tot := {"roll": 0.0, "stands": 0.0, "about": 0.0, "hang": 0.0, "knees": 0.0, "l_stands": 0.0, "l_about": 0.0, "l_hang": 0.0}
	for r: Dictionary in runs:
		var fr: Array = r.frames
		var roll: Array = fr.filter(rolls)
		all.append_array(roll)
		var one := {"roll": roll.size() / ST.FPS}
		for f in fr:
			secs_of[f.kind] = float(secs_of.get(f.kind, 0.0)) + 1.0 / ST.FPS
		var s1 := ST.spells(fr, func(f): return rolls(f) and ST.stands(f))
		var s2 := ST.spells(fr, func(f): return rolls(f) and ST.stands_about(f))
		var s3 := ST.spells(fr, func(f): return rolls(f) and ST.hangs(f))
		one.stands = roll.filter(func(f): return ST.stands(f)).size() / ST.FPS
		one.about = roll.filter(func(f): return ST.stands_about(f)).size() / ST.FPS
		one.hang = roll.filter(func(f): return ST.hangs(f)).size() / ST.FPS
		one.knees = roll.filter(func(f): return f.knee_l > 100.0 and f.knee_l < 150.0 and f.knee_r > 100.0 and f.knee_r < 150.0).size() / ST.FPS
		one.l_stands = ST.longest(s1)
		one.l_about = ST.longest(s2)
		one.l_hang = ST.longest(s3)
		for k: String in tot:
			tot[k] = maxf(tot[k], one[k]) if k.begins_with("l_") else tot[k] + one[k]
		one.events = r.ev
		out.runs[r.name] = one
		print("%-10s rolling %5.1f s: upright, straight, hanging %4.1f %% (longest %.2f s); as the eye counts %4.1f %% = %.1f s (longest %.2f s); both hands hanging %4.1f %% (longest %.2f s); knees 100-150 %4.1f %%" % [r.name, one.roll,
			100.0 * one.stands / maxf(one.roll, 0.1), one.l_stands, 100.0 * one.about / maxf(one.roll, 0.1), one.about, one.l_about, 100.0 * one.hang / maxf(one.roll, 0.1), one.l_hang, 100.0 * one.knees / maxf(one.roll, 0.1)])
	var T := maxf(tot.roll, 0.1)
	out.roll = {"secs": tot.roll, "stands_pc": 100.0 * tot.stands / T, "stands_longest": tot.l_stands, "about_pc": 100.0 * tot.about / T, "about_longest": tot.l_about,
		"hang_pc": 100.0 * tot.hang / T, "hang_longest": tot.l_hang, "knees_pc": 100.0 * tot.knees / T}
	for k: String in ["trunk", "knee_l", "knee_r", "hip", "hand_l", "hand_r", "off_l", "off_r", "elb_l", "elb_r", "feet"]:
		out.roll["median_" + k] = _med(all.map(func(f): return f[k]))
	print("ALL        rolling %5.1f s: upright, straight, hanging %4.1f %% (longest %.2f s); as the eye counts %4.1f %% (longest %.2f s); both hands hanging %4.1f %% (longest %.2f s); knees 100-150 %4.1f %%" % [tot.roll, out.roll.stands_pc, tot.l_stands, out.roll.about_pc, tot.l_about, out.roll.hang_pc, tot.l_hang, out.roll.knees_pc])
	print("           medians: trunk %.0f deg, knees %.0f %.0f, hips %.2f, hands over hips %.2f %.2f, off the trunk %.2f %.2f, elbows %.0f %.0f, feet %.2f m apart" % [out.roll.median_trunk, out.roll.median_knee_l, out.roll.median_knee_r, out.roll.median_hip, out.roll.median_hand_l, out.roll.median_hand_r, out.roll.median_off_l, out.roll.median_off_r, out.roll.median_elb_l, out.roll.median_elb_r, out.roll.median_feet])
	var ks: Array = secs_of.keys()
	ks.sort()
	for k: String in ["rolling"] + ks:
		if k in ["other", "load"]:
			continue
		var kn: Array = all if k == "rolling" else runs.reduce(func(a, r): return a + r.frames.filter(func(f): return f.kind == k), [])
		var h_n := 0.0
		var h_in := 0.0
		var h_long := 0.0
		var al := {"trunk": 0.0, "arms": 0.0, "knees": 0.0}
		var al_w := 0.0
		var over := 0.0
		var hook := 0.0
		var hook_long := 0.0
		var ah := 0
		var ah_long := 0.0
		var sleep := 0.0
		var sleep_long := 0.0
		var reach := 0.0
		var reach_long := 0.0
		for r: Dictionary in runs:
			var yes: Callable = (func(f): return rolls(f)) if k == "rolling" else (func(f): return f.kind == k)
			for st: Array in ST.stretches(r.frames, yes):
				var L: float = st.size() / ST.FPS
				var h := ST.held(st)
				h_n += L
				h_in += L * h[0]
				h_long = maxf(h_long, h[1])
				var a := ST.alive(st)
				for q: String in al:
					al[q] += a[q] * a[q] * L
				al_w += L
				over += ST.share(st, func(f): return f.over_l > 0.0 or f.over_r > 0.0) * L
				hook += ST.share(st, func(f): return f.hook_l or f.hook_r) * L
				for side: String in ["hook_l", "hook_r"]:
					hook_long = maxf(hook_long, ST.longest(ST.spells(st, func(f): return f[side])))
				sleep += ST.share(st, func(f): return ST.sleepwalks(f)) * L
				sleep_long = maxf(sleep_long, ST.longest(ST.spells(st, func(f): return ST.sleepwalks(f))))
				reach += ST.share(st, func(f): return ST.reaches(f)) * L
				reach_long = maxf(reach_long, ST.longest(ST.spells(st, func(f): return ST.reaches(f))))
				for side: String in ["ahead_l", "ahead_r"]:
					for sp: Array in ST.spells(st, func(f): return f[side] < ST.AHEAD):
						var s: float = (sp[1] - sp[0] + 1) / ST.FPS
						ah_long = maxf(ah_long, s)
						if s > ST.AHEAD_T:
							ah += 1
		if h_n < 0.3:
			continue
		out.held[k] = {"secs": h_n, "held_pc": 100.0 * h_in / h_n, "longest": h_long}
		out.alive[k] = {"trunk": sqrt(al.trunk / al_w), "arms": sqrt(al.arms / al_w), "knees": sqrt(al.knees / al_w)}
		out.over[k] = 100.0 * over / h_n
		out.hook[k] = [100.0 * hook / h_n, hook_long]
		out.ahead[k] = [ah, ah_long]
		out.sleep[k] = [100.0 * sleep / h_n, sleep_long]
		out.reach[k] = [100.0 * reach / h_n, reach_long]
		out.knees[k] = {"secs": kn.size() / ST.FPS, "pc": 100.0 * ST.share(kn, func(f): return minf(f.knee_l, f.knee_r) > 100.0 and maxf(f.knee_l, f.knee_r) < 150.0),
			"below": 100.0 * ST.share(kn, func(f): return minf(f.knee_l, f.knee_r) <= 100.0), "less": _med(kn.map(func(f): return minf(f.knee_l, f.knee_r))),
			"more": _med(kn.map(func(f): return maxf(f.knee_l, f.knee_r))), "hip": _med(kn.map(func(f): return f.hip))}
		print("%-16s %6.1f s in spells of 0.3 s or more: one pose held (4 deg, 0.7 s) %5.1f %% (longest %.2f s); trunk %3.0f, arms %3.0f, knees %3.0f deg/s; a hand over the head %4.1f %%, over or round it %4.1f %% (longest %.2f s); an upper arm straight ahead over 0.4 s: %d times (longest %.2f s); both arms out before him %4.1f %% (longest %.2f s); one stretched out ahead %4.1f %% (longest %.2f s); knees 100-150 %.0f %% (one under 100 %.0f %%; medians %.0f and %.0f), hips %.2f" % [k, h_n, out.held[k].held_pc, h_long, out.alive[k].trunk, out.alive[k].arms, out.alive[k].knees, out.over[k], out.hook[k][0], out.hook[k][1], ah, ah_long, out.sleep[k][0], sleep_long, out.reach[k][0], reach_long,
			out.knees[k].pc, out.knees[k].below, out.knees[k].less, out.knees[k].more, out.knees[k].hip])
	var worst := int(_arg("--worst", "0"))
	if worst > 0:
		_where("stands about", runs, func(f): return rolls(f) and ST.stands_about(f), worst)
		_where("a hand over or round the head", runs, func(f): return f.kind != "other" and (f.hook_l or f.hook_r), worst)
		_where("an upper arm straight ahead", runs, func(f): return f.kind != "other" and minf(f.ahead_l, f.ahead_r) < ST.AHEAD, worst)
		_where("a knee under 80", runs, func(f): return rolls(f) and f.kind != "land" and minf(f.knee_l, f.knee_r) < 80.0, worst)
	# ---- landings
	var down: Array = []
	var rise: Array = []
	var lows: Array = []
	var ends: Array = []
	for r: Dictionary in runs:
		for i: int in r.lands:
			var q := ST.landing(r.frames, i)
			if q.size() == 4:
				down.append(q[0])
				rise.append(q[1])
				lows.append(q[2])
				ends.append(q[3])
	out.landing = {"n": down.size(), "down": _med(down), "rise": _med(rise), "low": _med(lows), "stands_at": _med(ends), "rise_p90": rise[int(0.9 * (rise.size() - 1))] if not rise.is_empty() else NAN}
	print("%d landings with a second and a half of rolling after them: to the lowest %.2f s, and up again in %.2f s (nine in ten under %.2f); hips %.2f at the lowest, %.2f afterwards" % [down.size(), out.landing.down, out.landing.rise, out.landing.rise_p90, out.landing.low, out.landing.stands_at])
