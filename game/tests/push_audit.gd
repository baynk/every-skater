extends SceneTree
## Every push there is: from standing and at 3, 5, 6 and 7 m/s, PUSH held and as he pushes by himself, regular, goofy and switch.
## The parts of each in seconds and metres, on the drawn skeleton (tests/push.gd).
##   godot --headless --fixed-fps 60 --path game -s res://tests/push_audit.gd -- [--json ABS.json]
## The same for tracked skaters, and both beside each other: tools/anim/push_parts.py [--ours ABS.json]

const PU := preload("res://tests/push.gd")
const F := Vector3(0, 0, -1)
const KEYS := ["speed", "off_s", "ground_s", "ground_m", "plant_x", "off_x", "back_x", "back_tail", "behind_s", "high_heel", "high_low", "high_s", "air_s", "swing_s", "whole_s", "fast", "turn_after_s", "turn_before_s", "turn_x",
	"land_x", "yaw_ground", "yaw_touch", "yaw_land", "pitch_back", "knee_s_plant", "knee_s_min", "knee_s_land", "knee_p_off", "knee_p_min", "trunk_plant", "trunk_off", "trunk_land", "hip_plant", "hip_min", "hip_off", "hip_land", "pel_plant", "pel_off", "reach_p", "drop_p", "elbow_p", "reach_o", "drop_o", "elbow_o", "reach_most"]


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var holder := Node3D.new()
	root.add_child(holder)
	var k := TestKit.new(holder)
	k.plane("concrete", -120, -260, 120, 60)
	k.commit()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	es.build()
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), es)
	var runs: Array = []
	for who: Array in [["regular", false, false], ["switch", false, true], ["goofy", true, false]]:
		for v: float in [0.0, 3.0, 5.0, 6.0, 7.0]:
			runs.append(ride(holder, sim, "%s %s" % [who[0], "standing" if v == 0.0 else "%.0f m/s" % v], who[1], who[2], v, true, 3.4 if v == 0.0 else 1.9))
		if not who[1]:
			runs.append(ride(holder, sim, "%s by himself" % who[0], who[1], who[2], 2.0, false, 4.0))
	# (the one in rounds/01/push_before.jpg and push_after.jpg)
	runs.append(ride(holder, sim, "as filmed, 2.2 m/s", false, false, 2.2, true, 1.0))
	print("%-20s %s" % ["", " ".join(KEYS.map(func(x): return "%7s" % String(x).left(7)))])
	for r: Dictionary in runs:
		for p: Dictionary in r.parts:
			print("%-20s %s" % [r.name.left(20), " ".join(KEYS.map(func(x): return "%7.2f" % float(p.get(x, NAN)) if absf(float(p.get(x, 0.0))) < 20.0 else "%7.0f" % float(p.get(x, NAN))))])
	var js := _arg("--json", "")
	if js != "":
		var tr: Array = []
		for r: Dictionary in runs:
			var d := PU.as_track(r.frames, r.name)
			tr.append(d)
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"runs": tr}))
		fa.close()
	quit(0)


func ride(holder: Node3D, sim: SkaterSim, name: String, goofy: bool, switched: bool, speed: float, held: bool, secs: float) -> Dictionary:
	sim.goofy = goofy
	sim.reset(Vector3(0, 0, 40), F, speed, 7)
	sim.switched = switched
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	var inp := SimInput.new()
	var L: Array = []
	for f in int((secs + 0.5) * 60.0):
		var t := f / 60.0 - 0.5
		inp.push = held and t >= 0.0
		# (he rolls at that speed until PUSH is pressed)
		if t < 0.0:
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
	an.queue_free()
	var P: Array = []
	for ev: Array in PU.find(L):
		P.append(PU.parts(L, ev))
	return {"name": name, "frames": L, "parts": P}
