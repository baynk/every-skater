extends "res://tests/cloth_tape.gd"
## How near his arms come to his own legs, over whole runs (a critic's tapes, random play), in every drawn frame; no window needed:
##   godot --headless --fixed-fps 60 --path game -s res://tests/arm_leg.gd -- --art=0 [--tapes "ABS.json;ABS.json"] [--random 8] [--seed 3] [--seconds 18] [--json ABS] [--old: without what the rig does about it]
##
## Upper arm, forearm and hand against thigh and shin, as lines. The flesh of an arm is 4 to 5 cm thick from its line, a thigh in its trousers 9 to 11,
## a shin 7 to 9. Under IN an arm is in a leg, not on it: in at most PC % of the frames he holds the board in, and in at most PC_ALL of all that he is on
## his feet in. (Falls are not counted: the body is another one there.) The sleeve and the elbow in the knee of the first critic's picture 060.

const IN := 0.095
const PC := 4.0
const PC_ALL := 0.6

var got: Array = []              # least distance, what, where, grab
var by := {}                     # grab: frames that he holds it, in a leg, deep in one; and the same as he reaches and lets go
var knee_fast := 0.0
var knee_at := ""


func _play(s: Session, nm: String, frames: int, _dump_to: String) -> void:
	Hero.still_clothes = true
	var args := OS.get_cmdline_user_args()
	var trace: Array = []
	RiderRig.over_knees = not args.has("--old")
	for i in args.size() - 1:
		if args[i] == "--trace":
			trace = Array(args[i + 1].split(",")).map(func(z: String) -> int: return int(z))
	var sk := s.anim.skel
	var b := {}
	for side: String in ["Left", "Right"]:
		for n: String in ["UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"]:
			b[side + n] = sk.find_bone(side + n)
	var was: Array = [Vector3.ZERO, Vector3.ZERO]
	var fresh := 3
	for f in frames:
		await process_frame
		if s.sim.state == SkaterSim.S.BAIL or f < 30:
			fresh = 3
			continue
		var p := {}
		for n: String in b:
			p[n] = sk.get_bone_global_pose(b[n]).origin
		var best := 9.0
		var what := ""
		for side: String in ["Left", "Right"]:
			var hand: Vector3 = p[side + "Hand"] + ((p[side + "Hand"] as Vector3) - p[side + "LowerArm"]).normalized() * 0.07
			for leg: String in ["Left", "Right"]:
				var hip: Vector3 = p[leg + "UpperLeg"]
				var kn: Vector3 = p[leg + "LowerLeg"]
				var an: Vector3 = p[leg + "Foot"]
				for e: Array in [["upper arm", p[side + "UpperArm"], p[side + "LowerArm"]], ["forearm", p[side + "LowerArm"], hand]]:
					for l: Array in [["thigh", hip.lerp(kn, 0.25), kn], ["shin", kn, kn.lerp(an, 0.75)]]:
						var r := Geometry3D.get_closest_points_between_segments(e[1], e[2], l[1], l[2])
						var d := r[0].distance_to(r[1])
						if d < best:
							best = d
							what = "%s %s %s %s" % [side, e[0], leg, l[0]]
		var id: String = s.anim.grab_was if s.anim.grab_was != "" else s.anim.grab_pose.trim_prefix("grab_")
		if s.anim.grab_w > 0.02:
			var b0: Array = by.get(id, [0, 0, 0, 0, 0, 0])
			var hold := 0 if s.anim.grab_w > 0.9 else 3
			b0[hold] += 1
			b0[hold + 1] += int(best < IN)
			b0[hold + 2] += int(best < 0.05)
			by[id] = b0
			what += " " + id
		what += "  [%s%s, held %.2f]" % [["rolling", "air", "grind", "wall", "fall"][clampi(int(s.sim.state), 0, 4)], " " + String(s.anim.air_clip) if s.sim.state == SkaterSim.S.AIR else "", s.anim.grab_w]
		got.append([best, what, "%s:%d" % [nm, f], s.anim.grab_w > 0.5 and s.anim.grab_hand >= 0])
		if trace.size() > 1 and f >= int(trace[0]) and f <= int(trace[1]):
			var rg := s.anim.rig
			print("%s:%d %.1f cm %s | state %d grab %s w %.2f hand %d | knee turn %s | off %s %s | %s" % [nm, f, best * 100.0, what, s.sim.state, s.sim.grab_id, s.anim.grab_w, s.anim.grab_hand, rg.get("knee_turn"), rg.arm_e, rg.arm_w, s.anim.get("clip") if "clip" in s.anim else ""])
		# a knee is not flung about (against the hips, so that he may turn)
		var q := sk.get_bone_global_pose(sk.find_bone("Hips")).affine_inverse()
		for k in 2:
			var kp: Vector3 = q * (p[["Left", "Right"][k] + "LowerLeg"] as Vector3)
			if fresh <= 0 and (kp - (was[k] as Vector3)).length() * 60.0 > knee_fast:
				knee_fast = (kp - (was[k] as Vector3)).length() * 60.0
				knee_at = "%s:%d" % [nm, f]
			was[k] = kp
		fresh -= 1


