extends RefCounted
## Through the whole game by keys, from the title to the title again: the card, a run with a jump, every lesson, a line of many places, the
## meter, a gap, a goal, a line that is banked, a fall, a pause and every page that can be opened from it, the last ten seconds, the result,
## the line seen again, the sources, practice. Used by firsts_ui.gd (what the renderer makes on the way, in a window) and by t42.

var main: Node
var drive: Node
var tree: SceneTree
var label := "boot"
var scroll := false              # through the sources to their end, and every row of every district: for who wants to have read everything


func _f(n := 1) -> void:
	for i in n:
		await tree.process_frame


func tap(k: String, after := 4) -> void:
	drive.send_key(k, true)
	await _f(4)
	drive.send_key(k, false)
	await _f(after)


func until(f: Callable, most := 1200) -> bool:
	for i in most:
		if f.call():
			return true
		await _f()
	return false


func grind(g: int) -> void:
	var sc: LineScore = main.session.score
	sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": main.session.sim.pos, "t": 0.0})
	sc.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": g})


## A line of a list, by its id.
func choose(id: String) -> void:
	for i in 24:
		if main.screens.items.size() > 0 and main.screens.items[main.screens.sel].id == id:
			break
		await tap("s", 3)
	await tap("enter", 30)


func go() -> void:
	label = "title"
	await _f(60)
	label = "card"
	await tap("enter", 40)
	label = "run begins"
	await tap("enter", 60)
	label = "a jump"
	drive.send_key("space", true)
	await _f(24)
	drive.send_key("space", false)
	await _f(90)
	label = "every lesson"
	var knew: Dictionary = main.coach.known.duplicate()
	var on: bool = main.coach.on
	main.coach.on = true
	for l: Array in Coach.LESSONS:
		main.coach.known.erase(l[0])
	for l: Array in Coach.LESSONS:
		main.coach.begin()
		main.coach.asking = l[0]
		main.coach._on = true
		main.coach._t = 0.0
		await _f(12)
		main.coach.known[l[0]] = true
		await _f(14)
	main.coach.known.merge(knew, true)
	main.coach.on = on
	label = "a line of many places"
	main.session.listening = false
	for g in range(1, 9):
		grind(g)
		await _f(40)
	main.test_feed({"k": "trick", "name": "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind", "pts": 1834, "again": true, "factor": 0.5, "q": 1.0, "tight": false, "why": "3rd Crooked Grind"})
	main.test_feed({"k": "tell", "text": "Too far from the ledge"})
	await _f(60)
	label = "the meter"
	for i in 40:
		main.session.sim.manual = 1
		main.session.sim.bal = 0.4
		await _f()
	main.session.sim.manual = 0
	label = "gap and goal"
	main.test_feed({"k": "gap", "name": "Headwall Drop", "first": true})
	await _f(40)
	main._on_goal(main.session.goals.list[0])
	await _f(150)
	label = "banked"
	main.session.score.bank()
	await _f(150)
	label = "a fall"
	for g in range(9, 12):
		grind(g)
		await _f(30)
	main.session.sim._bail("Came down on the stairs")
	await _f(60)
	await until(func(): return main.session.sim.state != SkaterSim.S.BAIL, 400)
	await _f(60)
	label = "pause"
	await tap("esc", 60)
	label = "controls"
	await choose("controls")
	await _f(20)
	await tap("esc", 30)
	label = "place"
	await choose("place")
	for i in 14:
		await tap("s", 8)
		if scroll and main.screens.place.zone > 0:
			await tap("d", 4)
			for k in main.screens.place.rows.size() + 1:
				await tap("s", 2)
			await tap("esc", 4)
	await tap("esc", 30)
	label = "settings"
	await choose("settings")
	await _f(20)
	if scroll:
		for i in main.screens.items.size() - 1:
			await tap("s", 2)
	label = "keys"
	await choose("keys")
	await tap("esc", 20)
	await tap("esc", 30)
	label = "last 20 seconds"
	await choose("last")
	await _f(90)
	await tap("esc", 30)
	label = "carry on"
	await choose("resume")
	await _f(60)
	label = "the last ten seconds"
	main.test_clock(10.4)
	await until(func(): return main.mode == "result", 1500)
	label = "result"
	await _f(120)
	label = "watch the line"
	await choose("watch")
	await _f(120)
	await tap("space", 20)
	await tap("esc", 30)
	label = "watch the one he lost"
	await choose("lost")
	await _f(120)
	await tap("esc", 30)
	label = "title again"
	await choose("title")
	await _f(60)
	label = "sources"
	await choose("credits")
	await _f(20)
	if scroll:
		drive.send_key("s", true)
		await _f(60 * 12)
		drive.send_key("s", false)
	await tap("esc", 30)
	label = "practice"
	await choose("practice")
	await _f(60)
	await tap("f", 60)
	await tap("esc", 30)
	label = "end"
