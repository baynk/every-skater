extends SceneTree
## Tests of the director: hands that are only human, tapes that are the run again, lines that are no knife edge.
## (the runner is prove/run_prove_tests.gd with another folder)
##   godot --headless --path game -s res://tests/director/run_director_tests.gd -- [filter] [--json out.json]

const Watch := preload("res://tests/prove/lib/watch.gd")

var filter := ""
var json_out := ""
var watch := Watch.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if args[i] == "--json":
			json_out = args[i + 1]
			i += 1
		else:
			filter = args[i]
		i += 1
	OS.add_logger(watch)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var results: Array = []
	var files := Array(DirAccess.get_files_at("res://tests/director/cases"))
	files.sort()
	var t0 := Time.get_ticks_msec()
	for f in files:
		if not String(f).ends_with(".gd"):
			continue
		var script: GDScript = load("res://tests/director/cases/" + f)
		if script == null or not script.can_instantiate():
			results.append({"file": f, "test": "(loads)", "ok": false, "failures": ["does not compile"], "info": {}})
			print("FAIL ", f, " does not compile")
			continue
		for m in script.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_") or (filter != "" and not (String(f) + ":" + name).contains(filter)):
				continue
			var tc: TestCase = script.new()
			tc.tree = self
			tc.begin()
			var t1 := Time.get_ticks_msec()
			var e0 := watch.errors
			await tc.call(name)
			tc.finish()
			if watch.errors > e0:
				tc.failures.append("%d script errors, e.g. %s" % [watch.errors - e0, watch.last])
			var ok := tc.failures.is_empty()
			results.append({"file": f, "test": name, "ok": ok, "failures": tc.failures, "info": tc.info})
			print(("PASS " if ok else "FAIL ") + f + ":" + name + " (%d ms)" % (Time.get_ticks_msec() - t1) + ("  " + JSON.stringify(tc.info) if not tc.info.is_empty() else ""))
			for x in tc.failures:
				print("     - ", x)
			await physics_frame
			await physics_frame
	var bad := results.filter(func(r): return not r.ok).size()
	print("%d tests, %d failed, %.1f s" % [results.size(), bad, (Time.get_ticks_msec() - t0) / 1000.0])
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"results": results, "failed": bad, "total": results.size()}, "  "))
		fa.close()
	quit(1 if bad > 0 else 0)
