extends SceneTree
## Foot slip and sudden jumps, in every move and every blend between moves.
##   godot --headless --path game -s res://tests/motion_audit.gd -- [--json out.json] [--only name] [--frames name]
##   ... -- --fuzz 40 [--seed 1] [--level]     40 plays of 30 s with random buttons, on the test lot or the real level
## The real sim and the real animator are driven by scripted buttons at 60 drawn frames a second
## (two ticks a frame, as in the game). Everything is measured on the solved skeleton.


const FPS := 60
# what counts as a fault
const SLIP_MM := 6.0            # sole moved over the grip while it should be planted
const SOLE := [Vector3(-0.045, 0, -0.10), Vector3(0.045, 0, -0.10), Vector3(-0.045, 0, 0), Vector3(0.045, 0, 0), Vector3(-0.045, 0, 0.11), Vector3(0.045, 0, 0.11)]
const LIFT_MM := 6.0            # sole left the deck while it should be planted
const PLANT_MM := 15.0          # pushing foot moved over the ground: the end of its shoe, for the heel comes up and the foot rolls over that
const TIP := Vector3(0, 0.0136, 0.181)      # ... from the middle of the sole (measured on the mesh; it bends with the toes)
# second difference per frame (how far a joint ended from where it was heading), millimetres
const JUMP := {"Hips": 30.0, "UpperChest": 34.0, "Head": 40.0, "Hand": 75.0, "Knee": 70.0, "Board": 60.0}
const TURN := 14.0              # second difference of a bone's rotation, degrees per frame

var only := ""
var frames_of := ""
var json_out := ""
var results: Array = []
var fuzz := 0
var seed0 := 1
var on_level := false
var FUZZ_SECS := 30.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		match a[i]:
			"--json":
				json_out = a[i + 1]
				i += 1
			"--fuzz":
				fuzz = int(a[i + 1])
				i += 1
			"--seed":
				seed0 = int(a[i + 1])
				i += 1
			"--level":
				on_level = true
			"--only":
				only = a[i + 1]
				i += 1
			"--frames":
				frames_of = a[i + 1]
				i += 1
		i += 1
	_run.call_deferred()


