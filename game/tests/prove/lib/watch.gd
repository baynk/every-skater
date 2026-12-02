extends Logger
## Counts script errors and engine errors, so that a program or a test that broke cannot pass.

var errors := 0
var texts: Array[String] = []
var last := ""
var _m := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_m.lock()
	errors += 1
	last = "%s:%d %s %s %s" % [file, line, function, code, rationale]
	if texts.size() < 20:
		texts.append("%s:%d %s %s %s" % [file, line, function, code, rationale])
	_m.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass
