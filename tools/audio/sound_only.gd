extends SceneTree
## The sound of skating of many tapes, exact and quickly: the simulation in the level's collision with the game's own SkateSound behind a camera that
## rides 3.4 m after him; nothing is drawn, no place, no music, no falls (a fall's knocks come from the body, which is not here).
##   tools/audio/sound_only.sh GAME OUT TAPE [TAPE ...]
## OUT/NAME_skate.wav (the Skate bus, before its volume, 12 dB down, so that nothing over full scale is cut off in the file), NAME.json (events with picture
## numbers, 60 a second), NAME_played.json. --master: also NAME_in.wav and NAME_out.wav, what goes into the last limiter (12 dB down) and what comes out of it
## (12 dB down too), with the volume the settings give the skating (-1.8 dB).
## --whole: with the place and the music too, as in the game (a track by the name of the tape, so that two hearings of a tape have the same): NAME.wav is what
## is heard, NAME_place.wav the place (12 dB down). A tape may be PATH@SECONDS.
## In a film (--write-movie) picture by picture. Without one (--headless, --mix=1) in step with the mixer: a minute takes a minute, and the simulation goes on
## as far as the mixer has mixed (pieces of 10 to 20 ms), so that an event is where its sound is, however busy the Mac is.
const World := preload("res://tests/prove/lib/world.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")


var cap: AudioEffectCapture
var film := false
var mixed := 0                      # frames the mixer has mixed


## Seconds the mixer has mixed.
func _clock() -> float:
	var n := cap.get_frames_available()
	if n > 0:
		cap.get_buffer(n)
		mixed += n
	return mixed / AudioServer.get_mix_rate()


class Ground:
	var level: Variant


