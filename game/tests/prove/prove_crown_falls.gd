extends SceneTree
## Falls out of the crowns of the trees, with the body the game has (Session, Fall): begun just over a bough with any speed he could have there, off his board at once; every part of the body
## and the board are looked at in every tick of three seconds: is any of them in wood thicker than 5 cm, and for how long?
##   godot --headless --fixed-fps 60 --path game -s res://tests/prove/prove_crown_falls.gd -- --out ABS_DIR --level DIR [--falls 100] [--seed 1] [--turn S]
## One row a fall in crownfalls_<level>_<sim>_v<programs and body>_0of1.jsonl

const World := preload("res://tests/prove/lib/world.gd")
const Boughs := preload("res://tests/prove/lib/boughs.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const BODY := ["src/game/session.gd", "src/game/fall.gd", "src/anim/rider_animator.gd", "src/anim/rider_rig.gd"]
const THICK := 0.05


const Played := preload("res://tests/prove/lib/played.gd")


## A skater who comes off his board in the third tick of a flight.
class Thrown extends Played.Watched:
	var armed := false
	var fell := -1

	func _tick_air(i: SimInput, dt: float) -> void:
		super._tick_air(i, dt)
		if armed and air_t > 0.015 and state == S.AIR:
			armed = false
			fell = ticks
			_bail("Hit the wall")


## The game's own session (lib/played.gd), and in every tick of a fall where the parts are.
class Crowned extends "res://tests/prove/lib/played.gd":
	var boughs = null
	var looked := 0                      # ticks of a fall
	var close := 0                       # parts of it (a part, a tick) that were within a hand's breadth of the crown's wood or in its box
	var now := {}                        # part -> ticks in a row in thick wood
	var most := {}                       # part -> the longest of it
	var at := {}

	func after() -> void:
		super.after()
		if boughs == null or not session.fall.active:
			now = {}
			return
		looked += 1
		var parts: Array = []
		for i in session.fall.bodies.size():
			parts.append([session.fall.NAMES[i] + str(i), session.fall.bodies[i].global_position])
		# (the middle of its deck: where it lies its wheels, the origin, are on the wood)
		parts.append(["board", session.fall.board_body.global_transform * Vector3(0, 0.092, 0)])
		for p: Array in parts:
			var deep := 0.0
			if boughs.near_any(p[1], 0.4):
				close += 1
				deep = boughs.in_wood(p[1])
			now[p[0]] = int(now.get(p[0], 0)) + 1 if deep > 0.05 else 0
			if int(now[p[0]]) > int(most.get(p[0], 0)):
				most[p[0]] = now[p[0]]
				at[p[0]] = [snappedf(p[1].x, 0.01), snappedf(p[1].y, 0.01), snappedf(p[1].z, 0.01), snappedf(deep, 0.001), _k]


var opt := {"out": "", "level": "res://level/", "falls": "100", "seed": "1", "turn": "0"}
var watch := Watch.new()
var more := false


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
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var b := Boughs.new()
	b.setup(w, 2.0)
	await physics_frame
	var p := Crowned.new()
	var thrown := Thrown.new()
	p.open(w, root, thrown)
	p.boughs = b
	var src := FileAccess.get_md5("res://src/sim/skater_sim.gd") + FileAccess.get_md5("res://src/sim/world_query.gd") + FileAccess.get_md5("res://src/sim/edge_set.gd")
	var chk := ""
	for c: String in BODY:
		chk += FileAccess.get_md5("res://" + c)
	for c: String in ["lib/played", "lib/boughs", "prove_crown_falls"]:
		chk += FileAccess.get_md5("res://tests/prove/%s.gd" % c)
	var head := "crownfalls_%s_%s_v%s" % [w.key, src.md5_text().substr(0, 8), chk.md5_text().substr(0, 4)]
	DirAccess.make_dir_recursive_absolute(opt.out)
	var done := Shares.done(opt.out, head, "fall")
	var path := String(opt.out).path_join(head + "_0of1.jsonl")
	# (the first fall of a session is begun where the session itself began: it is not looked at)
	thrown.armed = true
	p.boughs = null
	await p.one({"kind": "air", "pos": b.trees[0].foot + Vector3(0, 6.0, 0), "up": Vector3.UP, "fwd": Vector3.RIGHT, "vel": Vector3(1, 0, 0), "seed": 7}, 60, func(_tick: int, inp: SimInput) -> void: inp.clear())
	p.boughs = b
	var n := 0
	for i in b.trees.size() * int(opt.falls):
		if done.has(i):
			continue
		if n > 0 and Shares.over(opt.turn):
			more = true
			break
		n += 1
		var k: int = i % b.trees.size()
		var t: Dictionary = b.trees[k]
		var rng := RandomNumberGenerator.new()
		rng.seed = int(opt.seed) * 100003 + i
		# (begun where all of him has room: a body that is put into a bough says nothing about how bodies fall)
		var at := Vector3.INF
		for x in 60:
			var q: Vector3 = t.tops[rng.randi() % t.tops.size()] + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.05, 0.6), rng.randf_range(-0.2, 0.2))
			var free := b.in_wood(q) == 0.0
			for h: float in [0.12, 0.4, 0.7, 1.0, 1.3, 1.5]:
				free = free and not b.touches(q + Vector3.UP * h, 0.24 if h > 0.2 else 0.11)
			if free:
				at = q
				break
		if not at.is_finite():
			var fn := Shares.open(path)
			fn.store_line(JSON.stringify({"fall": i, "tree": k, "no_room": true, "looked": 0, "close": 0, "in_thick_wood": {}, "longer_than_a_tick": {}, "went_through": [], "errors": watch.errors}))
			fn.close()
			continue
		var a := rng.randf() * TAU
		var v := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.3, 7.0) + Vector3.UP * rng.randf_range(-4.0, 1.5)
		p.most = {}
		p.at = {}
		p.now = {}
		p.looked = 0
		p.close = 0
		thrown.armed = true
		thrown.fell = -1
		p.clear()
		p.wild.fresh(int(opt.seed) * 100003 + i)
		p.wild.fps = 60
		await p.one({"kind": "air", "pos": at, "up": Vector3.UP, "fwd": Vector3(cos(a), 0, sin(a)), "vel": v, "seed": 7}, 360, func(_tick: int, inp: SimInput) -> void: inp.clear())
		var bad := {}
		for x: String in p.most:
			if int(p.most[x]) > 1:
				bad[x] = [p.most[x], p.at[x]]
		var f := Shares.open(path)
		f.store_line(JSON.stringify({"fall": i, "tree": k, "start": [at.x, at.y, at.z], "v": [v.x, v.y, v.z], "fell": thrown.fell, "ticks": p.ticks, "looked": p.looked, "close": p.close, "in_thick_wood": p.most, "longer_than_a_tick": bad, "went_through": p.events.map(func(e): return "%s %s %s moved %s after %s tick %s at %s" % [e.check, e.get("part", ""), e.get("hit", ""), e.get("moved", ""), e.get("after", ""), e.get("tick", ""), e.get("at", "")]), "errors": watch.errors}))
		f.close()
	print("done: %d falls" % n)
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(Shares.MORE if more else 0)
