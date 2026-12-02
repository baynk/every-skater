extends SceneTree
## What a song costs the picture it begins in, in pieces: read from the disk, put into its player, played from where it begins (the decoder is made, and it seeks there).
##   tools/director/rel.sh run work/snap/screens_baser --fixed-fps 60 -- --prog ../radio_cpu        (or the editor's engine: godot --headless --path game -s res://tests/radio_cpu.gd)
## Every song once, as it comes in the game, and once more when it has been read on a thread before.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music_manifest.json"))
	var p := AudioStreamPlayer.new()
	root.add_child(p)
	await process_frame
	for ahead: bool in [false, true]:
		for t: Dictionary in m.tracks:
			var from := float(t.get("intro", t.get("from", 0.0))) if t.get("intro") != null else float(t.get("from", 0.0))
			if ahead:
				ResourceLoader.load_threaded_request(t.file)
				while ResourceLoader.load_threaded_get_status(t.file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					await process_frame
			var a := Time.get_ticks_usec()
			var s: AudioStream = ResourceLoader.load_threaded_get(t.file) if ahead else load(t.file)
			var b := Time.get_ticks_usec()
			p.stream = s
			var c := Time.get_ticks_usec()
			p.play(from)
			var d := Time.get_ticks_usec()
			print("%s  read %.1f ms, put in %.1f ms, play from %.1f s: %.1f ms   %s" % ["read before" if ahead else "as it is   ", (b - a) / 1000.0, (c - b) / 1000.0, from, (d - c) / 1000.0, String(t.file).get_file()])
			for i in 3:
				await process_frame
			p.stop()
			p.stream = null
			s = null
			await process_frame
	quit(0)
