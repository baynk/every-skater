extends SceneTree
## The start of the game, picture by picture: how long each one takes and how many pipelines the graphics card has to make in it. Drawn, and with
## a home of its own, it is the very first start on a Mac (nothing has been made before). Times go by how busy the Mac is; what is made does not.
##   O=$PWD/work/ui/quit/boot; mkdir -p $O; HOME=$O .venv/bin/python tools/gpu.py run -- godot --embedded -d --ignore-error-breaks \
##     --audio-driver Dummy --resolution 1280x720 --path work/snap/screens -s $PWD/tools/ui/boot_pictures.gd -- --out=ABS.json --nosave < /dev/null
## It ends with code 1 if one picture is more than a quarter of the whole loading: in that one nothing is heard, the window cannot be closed and the
## bar stands still (66 % before the loading was cut up, research/ui/boot_first_before.json; 13 % after, boot_first_after.json).

const LONGEST := 0.25

var main: Node
var rows: Array = []
var last := 0
var had := 0


func _initialize() -> void:
	_go.call_deferred()


func _kinds() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(m: int) -> int: return int(Performance.get_monitor(m)))


func _made() -> int:
	var n := 0
	for m: int in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += int(Performance.get_monitor(m))
	return n


func _opt(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return ""


func _go() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	last = Time.get_ticks_msec()
	var t0 := last
	var after := 0
	while after < 60:
		await process_frame
		var now := Time.get_ticks_msec()
		var n := _made()
		rows.append({"ms": now - last, "made": n - had, "bar": snappedf(float(main.screens.progress), 0.001), "mode": String(main.mode), "all": _kinds()})
		last = now
		had = n
		after += int(main.mode == "title")
	var boot := rows.filter(func(r: Dictionary) -> bool: return r.mode == "boot")
	var long := boot.duplicate()
	long.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ms > b.ms)
	var most := boot.duplicate()
	most.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.made > b.made)
	for r: Dictionary in rows:
		if r.ms > 700 or r.made > 20:
			print("PICTURE ", JSON.stringify(r))
	print("BOOT ", JSON.stringify({"loading_ms": boot.reduce(func(s: int, r: Dictionary) -> int: return s + int(r.ms), 0), "pictures": boot.size(), "made": boot.reduce(func(s: int, r: Dictionary) -> int: return s + int(r.made), 0),
		"longest": long.slice(0, 4), "most made": most.slice(0, 4), "title_longest_ms": rows.filter(func(r: Dictionary) -> bool: return r.mode == "title").reduce(func(s: int, r: Dictionary) -> int: return maxi(s, int(r.ms)), 0),
		"title_made": rows.filter(func(r: Dictionary) -> bool: return r.mode == "title").reduce(func(s: int, r: Dictionary) -> int: return s + int(r.made), 0)}))
	if _opt("out") != "":
		var f := FileAccess.open(_opt("out"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	var whole: int = boot.reduce(func(s: int, r: Dictionary) -> int: return s + int(r.ms), 0)
	var share: float = float(long[0].ms) / maxf(1.0, whole)
	print("BOOT the longest picture is %.2f of the loading: %s" % [share, "as it should be" if share <= LONGEST else "too much"])
	quit(int(share > LONGEST))