func scenarios() -> Array:
	var out: Array = []
	# name, position, heading (deg, 0 = -Z, + right), speed, seconds, script
	# (what is pressed after a pop is timed for a jump of 0.60 s: a ledge is reached 0.49 s after the pop. It was 0.85 and 0.73 until the
	# body fell as bodies fall, so everything that comes later in a play than its jump comes 0.24 s sooner than it did)
	out.append(["roll and push", Vector3(0, 0, 10), 0.0, 3.0, 5.0, []])
	out.append(["push hard", Vector3(0, 0, 10), 0.0, 5.0, 4.0, [[0.2, "y", 1.0]]])
	out.append(["push from standing", Vector3(0, 0, 30), 0.0, 0.0, 5.0, []])
	out.append(["push hard from standing", Vector3(0, 0, 30), 0.0, 0.0, 5.0, [[0.0, "y", 1.0]]])
	out.append(["push up a bank", Vector3(60, 0, -21), 0.0, 4.6, 4.0, [[0.0, "y", 1.0]]])
	out.append(["push up a bank, across", Vector3(58, 0, -21), 24.0, 5.4, 4.0, [[0.0, "y", 1.0]]])
	out.append(["carve left right", Vector3(0, 0, 10), 0.0, 6.0, 4.0, [[0.3, "x", 1.0], [1.2, "x", -1.0], [2.4, "x", 0.6], [3.0, "x", 0.0]]])
	out.append(["brake", Vector3(0, 0, 10), 0.0, 6.0, 2.5, [[0.5, "y", -1.0], [1.4, "y", 0.0]]])
	for s: Array in [["left", "left"], ["right", "right"]]:
		out.append(["powerslide " + s[0], Vector3(0, 0, 10), 0.0, 7.0, 2.5, [[0.5, s[1], true], [1.2, s[1], false]]])
		out.append(["revert " + s[0], Vector3(0, 0, 10), 0.0, 7.0, 2.5, [[0.5, s[1], true], [0.58, s[1], false]]])
	out.append(["manual", Vector3(0, 0, 10), 0.0, 6.0, 2.5, [[0.5, "lock", true], [1.4, "lock", false]]])
	out.append(["nose manual", Vector3(0, 0, 10), 0.0, 6.0, 2.5, [[0.4, "y", 1.0], [0.5, "lock", true], [0.6, "y", 0.0], [1.3, "lock", false]]])
	out.append(["ollie tap", Vector3(0, 0, 10), 0.0, 6.0, 2.2, [[0.5, "pop", true], [0.56, "pop", false]]])
	out.append(["ollie full", Vector3(0, 0, 10), 0.0, 6.0, 2.6, [[0.5, "pop", true], [0.95, "pop", false]]])
	out.append(["ollie ollie", Vector3(0, 0, 10), 0.0, 6.0, 3.2, [[0.5, "pop", true], [0.8, "pop", false], [1.16, "pop", true], [1.51, "pop", false]]])
	out.append(["nollie", Vector3(0, 0, 10), 0.0, 6.0, 2.6, [[0.5, "pop", true], [0.8, "y", 1.0], [0.9, "pop", false], [1.0, "y", 0.0]]])
	var dirs := {"kickflip": [0, 0], "heelflip": [1, 0], "shove": [0, -1], "fs shove": [0, 1], "treflip": [-1, -1], "laser": [1, -1], "hardflip": [-1, 1], "inward": [1, 1]}
	for k: String in dirs:
		var d: Array = dirs[k]
		out.append([k, Vector3(0, 0, 10), 0.0, 6.0, 2.6, [[0.4, "pop", true], [0.8, "pop", false], [0.84, "x", float(d[0])], [0.84, "y", float(d[1])], [0.86, "flip", true], [0.98, "flip", false], [1.0, "x", 0.0], [1.0, "y", 0.0]]])
	out.append(["double kickflip", Vector3(0, 0, 10), 0.0, 6.0, 2.6, [[0.4, "pop", true], [0.82, "pop", false], [0.86, "flip", true], [1.4, "flip", false]]])
	out.append(["flat ground kickflip", Vector3(0, 0, 10), 0.0, 6.0, 2.0, [[0.4, "flip", true], [0.5, "flip", false]]])
	out.append(["flip straight into manual", Vector3(0, 0, 10), 0.0, 6.0, 3.0, [[0.4, "pop", true], [0.8, "pop", false], [0.86, "flip", true], [0.96, "flip", false], [1.06, "lock", true], [1.96, "lock", false]]])
	for k: String in ["left", "right"]:
		out.append(["180 " + k, Vector3(0, 0, 10), 0.0, 6.0, 2.6, [[0.4, "pop", true], [0.8, "pop", false], [0.84, k, true], [1.26, k, false]]])
		# (wound up for it in the crouch: a whole turn on the flat)
		out.append(["wound 360 " + k, Vector3(0, 0, 10), 0.0, 6.0, 2.8, [[0.4, "pop", true], [0.42, k, true], [0.86, "pop", false], [1.40, k, false]]])
		out.append(["360 " + k, Vector3(0, 0, -17), 0.0, 8.5, 3.5, [[0.55, "pop", true], [1.0, "pop", false], [1.03, k, true], [1.83, k, false]]])
	var gd := {"indy": [0, 0], "melon": [-1, 0], "nose": [0, 1], "tail": [0, -1], "mute": [1, 1], "crail": [-1, 1], "stale": [-1, -1], "method": [1, -1]}
	for k: String in gd:
		var d: Array = gd[k]
		out.append(["grab " + k, Vector3(0, 0, -17), 0.0, 8.5, 3.2, [[0.4, "pop", true], [0.85, "pop", false], [0.95, "x", float(d[0])], [0.95, "y", float(d[1])], [0.98, "grab", true], [1.02, "x", 0.0], [1.02, "y", 0.0], [1.45, "grab", false]]])
	# grinds: along the ledge at x = 20 (solid to the right) and rail at x = 30
	var gr := {"5050": [0, 0], "5-0": [0, -1], "nosegrind": [0, 1], "crook": [-1, 1], "smith": [1, -1], "board": [1, 0], "lip": [-1, 0], "noseslide": [1, 1], "tailslide": [-1, -1]}
	for k: String in gr:
		var d: Array = gr[k]
		out.append(["ledge " + k, Vector3(19.35, 0, 9.0), 4.0, 6.5, 4.2, [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.06, "x", float(d[0])], [1.06, "y", float(d[1])], [1.51, "x", 0.0], [1.51, "y", 0.0], [2.36, "lock", false]]])
		out.append(["rail " + k, Vector3(29.35, 0, 9.0), 4.0, 6.5, 4.2, [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.06, "x", float(d[0])], [1.06, "y", float(d[1])], [1.51, "x", 0.0], [1.51, "y", 0.0], [1.86, "pop", true], [2.06, "pop", false], [2.06, "lock", false]]])
	for k: String in ["5050", "crook", "lip", "tailslide", "board"]:
		var d: Array = gr[k]
		out.append(["missed beside a ledge, " + k, Vector3(19.35, 0, 9.0), 4.0, 6.5, 3.4, [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.06, "x", float(d[0])], [1.06, "y", float(d[1])], [1.51, "x", 0.0], [1.51, "y", 0.0], [2.36, "lock", false]]])
		out.append(["missed beside a ledge, further, " + k, Vector3(19.20, 0, 9.0), 4.0, 6.5, 3.4, [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.06, "x", float(d[0])], [1.06, "y", float(d[1])], [1.51, "x", 0.0], [1.51, "y", 0.0], [2.36, "lock", false]]])
	out.append(["grind to flip out", Vector3(19.35, 0, 9.0), 4.0, 6.5, 4.2, [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.96, "flip", true], [2.06, "flip", false], [2.06, "lock", false]]])
	out.append(["quarter pipe", Vector3(-20, 0, -20), 0.0, 8.5, 5.0, []])
	out.append(["quarter pipe spin", Vector3(-20, 0, -20), 8.0, 9.0, 5.0, [[1.3, "right", true], [2.1, "right", false]]])
	out.append(["quarter pipe pop grab", Vector3(-20, 0, -20), 4.0, 9.5, 5.0, [[0.8, "pop", true], [1.35, "pop", false], [1.6, "grab", true], [2.4, "grab", false]]])
	out.append(["wallride", Vector3(38.2, 0, 0), 14.0, 7.5, 3.0, [[0.4, "pop", true], [0.75, "pop", false], [0.8, "lock", true], [1.6, "lock", false]]])
	out.append(["kerb hop", Vector3(8, 0, 2), 0.0, 5.0, 3.0, []])
	out.append(["drop 1.6 m", Vector3(-34, 1.6, 6), 0.0, 6.0, 3.0, []])
	out.append(["bank", Vector3(-9, 0, -10), 0.0, 8.0, 4.0, [[0.6, "pop", true], [1.0, "pop", false]]])
	out.append(["drop 3 m", Vector3(-54, 3.0, 6), 0.0, 6.5, 3.2, []])
	# up on to something (he lands with his legs still up and comes up from there), and popped when the wheels are already off it
	out.append(["onto a block", Vector3(73, 0, 10.2), 0.0, 6.0, 2.6, [[0.35, "pop", true], [0.8, "pop", false]]])
	for late: Array in [["", 0.05], ["very ", 0.11]]:
		out.append([late[0] + "late pop off a block", Vector3(73, 0.45, 0.0), 0.0, 5.0, 3.2, [[1.2, "pop", true], [1.52 + float(late[1]), "pop", false]]])
	out.append(["rest then ollie", Vector3(0, 0, 40), 0.0, 6.0, 5.0, [[3.0, "pop", true], [3.4, "pop", false]]])
	out.append(["sketchy landing", Vector3(0, 0, 10), 0.0, 6.0, 3.2, [[0.4, "pop", true], [0.8, "pop", false], [0.84, "left", true], [1.05, "left", false], [1.16, "left", true], [1.26, "left", false]]])
	out.append(["stumble into ledge", Vector3(20.3, 0, 2.6), 0.0, 3.9, 3.5, []])
	out.append(["axle stall", Vector3(-20, 0, -24), 0.0, 7.4, 5.0, [[0.6, "lock", true], [2.6, "lock", false]]])
	out.append(["axle stall pop out", Vector3(-20, 0, -24), 0.0, 7.4, 5.0, [[1.0, "lock", true], [2.2, "pop", true], [2.5, "pop", false], [2.6, "lock", false]]])
	out.append(["tail stall", Vector3(-20, 0, -24), 0.0, 7.4, 5.0, [[1.0, "lock", true], [1.2, "y", -1.0], [2.6, "lock", false], [2.6, "y", 0.0]]])
	out.append(["nose stall", Vector3(-20, 0, -24), 0.0, 7.4, 5.0, [[1.0, "lock", true], [1.2, "y", 1.0], [2.6, "lock", false], [2.6, "y", 0.0]]])
	out.append(["rock to fakie", Vector3(-20, 0, -24), 0.0, 7.4, 5.0, [[1.0, "lock", true], [1.30, "x", 1.0], [1.6, "x", 0.0], [2.6, "lock", false]]])
	out.append(["late flick", Vector3(0, 0, 10), 0.0, 6.0, 3.4, [[0.4, "pop", true], [0.8, "pop", false], [1.14, "flip", true], [1.22, "flip", false]]])
	out.append(["very late flick", Vector3(0, 0, 10), 0.0, 6.0, 3.4, [[0.4, "pop", true], [0.8, "pop", false], [1.34, "flip", true], [1.39, "flip", false]]])
	out.append(["steep angle land", Vector3(0, 0, 10), 0.0, 6.0, 2.6, [[0.4, "pop", true], [0.8, "pop", false], [0.84, "left", true], [1.02, "left", false]]])
	return out + wall_scenarios()


