extends "res://tests/motion_audit.gd"
## Does the moving cloth behave, in every scripted move and in falls? Needs a window (a rendering device), not --headless:
##   godot --fixed-fps 60 --path game --resolution 320x180 -s res://tests/cloth_audit.gd -- [--json ABS.json] [--only NAME or NAME;NAME;NAME] [--dump ABS.bin] [--every 10] [--fps 60] [--part moves|falls|rest|rates]
##     [--shots ABS_DIR --at "play:frame,frame;play:frame" [--from DEGREES] [--dist 1.6] [--look 0.8]]     pictures of those frames (use --resolution 960x540)
##
## Checked, written before the cloth was tuned:
##   numbers   no place, normal or velocity is ever not a number
##   leash     no bit of cloth is further from its target than it may be, plus what it takes to keep it out of the body (OVER_MM)
##   rest      2 s after he stands still (from a run, from a spin, from a fall of the whole body) every bit of cloth is within REST_MM of the same place
##   jitter    while he stands still the cloth moves less than JITTER_MM a frame against its targets, on average
##   rates     at 30, 60 and 120 pictures a second the mean swing of each part of the clothes is the same within RATE_MM
##   cut       put somewhere else in one frame, the cloth is there too and does not fly after him
## What is inside what is measured by tools/char/tests/test_cloth_motion.py on the frames --dump keeps.

const OVER_MM := 30.0           # a body may push cloth this much further than its leash
const REST_MM := 2.0
const JITTER_MM := 0.3
const RATE_MM := 4.0
const MEASURE := """#version 450
layout(local_size_x = 64) in;
layout(set = 0, binding = 0, std430) restrict readonly buffer B0 { vec4 stat[]; };
layout(set = 0, binding = 1, std430) restrict readonly buffer B1 { vec4 T1[]; };
layout(set = 0, binding = 2, std430) restrict readonly buffer B2 { vec4 XA[]; };
layout(set = 0, binding = 3, std430) restrict readonly buffer B3 { vec4 V[]; };
layout(set = 0, binding = 4, std430) restrict readonly buffer B4 { vec4 NX[]; };
layout(set = 0, binding = 5, std430) restrict buffer B5 { vec4 P[]; };
layout(set = 0, binding = 6, std430) restrict buffer B6 { int R[]; };
layout(push_constant, std430) uniform PC { ivec4 k; } pc;
// R: 0 count of not-a-number, 1 most over the leash (um), 2 sum of steps against the target (um/8), 3 count, 4 fastest (mm/s),
//    5.. per region of 8: sum of distance from target (um/8), count, most (um)
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= uint(pc.k.x)) return;
	vec4 s = stat[i * 4u];
	vec3 x = XA[i].xyz, t = T1[i].xyz, d = x - t;
	if (any(isnan(x)) || any(isinf(x)) || any(isnan(V[i].xyz)) || any(isnan(NX[i].xyz)) || any(greaterThan(abs(x), vec3(50.0)))) atomicAdd(R[0], 1);
	float r = length(d);
	atomicMax(R[1], int((r - max(s.w, 0.0)) * 1e6));
	atomicAdd(R[2], int(length(d - P[i].xyz) * 1.25e5));
	atomicAdd(R[3], 1);
	atomicMax(R[4], int(length(V[i].xyz) * 1e3));
	P[i] = vec4(d, 0.0);
	int g = stat[i * 4u + 3u].w > 0.5 ? (s.y > 1.25 ? 0 : (s.y > 1.0 ? 1 : 2)) : (s.y > 0.75 ? 4 : (s.y > 0.45 ? 5 : 6));
	if (stat[i * 4u + 3u].w > 0.5 && abs(s.x) > 0.24) g = 3;
	atomicAdd(R[8 + g * 4], int(r * 1.25e5));
	atomicAdd(R[9 + g * 4], 1);
	atomicMax(R[10 + g * 4], int(r * 1e6));
}
"""
const REGIONS := ["shirt chest", "shirt middle", "shirt hem", "sleeves", "trousers seat and thigh", "trousers knee", "trousers shin"]

