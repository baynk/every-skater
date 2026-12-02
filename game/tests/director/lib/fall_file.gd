extends RefCounted
## A fall as the game keeps it. The presses of a tape up to its fall are given to the game's own Session as if somebody pressed them; then
## nothing is pressed until he is up, and a moment later he pushes. When and where he was up again is the body's own (Session.downs): it is
## kept beside the tape, which the game then plays the same way again.  (--fixed-fps)

const LOOKS := 70                    # ticks from standing again to the first push
const PUSHES := 3
const PUSH := 30                     # ticks of 100

var tree: SceneTree
var stage: Stage
var parent: Node
var session: Session


func setup(t: SceneTree, s: Stage, p: Node) -> void:
	tree = t
	stage = s
	parent = p


func leave() -> void:
	if session != null:
		session.ext = Callable()
		session.get_parent().remove_child(session)
		session.free()
		session = null


func _new_session() -> void:
	leave()
	session = Session.new()
	parent.add_child(session)
	session.setup(stage, Hero.build())
	session.running = false
	session.cam.make_current()
	await tree.process_frame


## d: {at, bytes, fell_at (s), fell (why)}. `then`: seconds after the fall; `lead`: the moment begins so long before it.
## What a tape's file holds, and: downs, fell, fell_at, from, up_at, end, events, ticks, same_again.
func keep(d: Dictionary, then: float, lead: float) -> Dictionary:
	var n := int(roundf(float(d.fell_at) * 120.0)) + int(then * 120.0)
	var one: Dictionary = await _live(d, n)
	var out := {"at": d.at, "seconds": 120.0, "total": one.total, "lines": [], "tape": Marshalls.raw_to_base64(one.tape), "downs": one.downs, "fell": d.fell, "fell_at": d.fell_at, "from": maxf(0.0, float(d.fell_at) - lead), "up_at": one.up_at, "end": [one.end.x, one.end.y, one.end.z], "events": one.events, "ticks": n}
	var two: Dictionary = await again(out, n)
	out.same_again = two.end.distance_to(one.end) < 0.001 and int(two.total) == int(one.total)
	return out


func _live(d: Dictionary, n: int) -> Dictionary:
	await _new_session()
	var tape := PackedByteArray()
	var st := {"k": 0, "up": -1, "events": []}
	var fell := int(roundf(float(d.fell_at) * 120.0))
	session.happened.connect(func(e: Dictionary) -> void:
		if e.e in ["bail", "respawn", "land", "lock", "stumble"]:
			st.events.append([snappedf(st.k / 120.0, 0.01), e.e]))
	session.ext = func(inp: SimInput, _dt: float) -> void:
		var k: int = st.k
		st.k = k + 1
		inp.clear()
		if k >= n:
			return
		if k < mini(fell + 2, d.bytes.size() / 3):
			Session.unpack(d.bytes, k * 3, inp)
		elif session.sim.state != SkaterSim.S.BAIL:
			if int(st.up) < 0:
				st.up = k
			# he stands, looks, and pushes
			var since := k - int(st.up)
			if since >= LOOKS and since < LOOKS + PUSHES * 100 and (since - LOOKS) % 100 < PUSH:
				inp.push = true
		Session.pack(inp, tape)
	session.begin(d.at, 120.0)
	session.listening = false
	var most := 0
	while int(st.k) < n and most < n * 2:
		await tree.process_frame
		most += 1
	var out := {"tape": tape.slice(0, n * 3), "downs": session.downs.duplicate(true), "total": session.score.total, "end": session.sim.pos, "up_at": int(st.up) / 120.0, "events": st.events}
	session.ext = Callable()
	session.running = false
	return out


## What is kept, played once more: {total, end, falls}.
func again(d: Dictionary, n: int) -> Dictionary:
	await _new_session()
	var falls := [0]
	session.happened.connect(func(e: Dictionary) -> void:
		if e.e == "bail":
			falls[0] += 1)
	session.begin(d.at, 120.0)
	session.listening = false
	session.play(Marshalls.base64_to_raw(d.tape), d.downs)
	var most := 0
	while session.ticks < n and most < n * 2:
		await tree.process_frame
		most += 1
	var out := {"total": session.score.total, "end": session.sim.pos, "falls": falls[0]}
	session.running = false
	return out