## Beside a wall (what is inside it is measured by wall_audit.gd).
func wall_scenarios() -> Array:
	var out: Array = []
	# along a tall wall: toes to it and heels to it, at the closest the sim allows and a little further off
	for off: float in [0.24, 0.34]:
		for v: float in [2.5, 5.5]:
			out.append(["along the wall %.2f m at %.1f" % [off, v], Vector3(40.0 - off, 0, 14), 0.0, v, 3.0, []])
			out.append(["back along the wall %.2f m at %.1f" % [off, v], Vector3(40.0 - off, 0, -30), 180.0, v, 3.0, []])
	# carving along it, towards it and away
	for x: float in [1.0, -1.0]:
		out.append(["carve by the wall %+.0f" % x, Vector3(39.5, 0, 12), 4.0 if x > 0 else -4.0, 5.0, 3.0, [[0.3, "x", x], [1.6, "x", -x], [2.4, "x", 0.0]]])
	# into it, at a walk and at a jog, from square on to nearly along it
	for deg: float in [15.0, 35.0, 60.0, 90.0]:
		for v: float in [1.5, 3.2]:
			out.append(["into the wall at %.0f deg %.1f" % [deg, v], Vector3(38.6, 0, 8), deg, v, 3.0, []])
	out.append(["stick held to the wall", Vector3(39.2, 0, 10), 10.0, 3.0, 4.0, [[0.2, "x", 1.0], [3.6, "x", 0.0]]])
	out.append(["ollies along the wall", Vector3(39.72, 0, 14), 0.0, 5.0, 3.0, [[0.3, "pop", true], [0.7, "pop", false], [1.6, "pop", true], [2.0, "pop", false]]])
	out.append(["grabs along the wall", Vector3(39.72, 0, 14), 0.0, 5.0, 3.0, [[0.3, "pop", true], [0.7, "pop", false], [0.78, "grab", true], [1.1, "grab", false]]])
	out.append(["manual along the wall", Vector3(39.72, 0, 14), 0.0, 5.0, 3.0, [[0.3, "y", -1.0], [0.4, "y", 1.0], [0.5, "y", 0.0]]])
	out.append(["powerslide by the wall", Vector3(39.6, 0, 14), 0.0, 6.0, 3.0, [[0.3, "left", true], [1.2, "left", false], [1.8, "right", true], [2.6, "right", false]]])
	# a corner: the block and the ground beside it
	out.append(["along the block", Vector3(-49.75, 0, 15), 0.0, 4.0, 3.0, []])
	return out


