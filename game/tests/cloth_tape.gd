extends "res://tests/cloth_seen.gd"
## What shows through what over whole runs: a critic's tapes (every tick's input) and random play, in the real place. Needs a window:
##   godot --fixed-fps 60 --audio-driver Dummy --path game --resolution 320x180 -s res://tests/cloth_tape.gd -- --art=0 [--tapes "ABS.json;ABS.json"] [--random 12] [--seed 3] [--seconds 20]
##       [--every 6] [--json ABS.json] [--dump ABS_PREFIX --each 4] [--keep ABS_DIR --keep_every 20] [--show "NAME:frame,frame;NAME:frame"]
##
## Every `every`-th drawn frame of the run as it is played is looked at from eight sides (cloth_seen says how it is counted); of those every `each`-th
## is kept in PREFIX_NAME.bin for tools/char/tests/test_cloth_motion.py, which says how deep things are in each other. Nothing is held up for it:
## the session runs on in the engine's own loop, falls and all.

var tapes: PackedStringArray = []
var random_n := 0
var seed1 := 3
var seconds := 20.0
var each := 4
var keep_every := 20
var show := {}
var _at := 0
var _shots := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--tapes":
				tapes = a[i + 1].split(";", false)
			"--random":
				random_n = int(a[i + 1])
			"--seed":
				seed1 = int(a[i + 1])
			"--seconds":
				seconds = float(a[i + 1])
			"--each":
				each = int(a[i + 1])
			"--keep_every":
				keep_every = int(a[i + 1])
			"--show":
				for e in a[i + 1].split(";", false):
					var at := e.rfind(":")
					show[e.substr(0, at)] = Array(e.substr(at + 1).split(",", false)).map(func(z: String) -> int: return int(z))
	super._initialize()


func _run() -> void:
	await process_frame
	if RenderingServer.get_rendering_device() == null:
		print("no rendering device: run it with a window")
		quit(2)
		return
	var st := LevelStage.new()
	root.add_child(st)
	await st.build()
	var s := Session.new()
	root.add_child(s)
	s.setup(st, Hero.build())
	var dump_to := dump_file
	for t in tapes:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(t))
		s.ext = Callable()
		s.begin(d.at, float(d.seconds))
		s.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
		await _play(s, t.get_file().get_basename(), int(s.playing.size() / 3 / 2), dump_to)
		print("               the tape said %d" % int(d.get("total", -1)))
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
		await _play(s, "random %d" % (seed1 * 1000 + k), int(seconds * 60.0), dump_to)
	_tell()


func _play(s: Session, nm: String, frames: int, dump_to: String) -> void:
	var sk := s.anim.skel
	var c: ClothSim = (sk.get_node("Dress") as Hero).cloth
	_eyes()
	if not s.anim.has_meta("flat"):
		s.anim.set_meta("flat", true)
		flatten(s.anim)
	_alone(s.anim)
	for v in vps:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	dump = PackedByteArray()
	dump_index = []
	dump_n = 0
	var t0 := Time.get_ticks_msec()
	var n0 := rows.size()
	var falls := 0
	var was := false
	for f in frames:
		await process_frame
		var down: bool = s.sim.state == SkaterSim.S.BAIL
		if down and not was:
			falls += 1
		was = down
		var wanted: bool = f in (show.get(nm, []) as Array)
		if f < 30 or (f % every != 0 and not wanted) or (not show.is_empty() and not wanted):
			continue
		_aim(sk)
		for v in vps:
			v.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		_count(nm, f)
		_shots += 1
		if wanted or (keep_dir != "" and show.is_empty() and _shots % keep_every == 0):
			_picture(nm, f)
		if dump_to != "" and (f / every) % each == 0:
			dump_file = dump_to
			_keep(c, sk, nm, f)
	if dump_to != "" and dump_n > 0:
		var fa := FileAccess.open("%s_%s.bin" % [dump_to, nm.replace(" ", "_")], FileAccess.WRITE)
		var h := JSON.stringify({"index": dump_index, "frames": dump_n}).to_utf8_buffer()
		fa.store_32(h.size())
		fa.store_buffer(h)
		fa.store_buffer(dump)
		fa.close()
		dump = PackedByteArray()
	print("%-14s %5d frames, %4d looked at, %d falls, at (%.1f %.1f %.1f), score %d, tick %d of %d   (%.0f s)" % [nm, frames, rows.size() - n0, falls, s.sim.pos.x, s.sim.pos.y, s.sim.pos.z, int(s.score.total), s.play_i / 3, s.playing.size() / 3, (Time.get_ticks_msec() - t0) / 1000.0])

