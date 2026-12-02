class_name Mannequin
extends RefCounted
## Stand-in body for tests and early animation work: same bone names as the hero.

static func build() -> Skeleton3D:
	var s := Skeleton3D.new()
	s.name = "Skeleton3D"
	var b := {}
	var add := func(n: String, par: String, pos: Vector3) -> void:
		var i := s.add_bone(n)
		if par != "":
			s.set_bone_parent(i, s.find_bone(par))
		s.set_bone_rest(i, Transform3D(Basis.IDENTITY, pos))
		b[n] = i
	add.call("Hips", "", Vector3(0, 0.96, 0))
	add.call("Spine", "Hips", Vector3(0, 0.09, -0.005))
	add.call("Chest", "Spine", Vector3(0, 0.13, 0))
	add.call("UpperChest", "Chest", Vector3(0, 0.13, 0))
	add.call("Neck", "UpperChest", Vector3(0, 0.155, -0.005))
	add.call("Head", "Neck", Vector3(0, 0.09, 0.01))
	for k in [["Left", 1.0], ["Right", -1.0]]:
		var n: String = k[0]
		var x: float = k[1]
		add.call(n + "Shoulder", "UpperChest", Vector3(0.03 * x, 0.10, 0.0))
		add.call(n + "UpperArm", n + "Shoulder", Vector3(0.145 * x, 0.0, -0.01))
		add.call(n + "LowerArm", n + "UpperArm", Vector3(0.285 * x, 0, 0))
		add.call(n + "Hand", n + "LowerArm", Vector3(0.255 * x, 0, 0))
		add.call(n + "UpperLeg", "Hips", Vector3(0.092 * x, -0.03, 0))
		add.call(n + "LowerLeg", n + "UpperLeg", Vector3(0, -0.425, 0.005))
		add.call(n + "Foot", n + "LowerLeg", Vector3(0, -0.415, -0.01))
		add.call(n + "Toes", n + "Foot", Vector3(0, -0.06, 0.13))
	s.reset_bone_poses()
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.72, 0.55, 0.45)
	skin.roughness = 0.6
	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = Color(0.75, 0.74, 0.70)
	shirt.roughness = 0.9
	var pants := StandardMaterial3D.new()
	pants.albedo_color = Color(0.16, 0.18, 0.24)
	pants.roughness = 0.9
	var shoe := StandardMaterial3D.new()
	shoe.albedo_color = Color(0.1, 0.1, 0.1)
	var cap := func(bone: String, a: Vector3, c: Vector3, r: float, m: Material) -> void:
		var at := BoneAttachment3D.new()
		at.bone_name = bone
		s.add_child(at)
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = r
		cm.height = a.distance_to(c) + r * 2.0
		mi.mesh = cm
		mi.material_override = m
		var d := (c - a).normalized()
		var bb := Basis.IDENTITY
		if absf(d.dot(Vector3.UP)) < 0.999:
			bb = Basis(Quaternion(Vector3.UP, d))
		mi.transform = Transform3D(bb, (a + c) * 0.5)
		at.add_child(mi)
	cap.call("Hips", Vector3(-0.07, -0.02, 0), Vector3(0.07, -0.02, 0), 0.115, pants)
	cap.call("Spine", Vector3(-0.05, 0.05, 0), Vector3(0.05, 0.05, 0), 0.11, shirt)
	cap.call("Chest", Vector3(-0.06, 0.05, 0), Vector3(0.06, 0.05, 0), 0.12, shirt)
	cap.call("UpperChest", Vector3(-0.10, 0.06, 0), Vector3(0.10, 0.06, 0), 0.105, shirt)
	cap.call("Neck", Vector3(0, 0, 0), Vector3(0, 0.06, 0.01), 0.05, skin)
	cap.call("Head", Vector3(0, 0.06, 0.02), Vector3(0, 0.12, 0.01), 0.095, skin)
	for k in [["Left", 1.0], ["Right", -1.0]]:
		var n: String = k[0]
		var x: float = k[1]
		cap.call(n + "UpperArm", Vector3(0, 0, 0), Vector3(0.27 * x, 0, 0), 0.052, shirt)
		cap.call(n + "LowerArm", Vector3(0, 0, 0), Vector3(0.24 * x, 0, 0), 0.038, skin)
		cap.call(n + "Hand", Vector3(0.02 * x, 0, 0), Vector3(0.13 * x, 0, 0), 0.032, skin)
		cap.call(n + "UpperLeg", Vector3(0, 0, 0), Vector3(0, -0.42, 0), 0.085, pants)
		cap.call(n + "LowerLeg", Vector3(0, 0, 0), Vector3(0, -0.39, 0), 0.065, pants)
		cap.call(n + "Foot", Vector3(0, -0.045, -0.05), Vector3(0, -0.06, 0.16), 0.042, shoe)
	return s