func build() -> TestKit:
	var holder := Node3D.new()
	root.add_child(holder)
	var kit := TestKit.new(holder)
	kit.plane("concrete", -80, -120, 80, 60)
	kit.box("granite", Vector3(20.0, 0, -16), Vector3(20.6, 0.42, 1), true)
	kit.rail("steel", PackedVector3Array([Vector3(30, 0.40, 1), Vector3(30, 0.40, -14)]))
	kit.quarter("concrete", Vector3(-20, 0, -30), Vector3(0, 0, -1), 24, 2.4, 86.0, 3.0)
	kit.bank("concrete", Vector3(-9, 0, -20), Vector3(0, 0, -1), 5, 0.9, 22.0, 4.0)
	kit.bank("concrete", Vector3(0, 0, -24), Vector3(0, 0, -1), 6, 1.4, 28.0, 4.0)
	kit.bank("brick", Vector3(60, 0, -24), Vector3(0, 0, -1), 16, 2.6, 24.0, 8.0)
	kit.box("brick", Vector3(40.0, 0, -40), Vector3(41.0, 5.0, 20), false)
	kit.box("granite", Vector3(6.0, 0, -12), Vector3(10.0, 0.15, -2), true)
	kit.box("concrete", Vector3(-38.0, 0, 0), Vector3(-30.0, 1.6, 12), true)
	kit.box("concrete", Vector3(-58.0, 0, 0), Vector3(-50.0, 3.0, 12), true)
	kit.box("concrete", Vector3(70.0, 0, -8), Vector3(76.0, 0.45, 4), true)
	kit.commit()
	return kit


