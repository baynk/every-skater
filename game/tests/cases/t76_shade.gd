extends TestCase
## Out of the sun: the eye opens within half a second, he has an edge of the sky's light that is for him alone, and in the sun nothing of it is left.

const A := preload("res://src/art/art_director.gd")
const Look := preload("res://src/art/look.gd")

class StubSim:
	var pos := Vector3(500, 0, 500)
	var vel := Vector3.ZERO
	var snap_off := Vector3.ZERO
	var up := Vector3.UP
	var fwd := Vector3.FORWARD
	var grounded := true
	var slide_dir := 0
	var state := 0
	var surf := "concrete"
	var water: Array = []

class StubFall:
	signal thud(strength: float, at: Vector3, part: int)
	var active := false

class StubAnim:
	extends Node3D
	var skel: Skeleton3D
	var board: Node3D

class StubSes:
	extends Node
	signal happened(e: Dictionary)
	var sim := StubSim.new()
	var fall := StubFall.new()
	var anim: StubAnim
	var running := false

var art: Node3D
var ses: StubSes
var follow: Node


func _make() -> void:
	art = A.new()
	holder.add_child(art)
	art.env = Environment.new()
	art.fx = load("res://src/art/fx.gd").new()
	art.add_child(art.fx)
	ses = StubSes.new()
	holder.add_child(ses)
	ses.anim = StubAnim.new()
	holder.add_child(ses.anim)
	var k := Skeleton3D.new()
	k.add_bone("Hips")
	k.set_bone_pose_position(0, Vector3(0, 0.9, 0))
	ses.anim.add_child(k)
	ses.anim.skel = k
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	ses.anim.add_child(m)
	k.global_position = ses.sim.pos
	follow = load("res://src/art/follow.gd").new()
	follow.art = art
	follow.session = ses
	art.add_child(follow)


func _wall() -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(40, 40, 1)
	c.shape = s
	b.add_child(c)
	holder.add_child(b)
	var d := Look.SUN_DIR
	b.look_at_from_position(ses.sim.pos + d * 12.0, ses.sim.pos, Vector3.UP)


func test_the_sun_is_asked() -> void:
	_make()
	for i in 30:
		await tree.physics_frame
	near(art.shade, 0.0, 0.01, "nothing in the sun's way")
	_wall()
	for i in 30:
		await tree.physics_frame
	near(art.shade, 1.0, 0.01, "behind a wall")


func test_the_eye_opens_within_half_a_second_and_not_by_more() -> void:
	_make()
	var c := Camera3D.new()
	holder.add_child(c)
	c.global_position = Vector3(500, 2, 504)
	c.make_current()
	await tree.process_frame
	art.adapt_now()
	var lit: float = art.env.tonemap_exposure
	art.shade = 1.0
	for i in 30:
		art._process(1.0 / 60.0)
	var r: float = art.env.tonemap_exposure / lit
	between(log(r) / log(2.0), 0.8 * A.SHADE_EV, 1.02 * A.SHADE_EV, "stops after half a second")
	check(A.SHADE_EV <= 0.7, "what lies in the sun would burn")
	art.shade = 0.0
	for i in 60:
		art._process(1.0 / 60.0)
	near(art.env.tonemap_exposure / lit, 1.0, 0.02, "and closes again")


func test_his_edge_is_for_him_alone() -> void:
	_make()
	follow._process(1.0 / 60.0)
	var bit := 1 << (A.HIS_LAYER - 1)
	var m: MeshInstance3D = ses.anim.find_children("*", "MeshInstance3D", true, false)[0]
	check(m.layers & bit != 0 and m.layers & 1 != 0, "his mesh lies in layers %d" % m.layers)
	var c := Camera3D.new()
	holder.add_child(c)
	c.global_position = Vector3(500, 2, 504)
	c.make_current()
	await tree.process_frame
	art.shade = 1.0
	for i in 60:
		art._process(1.0 / 60.0)
	check(art.rim != null and art.rim.visible, "no edge in the shade")
	if art.rim == null:
		return
	check(art.rim.light_cull_mask == bit and not art.rim.shadow_enabled, "the edge's light falls on the place too, or draws shadows")
	check((art.rim.global_position - art.him).dot(art.him - c.global_position) > 0.0, "it comes from before him")
	art.shade = 0.0
	for i in 120:
		art._process(1.0 / 60.0)
	check(not art.rim.visible, "an edge in the sun")


