extends RefCounted
## Is all of him where his board is, in every picture? Watches a rider that is drawn beside a simulation: hips, spine, chest, head, hands and feet (as the skeleton has them, and as the rig's own table
## RiderRig.g has them: that is what a fall begins from) within NEAR of the middle of the board while he is on it; the spring the hips hang in; and, after every event, whether the table still says what was
## drawn (Nov 29: RiderAnimator._touched left the trunk of an unfinished pose in it, and a start in the air left the hips' spring at the height of the place before).

const NEAR := 1.6
const BONES := {"hips": RiderRig.HIPS, "spine": RiderRig.SPINE, "chest": RiderRig.CHEST, "uchest": RiderRig.UCHEST, "neck": RiderRig.NECK, "head": RiderRig.HEAD, "lh": RiderRig.LH, "rh": RiderRig.RH, "lf": RiderRig.LF, "rf": RiderRig.RF}
const TRUNK := ["hips", "spine", "chest", "uchest"]

var an: RiderAnimator
var sim: SkaterSim
var k := 0
var jumped_at := -1                  # the picture after which he was put somewhere
var what := ""                       # what is played now
var n := {"pictures": 0, "outside_drawn": 0, "outside_table": 0, "spring_off": 0, "table_off_2cm": 0, "touches": 0, "touch_table_off_2cm": 0, "touch_table_off_10cm": 0, "bails": 0, "bail_table_off_2cm": 0, "bail_table_off_10cm": 0}
var most := {"drawn": 0.0, "table": 0.0, "touch_table": 0.0, "bail_table": 0.0, "spring_low": 9.0, "spring_high": -9.0}
var by_part := {}                    # part: [pictures farther than NEAR, the farthest]
var hips := [9.0, -9.0]              # how near and how far from the board's middle they ever are
var list: Array = []                 # the first of each kind
var dt := 1.0 / 60.0


func _tell(kind: String, d: Dictionary) -> void:
	# (a head of one who stands upright is 1.6 m from the board's middle, a raised hand up to 2 m: of those only the first few; the trunk and the feet never)
	if list.filter(func(x): return x.kind == kind and x.get("part", "") == d.get("part", "")).size() < 4:
		d.kind = kind
		d.of = what
		d.picture = n.pictures
		d.state = sim.state
		d.at = [snappedf(sim.pos.x, 0.01), snappedf(sim.pos.y, 0.01), snappedf(sim.pos.z, 0.01)]
		list.append(d)


## How far the table's trunk is from what was drawn.
func off() -> float:
	var d := 0.0
	for b: String in TRUNK:
		d = maxf(d, (an.rig.g[BONES[b]] as Transform3D).origin.distance_to(an.skel.get_bone_global_pose(an.rig.idx[BONES[b]]).origin))
	return d


## After a picture while he is on his board.
func look() -> void:
	n.pictures += 1
	var gx := an.global_transform
	var mid: Vector3 = an.board.global_position
	for b: String in BONES:
		var drawn := (gx * an.skel.get_bone_global_pose(an.rig.idx[BONES[b]]).origin).distance_to(mid)
		var table := (gx * (an.rig.g[BONES[b]] as Transform3D).origin).distance_to(mid)
		most.drawn = maxf(most.drawn, drawn)
		most.table = maxf(most.table, table)
		var bp: Array = by_part.get_or_add(b, [0, 0.0])
		bp[1] = maxf(bp[1], drawn)
		if b == "hips":
			hips = [minf(hips[0], drawn), maxf(hips[1], drawn)]
		if drawn > NEAR:
			bp[0] += 1
			n.outside_drawn += 1
			_tell("drawn", {"part": b, "far": snappedf(drawn, 0.01), "since_put": n.pictures - jumped_at})
		if table > NEAR:
			n.outside_table += 1
			_tell("table", {"part": b, "far": snappedf(table, 0.01), "since_put": n.pictures - jumped_at})
	if off() > 0.02:
		n.table_off_2cm += 1
	most.spring_low = minf(most.spring_low, an.h.y)
	most.spring_high = maxf(most.spring_high, an.h.y)
	if an.h.y < -0.3 or an.h.y > 1.9:
		n.spring_off += 1
		_tell("spring", {"h": snappedf(an.h.y, 0.01), "since_put": n.pictures - jumped_at})


## After an event.
func heard(e: Dictionary) -> void:
	if e.e in ["brush", "knock", "stumble"]:
		n.touches += 1
		var o := off()
		most.touch_table = maxf(most.touch_table, o)
		if o > 0.02:
			n.touch_table_off_2cm += 1
		if o > 0.10:
			n.touch_table_off_10cm += 1
			_tell("touch", {"e": e.e, "off": snappedf(o, 0.01)})
	if e.e == "bail":
		n.bails += 1
		var o := off()
		most.bail_table = maxf(most.bail_table, o)
		if o > 0.02:
			n.bail_table_off_2cm += 1
		if o > 0.10:
			n.bail_table_off_10cm += 1
			_tell("bail", {"why": sim.bail_why, "off": snappedf(o, 0.01)})


func put() -> void:
	jumped_at = n.pictures
	an.teleport()


## After a tick of a simulation that is played without a session.
func after() -> void:
	an.record_tick()
	for e: Dictionary in sim.events:
		an.on_event(e)
		heard(e)
		if e.e == "respawn":
			put()
	k += 1
	if k % 2 == 0 and sim.state != SkaterSim.S.BAIL:
		an.update(dt, 1.0)
		look()


## The simulation that tells of itself.
class Seen extends SkaterSim:
	var eye = null

	func tick(i: SimInput, d: float) -> void:
		super.tick(i, d)
		if eye != null:
			eye.after()

	func restore(d: Array) -> void:
		super.restore(d)
		if eye != null:
			eye.put()

	func reset(p: Vector3, direction: Vector3, speed := 0.0, rseed := 1) -> void:
		super.reset(p, direction, speed, rseed)
		if eye != null:
			eye.put()
