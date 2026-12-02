extends SceneTree
## t26l's numbers (his legs as he gets up, goes to his board and steps on to it) for many throws of the dice of the lab, nine falls each, and not only for the one the test looks at: the same throws
## for every copy of the game (--poses: each throw begins in another pose). tools/falls/rate7.py puts copies beside each other.
##   godot --headless --fixed-fps 60 --path game -s res://tests/rate_legs.gd -- --out ABS.json --from 0 --to 9
func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var out: Array = []
	for k in range(int(_arg("--from", "0")), int(_arg("--to", "9")) + 1):
		# (--poses: from another pose each, and not from so many tenths of a millimetre beside it: falls that begin otherwise)
		OS.set_environment("T26_POSE" if "--poses" in OS.get_cmdline_user_args() else "T26_THROW", str(k))
		var t = load("res://tests/cases/t26l_legs.gd").new()
		var holder := Node3D.new()
		root.add_child(holder)
		t.holder = holder
		t.tree = self
		t._n = {}
		var n: Dictionary = await t._count()
		var row: Dictionary = n.duplicate(true)
		row.throw = k
		out.append(row)
		t._n = {}
		holder.queue_free()
		await process_frame
		await process_frame
		var fa := FileAccess.open(_arg("--out", ""), FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, " "))
		fa.close()
	print("throws ", out.size())
	quit(0)
