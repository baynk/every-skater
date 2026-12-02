extends SceneTree
## What other rules of the score would make of the same skating. Mashers are played from many dice, kept runs are played
## again, and every rule counts the same events. For choosing a rule by numbers; changes nothing in the game.
##   godot --headless --path game -s res://tests/prove/score_try.gd -- --out ABS.jsonl [--level DIR] [--shard i/n]
##        [--bots "mash pop and flip,mash fast"] [--seeds 6] [--tapes "ABS1.jsonl,ABS2.jsonl"] [--keep varied]
## One line of --out a run: {"who", "at", "key", "by": {rule: [points, best line, its multiplier]}}

const World := preload("res://tests/prove/lib/world.gd")
const Bots := preload("res://tests/prove/lib/bots.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")

const DT := 1.0 / 120.0

var opt := {"out": "", "level": "res://level/", "shard": "0/1", "bots": "mash pop and flip,mash fast", "seeds": "6", "tapes": "", "keep": "varied"}


## Time in the air costs what time on the ground does (the line still waits for the landing).
class FullAir extends LineScore:
	func tick(dt: float) -> void:
		var p := patience
		var was := open
		super.tick(dt)
		if was and open and not over and sim.state == SkaterSim.S.AIR:
			patience = maxf(minf(p, 0.05), p - dt)


## A landing gives time to settle only when the last trick was worth something of its own.
class NewSettles extends LineScore:
	func _settle() -> void:
		if not items.is_empty() and int(items[-1].full) > 0 and float(items[-1].pts) < 0.3 * float(items[-1].full):
			return
		super._settle()


## One pop, one flip: every further flip of the same air pays half, and there is no bonus for several.
class OneFlip extends LineScore:
	func air_points(a: Dictionary, e: Dictionary) -> float:
		var p := super.air_points(a, e)
		if a.flips.size() < 2:
			return p
		var all: Array = a.flips
		var worth: Array = []
		for f in all:
			worth.append(float(SkaterSim.FLIPS[f[0]].pts) * (1.0 + 0.75 * (int(f[1]) - 1)))
		worth.sort()
		worth.reverse()
		var b := a.duplicate()
		b.flips = []
		var none := super.air_points(b, e)
		var k := 1.25 if int(a.spin) >= 180 else 1.0
		var got: float = none + worth[0] * k
		for i in range(1, worth.size()):
			got += worth[i] * 0.5 * k
		return minf(p, got)


## Plain ground wears by the run of tricks on it; something new gives only two of them back.
class FlatStays extends LineScore:
	func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
		var n := flat_n
		super._add(name, key, pts, spot, q, parts, tight, counts)
		if flat_n == 0 and n > 0:
			flat_n = maxi(0, n - 2)


## An obstacle counts for the multiplier when what was done on it was worth something (40 points of its own).
class WorthIt extends LineScore:
	func _touch(spot: int) -> void:
		pass

	func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
		super._add(name, key, pts, spot, q, parts, tight, counts)
		if not over and not items.is_empty() and int(items[-1].pts) >= 40 and spot != 0:
			super._touch(spot)


class Both extends FullAir:
	func air_points(a: Dictionary, e: Dictionary) -> float:
		var o := OneFlip.new()
		return o.air_points(a, e)


class BothFlat extends Both:
	func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
		var n := flat_n
		super._add(name, key, pts, spot, q, parts, tight, counts)
		if flat_n == 0 and n > 0:
			flat_n = maxi(0, n - 2)


## A popped trick off a bank, a hip or a pipe is a trick on it only when he went up it, not over or down it.
class GoesUp extends LineScore:
	var v_before := Vector3.ZERO

	func tick(dt: float) -> void:
		if sim.state == SkaterSim.S.RIDE:
			v_before = sim.vel
		super.tick(dt)

	func _begin_air(e: Dictionary) -> void:
		super._begin_air(e)
		if not air.is_empty() and not air.vert and air.kind == "pop" and air.slope < 0.96 and v_before.y < 0.8:
			air.slope = 1.0


class GoesUpFullAir extends GoesUp:
	func tick(dt: float) -> void:
		var p := patience
		var was := open
		super.tick(dt)
		if was and open and not over and sim.state == SkaterSim.S.AIR:
			patience = maxf(minf(p, 0.05), p - dt)


var rules := {
	"as it is": LineScore, "air at full price": FullAir, "settling only after something new": NewSettles,
	"second flip at half": OneFlip, "flat stays worn": FlatStays, "obstacle needs 40 points": WorthIt,
	"slope counts going up": GoesUp, "full air + second flip": Both, "full air + second flip + flat": BothFlat,
	"full air + going up": GoesUpFullAir,
}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var q: PackedStringArray = String(opt.shard).split("/")
	var shard := int(q[0])
	var shards := int(q[1])
	var rig := Rig.new()
	rig.setup(w)
	rig.keep = false
	var n := 0
	var t0 := Time.get_ticks_msec()
	# runs that were kept
	for path: String in String(opt.tapes).split(",", false):
		for l in FileAccess.get_file_as_string(path).split("\n", false):
			var d = JSON.parse_string(l)
			if not (d is Dictionary) or not d.has("tape") or not String(d.key).begins_with(opt.keep):
				continue
			n += 1
			if n % shards == shard:
				_count(rig, w, String(d.key).get_slice("|", 0), String(d.key), d.start, Marshalls.base64_to_raw(d.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
	# mashers from new dice
	var b := Bots.new()
	b.setup(w)
	for s in int(opt.seeds):
		for name: String in String(opt.bots).split(",", false):
			var vs: Array = b.variants(name)
			for k in vs.size():
				n += 1
				if n % shards != shard:
					continue
				b.play(name, vs[k], 1000 * (s + 100) + k + 1)
				_count(rig, w, name, "%s|%d|%d" % [name, k, s], b.pl.rig.start, b.pl.rig.tape.duplicate())
	print("%d runs in %.0f s" % [n / shards, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)


## The same hands once more, with every rule counting.
func _count(rig: Rig, w, who: String, key: String, start: Dictionary, tape: PackedByteArray) -> void:
	rig.begin(start, 120.0)
	var scores := {}
	for r: String in rules:
		var sc: LineScore = rules[r].new()
		sc.setup(rig.sim, w.meta)
		sc.start(120.0)
		scores[r] = sc
	for i in tape.size() / 3:
		rig.inp.x = (tape[i * 3] - 128) / 100.0
		rig.inp.y = (tape[i * 3 + 1] - 128) / 100.0
		rig.inp.set_bits(tape[i * 3 + 2])
		rig.step()
		for r: String in scores:
			var sc: LineScore = scores[r]
			for e: Dictionary in rig.events:
				sc.on_event(e)
			sc.tick(DT)
			if not sc.feed.is_empty():
				sc.feed.clear()
	var by := {}
	for r: String in scores:
		var sc: LineScore = scores[r]
		sc.bank()
		by[r] = [sc.total, int(sc.best.get("value", 0)), int(sc.best.get("mult", 0))]
	var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify({"who": who, "key": key, "at": start.get("name", ""), "by": by, "is": rig.score.total}))
	f.close()
