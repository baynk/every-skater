class_name HeroShapes
extends Node
## Sets the hero's corrective cloth shapes (CrouchL, ArmsUpR, ...) from the skeleton's pose. Same formulas as
## tools/char/hero/rigmath.py _drivers(); tools/char/godot/check.gd compares the two.
## Put it under the hero's scene root and call update() after the pose for the frame is final.

const HANG := 139.06   ## angle from straight up of the upper arm in the A pose the cloth was cut on, degrees

var skel: Skeleton3D
var meshes: Array = []   # [MeshInstance3D, {shape name -> index}]
var _i := {}


func _ready() -> void:
	setup(get_parent())


func setup(root: Node) -> void:
	meshes.clear()
	for n in root.find_children("*", "Skeleton3D", true, false):
		skel = n
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n
		if m.mesh and m.mesh.get_blend_shape_count() > 0:
			var d := {}
			for k in m.mesh.get_blend_shape_count():
				d[String(m.mesh.get_blend_shape_name(k))] = k
			meshes.append([m, d])
	if skel:
		for b in ["Hips", "UpperChest", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
				"LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm"]:
			_i[b] = skel.find_bone(b)


static func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))


func weights() -> Dictionary:
	var out := {}
	var P := func(b: String) -> Vector3: return skel.get_bone_global_pose(_i[b]).origin
	var Q := func(b: String) -> Basis: return skel.get_bone_global_pose(_i[b]).basis.orthonormalized() * skel.get_bone_global_rest(_i[b]).basis.orthonormalized().inverse()
	var up: Vector3 = Q.call("UpperChest") * Vector3.UP
	var dn: Vector3 = Q.call("Hips") * Vector3.DOWN
	# how far the chest faces the sky; gravity is the world's, so a tilted character counts
	var sky := skel.global_transform.basis.orthonormalized().inverse() * Vector3.UP if skel.is_inside_tree() else Vector3.UP
	var lean := 90.0 - _ang(Q.call("UpperChest") * Vector3.BACK, sky)
	for s: String in ["Left", "Right"]:
		var t: Vector3 = P.call(s + "LowerLeg") - P.call(s + "UpperLeg")
		var k := _ang(t, P.call(s + "Foot") - P.call(s + "LowerLeg"))
		var fl := _ang(t, dn)
		var c := s[0]
		out["Crouch" + c] = clampf((k - 36.0) / 84.0, 0.0, 1.1)
		out["Straight" + c] = clampf((36.0 - k) / 36.0, 0.0, 1.0)
		var arm := _ang(P.call(s + "LowerArm") - P.call(s + "UpperArm"), up)
		out["ArmsUp" + c] = clampf((HANG - arm) / 100.0, 0.0, 1.1)
		out["Down" + c] = clampf((arm - HANG) / 36.0, 0.0, 1.0)
		out["Bend" + c] = clampf(minf((fl - 22.0) / 24.0, (92.0 - fl) / 46.0), 0.0, 1.0)
		var spread := 90.0 - _ang(t, Q.call("Hips") * Vector3(1.0 if s == "Left" else -1.0, 0, 0))
		out["Lap" + c] = clampf((fl - 46.0) / 68.0, 0.0, 1.1) * clampf((62.0 - spread) / 27.0, 0.0, 1.0)
		out["Hang" + c] = clampf((25.4 - fl) / 25.4, 0.0, 1.0)
		out["Back" + c] = clampf((lean + 8.0) / 10.6, 0.0, 1.0) * clampf((20.0 - fl) / 11.0, 0.0, 1.0)
	return out


func update() -> void:
	if skel == null:
		return
	var w := weights()
	for e in meshes:
		for k: String in e[1]:
			if w.has(k):
				(e[0] as MeshInstance3D).set_blend_shape_value(e[1][k], w[k])