func _eyes() -> void:
	pass


func _run() -> void:
	await process_frame
	var st := LevelStage.new()
	root.add_child(st)
	await st.build()
	var s := Session.new()
	root.add_child(s)
	s.setup(st, Hero.build())
	for t in tapes:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(t))
		s.ext = Callable()
		s.begin(d.at, float(d.seconds))
		s.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
		await _play(s, t.get_file().get_basename(), int(s.playing.size() / 3 / 2), "")
	var rng := RandomNumberGenerator.new()
	var spawns: Array = st.meta.spawns
	for k in random_n:
		rng.seed = seed1 * 1000 + k
		var script := random_script(rng, seconds)
		script.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var sp: Dictionary = spawns[k % spawns.size()].duplicate()
		s.begin({"pos": sp.pos, "dir": sp.dir, "speed": 5.0, "seed": 1}, 1.0e7)
		s.sim.goofy = k % 4 == 3
		var m := {"t": 0.0, "k": 0}
		s.ext = func(inp: SimInput, dt: float) -> void:
			while m.k < script.size() and float(script[m.k][0]) <= m.t + 1e-6:
				inp.set(script[m.k][1], script[m.k][2])
				m.k += 1
			m.t += dt
		await _play(s, "random %d" % (seed1 * 1000 + k), int(seconds * 60.0), "")
	var n := [0, 0]
	var bad := [0, 0]
	var deep := [0, 0]
	for e: Array in got:
		for k in [0, 1]:
			if k == 0 or e[3]:
				n[k] += 1
				bad[k] += int(float(e[0]) < IN)
				deep[k] += int(float(e[0]) < 0.05)
	got.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
	print("%d frames on his feet: an arm in a leg (nearer than %.1f cm) in %.2f %% of them, nearer than 5 cm in %.2f %%; %d frames of a grab: %.2f %%, %.2f %%; fastest knee %.1f m/s at %s" % [n[0], IN * 100.0, 100.0 * bad[0] / maxf(n[0], 1.0), 100.0 * deep[0] / maxf(n[0], 1.0), n[1], 100.0 * bad[1] / maxf(n[1], 1.0), 100.0 * deep[1] / maxf(n[1], 1.0), knee_fast, knee_at])
	for id: String in by:
		var b0: Array = by[id]
		print("   %-12s held in %d frames: in a leg %.1f %%, deep %.1f %%; reaching and letting go %d frames: %.1f %%, %.1f %%" % [id, b0[0], 100.0 * b0[1] / maxf(b0[0], 1.0), 100.0 * b0[2] / maxf(b0[0], 1.0), b0[3], 100.0 * b0[4] / maxf(b0[3], 1.0), 100.0 * b0[5] / maxf(b0[3], 1.0)])
	var seen := {}
	var line := 0
	for e: Array in got:
		var run: String = String(e[2]).get_slice(":", 0)
		var at := int(String(e[2]).get_slice(":", 1))
		var key := "%s %d" % [run, at / 30]
		if seen.has(key):
			continue
		seen[key] = true
		print("   %.1f cm  %s  %s%s" % [float(e[0]) * 100.0, e[1], e[2], "  (grab)" if e[3] else ""])
		line += 1
		if line >= 24:
			break
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"frames": n, "in": bad, "deep": deep, "worst": got.slice(0, 400), "knee": knee_fast, "knee_at": knee_at}))
		fa.close()
	var fails_n := int(100.0 * bad[0] / maxf(n[0], 1.0) > PC_ALL) + int(100.0 * bad[1] / maxf(n[1], 1.0) > PC)
	print("%d failures" % fails_n)
	quit(mini(fails_n, 1))