func test_rooms_are_not_the_open() -> void:
	A._volume()
	if A._rooms == 0:
		return
	var mid: Vector3 = (A._room_lo[0] + A._room_hi[0]) * 0.5
	near(A.inside(mid), 1.0, 0.01, "the middle of a room")
	near(A.inside(Vector3(0, 60, 0)), 0.0, 0.01, "high over everything")


func test_with_the_sun_behind_the_lens_less_is_let_in() -> void:
	_make()
	var c := Camera3D.new()
	holder.add_child(c)
	c.global_position = Vector3(500, 2, 504)
	c.make_current()
	await tree.process_frame
	var flat := (Look.SUN_DIR * Vector3(1, 0, 1)).normalized()
	c.look_at(c.global_position + flat)
	art.adapt_now()
	var into: float = art.env.tonemap_exposure
	c.look_at(c.global_position - flat)
	art.adapt_now()
	var away: float = art.env.tonemap_exposure
	between(log(into / away) / log(2.0), 0.2, 0.4, "stops between looking into the sun and with it")
	# and not at once: it would pump as the lens swings
	c.look_at(c.global_position + flat)
	art._process(1.0 / 60.0)
	check(absf(log(art.env.tonemap_exposure / away) / log(2.0)) < 0.03, "it jumps as the lens turns")
	for i in 150:
		art._process(1.0 / 60.0)
	near(art.env.tonemap_exposure / into, 1.0, 0.02, "and comes in two seconds")


func test_coming_out_of_a_room_the_eye_is_still_open_and_there_is_a_glare_that_goes() -> void:
	A._volume()
	if A._rooms == 0:
		return
	_make()
	var hall := -1
	for k in A._rooms:
		var d: Vector3 = A._room_hi[k] - A._room_lo[k]
		if hall < 0 or d.x * d.y * d.z > (A._room_hi[hall] - A._room_lo[hall]).x * (A._room_hi[hall] - A._room_lo[hall]).y * (A._room_hi[hall] - A._room_lo[hall]).z:
			hall = k
	var lo: Vector3 = A._room_lo[hall]
	var hi: Vector3 = A._room_hi[hall]
	var c := Camera3D.new()
	holder.add_child(c)
	c.make_current()
	# from the hall's middle out by its western arch
	c.global_position = Vector3(lo.x + 14.0, lo.y + 4.6, -12.5)
	c.look_at(c.global_position + Vector3.LEFT)
	await tree.process_frame
	art.adapt_now()
	var within: float = art.env.tonemap_exposure
	check(art.glare < 0.05, "a glare in the hall: %.2f" % art.glare)
	c.global_position.x = lo.x + 2.5
	for i in 20:
		art._process(1.0 / 60.0)
	check(art.env.tonemap_exposure > within * 0.9, "the eye closes before the arch is behind it: %.2f of %.2f" % [art.env.tonemap_exposure, within])
	c.global_position.x = lo.x - 2.5
	art._process(1.0 / 60.0)
	check(art.glare > 0.5, "no glare outside the arch: %.2f" % art.glare)
	var bright: float = art.env.tonemap_exposure
	for i in 45:
		art._process(1.0 / 60.0)
	check(art.env.tonemap_exposure < bright * 0.82, "the eye does not close: %.2f of %.2f" % [art.env.tonemap_exposure, bright])
	for i in 90:
		art._process(1.0 / 60.0)
	check(art.glare < 0.05, "the glare stays: %.2f" % art.glare)


func test_down_in_a_pit_the_eye_opens_and_before_the_arc_it_closes() -> void:
	A._volume()
	if A._cpu.is_empty():
		return
	_make()
	var c := Camera3D.new()
	holder.add_child(c)
	c.make_current()
	c.global_position = Vector3(24.0, 2.2, -8.0)
	c.look_at(Vector3(20.0, 1.5, -10.0))
	await tree.process_frame
	art.him = Vector3(21.0, 4.8, -10.0)                  # at the lip
	art.adapt_now()
	var lip: float = art.env.tonemap_exposure
	art.him = Vector3(21.0, 1.2, -10.0)
	art.adapt_now()
	between(art.env.tonemap_exposure / lip, 1.15, 1.35, "down in the pit")
	# it does not jump: a tenth of a second on the way up hardly shows
	art.him = Vector3(21.0, 4.8, -10.0)
	for i in 6:
		art._process(1.0 / 60.0)
	check(art.env.tonemap_exposure > lip * 1.12, "it jumps: %.2f of %.2f" % [art.env.tonemap_exposure, lip])


