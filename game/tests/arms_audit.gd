extends "res://tests/air_audit.gd"
## The arms in every air (plain, flips, spins, grabs, drops of 0.5 to 3 m, over a coping; both stances), measured on the drawn skeleton: how
## far each upper arm is over the horizon, the elbow, the longest time within 5 degrees of one pose, an arm that stands straight out at
## shoulder height, arms that mirror each other. (The same of tracked people: work/bodyb/arms_people.py.)
##   godot --headless --fixed-fps 60 --path game -s res://tests/arms_audit.gd -- [--json ABS.json] [--only NAME] [--rows 1]

const DROPS := [["0.5", 52.0, 0.5], ["1.0", 62.0, 1.0], ["1.6", -34.0, 1.6], ["3.0", -54.0, 3.0]]


static func drop_kit(k: TestKit, only_new := false) -> void:
	for d: Array in DROPS:
		if only_new and float(d[1]) < 0.0:
			continue
		k.box("concrete", Vector3(float(d[1]) - 4.0, 0, 0), Vector3(float(d[1]) + 4.0, float(d[2]), 12), true)


## Every air: [name, from, degrees, speed, seconds, buttons].
static func airs() -> Array:
	var out: Array = []
	var flat := Vector3(13, 0, 40)
	for h: float in [0.02, 0.1, 0.2, 0.4]:
		out.append(["ollie %.2f" % h, flat, 0.0, 6.0, 2.6, [[0.6, "pop", true], [0.6 + h, "pop", false]]])
	out.append(["ollie fast", flat, 0.0, 9.0, 2.6, [[0.6, "pop", true], [1.0, "pop", false]]])
	for id: String in ["kickflip", "heelflip", "shove", "treflip", "hardflip"]:
		var d: Array = FLIP_IDS[id]
		out.append([id, flat, 0.0, 6.0, 2.6, [[0.6, "pop", true], [1.0, "pop", false], [1.04, "x", float(d[0])], [1.04, "y", float(d[1])], [1.06, "flip", true], [1.18, "flip", false], [1.2, "x", 0.0], [1.2, "y", 0.0]]])
	for w: String in ["left", "right"]:
		out.append(["180 " + w, flat, 0.0, 6.0, 2.6, [[0.6, "pop", true], [1.0, "pop", false], [1.02, w, true], [1.4, w, false]]])
		out.append(["360 " + w, flat, 0.0, 6.0, 2.6, [[0.6, "pop", true], [0.75, w, true], [1.0, "pop", false], [1.6, w, false]]])
	out.append(["indy flat", flat, 0.0, 6.0, 2.6, [[0.6, "pop", true], [1.0, "pop", false], [1.08, "grab", true], [1.36, "grab", false]]])
	for d: Array in DROPS:
		var at := Vector3(float(d[1]), float(d[2]), 6)
		out.append(["drop " + str(d[0]), at, 0.0, 6.0, 3.0, []])
		out.append(["drop %s ollie" % d[0], Vector3(at.x, at.y, 9.0), 0.0, 6.0, 3.4, [[0.6, "pop", true], [1.3, "pop", false]]])
		out.append(["drop %s kickflip" % d[0], Vector3(at.x, at.y, 9.0), 0.0, 6.0, 3.4, [[0.6, "pop", true], [1.3, "pop", false], [1.36, "flip", true], [1.48, "flip", false]]])
	return out


static func vert() -> Array:
	var out: Array = []
	for a: Array in [["vert plain", "", 0, ""], ["vert indy", "indy", 0, ""], ["vert right", "", 1, ""], ["vert left", "", -1, ""], ["vert kickflip", "", 0, "kickflip"]]:
		out.append(a)
	return out


## What one arm does in these pictures (k: f or b). {} without any.
static func arm_of(fr: Array, k: String) -> Dictionary:
	var v: Array = fr.filter(func(f): return not f["held_" + k])
	if v.size() < 6:
		return {}
	var o := {"n": v.size(), "holds": v.size() < fr.size(), "still": 0.0, "still_trunk": 0.0, "still10": 0.0, "el_min": INF, "el_max": -INF, "up_min": INF, "up_max": -INF, "at": 0.0, "level": 0.0, "level_t": 0.0, "speed": 0.0, "el_speed": 0.0, "el_med": 0.0}
	var els: Array = []
	var run := 0
	for i in v.size():
		var f: Dictionary = v[i]
		var el: float = f["elb_" + k]
		var up: float = f["uaw_" + k]
		els.append(el)
		o.el_min = minf(o.el_min, el)
		o.el_max = maxf(o.el_max, el)
		o.up_min = minf(o.up_min, up)
		o.up_max = maxf(o.up_max, up)
		var lv := el > 155.0 and absf(up) < 25.0
		o.level += 1.0 if lv else 0.0
		run = run + 1 if lv else 0
		o.level_t = maxf(o.level_t, run / float(FPS))
		if i > 0:
			o.speed += _deg(v[i - 1]["uad_" + k], f["uad_" + k])
			o.el_speed += absf(float(v[i - 1]["elb_" + k]) - el)
		for w: Array in [["still", "uad_", 5.0], ["still_trunk", "ua_", 5.0], ["still10", "uad_", 10.0]]:
			var j := i
			while j + 1 < v.size() and float(v[j + 1].t) - float(v[j].t) < 1.5 / FPS and maxf(_deg(f[str(w[1]) + k], v[j + 1][str(w[1]) + k]), absf(el - float(v[j + 1]["elb_" + k]))) < float(w[2]):
				j += 1
			if (j - i) / float(FPS) > float(o[w[0]]) and w[0] == "still":
				o["at"] = float(f.t) - float(v[0].t)
			o[w[0]] = maxf(o[w[0]], (j - i) / float(FPS))
	els.sort()
	o.el_med = els[els.size() / 2]
	o.level /= v.size()
	var T := v.size() / float(FPS)
	o.speed /= T
	o.el_speed /= T
	return o