var dump_file := ""
var every := 10
var fps := 60
var part := ""
var report := {}
var fails: Array = []
var dump := PackedByteArray()
var dump_index: Array = []
var dump_n := 0
var shots_dir := ""
var shots := {}
var shot_from := 80.0
var shot_dist := 1.6
var shot_look := 0.8
var cam: Camera3D
var targets_only := false
var hide := ""
var skip := 0
var tune := {}
var last_edges: Array = []
var _m := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		match a[i]:
			"--json":
				json_out = a[i + 1]
				i += 1
			"--only":
				only = a[i + 1]
				i += 1
			"--dump":
				dump_file = a[i + 1]
				i += 1
			"--every":
				every = int(a[i + 1])
				i += 1
			"--fps":
				fps = int(a[i + 1])
				i += 1
			"--part":
				part = a[i + 1]
				i += 1
			"--shots":
				shots_dir = a[i + 1]
				i += 1
			"--at":
				for e in a[i + 1].split(";", false):
					var at := e.rfind(":")
					shots[e.substr(0, at)] = Array(e.substr(at + 1).split(",", false)).map(func(z: String) -> int: return int(z))
				i += 1
			"--from":
				shot_from = float(a[i + 1])
				i += 1
			"--dist":
				shot_dist = float(a[i + 1])
				i += 1
			"--look":
				shot_look = float(a[i + 1])
				i += 1
			"--targets":          # the pictures show the targets (no swing at all)
				targets_only = true
			"--skip":
				skip = int(a[i + 1])
				i += 1
			"--hide":
				hide = a[i + 1]
				i += 1
			"--tune":             # numbers of ClothSim, as air=0,gust=0.5 (to see what does what)
				for e in a[i + 1].split(",", false):
					tune[e.get_slice("=", 0)] = float(e.get_slice("=", 1))
				i += 1
		i += 1
	_run.call_deferred()


func build() -> TestKit:
	var kit := super.build()
	last_edges = kit.edges
	return kit


# ---- measuring on the GPU ------------------------------------------------------------------------

func _meter(c: ClothSim) -> void:
	if _m.has("c") and _m.c == c:
		return
	_m = {"c": c}
	var rd := c.rd
	var src := RDShaderSource.new()
	src.source_compute = MEASURE
	var spv := rd.shader_compile_spirv_from_source(src)
	assert(spv.compile_error_compute == "", spv.compile_error_compute)
	_m.sh = rd.shader_create_from_spirv(spv)
	_m.pipe = rd.compute_pipeline_create(_m.sh)
	_m.p = rd.storage_buffer_create(int(c.head.all) * 16)
	_m.r = rd.storage_buffer_create(64 * 4)
	var us: Array[RDUniform] = []
	var ids := [c.buffer("stat"), c.buffer("T1"), c.buffer("XA"), c.buffer("V"), c.buffer("NX"), _m.p, _m.r]
	for b in ids.size():
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = b
		u.add_id(ids[b])
		us.append(u)
	_m.set = rd.uniform_set_create(us, _m.sh, 0)


func _unmeter() -> void:
	if _m.has("c"):
		var rd := RenderingServer.get_rendering_device()
		for k: String in ["p", "r", "pipe", "sh"]:
			rd.free_rid(_m[k])
	_m = {}


## What the cloth did in the frame just worked out.
func measure(c: ClothSim) -> PackedInt32Array:
	_meter(c)
	var rd := c.rd
	rd.buffer_clear(_m.r, 0, 256)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _m.pipe)
	rd.compute_list_bind_uniform_set(cl, _m.set, 0)
	var pc := PackedInt32Array([int(c.head.cloth), 0, 0, 0]).to_byte_array()
	rd.compute_list_set_push_constant(cl, pc, pc.size())
	rd.compute_list_dispatch(cl, ClothSim.groups(int(c.head.cloth)), 1, 1)
	rd.compute_list_end()
	return rd.buffer_get_data(_m.r).to_int32_array()


func _keep(c: ClothSim, sk: Skeleton3D, nm: String, f: int) -> void:
	if dump_file == "":
		return
	if dump_index.is_empty() or dump_index[-1][0] != nm:
		dump_index.append([nm, dump_n, 0, []])
	# the cloth as it is drawn, the body, and the skin matrices, in the skeleton's axes turned to the world's
	var x := c.rd.buffer_get_data(c.buffer("XA"))
	var drawn: String = (c.get_script() as Script).get_script_constant_map().get("DRAWN", "XA")
	if drawn != "XA":
		var n := (int(c.head.cloth) + int(c.head.follow)) * 16
		x = c.rd.buffer_get_data(c.buffer(drawn), 0, n) + x.slice(n)
	dump.append_array(x)
	dump.append_array(c.rd.buffer_get_data(c.buffer("T1")))
	dump.append_array(c._fr.to_byte_array())
	dump_n += 1
	dump_index[-1][2] += 1
	dump_index[-1][3].append(f)


