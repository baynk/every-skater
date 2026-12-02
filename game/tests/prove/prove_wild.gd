extends SceneTree
## R3 (the rider's half): does anybody fall, ride, grind, land, stumble or get up into or through anything solid, or out of
## the place? Two-minute runs of many different wild players (lib/wild.gd) at 30, 60 and 120 pictures a second, every tick
## watched by lib/guard.gd (board, hips, head, the body that lies, what he stands on and in after a fall).
##   godot --headless --path game -s res://tests/prove/prove_wild.gd -- --out ABS_DIR [--level DIR] [--shard i/n]
##        [--players 200] [--secs 120] [--seed 1] [--prepare]
## One line per run in OUT/wild_<level>_<sim>_<i>of<n>.jsonl (resumable), what a run brought with its start and its inputs.

const World := preload("res://tests/prove/lib/world.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")

var opt := {"out": "", "level": "res://level/", "shard": "0/1", "players": "200", "secs": "120", "seed": "1", "only": "", "turn": "0"}
var more := false                       # (the turn was over, and there is more to do)
var watch := Watch.new()


func _initialize() -> void:
	OS.add_logger(watch)
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var a := args[i].trim_prefix("--")
		if a == "prepare":
			opt[a] = true
		else:
			i += 1
			opt[a] = args[i]
		i += 1
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var src := FileAccess.get_md5("res://src/sim/skater_sim.gd") + FileAccess.get_md5("res://src/sim/world_query.gd") + FileAccess.get_md5("res://src/sim/edge_set.gd")
	var sim_key := src.md5_text().substr(0, 8)
	var chk := ""
	for c: String in ["guard", "wild"]:
		chk += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % c)
	chk = chk.md5_text().substr(0, 4)
	var out: String = opt.out
	DirAccess.make_dir_recursive_absolute(out)
	var wild := Wild.new()
	var cache := out.path_join("wild_places_%s_v%d.bin" % [w.key, Wild.LISTS])
	var lists := {}
	if FileAccess.file_exists(cache):
		var f := FileAccess.open(cache, FileAccess.READ)
		lists = f.get_var()
	wild.setup(w)
	if lists.is_empty():
		lists = wild.read()
		var f := FileAccess.open(cache + ".tmp%d" % OS.get_process_id(), FileAccess.WRITE)
		f.store_var(lists)
		f.close()
		DirAccess.rename_absolute(cache + ".tmp%d" % OS.get_process_id(), cache)
	else:
		wild.read(lists)
	var squares := {}
	for q: Dictionary in lists.floors:
		squares[Vector2i(int(floor(q.p.x)), int(floor(q.p.z)))] = true
	print("level %s sim %s: %d things to aim at (%s), %d square metres of floor, ready in %.1f s" % [w.key, sim_key, _sum(lists.spots), _kinds(lists.spots), squares.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	if opt.has("prepare"):
		quit(0)
		return
	var sh: PackedStringArray = String(opt.shard).split("/")
	var me := int(sh[0])
	var of := int(sh[1])
	var path := out.path_join("wild_%s_%s_v%s_%dof%d.jsonl" % [w.key, sim_key, chk, me, of])
	var done := Shares.done(out, "wild_%s_%s_v%s" % [w.key, sim_key, chk], "run")
	var f := Shares.open(path)
	var n := int(opt.players)
	var played := 0
	for r in n:
		if r % of != me or done.has(r):
			continue
		if played > 0 and Shares.over(opt.turn):
			more = true
			break
		played += 1
		var t := Time.get_ticks_msec()
		var seed_ := int(opt.seed) * 100003 + r
		var ev: Array = wild.play(seed_, float(opt.secs))
		for e: Dictionary in ev:
			# (to the last bit: rounded, the same hands soon make another run of it)
			e.start = Marshalls.raw_to_base64(var_to_bytes(e.episode))
		# (of the square metres he was over, those that have a floor one can stand on)
		for c: Vector2i in wild.cells.keys():
			if not squares.has(c):
				wild.cells.erase(c)
		if int(opt.get("reach", "0")) > 0:
			var rf := Shares.open(out.path_join("reach_wild_%s_%s_v%s_%dof%d.jsonl" % [w.key, sim_key, chk, me, of]))
			rf.store_line(JSON.stringify({"run": r, "secs": wild.run_ticks / 120.0, "cells": wild.reach_cells()}))
		f.store_line(JSON.stringify({"run": r, "players": n, "seed": seed_, "ticks": wild.run_ticks, "events": _js(ev), "seen": wild.seen, "again": wild.again_at, "cells": wild.cells_text(), "floor": squares.size(), "errors": watch.errors, "error_texts": watch.texts, "ms": Time.get_ticks_msec() - t}))
		f.flush()
	print("done: ", Time.get_ticks_msec() - t0, " ms")
	quit(Shares.MORE if more else 0)


## Vectors as numbers, keys as they are.
func _js(v):
	if v is Vector3:
		return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
	if v is Array:
		return v.map(func(q): return _js(q))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _js(v[k])
		return d
	if v is PackedByteArray:
		return Marshalls.raw_to_base64(v)
	return v


static func _sum(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += (d[k] as Array).size()
	return n


static func _kinds(d: Dictionary) -> String:
	var s := ""
	for k in d:
		s += "%s %d, " % [k, (d[k] as Array).size()]
	return s.trim_suffix(", ")
