extends TestCase
## Wild players in the game's own session (played.gd), where a body falls, lies and gets up in its own time and tells the simulation
## where: a body that goes through something or is in something, one that says it lies where it does not, and somebody who is put where
## there is no way to from where he lay or no room to stand is seen; of the game's own in a sound place nothing is told.
## (with --fixed-fps 60, or a minute of it takes a minute)

const Yard := preload("res://tests/prove/lib/yard.gd")
const Played := preload("res://tests/prove/lib/played.gd")


## Gets up in the middle of the vault.
class Buries extends Played.Watched:
	func respawn() -> void:
		super.respawn()
		pos = Vector3(-10.5, 0.4, 0.0)


## Is told that he lies two metres further on, whatever is between.
class Elsewhere extends Played.Watched:
	var where := Vector3.ZERO
	func respawn() -> void:
		lies_at = where
		super.respawn()


## Is put on the other side of whatever he lies beside.
class Behind extends Played.Watched:
	func respawn() -> void:
		super.respawn()
		pos = Vector3(13.0, 0.0, 0.0)


## Never up by himself.
class Lazy extends Fall:
	func is_up() -> bool:
		return false


## Is drawn as if the ground gave way under him, a hand's breadth a picture.
class Sinks extends Played:
	var deep := 0.0
	func trunk() -> Array:
		deep = deep + 0.1 if session.fall.active else 0.0
		return super.trunk().map(func(p): return p - Vector3.UP * deep)


func _played(p, sim = null, fall: Fall = null):
	for k in holder.get_children():
		k.free()
	var w = Yard.make().world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	p.open(w, holder, sim)
	if fall != null:
		p.session.fall.queue_free()
		p.session.fall = fall
		p.session.add_child(fall)
		fall.setup(p.session.anim)
	p.read()
	return p


func _told(events: Array) -> Dictionary:
	var by := {}
	for e: Dictionary in events:
		by[e.check] = int(by.get(e.check, 0)) + 1
	return by


## Somebody who rides at the wall of the yard at 8 m/s and is thrown down in front of it.
func _into_the_wall(p, at: Vector3, dir: Vector3, n := 900, wait := 0) -> void:
	var st := {"kind": "ride", "pos": at, "up": Vector3.UP, "fwd": dir, "vel": dir * 8.0, "seed": 1}
	await p.one(st, n, func(k: int, inp: SimInput):
		inp.clear()
		inp.pop = wait > 0 and k > wait and k % 30 < 4)


func test_players_in_the_games_own_session() -> void:
	var p = await _played(Played.new())
	var got: Array = []
	for s in [3, 4, 5]:
		got.append_array(await p.play(s, 20.0))
	info["ticks"] = p.ticks
	info["falls"] = p.falls
	info["told"] = _told(got)
	check(p.ticks > 3 * 2000, "every tick of twenty seconds, three times over, or nearly: %d" % p.ticks)
	check(int(p.falls.n) > 3, "somebody has fallen: %s" % [p.falls])
	check(int(p.falls.by_himself) > 0, "and got up by himself: %s" % [p.falls])
	check(int(p.falls.n) <= int(p.falls.by_himself) + int(p.falls.pop) + int(p.falls.waited) + int(p.falls.cut), "every fall has an end: %s" % [p.falls])
	check(p.pictures > 60, "falls are looked at, picture by picture: %d" % p.pictures)
	check(got.is_empty(), "nothing is told of the game's own in the yard: %s %s" % [_told(got), got.slice(0, 2)])


## What is planted is told by its own word; each by somebody who falls in front of a wall.
func test_what_goes_wrong_with_the_body_is_seen() -> void:
	var told := {}
	var e: Array
	var p
	# --- a sound one
	p = await _played(Played.new())
	await _into_the_wall(p, Vector3(5.0, 0, 0), Vector3.RIGHT)
	info["sound"] = [_told(p.events), p.falls]
	check(int(p.falls.n) == 1 and int(p.falls.by_himself) == 1, "one fall, and up by himself: %s" % [p.falls])
	check(p.events.is_empty(), "nothing is told of it: %s" % [p.events])
	# --- put inside something
	p = await _played(Played.new(), Buries.new())
	await _into_the_wall(p, Vector3(5.0, 0, 0), Vector3.RIGHT)
	told = _told(p.events)
	check(told.keys().any(func(k): return String(k).begins_with("got up")), "who gets up in the vault is seen: %s" % [told])
	# --- said to lie behind the wall, and drawn in front of it
	var els := Elsewhere.new()
	els.where = Vector3(12.0, 0.0, 0.0)
	p = await _played(Played.new(), els)
	await _into_the_wall(p, Vector3(5.0, 0, 0), Vector3.RIGHT)
	told = _told(p.events)
	check(told.has("got up: does not lie there"), "a body that says it lies behind the wall: %s" % [told])
	# --- put behind the wall
	p = await _played(Played.new(), Behind.new())
	await _into_the_wall(p, Vector3(5.0, 0, 0), Vector3.RIGHT)
	told = _told(p.events)
	check(told.has("got up: no way there"), "who lies in front of the wall and rolls again behind it: %s" % [told])
	# --- drawn through the ground
	p = await _played(Sinks.new())
	await _into_the_wall(p, Vector3(5.0, 0, 0), Vector3.RIGHT)
	told = _told(p.events)
	check(told.has("body: went through"), "a body drawn through the ground: %s" % [told])
	check(told.has("body: inside something"), "... and under it: %s" % [told])
	# --- one that never gets up
	p = await _played(Played.new(), null, Lazy.new())
	await _into_the_wall(p, Vector3(5.0, 0, 0), Vector3.RIGHT, 1300)
	info["lazy"] = p.falls
	check(int(p.falls.waited) == 1 and float(p.falls.longest) > 7.4, "who never says he is up is up after seven seconds and a half: %s" % [p.falls])


