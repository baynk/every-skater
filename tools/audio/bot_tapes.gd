extends SceneTree
## Tapes to hear: the varied bot from every start, SECS long, kept as tapes the game plays.
##   godot --headless --path game -s "$PWD/tools/audio/bot_tapes.gd" -- --out ABS_DIR [--secs 45] [--seed 1] [--only "0|3|5"]
##   godot --headless --path game -s "$PWD/tools/audio/bot_tapes.gd" -- --out ABS_DIR --secs 30 --only pump      (pumped airs in the bowls)
## DIR/NN_START_SEED.json; tools/audio/render_sound.py makes sound of them. They fit the simulation they were made on.
const World := preload("res://tests/prove/lib/world.gd")
const Bots := preload("res://tests/prove/lib/bots.gd")
const Places := preload("res://tests/prove/lib/places.gd")
var opt := {"out": "", "secs": "45", "only": "", "bank": "6", "seed": "1"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var w := World.new()
	w.load_dir(root, "res://level/")
	await physics_frame
	await physics_frame
	w.ready()
	DirAccess.make_dir_recursive_absolute(opt.out)
	var pl := Places.new()
	pl.setup(w)
	var b := Bots.new()
	b.setup(w, Callable(), pl)
	if opt.only == "pump":
		_airs(w, b)
		quit(0)
		return
	var spawns: Array = w.meta.get("spawns", [])
	for s in spawns.size():
		if opt.only != "" and not (str(s) in String(opt.only).split("|")):
			continue
		var t0 := Time.get_ticks_msec()
		var r: Dictionary = b.play("varied", {"spawn": s, "bank": int(opt.bank), "skill": 1.0}, 7000 + s + 1000 * int(opt.seed), float(opt.secs))
		var name := "%s/%02d_%s_%s.json" % [opt.out, s, spawns[s].id, opt.seed]
		var f := FileAccess.open(name, FileAccess.WRITE)
		f.store_string(JSON.stringify({"at": b.pl.rig.start, "seconds": float(opt.secs), "total": r.total, "tape": Marshalls.raw_to_base64(b.pl.rig.tape)}))
		f.close()
		print("%s total %d falls %s in %.0f s" % [name.get_file(), int(r.total), str(r.get("falls", "?")), (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)


## Pumped airs: POP held through the curve and let go near the lip, a grab in the air.
func _airs(w: World, b: Bots) -> void:
	var seen := 0
	var done := {}
	for v: Dictionary in b.variants("pump"):
		if float(v.steer) != 0.0 or done.has(v.at):
			continue
		var pl := b.pl
		pl.begin(b._run_up(b._entries(v.group, ["lip"]), 7), 7, float(opt.secs))
		var sim: SkaterSim = pl.rig.sim
		var airs: Array = []
		var t := 0.0
		var slow := 0
		while not pl.over():
			if sim.state != SkaterSim.S.RIDE and sim.state != SkaterSim.S.AIR and not pl.ready():
				continue
			var inp: SimInput = pl.rig.inp
			inp.clear()
			var riding: bool = sim.state == SkaterSim.S.RIDE
			inp.pop = riding and not (sim.up.y < 0.30 and sim.vel.y > 0.0)
			inp.push = riding and sim.up.y > 0.97 and sim.vel.length() < 7.0
			if sim.state == SkaterSim.S.AIR and sim.air_t > 0.15 and sim.land_t > 0.35:
				inp.grab = true
			pl.rig.step()
			if sim.state == SkaterSim.S.AIR:
				t += 1.0 / 120.0
			else:
				if t > 0.3:
					airs.append(snappedf(t, 0.01))
				t = 0.0
			slow = slow + 1 if sim.vel.length() < 1.0 else 0
			if slow > 120:
				slow = 0
				b._on(0.8)
		pl.finish()
		var name := "%s/p%02d_pump_%s.json" % [opt.out, seen, String(v.at).to_snake_case().replace(" ", "_")]
		print(name.get_file(), " airs ", airs)
		if airs.size() >= 4 and float(airs.max()) > 1.0:
			done[v.at] = true
			seen += 1
			var f := FileAccess.open(name, FileAccess.WRITE)
			f.store_string(JSON.stringify({"at": pl.rig.start, "seconds": float(opt.secs), "total": 0, "tape": Marshalls.raw_to_base64(pl.rig.tape)}))
			f.close()
		if seen >= 6:
			break
