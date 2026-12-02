extends SceneTree
## Whose are the "7 RIDs of type Texture" that are said to be left behind when the game is closed? A box, a light and a camera; with
## --probe=1 also a reflection probe. Godot 4.7.2 says it of every program that has had one, however it is let go first (--free=1), so it is
## the engine's and not ours; the graphics card forgets them with the program.
##   .venv/bin/python tools/gpu.py run -- godot --embedded -d --ignore-error-breaks --audio-driver Dummy --resolution 640x360 --fixed-fps 60 \
##     --path game -s $PWD/tools/ui/probe_leak.gd -- --probe=1 < /dev/null


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var w := Node3D.new()
	root.add_child(w)
	for n: Node3D in [Camera3D.new(), MeshInstance3D.new(), DirectionalLight3D.new()]:
		w.add_child(n)
		if n is MeshInstance3D:
			n.mesh = BoxMesh.new()
			n.position.z = -4.0
	if args.has("--probe=1"):
		w.add_child(ReflectionProbe.new())
	for i in 30:
		await process_frame
	if args.has("--free=1"):
		w.queue_free()
		for i in 4:
			await process_frame
	print("drawn, with a probe: ", args.has("--probe=1"))
	quit()
