extends RefCounted
## The plan of a run (what was gone for, how, in turn) made again: on the same level it is the same run to the last bit, on a
## changed one it is skated by sight, and where it does not come off is told.

const Moves := preload("res://tests/director/lib/moves.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")


## A step as it comes from a file, with the entry it means looked up in this level. {} when there is nothing like it.
static func resolve(step: Dictionary, pl: Places) -> Dictionary:
	var out := step.duplicate(true)
	if out.has("p"):
		for k: String in ["flip", "grab", "stick", "way_flip", "out_flip", "again_flip", "again_stick"]:
			if out.p.has(k):
				out.p[k] = int(out.p[k])
	if out.k == "roll":
		if out.to is Array:
			out.to = Vector3(out.to[0], out.to[1], out.to[2])
		return out
	if out.k == "via":
		for k: String in ["at", "d"]:
			if out[k] is Array:
				out[k] = Vector3(out[k][0], out[k][1], out[k][2])
		return out
	if out.k != "go":
		return out
	var what: Dictionary = step.get("what", {})
	var i := int(step.e)
	if what.is_empty():
		out.e = i
		return out
	if i < pl.entries.size() and _off(pl.entries[i], what, pl) < 0.1:
		out.e = i
		return out
	var best := -1
	var bd := 2.5
	var g := pl.group_named(what.on)
	for id: int in pl.by_group.get(g, []):
		var q := _off(pl.entries[id], what, pl)
		if q < bd:
			bd = q
			best = id
	if best < 0:
		return {}
	out.e = best
	return out


static func _off(e: Dictionary, what: Dictionary, pl: Places) -> float:
	if e.how != what.how:
		return 99.0
	var d := Vector3(what.d[0], 0, what.d[1])
	var off := Vector3(what.at[0], what.at[1], what.at[2]).distance_to(e.at) + 2.0 * Vector3(e.d).angle_to(d)
	# (what is called otherwise now has to be in the very place)
	return off if pl.name_of(int(e.group)) == what.on else (off + 0.04 if off < 0.05 else 99.0)


## Did a step come off? One that did something else than it meant to when it was found ("as": false) has to do something again.
static func came_off(step: Dictionary, r: Dictionary) -> bool:
	return not r.fell and (r.ok or step.k == "roll" or not step.get("as", true) and int(r.get("new", 0)) > 0)


## Makes one step with these moves.
static func make(mv: Moves, pl: Places, step: Dictionary) -> Dictionary:
	match String(step.k):
		"go":
			return mv.go(pl.entries[int(step.e)], step.p)
		"flat":
			return mv.flat(step.p)
		"roll":
			return mv.roll(step.to, step.v, step.secs)
		"via":
			return mv.via(step.at, step.d, step.p)
		"wait":
			return mv.wait(int(step.n))
	return {"ok": false, "fell": false, "why": "no such step"}