## Random but plausible play: holds and taps of every button, steering, at the pace of a keen beginner.
func random_script(rng: RandomNumberGenerator, secs: float) -> Array:
	var out: Array = []
	var t := 0.4
	while t < secs:
		var r := rng.randf()
		if r < 0.34:
			var hold := rng.randf_range(0.05, 0.55)
			out.append([t, "pop", true])
			out.append([t + hold, "pop", false])
			t += hold + rng.randf_range(0.02, 0.15)
			var q := rng.randf()
			if q < 0.35:
				out.append([t, "x", float(rng.randi_range(-1, 1))])
				out.append([t, "y", float(rng.randi_range(-1, 1))])
				out.append([t + 0.02, "flip", true])
				var fh := rng.randf_range(0.05, 0.30)
				out.append([t + 0.02 + fh, "flip", false])
				out.append([t + 0.06, "x", 0.0])
				out.append([t + 0.06, "y", 0.0])
				t += fh
			elif q < 0.55:
				out.append([t, "x", float(rng.randi_range(-1, 1))])
				out.append([t, "y", float(rng.randi_range(-1, 1))])
				out.append([t + 0.02, "grab", true])
				var gh := rng.randf_range(0.1, 0.7)
				out.append([t + 0.02 + gh, "grab", false])
				out.append([t + 0.06, "x", 0.0])
				out.append([t + 0.06, "y", 0.0])
				t += gh
			elif q < 0.80:
				out.append([t, "lock", true])
				out.append([t + 0.15, "x", float(rng.randi_range(-1, 1))])
				out.append([t + 0.15, "y", float(rng.randi_range(-1, 1))])
				var lh := rng.randf_range(0.3, 2.0)
				out.append([t + 0.6, "x", 0.0])
				out.append([t + 0.6, "y", 0.0])
				out.append([t + lh, "lock", false])
				t += lh
			if rng.randf() < 0.4:
				var side := "left" if rng.randf() < 0.5 else "right"
				var sh := rng.randf_range(0.08, 0.8)
				out.append([t - 0.05, side, true])
				out.append([t - 0.05 + sh, side, false])
		elif r < 0.60:
			var x := [-1.0, 1.0, -0.5, 0.5][rng.randi_range(0, 3)] as float
			var d := rng.randf_range(0.15, 1.1)
			out.append([t, "x", x])
			out.append([t + d, "x", 0.0])
			t += d
		elif r < 0.72:
			var y := 1.0 if rng.randf() < 0.75 else -1.0
			var d := rng.randf_range(0.2, 1.2)
			out.append([t, "y", y])
			out.append([t + d, "y", 0.0])
			t += d
		elif r < 0.82:
			var side := "left" if rng.randf() < 0.5 else "right"
			var d := rng.randf_range(0.05, 0.8)
			out.append([t, side, true])
			out.append([t + d, side, false])
			t += d
		elif r < 0.92:
			var d := rng.randf_range(0.2, 1.6)
			out.append([t, "lock", true])
			if rng.randf() < 0.3:
				out.append([t - 0.05, "y", 1.0])
				out.append([t + 0.2, "y", 0.0])
			out.append([t + d, "lock", false])
			t += d
		else:
			out.append([t, "flip", true])
			out.append([t + 0.1, "flip", false])
		t += rng.randf_range(0.05, 0.9)
	return out


func _run_fuzz(wq: WorldQuery, es: EdgeSet, spawns: Array) -> void:
	var rng := RandomNumberGenerator.new()
	var bad := 0
	var kinds := {}
	var frames := 0
	for k in fuzz:
		rng.seed = seed0 * 1000 + k
		var sp: Array = spawns[k % spawns.size()]
		var sc := ["fuzz %d" % (seed0 * 1000 + k), sp[0], sp[1], 5.0, FUZZ_SECS, random_script(rng, FUZZ_SECS)]
		if only != "" and not String(sc[0]).ends_with(only):
			continue
		var r := audit(sc[0], sc, k % 4 == 3, wq, es, true)
		results.append(r)
		bad += r.faults.size()
		frames += int(FUZZ_SECS * FPS)
		for x: Array in r.faults:
			var key: String = String(x[0]) + " " + String(x[4])
			kinds[key] = int(kinds.get(key, 0)) + 1
		print("%-14s faults %3d   worst %s" % [sc[0], r.faults.size(), r.worst])
		if only != "":
			for x: Array in r.faults:
				print("     fault %s %s f%d %.1f  %s" % [x[0], x[2], x[1], x[3], x[4]])
			print("   events: ", ",".join(r.events))
		await process_frame
	var mins := frames / 60.0 / FPS
	print("%d plays, %.1f min, %d faults, %.2f a minute" % [results.size(), mins, bad, bad / maxf(mins, 0.01)])
	var ks := kinds.keys()
	ks.sort_custom(func(a, b): return kinds[a] > kinds[b])
	for x in ks.slice(0, 24):
		print("   %4d  %s" % [kinds[x], x])
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"thresholds": {"slip_mm": SLIP_MM, "lift_mm": LIFT_MM, "plant_mm": PLANT_MM, "jump_mm": JUMP, "turn_deg": TURN}, "plays": results, "faults": bad, "minutes": mins, "kinds": kinds}, " "))
		fa.close()
	quit(1 if bad > 0 else 0)