class Parent extends Node3D:
	var stage := Ground.new()
	var mode := "run"                # (the music asks)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := ""
	var tapes: Array = []
	var secs := 0.0
	var master := false
	var whole := false
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		match args[i]:
			"--out":
				i += 1
				out = args[i]
			"--secs":
				i += 1
				secs = float(args[i])
			"--master":
				master = true
			"--whole":
				whole = true
			_:
				if not args[i].begins_with("--"):
					tapes.append(args[i])
		i += 1
	await process_frame
	var w := World.new()
	w.load_dir(root, "res://level/")
	await physics_frame
	await physics_frame
	w.ready()
	Buses.build()
	var bus := AudioServer.get_bus_index("Skate")
	var recs := {"skate": _tap(bus, AudioServer.get_bus_effect_count(bus))}
	cap = AudioEffectCapture.new()
	cap.buffer_length = 20.0
	AudioServer.add_bus_effect(bus, cap)
	AudioServer.set_bus_volume_db(bus, -1.8)
	if master:
		recs["in"] = _tap(0, 0)
		recs["out"] = _tap(0, AudioServer.get_bus_effect_count(0))
	var place: PlaceSound = null
	if whole:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Place"), -1.8)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), -6.2)
		recs["place"] = _tap(AudioServer.get_bus_index("Place"), 0)
		recs[""] = _tap(0, AudioServer.get_bus_effect_count(0), 0.0)
	film = OS.has_feature("movie")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var up := Parent.new()
	root.add_child(up)
	up.stage.level = _places(w.meta)
	if whole:
		place = PlaceSound.new()
		up.add_child(place)
	for tape: String in tapes:
		var path := tape.get_slice("@", 0)
		var upto := float(tape.get_slice("@", 1)) if tape.contains("@") else secs
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (got is Dictionary):
			print("no tape: ", path)
			continue
		var d: Dictionary = got
		var raw := Marshalls.base64_to_raw(d.tape)
		var rig := Rig.new()
		rig.setup(w)
		rig.keep = false
		var radio: Radio = null
		if whole:
			radio = Radio.new()
			radio.only = _track(path.get_file())
			up.add_child(radio)
			radio.play("run")
		var snd := SkateSound.new()
		up.add_child(snd)
		snd.open(rig.sim)
		snd.keep_log = 100000
		rig.begin(d.at, float(d.seconds))
		var sim: SkaterSim = rig.sim
		var fwd := Vector3(float(d.at.dir[0]), 0.0, float(d.at.dir[2])).normalized()
		cam.global_position = sim.pos - fwd * 3.2 + Vector3.UP * 1.15
		for k in 20:
			snd.update(1.0 / 60.0)
			await process_frame
		_clock()
		for r in recs:
			recs[r].set_recording_active(true)
		var t0 := _clock()
		var late := 0.0
		var log: Array = []
		var n := raw.size() / 3
		if upto > 0.0:
			n = mini(n, int(upto * 120.0))
		var f := 0
		var t := 0
		var at := 0.0
		while t + 1 < n:
			var todo := 2
			var dt := 1.0 / 60.0
			if not film:
				var now := _clock() - t0
				todo = mini(int(now * 120.0) - t, n - t)
				if todo <= 0:
					OS.delay_usec(400)
					await process_frame
					continue
				dt = now - at
				late = maxf(late, dt)
				at = now
				f = int(round(now * 60.0))
			for q in todo:
				rig.inp.x = (raw[t * 3] - 128) / 100.0
				rig.inp.y = (raw[t * 3 + 1] - 128) / 100.0
				rig.inp.set_bits(raw[t * 3 + 2])
				rig.step()
				t += 1
				for e: Dictionary in rig.events:
					snd.on_event(e)
					var o := {"frame": f, "t": snappedf(sim.time, 0.001)}
					for key in e:
						o[key] = e[key] if not (e[key] is Vector3) else [e[key].x, e[key].y, e[key].z]
					log.append(o)
			var v := Vector3(sim.vel.x, 0.0, sim.vel.z)
			if v.length() > 0.5:
				fwd = fwd.slerp(v.normalized(), 0.05).normalized() if fwd.dot(v.normalized()) > -0.99 else v.normalized()
			cam.global_position = sim.pos - fwd * 3.2 + Vector3.UP * 1.15
			cam.look_at(sim.pos + Vector3.UP * 0.6)
			snd.update(dt)
			if whole:
				var room := String(up.stage.level.place_at(sim.pos).get("reverb", "open"))
				Buses.room(room, dt)
				place.update(dt, room, _near_water(w.meta, sim.pos))
			if film:
				f += 1
			if t % 12 < todo:
				log.append({"frame": f, "e": "_", "v": snappedf(sim.vel.length(), 0.01), "surf": sim.surf, "state": sim.state, "y": snappedf(sim.up.y, 0.01), "x": snappedf(sim.pos.x, 0.01), "z": snappedf(sim.pos.z, 0.01)})
			await process_frame
		for k in 6 if film else 40:
			await process_frame
		for r in recs:
			recs[r].set_recording_active(false)
		var name := path.get_file().get_basename()
		DirAccess.make_dir_recursive_absolute(out)
		for r: String in recs:
			var wav: AudioStreamWAV = recs[r].get_recording()
			if wav != null:
				wav.save_to_wav(out.path_join("%s%s.wav" % [name, "_" + r if r != "" else ""]))
		var file := FileAccess.open(out.path_join(name + ".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"total": rig.score.total, "events": log}))
		file.close()
		file = FileAccess.open(out.path_join(name + "_played.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(snd.played.map(func(p): return {"t": snappedf(p.t, 0.001), "cat": p.cat, "file": String(p.file).get_file(), "db": snappedf(p.db, 0.1), "pitch": snappedf(p.pitch, 0.001)})))
		file.close()
		snd.hush()
		for k in 12:
			await process_frame
		snd.queue_free()
		if radio != null:
			radio.player.stop()
			radio.queue_free()
		print(name, " ", f / 60.0, " s", "" if film else "  longest step %.0f ms" % (late * 1000.0))
	quit(0)


## A recorder on a bus, at place `at` among its effects, that hears it DOWN dB quieter.
const DOWN := 12.0


func _tap(bus: int, at: int, by := DOWN) -> AudioEffectRecord:
	var down := AudioEffectAmplify.new()
	down.volume_db = -by
	var rec := AudioEffectRecord.new()
	var back := AudioEffectAmplify.new()
	back.volume_db = by
	AudioServer.add_bus_effect(bus, down, at)
	AudioServer.add_bus_effect(bus, rec, at + 1)
	AudioServer.add_bus_effect(bus, back, at + 2)
	return rec


## Where slabs are (the game's own level answers that; here its list of zones is enough).
func _places(meta: Dictionary) -> Variant:
	var l: Variant = load("res://src/level/level.gd").new()
	l.set("meta", meta)
	return l


## A track of those for a run, always the same one for a tape.
func _track(tape: String) -> String:
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music_manifest.json"))
	var of: Array = (m.get("tracks", []) if m is Dictionary else []).filter(func(t): return t.get("role", "run") == "run").map(func(t): return String(t.file).get_file().get_basename())
	of.sort()
	return of[tape.hash() % of.size()] if not of.is_empty() else ""


## As game/src/game/level_stage.gd has it: 0 far from the river, 1 beside it.
func _near_water(meta: Dictionary, p: Vector3) -> float:
	var best := 999.0
	for w in meta.get("water", []):
		var q := Vector2(clampf(p.x, w.min[0], w.max[0]), clampf(p.z, w.min[1], w.max[1]))
		best = minf(best, Vector3(q.x, w.level, q.y).distance_to(p))
	return clampf(1.0 - best / 45.0, 0.0, 1.0)
