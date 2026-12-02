extends Node
## Keeps drawing when the window is covered or the display sleeps (the system stops drawing a window nobody can see), so that pictures
## and timings taken by the art tools are of what they say. Added by shots.gd, sweep.gd, fxshots.gd, bench.gd and bench_ab.gd.

var drawn := 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1 << 20


func _process(dt: float) -> void:
	if not DisplayServer.window_can_draw():
		# not call_deferred: that comes before the tree hands moved transforms on, so places would be a frame older than bones.
		# Timers run after that and still in this frame
		get_tree().create_timer(0.0, true, false, true).timeout.connect(_paint.bind(dt), CONNECT_ONE_SHOT)


func _paint(dt: float) -> void:
	drawn += 1
	RenderingServer.force_draw(false, dt)