## A way is one a body can go: over what is low and under what is high, not through a wall or a fence.
func test_what_a_way_is() -> void:
	var p = await _played(Played.new())
	for q: Array in [[Vector3(0, 0, -15), Vector3(0, 0, -17), true, "over a rail"], [Vector3(8, 0, 0), Vector3(12, 0, 0), false, "through the wall"], [Vector3(0, 0, 4), Vector3(0, 0, 9), true, "under the shelf"],
			[Vector3(0, 0, -11), Vector3(0, 0, -7), true, "over a ledge"], [Vector3(-13, 0, 0), Vector3(-8, 0, 0), false, "through the vault"], [Vector3(23, 0, 10), Vector3(25.5, 0, 10), false, "through the fence"], [Vector3(2, 0, 10), Vector3(5, 0, 10), true, "over nothing"]]:
		check(p.way(q[0], q[1]) == q[2] and p.way(q[1], q[0]) == q[2], "%s: %s" % [q[3], "a way" if q[2] else "no way"])
	# (who lies so near a wall that a head does not fit between gets away from it, and not through it; nor does who lies in a corner)
	for q: Array in [[Vector3(9.9, 0, 0), Vector3(8.0, 0, 0), true, "away from the wall, 0.10 m from it"], [Vector3(9.9, 0, 0), Vector3(9.8, 0, 2.0), true, "along the wall, 0.10 m from it"], [Vector3(9.9, 0, 0), Vector3(12.0, 0, 0), false, "through the wall, 0.10 m from it"],
			[Vector3(9.97, 0, 0), Vector3(8.0, 0, 0), true, "away from the wall, 0.03 m from it"], [Vector3(10.25, 0, 0), Vector3(8.0, 0, 0), false, "out of the middle of the wall"],
			[Vector3(23.9, 0, 23.92), Vector3(22.0, 0, 22.0), true, "out of a corner of the fence, 0.10 m from one side and 0.08 m from the other"], [Vector3(23.9, 0, 23.92), Vector3(25.5, 0, 22.0), false, "through the fence, out of the corner"]]:
		check(p.way(q[0], q[1]) == q[2], "%s: %s" % [q[3], "a way" if q[2] else "no way"])


## A press gets him up at once.
func test_a_press_gets_him_up_before_the_body_is() -> void:
	var p = await _played(Played.new())
	await _into_the_wall(p, Vector3(5.0, 0, 0), Vector3.RIGHT, 600, 40)
	info["falls"] = p.falls
	check(int(p.falls.n) == 1 and int(p.falls.pop) == 1 and float(p.falls.longest) < 2.0, "POP: %s" % [p.falls])
	check(p.events.is_empty(), "nothing is told of it: %s" % [p.events])


## What is kept of an event is enough to see it again: the same at the same tick, whatever the body does this time.
func test_what_was_seen_can_be_had_again() -> void:
	var p = await _played(Played.new(), Buries.new())
	var got: Array = await p.play(5, 20.0)
	got = got.filter(func(q): return String(q.check).begins_with("got up"))
	check(got.size() > 0, "somebody got up in the vault: %s" % [_told(got)])
	var n := 0
	for e: Dictionary in got.slice(0, 2):
		var back: Array = await p.again(bytes_to_var(var_to_bytes(e.episode)), Marshalls.base64_to_raw(e.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP), e.downs)
		n += 1
		check(back.any(func(q): return q.check == e.check and q.tick == e.tick and q.at == e.at), "again: %s at tick %d: %s" % [e.check, e.tick, back.map(func(q): return [q.check, q.tick])])
	info["again"] = n