## A picture of this frame, from the side the rider faces turned by `shot_from` degrees.
func _shoot(sk: Skeleton3D, nm: String, f: int) -> void:
	if shots_dir == "" or not (f in (shots.get(nm, []) as Array)):
		return
	if cam == null:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, 40, 0)
		sun.shadow_enabled = true
		sun.light_energy = 1.4
		root.add_child(sun)
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.55, 0.6, 0.66)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.75, 0.8, 0.9)
		env.ambient_light_energy = 0.55
		we.environment = env
		root.add_child(we)
		cam = Camera3D.new()
		cam.fov = 40.0
		cam.near = 0.05
		root.add_child(cam)
		cam.make_current()
	var at := sk.global_position + Vector3(0, shot_look, 0)
	var fw := sk.global_basis.z
	fw.y = 0.0
	var dir := fw.normalized().rotated(Vector3.UP, deg_to_rad(shot_from))
	cam.global_position = at + dir * shot_dist + Vector3(0, 0.15, 0)
	cam.look_at(at)
	# the cloth has been worked out already (nothing is done twice): the engine needs turns of its loop to hand the pose to the picture
	await process_frame
	await process_frame
	RenderingServer.force_draw(true, 1.0 / 60.0)
	DirAccess.make_dir_recursive_absolute(shots_dir)
	root.get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [shots_dir, nm.replace(" ", "_").replace("(", "").replace(")", ""), f], 0.92)


# ---- plays ---------------------------------------------------------------------------------------

func _start(sc: Array, goofy: bool, wq: WorldQuery, es: EdgeSet) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(wq, es)
	sim.goofy = goofy
	sim.reset(sc[1], Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2]))), sc[3], 7)
	var an := RiderAnimator.new()
	root.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var c := (an.skel.get_node("Dress") as Hero).cloth
	if hide != "":
		for m: Node in an.skel.find_children("*", "MeshInstance3D", true, false):
			if hide.split(",").has(String(m.name)):
				(m as MeshInstance3D).visible = false
	c.skip = skip
	for k: String in tune:
		c.set(k, tune[k])
	return {"sim": sim, "an": an, "cloth": c}


func _stop(d: Dictionary) -> void:
	_unmeter()
	(d.an as Node).free()


func _move(sc: Array, name_: String, goofy: bool, wq: WorldQuery, es: EdgeSet, rate: int, each: Callable) -> Dictionary:
	var d := _start(sc, goofy, wq, es)
	var sim: SkaterSim = d.sim
	var an: RiderAnimator = d.an
	var c: ClothSim = d.cloth
	var inp := SimInput.new()
	var script: Array = sc[5].duplicate()
	script.sort_custom(func(a, b): return a[0] < b[0])
	var k := 0
	var r := {"name": name_, "nan": 0, "over": 0.0, "over_at": -1, "fast": 0.0, "sum": [], "n": [], "most": []}
	for g in REGIONS.size():
		r.sum.append(0.0)
		r.n.append(0)
		r.most.append(0.0)
	for f in int(float(sc[4]) * rate):
		var t := f / float(rate)
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 120 / rate:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / rate, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		if targets_only:
			c.reset()
		c.run()
		var m := measure(c)
		_add(r, m)
		if m[1] / 1000.0 >= r.over:
			r.over_at = f
		if each.is_valid():
			each.call(d, f)
		if (f > 6 or every == 1) and f % every == 0:
			_keep(c, an.skel, name_, f)
		await _shoot(an.skel, name_, f)
		if f % 20 == 0:
			RenderingServer.force_draw(false, 1.0 / rate)
	_stop(d)
	return r


func _add(r: Dictionary, m: PackedInt32Array) -> void:
	r.nan += m[0]
	r.over = maxf(r.over, m[1] / 1000.0)
	r.fast = maxf(r.fast, m[4] / 1000.0)
	for g in REGIONS.size():
		r.sum[g] += m[8 + g * 4] / 125.0
		r.n[g] += m[9 + g * 4]
		r.most[g] = maxf(r.most[g], m[10 + g * 4] / 1000.0)


func _line(r: Dictionary) -> String:
	var s := ""
	for g in REGIONS.size():
		s += " %4.1f/%4.0f" % [r.sum[g] / maxf(r.n[g], 1.0), r.most[g]]
	return s


func fail(what: String) -> void:
	fails.append(what)
	print("FAIL ", what)


