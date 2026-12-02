extends TestCase
## Falling into the river: water is thrown up where he goes in, once for what goes in, and nothing there raises dust.

const LEVEL := -2.2

class StubSim:
	var pos := Vector3(0, 1, 40)
	var snap_off := Vector3.ZERO
	var up := Vector3.UP
	var fwd := Vector3.FORWARD
	var vel := Vector3.ZERO
	var grounded := false
	var slide_dir := 0
	var state := 4
	var surf := "concrete"
	var water: Array = [{"name": "River", "level": -2.2, "min": [-75.0, 37.0], "max": [90.0, 95.0]}]

class StubFall:
	signal thud(strength: float, at: Vector3, part: int)
	var active := true

class StubAnim:
	var skel: Skeleton3D
	var board: Node3D

class StubSes:
	extends Node
	signal happened(e: Dictionary)
	var sim := StubSim.new()
	var fall := StubFall.new()
	var anim := StubAnim.new()
	var running := true

class StubArt:
	extends Node3D
	var fx: Node3D
	func rider(_p: Vector3, _v: Vector3, _u := Vector3.UP, _f := Vector3.ZERO, _h := Vector3.INF, _c := Vector3.INF) -> void:
		pass
	func shape(_t: Array, _b: PackedVector4Array, _d: Array) -> void:
		pass

var art: StubArt
var ses: StubSes
var follow: Node


func _make() -> void:
	art = StubArt.new()
	holder.add_child(art)
	art.fx = load("res://src/art/fx.gd").new()
	art.add_child(art.fx)
	ses = StubSes.new()
	holder.add_child(ses)
	var k := Skeleton3D.new()
	for b in ["Hips", "UpperChest", "Head", "LeftFoot", "RightFoot"]:
		k.add_bone(b)
	for i in k.get_bone_count():
		k.set_bone_pose_position(i, Vector3(0, [0.0, 0.35, 0.65, -0.8, -0.8][i], 0))
	holder.add_child(k)
	ses.anim.skel = k
	ses.anim.board = Node3D.new()
	holder.add_child(ses.anim.board)
	ses.anim.board.global_position = Vector3(0, 8, 20)
	follow = load("res://src/art/follow.gd").new()
	follow.art = art
	follow.session = ses
	art.add_child(follow)


func _put(y: float, z := 40.0) -> void:
	ses.anim.skel.global_position = Vector3(3, y, z)
	ses.sim.pos = ses.anim.skel.global_position
	ses.anim.skel.force_update_all_bone_transforms()
	follow._process(1.0 / 60.0)


func _puffs() -> int:
	return art.fx._k


func test_no_dust_in_the_river() -> void:
	_make()
	var k0 := _puffs()
	ses.fall.thud.emit(3.0, Vector3(3, -3.5, 40), 0)
	check(_puffs() == k0, "a blow on the bed of the river raised %d puffs of dust" % (_puffs() - k0))
	ses.fall.thud.emit(3.0, Vector3(3, -2.25, 40), 0)
	check(_puffs() == k0, "a blow in the water raised dust")
	ses.fall.thud.emit(3.0, Vector3(3, 0.4, 30), 0)
	check(_puffs() > k0, "a blow on the ground raised none")


func test_he_throws_water_up_where_he_goes_in() -> void:
	_make()
	var fx = art.fx
	check(fx.has_method("splash"), "nothing to throw water up with")
	if not fx.has_method("splash"):
		return
	var y := 2.0
	while y > -1.6:
		_put(y)
		y -= 9.0 / 60.0
	var feet: int = fx.splashes.size()
	check(feet >= 1, "his feet went in and nothing happened")
	while y > -3.4:
		_put(y)
		y -= 9.0 / 60.0
	var all: int = fx.splashes.size()
	check(all >= 2 and all <= 5, "%d splashes for a man going in" % all)
	for s: Dictionary in fx.splashes:
		near(s.at.y, LEVEL, 0.02, "the water goes up from its surface")
		near(s.at.x, 3.0, 0.3, "where he goes in")
	var big: float = fx.splashes.map(func(s): return s.hard).max()
	between(big, 0.6, 1.3, "how hard, from nine metres a second")
	# lying on the bed, nothing more
	for i in 60:
		_put(-3.4)
	check(fx.splashes.size() == all, "more water without anything going in")


func test_no_water_off_the_ground() -> void:
	_make()
	if not art.fx.has_method("splash"):
		check(false, "nothing to throw water up with")
		return
	var y := 2.0
	while y > -3.4:
		_put(y, 30.0)
		y -= 9.0 / 60.0
	check(art.fx.splashes.size() == 0, "water where there is none")


## The picture in which something goes in: the rings' clock must not lie behind the moment they began (rounds/02/rehearsal 734y: an age of minus some
## hundred seconds is e to the hundreds, times nothing, which is no number, and the whole river was drawn without sun or mirror).
func test_the_river_knows_what_time_it_is_when_something_goes_in() -> void:
	_make()
	var fx = art.fx
	fx.water = ShaderMaterial.new()
	fx.water.shader = load("res://art/shaders/water.gdshader")
	var clock := func() -> float: return float(fx.water.get_shader_parameter("now")) if fx.water.get_shader_parameter("now") != null else 0.0
	fx.now = 400.0
	fx.splash(Vector3(3, LEVEL, 40), Vector3(0, -9, 0), 1.0)
	near(clock.call(), 400.0, 0.001, "the first thing that goes in")
	# the rings are gone, the clock on the water stands; then something goes in again
	fx._process(12.0)
	fx._process(50.0)
	fx.splash(Vector3(5, LEVEL, 41), Vector3(0, -9, 0), 1.0)
	near(clock.call(), fx.now, 0.001, "the second, a minute later")
	var code: String = fx.water.shader.code
	check(code.contains("max(now - hits[i].z, 0.0)"), "a ring that has not begun has no age below nothing")
