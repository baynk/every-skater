extends SceneTree
## C. Searches the level for lines, and plays them again with hands that are not quite on time.
##   godot --headless --path game -s res://tests/prove/find_lines.gd -- --out ABS_DIR [--level DIR] [--shard i/n]
##        [--mode search|jitter] [--secs 600 | --total 0] [--round 300] [--samples 20] [--seed 1] [--practise 1|0] [--sure 6] [--each 12] [--left 1.0]
## search: rounds of --round seconds, each from nothing with its own dice, until --secs are over. A round writes
##   lines_<tag>_<i>of<n>_r<k>.json.gz (every line with the hands that made it) and one line of counts to
##   finds_<tag>_<i>of<n>.jsonl. Rounds that are there already stay; a new call adds more.
## --total 3600: so many seconds for all shares together, whatever was used before and in however many shares (instead of --secs).
## --sure 6: lines as a person plans them. A move is kept only when it also lands six times out of six with its own presses
##   and releases moved by up to 0.1 s each. Give it a folder of its own (run_all.sh: OUT/sure).
## --each 12: and with every press and release alone so many ticks too early and too late. --left 1.0: and when nothing is
##   counted with less than so many seconds left of the line's time.
## jitter: every line found (all shards and rounds of the same tag), each sequence once, in an order drawn once for all,
##   is played again exactly, and then 20 times with every press and release moved by up to 0.1 s, by three kinds of hands
##   (see lib/jitter.gd); then the same for the line as somebody skates it who has practised it, with how far each press
##   alone may be off; one line of jitter_<tag>_<i>of<n>.jsonl each. Lines that are there already are not done again.
##   shaken_<tag>_<i>of<n>.jsonl has one or two plays of every kind of going wrong (show_run.gd tells them).
## tag: <level>_<sim>_v<programs>: results of different levels, sims or programs never mix.

const World := preload("res://tests/prove/lib/world.gd")
const Lines := preload("res://tests/prove/lib/lines.gd")
const LineFile := preload("res://tests/prove/lib/linefile.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const PROGRAMS := ["world", "rig", "places", "skills", "lines"]

var opt := {"out": "", "level": "res://level/", "shard": "0/1", "mode": "search", "secs": "600", "round": "300", "samples": "20", "practise": "1", "seed": "1", "sure": "0", "each": "0", "left": "0", "total": "0", "turn": "0"}
var more := false                       # (the turn was over, and there is more to do)
var watch := Watch.new()
var w
var tag := ""
var shard := 0
var shards := 1


func _initialize() -> void:
	OS.add_logger(watch)
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var sim := ""
	for f: String in ["sim/skater_sim", "sim/world_query", "sim/edge_set"]:
		sim += FileAccess.get_md5("res://src/%s.gd" % f)
	var prog := ""
	for f: String in PROGRAMS + (["jitter"] if opt.mode == "jitter" or int(opt.sure) > 0 else []):
		prog += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % f)
	# the score is part of what is being searched
	prog += FileAccess.get_md5("res://src/score/line_score.gd")
	tag = "%s_%s_v%s" % [w.key, sim.md5_text().substr(0, 8), prog.md5_text().substr(0, 4)]
	var q: PackedStringArray = String(opt.shard).split("/")
	shard = int(q[0])
	shards = int(q[1])
	DirAccess.make_dir_recursive_absolute(opt.out)
	if opt.mode == "jitter":
		_jitter()
	else:
		_search()
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit((Shares.MORE if more else 0) if watch.errors == 0 else 1)


