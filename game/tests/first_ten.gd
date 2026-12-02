extends SceneTree
## The first ten seconds of somebody who has never played: from pressing start, what does he see that tells him what to do, and what has
## he landed by then if he reads it and does it? ("Within ten seconds of pressing start I should have landed something.") The whole game, the
## real place, a new profile; keys as a hand presses them, `--read` seconds after a lesson can be read.
##   godot --headless --fixed-fps 60 --path game -s res://tests/first_ten.gd -- --nosave [--read 1.5] [--secs 20] [--only space] [--json ABS.json]
##   ... --starts 1      the same in practice, from every start there is on the plan, by somebody who has never played (12 s each)

var main: Node
var reader: RefCounted
var going := false


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var drive := root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 6000:
		if main.mode == "title":
			break
		await process_frame
	reader = (load("res://tests/reader.gd") as GDScript).new()
	reader.setup(self, main, drive)
	reader.read = float(opt("read", "1.5"))
	reader.only = opt("only", "")
	reader.trace = opt("trace", "0") == "1"
	await reader.f(30)
	var out: Variant
	if opt("starts", "") != "":
		out = await _every_start()
	else:
		print("the page before the run: ", main.mode)
		await reader.begin()
		out = await reader.one(float(opt("secs", "20")))
		for x in reader.seen:
			print("%5.2f  %s  %s" % x)
		print(_told(out))
		print("ten seconds after start: ", out["at ten seconds"])
	if opt("json", "") != "":
		var fa := FileAccess.open(opt("json", ""), FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()
	quit()


func _told(o: Dictionary) -> String:
	return "the first trick %s, %d in ten seconds, %d points" % ["after %.1f s" % o.first if o.first >= 0.0 else "never", (o.in_ten as Array).size(), int(o.points)]


## From every start of the plan, by one who has never played: {start: what came of it}.
func _every_start() -> Dictionary:
	var out := {}
	var never := 0
	for sp: Dictionary in main.stage.meta.spawns:
		main.coach.forget()
		main.coach.falls = 0
		main.practice.from = sp
		main.go("practice")
		reader.t = 0.0
		reader.seen = []
		reader.going = true
		out[sp.id] = await reader.one(float(opt("secs", "12")))
		reader.going = false
		never += int(out[sp.id].first < 0.0 or out[sp.id].first > 10.0)
		var falls: Array = reader.seen.filter(func(x): return String(x[1]).begins_with("(bail"))
		print("%-26s %s%s" % [sp.id, _told(out[sp.id]), "; fell %s" % ", ".join(falls.map(func(x): return "%.1f s %s" % [x[0], String(x[1]).trim_prefix("(bail ").trim_suffix(")")])) if not falls.is_empty() else ""])
		main.go("title")
		await reader.f(5)
	print("%d of %d starts with nothing landed in ten seconds" % [never, out.size()])
	return out
