extends RefCounted
## Somebody who has never played, who reads what stands there and does it: keys as a hand presses them, `read` seconds after a lesson can be read. (tests/first_ten.gd; t176_first_ten.gd.)

const AGAIN := 1.5               # s after which he tries once more what has not been done

var tree: SceneTree
var main: Node
var drive: Node
var read := 1.5
var only := ""                   # "space": a hand that knows nothing but POP; "wait": one that presses nothing for the first lesson (he rolls by himself)
var seen: Array = []             # [seconds, what]
var t := 0.0                     # since start was pressed on the card
var going := false


func setup(tree_: SceneTree, main_: Node, drive_: Node) -> void:
	tree = tree_
	main = main_
	drive = drive_
	main.session.scored.connect(func(f: Dictionary) -> void:
		if f.k == "trick":
			note("landed: %s, %d" % [f.get("name", ""), int(f.get("pts", 0))]))
	main.session.happened.connect(func(e: Dictionary) -> void:
		if e.e in ["bail", "land", "lock", "stumble", "clip"]:
			note("(%s%s)" % [e.e, " " + str(e.get("why", "")) if e.e == "bail" else ""]))


var at10 := {}                    # what he had ten seconds after start
var trace := false                # what the coach is at, four times a second


func f(n := 1) -> void:
	for i in n:
		await tree.process_frame
		if going:
			t += 1.0 / 60.0
			if t >= 10.0 and at10.is_empty():
				at10 = {"paid": main.session.score.total, "open line": main.session.score.value() if main.session.score.open else 0}
			if trace and int(t * 60.0) % 15 == 0:
				var h: Hud = main.hud
				print("   %.2f: asks '%s' on %s a %.2f _t %.2f; fits %s wants %s waits %s line %s quiet %.2f early %s known %s tell '%s' big %s note %s coach.roofed %s" % [t, main.coach.asking, main.coach._on, main.coach.a, main.coach._t, h.lesson_fits(), h.prompts.wants, h.prompts.waits, h.line_there(), h.quiet_t, h.early, str(main.coach.known.keys()), h.tell.get("text", ""), h.big.get("text", ""), h._note_there, main.coach.roofed])


func tap(k: String) -> void:
	drive.send_key(k, true)
	await f(4)
	drive.send_key(k, false)
	await f(2)


func note(what: String) -> void:
	var p: Vector3 = main.session.sim.pos
	seen.append([snappedf(t, 0.01), what, "(%.0f, %.1f, %.0f)" % [p.x, p.y, p.z]])


func until(c: Callable, most: float) -> bool:
	var end := t + most
	while t < end:
		if c.call():
			return true
		await f()
	return false


## From the title: start, the page before the run, start.
func begin() -> void:
	await tap("enter")
	await f(60)
	going = true
	await tap("enter")
	await until(func() -> bool: return main.mode == "run", 2.0)


## He reads what there is to read and does it, for so many seconds.
func one(end: float) -> Dictionary:
	var was := ""
	var tried := 0.0
	at10 = {}
	while t < end:
		# (what still stands there after a while is tried again)
		var again: bool = main.coach.asking == was and t - tried > AGAIN
		if main.coach.a > 0.5 and (main.coach.asking != was or again):
			if not again:
				note("he can read: %s" % String(main.coach.text).replace("\n", " "))
			was = main.coach.asking
			await f(int((0.1 if again else read) * 60.0))
			if main.session.sim.state != SkaterSim.S.RIDE:
				await until(func() -> bool: return main.session.sim.state == SkaterSim.S.RIDE, 4.0)
			await do(was)
			tried = t
		else:
			await f()
	var tricks: Array = seen.filter(func(x: Array) -> bool: return String(x[1]).begins_with("landed"))
	return {"at ten seconds": at10, "read": read, "first": tricks[0][0] if not tricks.is_empty() else -1.0, "in_ten": tricks.filter(func(x: Array) -> bool: return x[0] <= 10.0).map(func(x: Array) -> String: return x[1]), "seen": seen,
		"points": main.session.score.total + main.session.score.value()}


## What the lesson says, with a hand that has never done it.
func do(id: String) -> void:
	# (only: a hand that knows nothing but POP)
	if only == "space":
		await hold("space", 0.45)
		return
	match id:
		"push":
			# (as it says: until now this hand did nothing, and stood there with nothing landed in ten seconds. With `only` = "wait" it still does nothing: he rolls by himself)
			if only == "wait":
				await f(30)
			else:
				await hold("shift", 1.3)
		"pop":
			await hold("space", 0.45)
		"flip":
			await hold("space", 0.45)
			await f(5)
			await hold("j", 0.4)
		"lock", "Guide Wall":
			# (POP, LOCK too, a lean to it with POP up, LOCK kept)
			drive.send_key("space", true)
			await f(20)
			drive.send_key("l", true)
			await f(6)
			# (he leans to it as he lets go: to the Guide Wall with the key it names, to another edge to the left as well as to the right)
			var to := "d" if main.coach._side > 0 and id != "lock" else "a"
			drive.send_key(to, true)
			await f(2)
			drive.send_key("space", false)
			await f(8)
			drive.send_key(to, false)
			await f(62)
			drive.send_key("l", false)
			await f(1)
		"manual":
			await hold("space", 0.35)
			await f(12)
			await hold("l", 1.2)
		_:
			await f(30)


func hold(k: String, secs: float) -> void:
	drive.send_key(k, true)
	await f(int(secs * 60.0))
	drive.send_key(k, false)
	await f(1)