func _run() -> void:
	await process_frame
	if RenderingServer.get_rendering_device() == null:
		print("no rendering device: run it with a window")
		quit(2)
		return
	build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in last_edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	var first := Hero.build()
	if (first.get_node("Dress") as Hero).cloth == null:
		print("no cloth: game/char/hero/cloth.bin missing or of another hero")
		quit(2)
		return
	first.free()
	if part in ["", "moves"]:
		await _moves(wq, es)
	if part in ["", "rest"]:
		await _rest(wq, es)
	if part in ["", "rates"]:
		await _rates(wq, es)
	if part in ["", "falls"]:
		await _falls()
	if dump_file != "":
		var fa := FileAccess.open(dump_file, FileAccess.WRITE)
		var h := JSON.stringify({"index": dump_index, "frames": dump_n}).to_utf8_buffer()
		fa.store_32(h.size())
		fa.store_buffer(h)
		fa.store_buffer(dump)
		fa.close()
		print("kept ", dump_n, " frames in ", dump_file)
	report["fails"] = fails
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify(report, " "))
		fa.close()
	print("%d failures" % fails.size())
	quit(1 if fails.size() > 0 else 0)


func _moves(wq: WorldQuery, es: EdgeSet) -> void:
	print("mean/most distance from the target, mm: ", REGIONS)
	var rows: Array = []
	for goofy: bool in [false, true]:
		for sc: Array in scenarios():
			var nm: String = sc[0] + (" (goofy)" if goofy else "")
			if only.contains(";") and not (nm in only.split(";")) or not only.contains(";") and only != "" and not nm.contains(only):
				continue
			if goofy and only == "" and not (sc[0] in ["ollie full", "kickflip", "treflip", "ledge crook", "manual", "revert left", "roll and push", "grab indy", "quarter pipe"]):
				continue
			var r: Dictionary = await _move(sc, nm, goofy, wq, es, fps, Callable())
			rows.append(r)
			print("%-28s nan %d over %5.1f (frame %d) fastest %5.1f |%s" % [nm, r.nan, r.over, r.over_at, r.fast, _line(r)])
			if r.nan > 0:
				fail("%s: %d not a number" % [nm, r.nan])
			if r.over > OVER_MM:
				fail("%s: %.1f mm past the leash" % [nm, r.over])
	report["moves"] = rows


## Standing still after three different things: the cloth must come to the same rest, and stay there.
func _rest(wq: WorldQuery, es: EdgeSet) -> void:
	var rest: Array = []
	var jit: Array = []
	for how: String in ["put down", "run", "spin", "drop"]:
		var d := _start(["", Vector3(0, 0, 10), 0.0, 0.0, 1.0, []], false, wq, es)
		var an: RiderAnimator = d.an
		var c: ClothSim = d.cloth
		for f in 90:
			an.update(1.0 / 60.0, 1.0)
			c.run()
		var sk := an.skel
		var home := an.global_transform
		var h: Hero = sk.get_node("Dress")
		for f in 60:
			var t := f / 60.0
			match how:
				"run":
					an.global_transform = home.translated(Vector3(0, 0, -7.0 * (t - 1.0)))
				"spin":
					an.global_transform = home * Transform3D(Basis(Vector3.UP, (1.0 - t) * 9.0), Vector3.ZERO)
				"drop":
					an.global_transform = home.translated(Vector3(0, 2.0 * maxf(0.0, 1.0 - t * t * 2.4), 0))
			h.dress(1.0 / 60.0)
			c.run()
		an.global_transform = home
		var still := 0.0
		var n := 0
		for f in 120 + 60:
			h.dress(1.0 / 60.0)
			c.run()
			if f >= 120:
				var m := measure(c)
				if f > 120:
					still += m[2] / 125.0 / maxf(m[3], 1.0)
					n += 1
			if f == 119:
				rest.append(c.read("XA"))
				shots["rest " + how] = [119]
				await _shoot(sk, "rest " + how, 119)
		jit.append(still / maxf(n, 1.0))
		_stop(d)
	var worst := 0.0
	var nc := 0
	for k in range(1, rest.size()):
		var a: PackedFloat32Array = rest[0]
		var b: PackedFloat32Array = rest[k]
		var d0 := _start(["", Vector3(0, 0, 10), 0.0, 0.0, 1.0, []], false, wq, es)
		nc = int((d0.cloth as ClothSim).head.cloth)
		_stop(d0)
		var far := 0.0
		var sum := 0.0
		var ids: Array = []
		for i in nc:
			var e := Vector3(a[i * 4] - b[i * 4], a[i * 4 + 1] - b[i * 4 + 1], a[i * 4 + 2] - b[i * 4 + 2]).length()
			far = maxf(far, e)
			sum += e
			if e > 0.002:
				ids.append([e * 1000.0, i])
		ids.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
		print("  over 2 mm: %d; " % ids.size(), ids.slice(0, 12).map(func(p: Array) -> String: return "%d (%.1f)" % [p[1], p[0]]))
		print("rest after '%s': furthest from the first rest %.3f mm, mean %.4f mm; moves %.4f mm a frame" % [["put down", "run", "spin", "drop"][k], far * 1000.0, sum / nc * 1000.0, jit[k]])
		worst = maxf(worst, far * 1000.0)
	report["rest_mm"] = worst
	report["jitter_mm"] = jit
	if worst > REST_MM:
		fail("rest differs by %.2f mm" % worst)
	for j: float in jit:
		if j > JITTER_MM:
			fail("cloth moves %.3f mm a frame while he stands still" % j)


