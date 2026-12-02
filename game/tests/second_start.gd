extends SceneTree
## One of several starts of the game, for tools/ui/second_start.py: what is done in it is in second_tour.gd.
##   HOME=/somewhere godot --headless --fixed-fps 60 --path COPY -s res://tests/second_start.gd -- --do hour|look|clear|crash --out ABS.json [--played ABS.json]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var t: RefCounted = (load("res://tests/second_tour.gd") as GDScript).new()
	t.set("tree", self)
	await t.call("go")
