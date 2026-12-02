extends SceneTree
## What the engine itself says about its licence and about everybody whose work is inside it, as JSON.
##   godot --headless --path EMPTY_PROJECT -s tools/build/licences.gd -- OUT.json
## (tools/build/sources.py and tools/build/test_sources.py make the empty project themselves.)


func _init() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"version": Engine.get_version_info().string,
		"licence": Engine.get_license_text(),
		"components": Engine.get_copyright_info(),
		"texts": Engine.get_license_info(),
	}, "\t"))
	f.close()
	quit()