func _search() -> void:
	var t0 := Time.get_ticks_msec()
	var pl := Places.new()
	pl.setup(w)
	print("%s: %d ways onto %d obstacles and %d gaps (%d ms)" % [tag, pl.entries.size(), pl.by_group.size(), w.meta.get("gaps", []).size(), Time.get_ticks_msec() - t0])
	_write_places(pl)
	_budget("finds")
	var n := 0
	var k := 0
	while Time.get_ticks_msec() - t0 < int(opt.secs) * 1000:
		var name := "lines_%s_%dof%d_r%d.json.gz" % [tag, shard, shards, k]
		if FileAccess.file_exists(String(opt.out).path_join(name)):
			k += 1
			continue
		if n > 0 and Shares.over(opt.turn, minf(float(opt.round), float(opt.secs) - (Time.get_ticks_msec() - t0) / 1000.0)):
			more = true
			break
		n += 1
		var ln := Lines.new()
		ln.setup(w, int(opt.seed) * 1000003 + shard * 1009 + (shards - 1) * 104729 + k * 17, null, pl)
		ln.sure = int(opt.sure)
		ln.each = int(opt.each)
		ln.left = float(opt.left)
		var ms := mini(int(opt.round) * 1000, maxi(1000, int(opt.secs) * 1000 - (Time.get_ticks_msec() - t0)))
		var t1 := Time.get_ticks_msec()
		ln.explore_for(ms)
		LineFile.write(String(opt.out).path_join(name), LineFile.pack(ln))
		for o: Dictionary in ln.rig.outs:
			o.key = "search %d" % k
			_append("outs", o)
		ln.rig.outs.clear()
		_append("reach", {"secs": ln.rig.skated / 120.0, "cells": ln.rig.reach_cells()})
		_append("finds", {"round": k, "secs": (Time.get_ticks_msec() - t1) / 1000.0, "tries": ln.tries, "lines": ln.lines.size(), "nodes": ln.nodes.size(), "live": ln.live.size(), "by_how": ln.by_how, "tries_of": ln.tries_of, "why_of": ln.why_of, "links": ln.links, "kinds": ln.kinds_landed, "names": ln.names_landed, "spots_landed": ln.spots_landed, "gaps": ln.gaps_seen, "in_line": ln.in_line, "tick_s": ln.rig_seconds(), "sure": ln.sure, "left": ln.left, "each": ln.each, "hasty": ln.hasty, "unsure": ln.unsure, "by_sure": ln.by_sure})
		print("round %d: %d tries, %d lines in %.0f s" % [k, ln.tries, ln.lines.size(), (Time.get_ticks_msec() - t1) / 1000.0])
		k += 1


## What there is to be reached, for the merge: names, kinds, zones and how many ways onto each.
func _write_places(pl: Places) -> void:
	var path := String(opt.out).path_join("places_%s.json" % tag)
	if FileAccess.file_exists(path):
		return
	var spots := {}
	for s: int in pl.names:
		spots[str(s)] = {"name": pl.names[s], "kind": pl.kinds.get(s, ""), "zone": pl.zones.get(s, ""), "ways": {}}
	for e: Dictionary in pl.entries:
		var ways: Dictionary = spots[str(e.group)].ways if spots.has(str(e.group)) else {}
		ways[e.how] = int(ways.get(e.how, 0)) + 1
	var gaps: Array = []
	for g: Dictionary in w.meta.get("gaps", []):
		gaps.append(g.name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"spots": spots, "gaps": gaps, "spawns": w.meta.get("spawns", []).map(func(s): return s.get("name", "")), "level": w.key}))


## (what is left of a time that is for all shares together)
func _budget(kind: String) -> void:
	if float(opt.total) > 0.0:
		opt.secs = str(int(Shares.left(opt.out, "%s_%s" % [kind, tag], shard, shards, float(opt.total), "took" if kind == "jitter" else "secs")))
		print("%s s are left for this share" % opt.secs)


func _append(kind: String, d: Dictionary) -> void:
	var path := String(opt.out).path_join("%s_%s_%dof%d.jsonl" % [kind, tag, shard, shards])
	var f := Shares.open(path)
	f.store_line(JSON.stringify(d))
	f.close()


