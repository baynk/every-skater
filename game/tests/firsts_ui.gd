extends SceneTree
## What the interface makes the first time it is seen. The game is gone through by keys from its start to the title again: the card, a run
## with a line of many places, a fall, a gap, a goal, a lesson, the meter, a pause with every page that can be opened from it, the last ten
## seconds, the result, the line seen again. For every picture: what the renderer had to make for it, and how long it took.
## Counts do not depend on how busy the machine is; times do. It needs a window (it closes it).
##   godot --path game --windowed --resolution 1920x1080 -s res://tests/firsts_ui.gd -- --nosave --windowed=1 --out ABS.json
## Ends with 1 if, from the title on, a pipeline for the canvas was made or more than TOLERANCE of textures came.

## MB in a whole run that are let pass: one page of glyphs of a small size, 256 by 256, 2 bytes, with its outline: a name nobody thought of.
const TOLERANCE := 0.3

const Tour := preload("res://tests/tour.gd")

var main: Node
var tour := Tour.new()
var rows: Array = []
var last := 0
var base: Array = []
var warm := {}


func opt(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--" + k and i + 1 < a.size():
			return a[i + 1]
		if a[i].begins_with("--" + k + "="):
			return a[i].get_slice("=", 1)
	return d


class Clock extends Node:
	var top: SceneTree

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = -(1 << 20)

	func _process(_dt: float) -> void:
		top.tick()


func _counts() -> Array:
	return [int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)), int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)), int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0]


func tick() -> void:
	var now := Time.get_ticks_usec()
	rows.append([tour.label, (now - last) / 1000.0 if last > 0 else 0.0] + _counts())
	last = now


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	tour.tree = self
	tour.drive = root.get_node_or_null("Drive")
	var c := Clock.new()
	c.top = self
	root.add_child(c)
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	tour.main = main
	await tour.until(func(): return main.mode == "title", 30000)
	var t_title := rows.size()
	main.coach.on = true
	await tour.go()
	_report(t_title)


func _report(t_title: int) -> void:
	var order: Array = []
	var by := {}
	for i in range(1, rows.size()):
		var l: String = rows[i][0]
		if not by.has(l):
			by[l] = {"pictures": 0, "canvas": 0, "draw": 0, "special": 0, "tex": 0.0, "slowest_ms": 0.0}
			order.append(l)
		var d: Dictionary = by[l]
		d.pictures += 1
		d.canvas += rows[i][2] - rows[i - 1][2]
		d.draw += rows[i][5] - rows[i - 1][5]
		d.special += rows[i][6] - rows[i - 1][6]
		d.tex += maxf(0.0, rows[i][7] - rows[i - 1][7])
		d.slowest_ms = maxf(d.slowest_ms, rows[i][1])
	var canvas := 0
	var tex := 0.0
	for l: String in order:
		var d: Dictionary = by[l]
		print("%-22s %4d pictures  canvas +%d  draw +%d special +%d  textures +%.2f MB  slowest %.0f ms" % [l, d.pictures, d.canvas, d.draw, d.special, d.tex, d.slowest_ms])
		if not l in ["boot"]:
			canvas += d.canvas
			tex += d.tex
	print("from the title on: %d canvas pipelines, %.2f MB of textures" % [canvas, tex])
	if main.get("warm") != null:
		print("made ready while it loaded: ", main.warm.told())
	for i in range(maxi(1, t_title), rows.size()):
		var m: float = rows[i][7] - rows[i - 1][7]
		if rows[i][2] != rows[i - 1][2] or m > 0.02:
			print("   %-22s picture %d: canvas +%d, textures %+.2f MB, %.0f ms" % [rows[i][0], i, rows[i][2] - rows[i - 1][2], m, rows[i][1]])
	var out := opt("out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify({"size": [root.size.x, root.size.y], "columns": ["label", "ms", "canvas", "mesh", "surface", "draw", "special", "tex_mb"], "by": by, "order": order, "canvas": canvas, "tex_mb": tex, "rows": rows}))
		f.close()
	main.queue_free()
	await process_frame
	quit(0 if canvas == 0 and tex <= TOLERANCE else 1)
