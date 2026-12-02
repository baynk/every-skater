extends SceneTree
## The sound of falls: cases of the falls' lab (tests/t26_lab.gd: the whole session, his body, the board) with the Skate bus written down, and what was played.
##   tools/audio/falls_only.sh GAME OUT ["case name" ...]      (in a film nobody looks at, picture by picture: exact; GAME a copy, not game/ itself)
## DIR/NAME.wav (12 dB down) from the beginning of a case, DIR/NAME.json {played: what was started and when, knocks: every part that met something and how fast,
## bail: when he fell, up: when he was up again}; times are the simulation's, seconds, knocks' are seconds in the file.
const Lab := preload("res://tests/t26_lab.gd")
const SOME := ["flat 6 manual", "flat 8 sideways", "flat 6 crooked", "flat 8 flip", "ledge 7.0", "kerb 8.5", "rail 5 left", "drop 2.2 at 4", "stairs 5.0", "quarter air", "slow flip", "brick 7"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := ""
	var want: Array = []
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if args[i] == "--out":
			i += 1
			out = args[i]
		elif not args[i].begins_with("--"):
			want.append(args[i])
		i += 1
	if want.is_empty():
		want = SOME
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	Buses.build()
	var bus := AudioServer.get_bus_index("Skate")
	var down := AudioEffectAmplify.new()
	down.volume_db = -12.0
	var rec := AudioEffectRecord.new()
	var back := AudioEffectAmplify.new()
	back.volume_db = 12.0
	for e: AudioEffect in [down, rec, back]:
		AudioServer.add_bus_effect(bus, e)
	var holder := Node3D.new()
	root.add_child(holder)
	var lab: Dictionary = await Lab.open(holder)
	var s: Session = lab.session
	for c: Dictionary in Lab.cases():
		if not (c.name in want):
			continue
		var knocks: Array = []
		var t0 := {"t": -1.0, "f": 0}
		var hear := func(speed: float, _at: Vector3, part: int): knocks.append([snappedf((Engine.get_process_frames() - int(t0.f)) / 60.0, 0.001), part, snappedf(speed, 0.01)])
		var hear_board := func(speed: float, _at: Vector3): knocks.append([snappedf((Engine.get_process_frames() - int(t0.f)) / 60.0, 0.001), 99, snappedf(speed, 0.01)])
		var contacts: Array = []
		var hear_contact := func(e: Dictionary): contacts.append([snappedf((Engine.get_process_frames() - int(t0.f)) / 60.0, 0.001), int(e.get("part", -1)), snappedf(float(e.get("v", 0.0)), 0.01), String(e.get("surf", "")), snappedf(float(e.get("along", 0.0)), 0.01)])
		s.fall.thud.connect(hear)
		s.fall.board_hit.connect(hear_board)
		if s.fall.has_signal("contact"):
			s.fall.connect("contact", hear_contact)
		rec.set_recording_active(true)
		t0.f = Engine.get_process_frames()
		t0.t = 0.0                     # (a case begins a run: the simulation counts from there)
		var r: Dictionary = await Lab.stage(lab, c, self)
		rec.set_recording_active(false)
		s.fall.thud.disconnect(hear)
		s.fall.board_hit.disconnect(hear_board)
		if s.fall.has_signal("contact"):
			s.fall.disconnect("contact", hear_contact)
		var name := String(c.name).replace(" ", "_").replace(".", "_")
		var wav := rec.get_recording()
		if wav != null:
			wav.save_to_wav(out.path_join(name + ".wav"))
		var first: float = r.played[0].t if not r.played.is_empty() else 0.0
		var d := {"name": c.name, "knocks": knocks, "contacts": contacts, "t0": t0.t, "bail": float(r.note.bail.t) if r.note.has("bail") else -1.0, "up": float(r.note.up.t) if r.note.has("up") else -1.0, "first": first, "swallowed": s.sound.swallowed,
			"played": r.played.map(func(p): return {"t": snappedf(p.t, 0.001), "cat": p.cat, "file": String(p.file).get_file(), "db": snappedf(p.db, 0.1), "pitch": snappedf(p.pitch, 0.001), "from": snappedf(p.get("from", 0.0), 0.001)})}
		var f := FileAccess.open(out.path_join(name + ".json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		print(c.name, ": ", r.played.size(), " sounds, ", knocks.size(), " knocks")
	quit(0)
