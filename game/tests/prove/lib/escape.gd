extends "res://tests/prove/lib/climb.gd"
## Looks on purpose for a way out of the place over its rim, near a point: as lib/climb.gd looks for a way on to a bough (begins within FAR of it as fast as anybody ever was there and no
## faster, up to four moves: jumps after a crouch, which is also what pumps a transition, LOCK, spins, flips, grabs, the stick). Out is what A says it is (surfaces.gd): past the rim by
## OUT_SLACK, not over water. What comes nearest to the top of the rim is kept and bred.

static var OUT_SLACK := 0.6                     # (--slack: how far past the line he has to be; where the wall's top leans back over it, 0.6 m is still on the wall)
const WIDE := 14.0                              # the rim this far along from the point
const CELL_M := 0.5


## Stands where the trees stand in climb.gd: {foot, tops}.
class Rim extends RefCounted:
	var trees: Array = []
	var edge: Array = []                        # [Vector3(x, top of what is there, z)]


## `points`: where somebody could be got out. Each is one "tree".
func begin(world, points: Array, reach_ := {}, speed_ := 7.0, lists := {}) -> void:
	var rim := Rim.new()
	for p: Vector3 in points:
		var tops := _tops(world, p)
		rim.trees.append({"foot": Vector3(p.x, 0.0, p.z), "tops": tops, "lo": p, "hi": p, "tris": 0, "wood": 0})
	setup(world, rim, reach_, speed_, lists)


## The top of the rim around p: every half metre where the place ends (and no river is beyond), the highest thing there.
static func _tops(world, p: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := int(WIDE / CELL_M)
	var inside := {}
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var q := Vector3(p.x + ix * CELL_M, p.y, p.z + iz * CELL_M)
			inside[Vector2i(ix, iz)] = world.in_play(q, OUT_SLACK)
	for c: Vector2i in inside:
		if not inside[c] or Vector2(c.x, c.y).length() * CELL_M > WIDE:
			continue
		var edge := false
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var m := c + Vector2i(dx, dz)
				if inside.has(m) and not inside[m] and not world.over_water(Vector3(p.x + m.x * CELL_M, p.y, p.z + m.y * CELL_M)):
					edge = true
		if not edge:
			continue
		var top := -1e9
		# (a line further out has what stands between it and the place before it)
		var r := 2 if OUT_SLACK < 1.0 else 6
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var q := Vector3(p.x + (c.x + dx * 0.5) * CELL_M, 60.0, p.z + (c.y + dz * 0.5) * CELL_M)
				var h: Dictionary = world.ray(q, Vector3(q.x, -20.0, q.z))
				if not h.is_empty():
					top = maxf(top, float(h.position.y))
		if top > -1e8:
			out.append(Vector3(p.x + c.x * CELL_M, top, p.z + c.y * CELL_M))
	return out


func gone(p: Vector3) -> bool:
	return not w.in_play(p, OUT_SLACK) and not w.over_water(p)


## How near he was to the top of the rim, and is he out.
func _look(r: Dictionary, k: int, t: int, _was: PackedVector3Array) -> void:
	var p := sim.pos
	if t % 3 == 0 and gone(p):
		r.on = true
		r.d = 0.0
		r.high = maxf(float(r.high), p.y)
		return
	if t % 3 != 0:
		return
	for q: Vector3 in b.trees[k].tops:
		var flat := Vector2(q.x - p.x, q.z - p.z).length()
		if flat > 6.0:
			continue
		var up := maxf(0.0, q.y + 0.05 - p.y)
		var d := sqrt(flat * flat + up * up)
		if d < float(r.d):
			r.d = d
			r.high = p.y
