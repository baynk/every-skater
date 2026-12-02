extends Node
## Runs one of the programs here in a build that cannot be told a script (Godot's release template: GDScript without the checks of the
## editor's build, about 1.8 times as fast): tools/director/rel.sh. The program (a SceneTree) is put on the tree that is there.
##   godot_rel --headless -- --prog find_runs --routes ... (what the program wants)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--prog")
	var prog: GDScript = load("res://tests/director/%s.gd" % a[i + 1]) if i >= 0 and i + 1 < a.size() else null
	if prog == null:
		print("--prog NAME")
		get_tree().quit(1)
		return
	_go.call_deferred(prog)


func _go(prog: GDScript) -> void:
	var t := get_tree()
	t.set_script(prog)
	t.call("_initialize")