func _jitter() -> void:
	var t0 := Time.get_ticks_msec()
	# (lines found by an older version of these programs are as good: each is first played as it was found and compared)
	var m := LineFile.merge(opt.out, "lines_%s_" % tag.get_slice("_v", 0))
	var keys: Array = m.lines.keys()
	keys.sort_custom(func(a, b): return String(a).md5_text() < String(b).md5_text())
	# first the shortest line over each obstacle, so that all of them are looked at
	var first := {}
	for k: String in keys:
		for s in m.lines[k].seq:
			if not first.has(int(s)) or int(m.lines[k].ticks) < int(m.lines[first[int(s)]].ticks):
				first[int(s)] = k
	var order: Array = []
	var got := {}
	var spots: Array = first.keys()
	spots.sort()
	for s: int in spots:
		if not got.has(first[s]):
			got[first[s]] = true
			order.append(first[s])
	var cover := order.size()
	for k: String in keys:
		if not got.has(k):
			order.append(k)
	_budget("jitter")
	# (whichever way it was shared out before)
	var done := {}
	for r: Array in Shares.rows(opt.out, "jitter_" + tag):
		done[r[2].key] = true
	print("%s: %d lines, %d of them cover every obstacle that is in one, %d done already" % [tag, order.size(), cover, done.size()])
	var rep := Rig.new()
	rep.setup(w)
	var n_done := 0
	var told := {}                              # what went wrong is kept twice for every kind of it
	for i in order.size():
		if i % shards != shard or done.has(order[i]):
			continue
		if Time.get_ticks_msec() - t0 > int(opt.secs) * 1000:
			print("time is over: %d lines done, %d not" % [n_done, order.size() - i])
			break
		if n_done > 0 and Shares.over(opt.turn):
			more = true
			break
		var key: String = order[i]
		var t1 := Time.get_ticks_msec()
		var l: Dictionary = m.lines[key]
		var t := LineFile.tape(m, l)
		var got2 := rep.replay(l.start, 120.0, t)
		var exact: bool = got2.best_seq == LineFile.ints(l.seq) and int(got2.value) == int(l.value)
		var j := Jitter.new()
		j.setup(w)
		j._told = told
		j.skip_before = int(l.line_tick) - 1
		j.line_of(LineFile.ints(l.seq))
		# (the hands are off from the last quiet moment before the line; what is before that is the way to it)
		j._record(l.start, t)
		j.begin_at = j.begin_of(int(l.line_tick))
		var r: Dictionary = j.shake(l, l.start, t, int(opt.samples), key.hash())
		r.merge({"key": key, "i": i, "cover": i < cover, "exact": exact, "seq": l.seq, "value": l.value, "ticks": l.ticks, "secs": l.secs, "spawn": l.spawn, "kinds": j.truth_kinds, "names": j.truth, "left": j.truth_left, "fragile": j.fragile, "broke_on": j.broke_on})
		# and once more as somebody skates it who knows it: every press in the middle of what it can be
		if exact and opt.practise == "1":
			var t2 := j.practise(l.start, t)
			j.fragile = {}
			j.broke_on = {}
			var p: Dictionary = j.shake(l, l.start, t2, int(opt.samples), key.hash() + 1, Jitter.MOST, [Jitter.SIGHT])
			p.fragile = j.fragile
			p.broke_on = j.broke_on
			p.names = j.truth
			p.kinds = j.truth_kinds
			p.half = j.shake(l, l.start, t2, int(opt.samples) / 2, key.hash() + 2, Jitter.MOST / 2, [Jitter.SIGHT]).line_sight
			p.windows = Jitter.table(j.windows(l.start, t2))
			p.tape = Marshalls.raw_to_base64(t2.compress(FileAccess.COMPRESSION_GZIP))
			r.practised = p
		r.took = (Time.get_ticks_msec() - t1) / 1000.0
		_append("jitter", r)
		for e: Dictionary in j.examples:
			_append("shaken", e)
		n_done += 1
	print("%d lines in %.0f s" % [n_done, (Time.get_ticks_msec() - t0) / 1000.0])
