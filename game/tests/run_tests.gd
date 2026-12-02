extends SceneTree
## Headless test runner:  godot --headless --path game -s res://tests/run_tests.gd -- [filter] [--json out.json]
## Each test file in tests/cases/*.gd extends TestCase and has methods named test_*.

## An error anywhere while a test runs is a failure of that test, whatever the test itself says.
class Errors:
	extends Logger
	var seen: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _trace: Array[ScriptBacktrace]) -> void:
		if type == Logger.ERROR_TYPE_WARNING:
			return
		seen.append("%s %s (%s:%d in %s)" % [code, rationale, file.get_file(), line, function])

	func _log_message(_m: String, _e: bool) -> void:
		pass


var filter := ""
var json_out := ""
var errors := Errors.new()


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
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(errors)
	await process_frame
	var results: Array = []
	var dir := DirAccess.open("res://tests/cases")
	var files := Array(dir.get_files())
	files.sort()
	var t0 := Time.get_ticks_msec()
	for f in files:
		if not String(f).ends_with(".gd"):
			continue
		errors.seen.clear()
		var script: GDScript = load("res://tests/cases/" + f)
		if script == null or not script.can_instantiate() or not errors.seen.is_empty():
			if filter == "" or String(f).contains(filter.get_slice(":", 0)):
				results.append({"file": f, "test": "(loads)", "ok": false, "failures": errors.seen.duplicate(), "info": {}})
				print("FAIL ", f, " does not load")
				for x in errors.seen:
					print("     - ", x)
			continue
		for m in script.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			if filter != "" and not (String(f) + ":" + name).contains(filter):
				continue
			var tc: TestCase = script.new()
			tc.tree = self
			errors.seen.clear()
			tc.begin()
			await tc.call(name)
			tc.finish()
			for x in errors.seen:
				tc.failures.append("error: " + x)
			var ok := tc.failures.is_empty()
			results.append({"file": f, "test": name, "ok": ok, "failures": tc.failures, "info": tc.info})
			print(("PASS " if ok else "FAIL ") + f + ":" + name + ("  " + JSON.stringify(tc.info) if not tc.info.is_empty() else ""))
			for x in tc.failures:
				print("     - ", x)
			await physics_frame
	var bad := results.filter(func(r): return not r.ok).size()
	print("%d tests, %d failed, %.1f s" % [results.size(), bad, (Time.get_ticks_msec() - t0) / 1000.0])
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"results": results, "failed": bad, "total": results.size()}, "  "))
		fa.close()
	quit(1 if bad > 0 else 0)
