extends "res://level/smoke.gd"
## The smoke lines with a rider drawn beside them (eye.gd).
##   godot --headless --path game -s res://tests/near/near_lines.gd -- --out=ABS_DIR --near=ABS.json [--only=Water,Hall]

const Eye := preload("res://tests/near/eye.gd")
var eye := Eye.new()


func _main() -> void:
	var s := Eye.Seen.new()
	sim = s
	eye.sim = s
	eye.an = RiderAnimator.new()
	root.add_child(eye.an)
	eye.an.setup(s, Hero.build())
	eye.what = "smoke"
	s.eye = eye
	await super._main()


func _skate(line: Dictionary) -> Dictionary:
	eye.what = line.name
	return super._skate(line)


func _finalize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--near="):
			FileAccess.open(a.trim_prefix("--near="), FileAccess.WRITE).store_string(JSON.stringify({"n": eye.n, "most": eye.most, "by_part": eye.by_part, "hips": eye.hips, "list": eye.list}, "\t"))
	print("NEAR ", JSON.stringify(eye.n), " ", JSON.stringify(eye.most))