## How much of these pictures the two arms are each other's mirror images in (within 15 degrees), the longest such time, how far off they are in the middle.
## (From a tenth of a second on: in the crouch people's arms hang alike, 19 degrees off each other, and they leave the ground with those.)
static func mirror_of(fr: Array) -> Dictionary:
	var n := 0
	var m := 0
	var run := 0
	var best := 0
	var off: Array = []
	for f: Dictionary in fr:
		if f.held_f or f.held_b or float(f.t) < float(fr[0].t) + 0.099:
			run = 0
			continue
		n += 1
		var a: Vector3 = f.ua_f
		var b: Vector3 = f.ua_b
		var d := maxf(_deg(a, Vector3(-b.x, b.y, b.z)), absf(float(f.elb_f) - float(f.elb_b)))
		off.append(d)
		m += 1 if d < 15.0 else 0
		run = run + 1 if d < 15.0 else 0
		best = maxi(best, run)
	off.sort()
	return {"share": m / maxf(n, 1.0), "t": best / float(FPS), "off": off[off.size() / 2] if n > 0 else 99.0}


func _run() -> void:
	await process_frame
	var k := build()
	var holder := Node3D.new()
	root.add_child(holder)
	var p := TestKit.new(holder)
	drop_kit(p, true)
	p.commit()
	extra.append(p)
	await physics_frame
	await physics_frame
	var wq := WorldQuery.new(root.get_world_3d())
	var es := EdgeSet.new()
	for e in k.edges + p.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var only := ""
	var rows := false
	var json := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--only":
			only = args[i + 1]
		elif args[i] == "--both":
			pass
		elif args[i] == "--rows":
			rows = true
		elif args[i] == "--json":
			json = args[i + 1]
	var all: Array = []
	var take := func(nm: String, r: Dictionary, high := -INF) -> void:
		var ta := -1.0
		for x: Array in r.events:
			if x[0] == "pop" or x[0] == "air":
				ta = x[1]
				var fr0 := air_frames(r, ta)
				if fr0.size() > 12 and (high == -INF or fr0.any(func(f): return float(f.over) > high)):
					break
				ta = -1.0
		if ta < 0.0:
			print("  %-22s no air" % nm)
			return
		var fr := air_frames(r, ta)
		var mi := mirror_of(fr)
		for q: String in ["f", "b"]:
			var o := arm_of(fr, q)
			if o.is_empty():
				continue
			o["name"] = nm
			o["arm"] = q
			o["T"] = fr.size() / float(FPS)
			o["mirror"] = mi.share
			all.append(o)
			print("  %-22s %s T %.2f | one pose %.2f s at %.2f (trunk %.2f; 10 deg %.2f) | elbow %3.0f (%3.0f to %3.0f) | upper arm %+4.0f to %+4.0f | straight and level %3.0f %%, longest %.2f s | %3.0f and %3.0f deg/s | mirror %3.0f %%, off %3.0f" % [nm, q, o.T, o.still, o.at, o.still_trunk, o.still10, o.el_med, o.el_min, o.el_max, o.up_min, o.up_max, o.level * 100, o.level_t, o.speed, o.el_speed, mi.share * 100, mi.off])
		if rows:
			for i in range(0, fr.size(), 2):
				var f: Dictionary = fr[i]
				var b: Vector3 = f.ua_b
				print("      %.3f  front %+4.0f / %3.0f %s  back %+4.0f / %3.0f %s  p %.2f %s  apart %.0f ua %.2v %.2v" % [f.t - float(fr[0].t), f.uaw_f, f.elb_f, "held" if f.held_f else "    ", f.uaw_b, f.elb_b, "held" if f.held_b else "    ", f.p, f.flip, _deg(f.ua_f, Vector3(-b.x, b.y, b.z)), f.ua_f, f.ua_b])
	for goofy: bool in ([false, true] if "--both" in args else [false]):
		var gn := " goofy" if goofy else ""
		for a: Array in airs():
			if only != "" and not str(a[0]).begins_with(only):
				continue
			take.call(str(a[0]) + gn, play(root, wq, es, a[1], a[2], a[3], a[4], a[5], goofy, false, Callable(), no_push))
		for a: Array in vert():
			if only != "" and not str(a[0]).begins_with(only):
				continue
			var who := Piper.new()
			who.grab = a[1]
			who.turn = a[2]
			who.flip = a[3]
			take.call(str(a[0]) + gn, pipe(root, wq, es, 8.5, 4.6, who, goofy), 1.0)
	if not all.is_empty():
		var md := func(key: String) -> String:
			var v: Array = all.map(func(o): return float(o[key]))
			v.sort()
			return "%.2f (%.2f to %.2f)" % [v[v.size() / 2], v[v.size() / 10], v[(9 * v.size()) / 10]]
		print("%d arms: one pose (5 deg) in the world %s s, most %.2f; within 10 deg %s s; elbow %s; straight and level %s of the air, longest %s s, most %.2f; upper arm %s deg/s, elbow %s" % [all.size(), md.call("still"), all.map(func(o): return o.still).max(), md.call("still10"), md.call("el_med"), md.call("level"), md.call("level_t"), all.map(func(o): return o.level_t).max(), md.call("speed"), md.call("el_speed")])
	if json != "":
		FileAccess.open(json, FileAccess.WRITE).store_string(JSON.stringify(all))
	quit(0)