func _run() -> void:
	await process_frame
	if fuzz > 0 and on_level:
		var lv := Level.new()
		lv.auto_load = false
		root.add_child(lv)
		lv.load_level()
		await physics_frame
		await physics_frame
		var sp: Array = []
		for s in lv.meta.spawns:
			var d: Array = s.dir
			sp.append([Vector3(s.pos[0], s.pos[1], s.pos[2]), rad_to_deg(atan2(d[0], -d[2]))])
		await _run_fuzz(WorldQuery.new(root.get_world_3d()), lv.edges, sp)
		return
	var kit := build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in kit.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	if fuzz > 0:
		await _run_fuzz(wq, es, [[Vector3(0, 0, 10), 0.0], [Vector3(20, 0, 9), 4.0], [Vector3(29.4, 0, 9), 2.0], [Vector3(-20, 0, -18), 0.0], [Vector3(-9, 0, -8), 0.0], [Vector3(0, 0, -12), 0.0], [Vector3(-34, 1.6, 8), 0.0], [Vector3(36, 0, 0), 14.0], [Vector3(8, 0, 3), 0.0]])
		return
	var bad := 0
	for goofy: bool in [false, true]:
		for sc: Array in scenarios():
			var name: String = sc[0] + (" (goofy)" if goofy else "")
			if only != "" and not name.contains(only):
				continue
			if goofy and only == "" and not (sc[0] in ["ollie full", "kickflip", "treflip", "ledge crook", "manual", "revert left", "roll and push", "grab indy", "quarter pipe"]):
				continue
			var r := audit(name, sc, goofy, wq, es)
			results.append(r)
			var n: int = r.faults.size()
			bad += n
			var ev := ",".join(r.events)
			print("%-28s slip %5.1f lift %5.1f plant %5.1f | jump hips %5.1f chest %5.1f head %5.1f hand %5.1f knee %5.1f board %5.1f turn %4.1f | faults %d %s" % [name, r.slip, r.lift, r.plant, r.jump.Hips, r.jump.UpperChest, r.jump.Head, r.jump.Hand, r.jump.Knee, r.jump.Board, r.turn, n, r.worst])
			if only != "":
				print("   events: ", ev)
				for x: Array in r.faults:
					print("     fault %s %s f%d %.1f" % [x[0], x[2], x[1], x[3]])
	print("%d moves, %d faults" % [results.size(), bad])
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"thresholds": {"slip_mm": SLIP_MM, "lift_mm": LIFT_MM, "plant_mm": PLANT_MM, "jump_mm": JUMP, "turn_deg": TURN}, "moves": results, "faults": bad}, " "))
		fa.close()
	quit(1 if bad > 0 else 0)