func _rates(wq: WorldQuery, es: EdgeSet) -> void:
	var by := {}
	var names := ["push hard", "ollie full", "kickflip", "360 left", "powerslide left", "quarter pipe", "revert left"]
	for rate: int in [30, 60, 120]:
		var tot := {"sum": [], "n": []}
		for g in REGIONS.size():
			tot.sum.append(0.0)
			tot.n.append(0)
		for sc: Array in scenarios():
			if sc[0] in names:
				var r: Dictionary = await _move(sc, sc[0], false, wq, es, rate, Callable())
				for g in REGIONS.size():
					tot.sum[g] += r.sum[g]
					tot.n[g] += r.n[g]
		var row: Array = []
		for g in REGIONS.size():
			row.append(tot.sum[g] / maxf(tot.n[g], 1.0))
		by[rate] = row
		print("%3d fps: mean swing mm " % rate, row.map(func(x: float) -> String: return "%.1f" % x))
	report["rates"] = by
	for g in REGIONS.size():
		var lo := minf(by[30][g], minf(by[60][g], by[120][g]))
		var hi := maxf(by[30][g], maxf(by[60][g], by[120][g]))
		if hi - lo > RATE_MM:
			fail("%s swings %.1f to %.1f mm at 30, 60, 120 fps" % [REGIONS[g], lo, hi])


func _falls() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	root.add_child(st)
	await st.build()
	var s := Session.new()
	root.add_child(s)
	s.setup(st, Hero.build())
	var c: ClothSim = (s.anim.skel.get_node("Dress") as Hero).cloth
	var fwd := Vector3(0, 0, -1)
	var rows: Array = []
	for cs: Array in [["flat 6", Vector3(20, 0, 20), fwd, 6.0, 0.4], ["flat 9", Vector3(20, 0, 20), fwd, 9.0, 0.4], ["into ledge 7", Vector3(-11.7, 0, -1.0), fwd, 7.0, -1.0], ["into wall 8", Vector3(26, 0, 0), Vector3(1, 0, 0), 8.0, -1.0], ["in the air", Vector3(20, 0, 20), fwd, 7.0, 0.45]]:
		if only != "" and not String(cs[0]).contains(only):
			continue
		s.begin({"pos": [cs[1].x, cs[1].y, cs[1].z], "dir": [cs[2].x, cs[2].y, cs[2].z], "speed": cs[3]}, 999.0)
		s.listening = false
		s.inp.pop = cs[0] == "in the air"
		var r := {"name": "fall " + String(cs[0]), "nan": 0, "over": 0.0, "fast": 0.0, "sum": [], "n": [], "most": []}
		for g in REGIONS.size():
			r.sum.append(0.0)
			r.n.append(0)
			r.most.append(0.0)
		var t := 0.0
		for f in 60 * 5:
			await process_frame
			t += 1.0 / 60.0
			if cs[4] >= 0.0 and t >= float(cs[4]) and t < float(cs[4]) + 0.1 and s.sim.state != SkaterSim.S.BAIL:
				s.sim._bail("Test")
			c.run()
			_add(r, measure(c))
			if f > 6 and f % every == 0:
				_keep(c, s.anim.skel, r.name, f)
			await _shoot(s.anim.skel, r.name, f)
		rows.append(r)
		print("%-28s nan %d over %5.1f fastest %5.1f |%s" % [r.name, r.nan, r.over, r.fast, _line(r)])
		if r.nan > 0:
			fail("%s: %d not a number" % [r.name, r.nan])
		if r.over > OVER_MM:
			fail("%s: %.1f mm past the leash" % [r.name, r.over])
	report["falls"] = rows
	_unmeter()
	s.queue_free()
	st.queue_free()
	await process_frame
