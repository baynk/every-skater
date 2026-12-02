extends RefCounted
## What to do for a goal, in one short sentence under its name in the pause and on the page of goals and places, in the words of the pages of how to do it. (A fourth fresh person, Nov 29, on
## "hip, face to face", "headwall", "Link the ...": "I never knew where or what these things are".) Made from what the goal needs; only what a word means is written by hand.

const MEANS := {"hip": "A hip is where two walls meet", "hubba": "A hubba is the slope beside stairs", "headwall": "The headwall is the wall over the pipe", "penstock": "A penstock is the big pipe"}
const COUNT := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]


## `g`: {text, need}. With the keys of what is in his hands.
static func of(g: Dictionary, pad := false) -> String:
	var n: Dictionary = g.need
	var k := func(a: String) -> String: return Bindings.name_of(a, pad)
	var pop: String = k.call("pop")
	var lock: String = k.call("lock")
	var lr: String = "the stick" if pad else "%s, %s" % [k.call("left"), k.call("right")]
	var on := "%s + %s beside it, let go of %s" % [pop, lock, pop]
	var air := ""
	if n.get("flip", false):
		air = ", %s in the air" % k.call("flip")
	elif n.get("grab", false):
		air = ", %s in the air" % k.call("grab")
	elif n.has("spin"):
		air = ", %s or %s in the air" % [k.call("turn_l"), k.call("turn_r")]
	elif n.get("switch", false):
		air = ", riding backwards (tap %s first)" % k.call("turn_l")
	var s := ""
	match String(n.k):
		"whole":
			s = "%s, and stay on to its end" % on if not String(g.text).contains("hubba") else "%s + %s, stay on to its end" % [pop, lock]
		"grind":
			s = "%s. %s balance" % [on, lr]
		"into":
			s = "Jump, %s in the air, then hold %s over its edge" % [k.call("flip"), lock]
		"manual":
			s = "Land on it with %s held, roll over all of it" % lock
		"gap":
			s = "Hold %s to its edge, let go%s" % [pop, air]
			if String(n.name).contains("Hip"):
				s = "up one, down the other%s" % air
		"all":
			s = "Skate each of them before the bar is empty"
		"some":
			s = "%s different ones before the bar is empty" % String(COUNT[mini(int(n.n), 12)]).capitalize()
		"air":
			s = "Up its wall with %s held, let go at the top%s" % [pop, air]
		"through":
			s = "through it with the bar running, then a trick"
		"wall":
			s = "Ride at them on a slant, hold %s" % lock
		"grinds":
			s = "%s times %s + %s with another direction" % [String(COUNT[mini(int(n.n), 12)]).capitalize(), pop, lock]
		"places":
			s = "On to another obstacle each time before the bar is empty"
		"value":
			s = "Each new obstacle multiplies: on before the bar is empty"
		"total":
			s = "All that is banked before the clock is at 0"
		"zones":
			s = "Do something in each of them before the bar is empty" if n.has("all") else "In %s parts of the place before the bar is empty" % COUNT[mini(int(n.n), 12)]
		"mix":
			s = "%s, %s in the air, %s at an edge, %s as you land" % [k.call("flip"), k.call("grab"), lock, lock]
		"switch":
			s = "Tap %s: you ride backwards. Then %s obstacles" % [k.call("turn_l"), COUNT[mini(int(n.n), 12)]]
		"differ":
			s = "%s different names before the bar is empty" % String(COUNT[mini(int(n.n), 12)]).capitalize()
		"clean":
			s = "Let the bar run out now and then: that is yours"
	for w: String in MEANS:
		if String(g.text).contains(w) and s != "":
			return "%s: %s." % [MEANS[w], s.left(1).to_lower() + s.substr(1) if s.left(1) == s.left(1).to_upper() and not s.begins_with(pop) else s]
	return s + "." if s != "" else ""
