extends SceneTree
## The splash as it is seen, picture by picture (splash_look.py): main with it, a new profile; a picture every so often from the first one on, and some of the title after it.   -- --out=DIR [--every=6] [--n=45]

var main: Node


func _opt(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var out := _opt("out")
	DirAccess.make_dir_recursive_absolute(out)
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	main.set("splash_for_test", true)
	root.add_child(main)
	var every := int(_opt("every", "6"))
	var n := int(_opt("n", "45"))
	var i := 0
	var k := 0
	while k < n:
		await process_frame
		i += 1
		if i % every == 0 or i == 2:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [out, k], 0.9)
			print("%03d: picture %d, %s, splash %s, t %.2f, title %s" % [k, i, main.mode, "there" if main.splash != null else "none", main.splash.t if main.splash != null else -1.0, str(main.placed)])
			k += 1
	quit(0)
