extends TestCase
## What has been found, done and set is there at the next start: it is written as soon as it is banked, whole or not at all; what cannot be read
## is laid aside and not written over. Written before it. (Two real starts: tools/ui/second_start.py.)

const Keep := preload("res://src/core/keep.gd")
const AT := "user://t54/"

var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
	for f in ["a.json", "a.json.new", "a_unread.json", "b.json", "b.json.new"]:
		if FileAccess.file_exists(AT + f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(AT + f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AT))
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _game() -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	await _f(10)


func _tap(k: String) -> void:
	drive.send_key(k, true)
	await _f(3)
	drive.send_key(k, false)
	await _f(3)


func _line(groups: Array, len := 4.0) -> void:
	var sc: LineScore = main.session.score
	for g: int in groups:
		sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": main.session.sim.pos, "t": 0.0})
		sc.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": len, "dur": 0.2 * len, "group": g})
	sc.bank()


func _text(f: String) -> String:
	return FileAccess.get_file_as_string(AT + f) if FileAccess.file_exists(AT + f) else ""


# ---- the files ---------------------------------------------------------------------------------------

func test_whole_or_not_at_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(AT))
	check(Keep.read(AT + "a.json") == null, "nothing there is nothing")
	Keep.write([[AT + "a.json", JSON.stringify({"best": 12})], [AT + "b.json", "{}"]])
	check((Keep.read(AT + "a.json") as Dictionary).best == 12.0 and (Keep.read(AT + "b.json") as Dictionary).is_empty(), "written and read")
	Keep.write([[AT + "a.json", JSON.stringify({"best": 13})]])
	check((Keep.read(AT + "a.json") as Dictionary).best == 13.0, "and once more")
	check(not FileAccess.file_exists(AT + "a.json.new") and not FileAccess.file_exists(AT + "b.json.new"), "nothing is left beside it")
	# (what it is written to first cannot be written: what there was stays)
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(AT + "a.json.new"))
	Keep.write([[AT + "a.json", JSON.stringify({"best": 14})]])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AT + "a.json.new"))
	check((Keep.read(AT + "a.json") as Dictionary).best == 13.0, "what there was is there: %s" % _text("a.json"))


func test_what_cannot_be_read_is_laid_aside() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(AT))
	for bad in ["{\"best\": 12, \"gaps\": {\"A", "", "[1, 2]", "nothing"]:
		var f := FileAccess.open(AT + "a.json", FileAccess.WRITE)
		f.store_string(bad)
		f.close()
		check(Keep.read(AT + "a.json") == null, "'%s' is nothing" % bad)
		check(not FileAccess.file_exists(AT + "a.json") and _text("a_unread.json") == bad, "and laid aside: '%s'" % _text("a_unread.json"))
		Keep.write([[AT + "a.json", "{\"best\": 1}"]])
		check(_text("a_unread.json") == bad and (Keep.read(AT + "a.json") as Dictionary).best == 1.0, "what is written next leaves it there")


func test_beside_the_picture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(AT))
	for i in 12:
		Keep.write([[AT + "a.json", JSON.stringify({"best": i})], [AT + "b.json", JSON.stringify({"i": i})]], true)
	Keep.wait()
	check((Keep.read(AT + "a.json") as Dictionary).best == 11.0 and (Keep.read(AT + "b.json") as Dictionary).i == 11.0, "the last one is what stays: %s" % _text("a.json"))
	Keep.write([[AT + "a.json", "{\"best\": 20}"]], true)
	Keep.write([[AT + "a.json", "{\"best\": 21}"]])
	check((Keep.read(AT + "a.json") as Dictionary).best == 21.0, "one that is wanted at once waits for the one before: %s" % _text("a.json"))


# ---- the game ----------------------------------------------------------------------------------------

## In the middle of a run or of practice somebody stops the game in whatever way: what was banked is kept.
func test_a_banked_line_is_kept_at_once() -> void:
	await _game()
	for m in ["run", "practice"]:
		main.scores.spots.clear()
		main.scores.zones.clear()
		main.go(m)
		await _f(20)
		var saves: int = main.saves
		await _f(60)
		check(main.saves == saves, "%s: riding about writes nothing" % m)
		_line([1, 2])
		await _f(4)
		check(main.scores.spots.has("1") and main.scores.spots.has("2"), "%s: the obstacles of a banked line are ticked off: %s" % [m, str(main.scores.spots)])
		check(main.saves == saves + 1, "%s: and kept, once: %d" % [m, main.saves - saves])
		# once more the same, worth less: there is nothing to keep
		_line([1], 1.0)
		await _f(4)
		check(main.saves == saves + 1, "%s: nothing new, nothing written: %d" % [m, main.saves - saves])
		_line([1, 2, 3], 6.0)
		main.session.score.gaps_banked.append("Upper Eight")
		await _f(4)
		check(main.saves == saves + 2 and main.scores.spots.has("3") and main.scores.gaps.has("Upper Eight"), "%s: one more obstacle and a gap: %d" % [m, main.saves - saves])
		main.session.score.gaps_banked.append("Lower Eight %s" % m)
		_line([1], 1.0)
		await _f(4)
		check(main.saves == saves + 3 and main.scores.gaps.has("Lower Eight %s" % m), "%s: a gap alone: %d" % [m, main.saves - saves])
	main.go("title")


## What a run has found is new at its end, though it has been kept meanwhile.
func test_new_in_this_run_stays_new() -> void:
	await _game()
	main.go("run")
	await _f(20)
	main.session.score.gaps_banked.append("Upper Eight")
	_line([1, 2])
	await _f(10)
	check(main.scores.gaps.has("Upper Eight"), "kept")
	main._finish_run()
	check(main.screens.result.new_gaps == ["Upper Eight"], "and new on the page of the run: %s" % str(main.screens.result.new_gaps))
	main.mode = "title"


func test_the_list_of_keys_stays_away() -> void:
	await _game()
	main.go("practice")
	main.coach.on = false
	await _f(20)
	var saves: int = main.saves
	check(not main.hud.keys.is_empty() and main.settings.list == "On", "the list is there")
	await _tap("h")
	check(main.hud.keys.is_empty() and main.settings.list == "Off" and main.saves > saves, "put away, and that is kept: %s" % main.settings.list)
	main.practice.show = true
	main._apply_settings()
	check(not main.practice.show, "the next time it is as it was set")
	main._open_settings("title")
	await _f(3)
	main._settings_key("list:+")
	check(main.settings.list == "On" and main.practice.show, "and it can be had back on the page")
	check(main.screens.items.any(func(x): return x.id == "list" and String(x.help).contains("H")), "which says which key does it")
	main.go("title")
