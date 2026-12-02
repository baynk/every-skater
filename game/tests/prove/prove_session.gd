extends SceneTree
## E. (with prove_wild.gd): wild players in the game's own session (lib/played.gd), where the body that comes off the board falls, lies and
## gets up in its own time and says where: does the body go through anything or lie in anything, and does he roll again where there is a
## way to from where it lay, and room? What is asked of everybody (lib/guard.gd) is asked here too, every tick.
##   godot --headless --fixed-fps 60 --path game -s res://tests/prove/prove_session.gd -- --out ABS_DIR [--level DIR] [--shard i/n]
##        [--players 60] [--secs 120] [--seed 1]
##   ... -- --show FILE.jsonl --run 12 [--event 0] [--level DIR]     one of them again
## One line per run in OUT/session_<level>_<sim>_v<checks and body>_<i>of<n>.jsonl (resumable), what a run brought with its start, its
## inputs, and when and where he was up.

const World := preload("res://tests/prove/lib/world.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")
const Played := preload("res://tests/prove/lib/played.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
## what makes the fall what it is
const BODY := ["src/game/session.gd", "src/game/fall.gd", "src/anim/rider_animator.gd", "src/anim/rider_rig.gd", "anim/getups.json", "anim/poses.json"]

var opt := {"out": "", "level": "res://level/", "shard": "0/1", "players": "60", "secs": "120", "seed": "1", "show": "", "run": "0", "event": "0", "turn": "0"}
var more := false                       # (the turn was over, and there is more to do)
var watch := Watch.new()


func _initialize() -> void:
	OS.add_logger(watch)
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var p := Played.new()
	p.open(w, root)
	if opt.show != "":
		await _show(p)
		quit(0)
		return
	var src := FileAccess.get_md5("res://src/sim/skater_sim.gd") + FileAccess.get_md5("res://src/sim/world_query.gd") + FileAccess.get_md5("res://src/sim/edge_set.gd")
	var sim_key := src.md5_text().substr(0, 8)
	var chk := ""
	for c: String in ["guard", "wild", "played"]:
		chk += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % c)
	for c: String in BODY:
		chk += FileAccess.get_md5("res://" + c)
	chk = chk.md5_text().substr(0, 4)
	var out: String = opt.out
	DirAccess.make_dir_recursive_absolute(out)
	var cache := out.path_join("wild_places_%s_v%d.bin" % [w.key, Wild.LISTS])
	if FileAccess.file_exists(cache):
		p.read(FileAccess.open(cache, FileAccess.READ).get_var())
	else:
		var lists := p.read()
		var f := FileAccess.open(cache + ".tmp%d" % OS.get_process_id(), FileAccess.WRITE)
		f.store_var(lists)
		f.close()
		DirAccess.rename_absolute(cache + ".tmp%d" % OS.get_process_id(), cache)
	var body := "hero" if ResourceLoader.exists(Hero.SCENE) else "mannequin"
	print("level %s sim %s programs and body %s (%s), ready in %.1f s" % [w.key, sim_key, chk, body, (Time.get_ticks_msec() - t0) / 1000.0])
	var sh: PackedStringArray = String(opt.shard).split("/")
	var me := int(sh[0])
	var of := int(sh[1])
	var path := out.path_join("session_%s_%s_v%s_%dof%d.jsonl" % [w.key, sim_key, chk, me, of])
	var done := Shares.done(out, "session_%s_%s_v%s" % [w.key, sim_key, chk], "run")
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
		p.clear()
		var ev: Array = await p.play(seed_, float(opt.secs))
		for e: Dictionary in ev:
			# (to the last bit: rounded, the same hands soon make another run of it)
			e.start = Marshalls.raw_to_base64(var_to_bytes(e.episode))
		var rf := Shares.open(out.path_join("reach_session_%s_%s_v%s_%dof%d.jsonl" % [w.key, sim_key, chk, me, of]))
		rf.store_line(JSON.stringify({"run": r, "secs": p.ticks / 120.0, "cells": p.wild.reach_cells()}))
		rf.flush()
		f.store_line(JSON.stringify({"run": r, "players": n, "seed": seed_, "ticks": p.ticks, "pictures": p.pictures, "falls": p.falls, "events": _js(ev), "seen": p.wild.seen, "body": body, "errors": watch.errors, "error_texts": watch.texts, "ms": Time.get_ticks_msec() - t}))
		f.flush()
	print("done: ", Time.get_ticks_msec() - t0, " ms")
	quit(Shares.MORE if more else 0)


func _show(p: Played) -> void:
	var e := {}
	for l in FileAccess.get_file_as_string(opt.show).split("\n", false):
		var r = JSON.parse_string(l)
		if r is Dictionary and int(r.run) == int(opt.run) and (r.events as Array).size() > int(opt.event):
			e = r.events[int(opt.event)]
	if e.is_empty():
		print("no such event in ", opt.show)
		return
	var ep: Dictionary = bytes_to_var(Marshalls.base64_to_raw(e.start))
	print(e.check, "  tick ", e.tick, "  at ", e.at, "  ", e.get("hit", ""), "  ", e.get("why", ""), "\nstart ", ep, "\nup: ", e.downs)
	for q: Dictionary in await p.again(ep, Marshalls.base64_to_raw(e.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP), e.downs):
		q.erase("tape")
		q.erase("episode")
		print("again: ", q)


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
	return v