func test_by_a_wide_arch_the_eye_goes_with_him() -> void:
	A._volume()
	if A._cpu.is_empty():
		return
	_make()
	var c := Camera3D.new()
	holder.add_child(c)
	c.make_current()
	await tree.process_frame
	# out of the undercroft by an arch (the judges' tape m07 at 12.3 s), and in its dark middle
	c.global_position = Vector3(38.6, 0.0, 7.6)
	c.look_at(c.global_position + Vector3(0.87, 0.11, 0.48))
	art.him = Vector3.INF
	var alone: float = art._wanted(c)
	art.him = Vector3(40.5, 0.25, 8.95)
	check(art._wanted(c) < alone * 0.88, "by the arch: %.2f of %.2f" % [art._wanted(c), alone])
	c.global_position = Vector3(27.1, 0.1, 1.5)
	c.look_at(c.global_position + Vector3(-0.2, 0.0, 1.0))
	art.him = Vector3.INF
	alone = art._wanted(c)
	art.him = Vector3(26.6, 0.25, 4.0)
	near(art._wanted(c), alone, 0.02, "in its middle")


## Whoever moves him (main.gd) is done before his shade is laid on the ground, and what the first picture needs (warm.gd) comes after: else his shade, the mark of his board and the spots under his wheels lie where he was a picture ago (at 8 m/s: 13 cm).
func test_his_shade_is_laid_where_he_is_in_this_picture() -> void:
	_make()
	var at := func(f: String) -> int:
		var r := RegEx.create_from_string("(?m)^[ \t]process_priority = ([0-9]+)")
		return int(r.search(FileAccess.get_file_as_string(f)).get_string(1))
	check(follow.process_priority > at.call("res://src/main.gd"), "after him: %d" % follow.process_priority)
	check(follow.process_priority < at.call("res://src/ui/warm.gd"), "before the first picture is seen to")


## Put somewhere else, the eye is used to it in the first pictures: a start that lies in the shade is not a black picture that brightens.
func test_where_he_is_put_the_eye_is_at_home() -> void:
	_make()
	var c := Camera3D.new()
	holder.add_child(c)
	c.make_current()
	follow._process(1.0 / 60.0)
	var here: float = art._wanted(c)
	art._ev = here + 2.0
	ses.sim.pos += Vector3(0.1, 0, 0)
	follow._process(1.0 / 60.0)
	art._process(1.0 / 60.0)
	check(art._ev > here + 1.5, "rolling on it takes its time: %.2f" % art._ev)
	ses.sim.pos += Vector3(30, 0, 0)
	follow._process(1.0 / 60.0)
	art._process(1.0 / 60.0)
	near(art._ev, art._wanted(c), 0.01, "put somewhere else: at once")


func test_the_sun_knows_roofs_and_trees() -> void:
	var A: GDScript = load("res://src/art/art_director.gd")
	if not ResourceLoader.exists("res://art/light/sun_depth.res"):
		return                                       # (a worktree without it: rays through what is solid, as before)
	for q: Array in [["high in the hall", Vector3(13.4, 6.3, -7.2), 0.0, 0.2], ["at the lip there", Vector3(13.4, 3.5, -7.2), 0.0, 0.5], ["in the undercroft", Vector3(27.0, 1.5, -2.5), 0.0, 0.1],
			["on the plaza", Vector3(-30.0, 6.0, -37.0), 0.8, 1.0], ["before the gates", Vector3(45.4, 6.0, -50.1), 0.8, 1.0], ["in the fish ladder's shade", Vector3(-41.1, 3.3, -11.6), 0.0, 0.4]]:
		between(A.sunlit(q[1]), q[2], q[3], q[0])


func test_he_is_seen_in_the_dark() -> void:
	var A: GDScript = load("res://src/art/art_director.gd")
	# as light as at the lip, not lighter: nothing is added where there is enough
	check(A.bounce_for(0.40, 1.3) == 0.0, "in the open")
	check(A.bounce_for(0.16, 2.1) < 0.10, "at the lip of the hall: %.3f" % A.bounce_for(0.16, 2.1))
	between(A.bounce_for(0.095, 1.9), 0.15, 0.30, "under its roof")
	between(A.bounce_for(0.018, 2.4), 0.15, 0.30, "in the undercroft")
	check(A.bounce_for(0.0, 0.3) <= A.BOUNCE * A.BOUNCE_MOST + 0.001, "never more than that")
	# out of doors the shade of a wall (what is behind him is in it too)
	check(A.bounce_for(0.40, 1.3, 0.0) == 0.0, "in the open, out of doors")
	between(A.bounce_for(0.192, 1.77, 0.0), 0.12, 0.24, "under the tailrace wall")
	between(A.bounce_for(0.222, 2.05, 0.0), 0.02, 0.12, "in the fish ladder")
