extends SceneTree
## What a run that was played was told of tricks that pay less: the name, the reason the score has for it, and the words beside it. ("done before" beside a trick that had not been: rounds/04/critic/verdict_play.md.)
##   godot --headless --fixed-fps 60 --path game -s res://tests/done_before.gd -- --nosave --of ABS.json

const Plain := preload("res://src/ui/plain.gd")


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var main: Node = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 20000:
		if main.mode == "title":
			break
		await process_frame
	main.play_tape(opt("of", ""))
	main.tape_wait = 0.0
	var sc: LineScore = main.session.score
	var n := 0
	while not sc.over and n < 60 * 130 and main.session.play_i < main.session.playing.size() - 2:
		n += 1
		# (what has just been put there by the simulation, before the screen reads it)
		for f: Dictionary in sc.feed:
			if f.k != "trick" or String(f.why) == "":
				continue
			var pay: float = float(f.get("factor", 1.0)) * (LineScore.CIRCLE_PAY if f.get("tight", false) else 1.0)
			var shown := Plain.why(String(f.why), pay)
			print("  %.1f s: %s %d pays %.2f; the reason it has: '%s'; shown: '%s'" % [120.0 - sc.time_left, f.name, f.pts, pay, f.why, shown])
		await process_frame
	quit(0)
