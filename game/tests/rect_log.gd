extends SceneTree
## Every engine error in a run that was played, with where it comes from: the whole game, nothing drawn (what is worked out for drawing is), in pictures of any shape.
##   godot --headless --fixed-fps 60 --path game -s res://tests/rect_log.gd -- --nosave --of ABS.json [--size 1280x720] [--base 160x90] [--new 1: somebody who has never played]

class Ears:
	extends Logger
	var found := {}              # what -> [how often, the first place it was said]
	var n := 0
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		n += 1
		var key := "%s %s" % [code, rationale]
		if found.has(key):
			found[key][0] += 1
			return
		var where := ""
		for b: ScriptBacktrace in backtraces:
			for i in b.get_frame_count():
				where += "\n        %s:%d in %s" % [b.get_frame_file(i), b.get_frame_line(i), b.get_frame_function(i)]
		found[key] = [1, where if where != "" else "%s:%d %s" % [file, line, function]]
	func _log_message(_m: String, _e: bool) -> void:
		pass

var main: Node
var ears := Ears.new()


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	OS.add_logger(ears)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var w := opt("size", "1280x720").split("x")
	root.size = Vector2i(int(w[0]), int(w[1]))
	# (--base: as if the picture itself were worked out that small, as the sound's renders do: 160x90)
	if opt("base", "") != "":
		var b := opt("base", "").split("x")
		root.content_scale_size = Vector2i(int(b[0]), int(b[1]))
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 20000:
		if main.mode == "title":
			break
		await process_frame
	if opt("new", "0") == "1":
		main.scores.runs = 0
	main.play_tape(opt("of", ""))
	main.tape_wait = 0.0
	var n := 0
	var first := {}
	while not main.session.score.over and n < 60 * 1300 and main.session.play_i < main.session.playing.size() - 2:
		n += 1
		var was := ears.n
		await process_frame
		if ears.n > was:
			for k: String in ears.found:
				if not first.has(k):
					first[k] = n / 60.0
	print("rect: %s at %s: hud size %s, %.0f s, %d errors" % [opt("of", "").get_file(), opt("size", "1280x720"), str(main.hud.size), n / 60.0, ears.n])
	for k: String in ears.found:
		print("  %d x %s; the first at %.1f s%s" % [ears.found[k][0], k, float(first.get(k, -1.0)), ears.found[k][1]])
	quit(0)
