extends RefCounted
## Looks for a cheap way to points by breeding: a way to play is at most three actions, done in turn at one or two
## places for the whole run. What scores breeds.

const Bots := preload("res://tests/prove/lib/bots.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const FLAT := ["ollie", "flip", "spin", "manual", "nose", "nollie", "revert", "slide", "flatland"]

var w
var bots: Bots
var rng := RandomNumberGenerator.new()
var best := {}
var runs := 0
var history: Array = []                 # best fitness of every generation
var pool: Array = []


func setup(world, seed_: int, make_score := Callable(), places: Places = null) -> void:
	w = world
	rng.seed = seed_
	bots = Bots.new()
	bots.setup(w, make_score, places)
	bots.find_homes()


## The first generation has everything there is on the flat, alone and in pairs, and `size` ways drawn at random.
func run(size: int, generations: int, secs: float, until_msec := 0) -> void:
	for a in FLAT.size():
		for b in range(a, FLAT.size()):
			pool.append({"acts": [_flat(FLAT[a])] if a == b else [_flat(FLAT[a]), _flat(FLAT[b])]})
	for k in size:
		pool.append(_random())
	for g in generations:
		for x: Dictionary in pool:
			if not x.has("fitness"):
				x.fitness = _play(x, secs, 100 + runs).total
				runs += 1
			if until_msec > 0 and Time.get_ticks_msec() > until_msec:
				break
		pool = pool.filter(func(x): return x.has("fitness"))
		pool.sort_custom(func(a, b): return a.fitness > b.fitness)
		history.append(pool[0].fitness)
		if best.is_empty() or pool[0].fitness > best.fitness:
			best = pool[0]
		if until_msec > 0 and Time.get_ticks_msec() > until_msec:
			return
		if g == generations - 1:
			return
		var next: Array = pool.slice(0, maxi(2, size / 4))
		while next.size() < size:
			if rng.randf() < 0.15:
				next.append(_random())
				continue
			var a: Dictionary = pool[_tournament()]
			var c := {"acts": a.acts.duplicate(true)}
			if rng.randf() < 0.3:
				var b: Dictionary = pool[_tournament()]
				c.acts[rng.randi() % c.acts.size()] = b.acts[rng.randi() % b.acts.size()].duplicate()
			_mutate(c)
			next.append(c)
		pool = next


func _tournament() -> int:
	var i := rng.randi() % pool.size()
	for k in 2:
		i = mini(i, rng.randi() % pool.size())
	return i


func _random() -> Dictionary:
	var acts: Array = []
	for k in rng.randi_range(1, 3):
		acts.append(_act(acts))
	return {"acts": acts}


## An action: on the flat, or on an obstacle (near the one there is already, as often as not).
func _act(with: Array) -> Dictionary:
	if rng.randf() < 0.4 and not bots.homes.is_empty():
		return _flat(FLAT[rng.randi() % FLAT.size()])
	var es: Array = bots.pl.places.entries
	var e: Dictionary = es[rng.randi() % es.size()]
	var here := {}
	for a: Dictionary in with:
		if a.t == "go":
			here = a
	if not here.is_empty():
		for k in 60:
			var c: Dictionary = es[rng.randi() % es.size()]
			if Vector3(c.at).distance_to(here.at) < 22.0:
				e = c
				break
	var p := Skills.draw(e, rng)
	return {"t": "go", "how": e.how, "g": int(e.group), "at": e.at, "prm": p}


func _flat(act: String) -> Dictionary:
	return {"t": "flat", "do": act, "flip": rng.randi() % Skills.FLICKS.size(), "spin": [180.0, -180.0, 360.0][rng.randi() % 3], "dur": rng.randf_range(0.3, 2.0), "load": rng.randf_range(0.12, 0.42)}


func _mutate(c: Dictionary) -> void:
	var i := rng.randi() % int(c.acts.size())
	match rng.randi() % 5:
		0:
			c.acts[i] = _act(c.acts)
		1:
			if c.acts.size() < 3:
				c.acts.append(_act(c.acts))
			else:
				c.acts.remove_at(i)
		2:
			if c.acts.size() > 1:
				c.acts.remove_at(i)
		_:
			var a: Dictionary = c.acts[i]
			if a.t == "flat":
				match rng.randi() % 4:
					0:
						a.do = FLAT[rng.randi() % FLAT.size()]
					1:
						a.flip = rng.randi() % Skills.FLICKS.size()
					2:
						a.dur = rng.randf_range(0.3, 3.0)
					3:
						a.load = rng.randf_range(0.1, 0.44)
			else:
				var e := {"how": a.how, "h": a.prm.get("h", 0.4), "yaw": 0.0}
				var p := Skills.draw(e, rng)
				for k: String in p:
					if rng.randf() < 0.4:
						a.prm[k] = p[k]


func describe(g: Dictionary) -> String:
	var out := PackedStringArray()
	for a: Dictionary in g.acts:
		if a.t == "flat":
			out.append(a.do + ((" %d" % a.flip) if a.do in ["flip", "nollie", "flatland"] else "") + ((" %.1f s" % a.dur) if a.do in ["manual", "nose"] else ""))
		else:
			out.append("%s on %s%s%s" % [a.how, bots.pl.places.name_of(a.g), (" " + String(a.prm.get("do", ""))) if a.prm.has("do") else "", (", out: " + String(a.prm.get("exit", ""))) if a.how in ["grind", "slappy"] else ""])
	return " + ".join(out)


func _play(g: Dictionary, secs: float, seed_: int) -> Dictionary:
	return bots.play_acts(g.acts, seed_, secs)


func play(g: Dictionary, secs: float, seed_: int) -> Dictionary:
	return _play(g, secs, seed_)