func audit(name: String, sc: Array, goofy: bool, wq: WorldQuery, es: EdgeSet, go_on := false) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	sim.goofy = goofy
	var dir := Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2])))
	# (nobody is moved to an edge who does not lean: a grind begins where he comes down on it by himself; the same press from where it always began is a play of its own)
	if (sc[0] as String).begins_with("ledge ") or (sc[0] as String).begins_with("rail "):
		var type: String = (sc[0] as String).get_slice(" ", 1)
		sc = sc.duplicate()
		sc[1] = load("res://tests/air_audit.gd").start_for(wq, es, sc[1], sc[2], sc[3], sc[5], {"5-0": "50", "nosegrind": "nose"}.get(type, type), goofy)
	sim.reset(sc[1], dir, sc[3], 7)
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var script: Array = sc[5].duplicate()
	script.sort_custom(func(a, b): return a[0] < b[0])
	var k := 0
	var frames := int(float(sc[4]) * FPS)
	var hist := {}          # joint -> [prev2, prev]
	var qhist := {}
	var r := {"name": name, "slip": 0.0, "lift": 0.0, "plant": 0.0, "jump": {"Hips": 0.0, "UpperChest": 0.0, "Head": 0.0, "Hand": 0.0, "Knee": 0.0, "Board": 0.0}, "turn": 0.0, "faults": [], "events": [], "worst": ""}
	var start := [null, null]
	var plant_start = null
	var joints := {"Hips": RiderRig.HIPS, "UpperChest": RiderRig.UCHEST, "Head": RiderRig.HEAD, "LHand": RiderRig.LH, "RHand": RiderRig.RH, "LKnee": RiderRig.LLL, "RKnee": RiderRig.RLL}
	var worst_amt := 0.0
	var hard := -9          # frame of the last real impact: only the board may stop dead there
	var settle := 0
	var last_ev := ""
	var n_faults := 0
	var hard_v := 0.0       # how much the board's velocity changed there
	for f in frames:
		var t := f / float(FPS)
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			var v_was := an._tick_vel
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				r.events.append("%s@%.2f" % [e.e, e.t])
				last_ev = e.e
				if OS.has_environment("TRACE_EV") and absi(f - int(OS.get_environment("TRACE_EV"))) < 90:
					var show := {}
					for q: String in e:
						if not q in ["e", "t", "pos"]:
							show[q] = snappedf(e[q], 0.01) if e[q] is float else e[q]
					print("   ev f%d %s up %s fwd %s vel %s slide %.0f %s" % [f, e.e, sim.up, sim.fwd, sim.vel, sim.slide_yaw, show])
				if e.e in ["land", "pop", "lock", "hop", "wall", "wall_end", "grind_end", "bump", "clip", "roll_off", "respawn"]:
					# two knocks in two frames: the harder one still rings
					var dvh := (sim.vel - v_was).length()
					hard_v = maxf(dvh, hard_v if f - hard <= 1 else 0.0)
					hard = f
			sim.events.clear()
		an.update(1.0 / FPS, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			hist.clear()
			qhist.clear()
			if not go_on:
				break
			# the fall is the ragdoll's: straight to rolling again, and nothing counts till it settles
			sim.respawn()
			sim.events.clear()
			an.teleport()
			start = [null, null]
			plant_start = null
			settle = f + 20
			continue
		if f < settle:
			continue
		if f < 20:
			continue
		# --- feet
		for i in 2:
			var rig := an.rig
			var fg: Transform3D = rig.g[RiderRig.LF if i == 0 else RiderRig.RF]
			var fq := (fg.basis * (rig.rest_g[RiderRig.LF if i == 0 else RiderRig.RF].basis.inverse())).get_rotation_quaternion()
			var sole := fg.origin - fq * Vector3(0, rig.ankle_h, -rig.sole_shift)
			var deck := an.board.transform.affine_inverse() * sole
			if an.contact[i] and not an.sliding[i]:
				if start[i] == null:
					start[i] = deck
				var dd: Vector3 = deck - start[i]
				var slip := Vector2(dd.x, dd.z).length() * 1000.0
				# (the part of the sole that is nearest to the deck as it is there, nose and tail rising: a shoe may stand on its edge)
				var inv := an.board.transform.affine_inverse()
				var near := 9.0
				for e: Vector3 in SOLE:
					var sp := inv * (sole + fq * e)
					near = minf(near, sp.y - RiderAnimator.DECK - Board.rise(sp.z))
				var lift := absf(near) * 1000.0
				r.slip = maxf(r.slip, slip)
				r.lift = maxf(r.lift, lift)
				if slip > SLIP_MM:
					r.faults.append(["slip", f, i, slip])
				if lift > LIFT_MM:
					r.faults.append(["lift", f, i, lift])
			else:
				start[i] = null
		if an.planted:
			var i2 := 1 if an.facing > 0.0 else 0
			var fg2: Transform3D = an.rig.g[RiderRig.LF if i2 == 0 else RiderRig.RF]
			var fq2 := (fg2.basis * (an.rig.rest_g[RiderRig.LF if i2 == 0 else RiderRig.RF].basis.inverse())).get_rotation_quaternion()
			var tb2: int = RiderRig.LT if i2 == 0 else RiderRig.RT
			var tq2 := (an.rig.g[tb2].basis * an.rig.rest_g[tb2].basis.inverse()).get_rotation_quaternion()
			var bend: Vector3 = an.rig.rest_g[tb2].origin - an.rig.rest_g[RiderRig.LF if i2 == 0 else RiderRig.RF].origin + Vector3(0, an.rig.ankle_h, -an.rig.sole_shift)
			bend.x = 0.0
			var sole2 := an.global_transform * (fg2.origin - fq2 * Vector3(0, an.rig.ankle_h, -an.rig.sole_shift) + fq2 * bend + tq2 * (TIP - bend))
			if plant_start == null:
				plant_start = sole2
			else:
				var pd: Vector3 = sole2 - plant_start
				var pm := Vector2(pd.x, pd.z).length() * 1000.0
				r.plant = maxf(r.plant, pm)
				if pm > PLANT_MM:
					r.faults.append(["plant", f, i2, pm])
		else:
			plant_start = null
		# --- jumps, in world space
		for j: String in joints:
			var p := an.global_transform * an.rig.g[joints[j]].origin
			# The shank carries half of a board's dead stop into the knee. (Row 138 of rounds/04/limits/put_back.md: "nothing in the repository measures it"; tools/anim/knee_impact.py does. Of 24 legs of tracked people that come
			# down, the ankle at 1 m/s and faster, the knee changes its speed by 0.92 of what the ankle does in the middle, 0.76 a tenth, 0.63 the least; none by half or less. And it cannot: the ankle stops in the picture the
			# wheels do, the hip goes on, so a knee bent to 105 degrees changes by 0.82 of it, one bent to 120 by 1.00, and none by less than 0.5. A knee that keeps 70 mm is one that comes down slower than 4.2 m/s.)
			var allow := 0.5 * hard_v * 1000.0 / FPS if f - hard <= 1 and j.ends_with("Knee") else 0.0
			_jump(r, hist, j, p, f, allow)
			var q := (an.global_transform.basis * an.rig.g[joints[j]].basis).get_rotation_quaternion()
			_turn(r, qhist, j, q, f)
		if f - hard <= 2:
			hist.erase("Board")
		else:
			_jump(r, hist, "Board", an.board_xf * Vector3(0, RiderAnimator.DECK, 0), f, 0.0)
		while n_faults < r.faults.size():
			r.faults[n_faults].append("%s after %s" % [["RIDE", "AIR", "GRIND", "WALL", "BAIL"][sim.state], last_ev])
			n_faults += 1
		if OS.has_environment("TRACE_LEG") and name.contains(OS.get_environment("TRACE_LEG")):
			var L := OS.get_environment("SIDE") == "L"
			var ii := 0 if L else 1
			var G: Array = an.rig.g
			var hipj: Vector3 = G[RiderRig.LUL if L else RiderRig.RUL].origin
			var kneej: Vector3 = G[RiderRig.LLL if L else RiderRig.RLL].origin
			var ankj: Vector3 = G[RiderRig.LF if L else RiderRig.RF].origin
			print("   f%03d %s hip %s knee %s ank %s ft %s att %.2f step %.2f kdir %s reach %.3f push %.2f comp %.3f up %s bp %s boff %s by %s" % [f, ["RIDE", "AIR", "GRIND", "WALL", "BAIL"][sim.state], hipj, kneej, ankj, an.ft[ii], an.ft_att[ii], an.step_t[ii], an.kdir[ii], hipj.distance_to(ankj) / float(an.rig.len_ul[ii] + an.rig.len_ll[ii]), sim.push_t, an.comp, sim.up, an.bp, an.b_off, an.board.transform.basis.z])
		if OS.has_environment("TRACE_ARM") and name.contains(OS.get_environment("TRACE_ARM")):
			var G2: Array = an.rig.g
			var q2 := (G2[RiderRig.RH] as Transform3D).basis.get_rotation_quaternion()
			print("   f%03d gw %.3f sh %s el %s wr %s pt %s handq %s" % [f, an.grab_w, G2[RiderRig.RUA].origin, G2[RiderRig.RLA].origin, G2[RiderRig.RH].origin, an.C * (an.board_local * an.grab_point), q2])
		if frames_of != "" and name.contains(frames_of):
			var jn: String = OS.get_environment("JOINT") if OS.has_environment("JOINT") else "Hips"
			var hp := an.global_transform * an.rig.g[joints.get(jn, RiderRig.HIPS)].origin
			print("   f%03d %s hips %s board %.3f comp %.3f  up %s fwd %s ln %s lt %.2f Bw %.1f wff %.1f" % [f, ["RIDE", "AIR", "GRIND", "WALL", "BAIL"][sim.state], hp, an.board_xf.origin.y, an.comp, sim.up, sim.fwd, sim.land_n, sim.land_t, an.Bw.length(), an.w_ff.length()])
	an.queue_free()
	for x: Array in r.faults:
		var amt: float = x[3] / {"slip": SLIP_MM, "lift": LIFT_MM, "plant": PLANT_MM}.get(x[0], JUMP.get(x[0], TURN))
		if amt > worst_amt:
			worst_amt = amt
			r.worst = "%s f%d %.1f" % [x[0] + ("" if not (x[2] is String) else " " + x[2]), x[1], x[3]]
	return r


func _jump(r: Dictionary, hist: Dictionary, j: String, p: Vector3, f: int, allow: float) -> void:
	var key := "Hand" if j.ends_with("Hand") else ("Knee" if j.ends_with("Knee") else j)
	if hist.has(j):
		var h: Array = hist[j]
		if h.size() == 2:
			var d: float = (p - (h[1] * 2.0 - h[0])).length() * 1000.0
			r.jump[key] = maxf(r.jump[key], d - allow)
			if d > JUMP[key] + allow:
				r.faults.append([key, f, j, d])
			hist[j] = [h[1], p]
		else:
			hist[j] = [h[0], p]
	else:
		hist[j] = [p]


func _turn(r: Dictionary, qh: Dictionary, j: String, q: Quaternion, f: int) -> void:
	if qh.has(j):
		var h: Array = qh[j]
		if h.size() == 2:
			var d1: Quaternion = h[1] * h[0].inverse()
			var pred: Quaternion = (d1 * h[1]).normalized()
			var a := rad_to_deg(pred.angle_to(q))
			r.turn = maxf(r.turn, a)
			if a > TURN:
				r.faults.append(["turn", f, j, a])
			qh[j] = [h[1], q]
		else:
			qh[j] = [h[0], q]
	else:
		qh[j] = [q]
