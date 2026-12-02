extends TestCase
## What the shirt hangs on (ClothSim._hang): on him as he was made it hangs as it was cut; behind a hollow back it does not stand out with the hips;
## over hips that are tipped forward it comes down; one who lies has it as it was cut. (What shows through what is counted on pictures: cloth_seen.gd.)


## Cloth without a graphics card.
class Dry extends ClothSim:
	func _make(_all: PackedByteArray, _at: int, ok: Array) -> void:
		ok[0] = true


var _c: Dry


## His cloth, and he as he was made.
func _dry() -> ClothSim:
	if _c == null:
		var h := Hero.build()
		holder.add_child(h)
		var sk: Skeleton3D = h.find_children("*", "Skeleton3D", true, false)[0] if not h is Skeleton3D else h
		var ms := {}
		for m in sk.find_children("*", "MeshInstance3D", true, false):
			ms[String(m.name)] = m
		_c = Dry.new()
		check(_c._setup(sk, null, ms), "cloth.bin is missing or of another hero.glb (tools/char/install_hero.sh)")
	for k in _c.bone_id.size():
		_turn(_c, k, Basis.IDENTITY)
	return _c


## The bone stands where it stood when he was made, turned by `b` about where it is.
func _turn(c: ClothSim, k: int, b: Basis) -> void:
	var at := c.bind_pose[k].affine_inverse()
	var want := Transform3D(b * at.basis.orthonormalized(), at.origin)
	var up := c.skel.get_bone_parent(c.bone_id[k])
	var l := (c.skel.get_bone_global_pose(up).affine_inverse() * want) if up >= 0 else want
	c.skel.set_bone_pose_position(c.bone_id[k], l.origin)
	c.skel.set_bone_pose_rotation(c.bone_id[k], l.basis.get_rotation_quaternion())


## How the shirt's hips are turned against his own: degrees about his right, his up and his front.
func _against(c: ClothSim, hips: Basis) -> Vector3:
	var d := (hips.orthonormalized().inverse() * c._hang().basis).get_rotation_quaternion()
	return d.get_axis() * rad_to_deg(d.get_angle()) * signf(d.w) if absf(d.w) < 0.9999999 else Vector3.ZERO


func _bent(hips: float, chest: float) -> Vector3:
	var c := _dry()
	var at := Basis(Vector3.RIGHT, deg_to_rad(hips))
	_turn(c, int(c.head.b_hips), at)
	_turn(c, c._upper, Basis(Vector3.RIGHT, deg_to_rad(chest)))
	return _against(c, at)


func test_on_him_as_he_was_made_it_hangs_as_it_was_cut() -> void:
	var v := _bent(0.0, 0.0)
	check(v.length() < 1.2, "turned by %s" % v)
	# and it is turned about the joints of the hips: they stay where they are
	var c := _dry()
	_turn(c, int(c.head.b_hips), Basis(Vector3.RIGHT, deg_to_rad(30.0)))
	var own: Transform3D = c.skel.get_bone_global_pose(c._hips) * c.bind_pose[int(c.head.b_hips)]
	check((c._hang() * c._joints).distance_to(own * c._joints) < 0.0005, "the joints moved by %.1f mm" % ((c._hang() * c._joints).distance_to(own * c._joints) * 1000.0))


func test_behind_a_hollow_back_it_does_not_stand_out() -> void:
	# hips tipped forward by 30 degrees under an upright chest: all of that is taken away
	near(_bent(30.0, 0.0).x, -30.0, 2.0, "hollow by 30 degrees")
	near(_bent(40.0, 15.0).x, -25.0, 4.0, "hollow by 25 degrees, leaning")
	# a round back is left alone
	near(_bent(0.0, 30.0).x, 0.0, 0.5, "round by 30 degrees")


func test_over_tipped_hips_it_comes_down() -> void:
	near(_bent(35.0, 35.0).x, -(35.0 - 12.0), 2.0, "all of him tipped by 35 degrees")
	check(_bent(80.0, 30.0).x > -46.0, "never more than 45 degrees: %s" % _bent(80.0, 30.0))


func test_one_who_lies_has_it_as_it_was_cut() -> void:
	check(_bent(90.0, 90.0).length() < 0.5, "on his face: %s" % _bent(90.0, 90.0))
	check(_bent(-90.0, -90.0).length() < 0.5, "on his back: %s" % _bent(-90.0, -90.0))
