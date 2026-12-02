extends TestCase
## His shadow comes from coarse meshes of his (him_shade.gd): a third of the triangles at most, and nobody can tell by the outline, in five poses, with the sun as low as it stands.

const Shade := preload("res://src/art/him_shade.gd")
const Look := preload("res://src/art/look.gd")
const PX := 0.015                      # a dot of the outline, metres
const W := 260
const H := 200

# bones turned (degrees about x, y, z of the bone's own axes) and how far the hips go down
const POSES := {
	"stands": [{}, 0.0],
	"crouches": [{"LeftUpperLeg": Vector3(-70, 0, 0), "RightUpperLeg": Vector3(-70, 0, 0), "LeftLowerLeg": Vector3(95, 0, 0), "RightLowerLeg": Vector3(95, 0, 0), "Spine": Vector3(25, 0, 0)}, 0.35],
	"arms out": [{"LeftUpperArm": Vector3(0, 0, 55), "RightUpperArm": Vector3(0, 0, -55), "Chest": Vector3(0, 35, 0)}, 0.0],
	"pushes": [{"LeftUpperLeg": Vector3(-30, 0, 0), "LeftLowerLeg": Vector3(40, 0, 0), "RightUpperLeg": Vector3(38, 0, 0), "RightLowerLeg": Vector3(20, 0, 0), "Spine": Vector3(30, 15, 0)}, 0.1],
	"grabs": [{"LeftUpperLeg": Vector3(-95, 10, 0), "RightUpperLeg": Vector3(-85, 0, 0), "LeftLowerLeg": Vector3(110, 0, 0), "RightLowerLeg": Vector3(100, 0, 0), "Spine": Vector3(40, 0, 10), "LeftUpperArm": Vector3(30, 0, 50), "LeftLowerArm": Vector3(0, 0, 30)}, 0.1],
}

var skel: Skeleton3D


func _pose(p: Array) -> void:
	skel.reset_bone_poses()
	for b: String in p[0]:
		var i := skel.find_bone(b)
		if i >= 0:
			var q := Quaternion.from_euler(p[0][b] * PI / 180.0)
			skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * q)
	var h := skel.find_bone("Hips")
	skel.set_bone_pose_position(h, skel.get_bone_pose_position(h) - Vector3(0, float(p[1]), 0))


## Where a mesh's points are in the pose he is in.
func _where(mi: MeshInstance3D) -> PackedVector3Array:
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if mi.skin == null or a[Mesh.ARRAY_BONES] == null:
		return v
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var m: Array[Transform3D] = []
	for k in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(k)
		if b < 0:
			b = skel.find_bone(mi.skin.get_bind_name(k))
		m.append(skel.get_bone_global_pose(b) * mi.skin.get_bind_pose(k))
	var out := PackedVector3Array()
	out.resize(v.size())
	for i in v.size():
		var p := Vector3.ZERO
		for k in per:
			var f := w[i * per + k]
			if f > 0.0:
				p += (m[bones[i * per + k]] * v[i]) * f
		out[i] = p
	return out


## The shadow on level ground, as dots.
func _draw(into: PackedByteArray, p: PackedVector3Array, ix: PackedInt32Array) -> void:
	var sun: Vector3 = Look.SUN_DIR
	var q := PackedVector2Array()
	q.resize(p.size())
	for i in p.size():
		var s := p[i] - sun * (p[i].y / sun.y)
		q[i] = Vector2(s.x / PX + W * 0.5 + 60.0 * signf(sun.x), s.z / PX + H * 0.5 + 60.0 * signf(sun.z))
	for t in range(0, ix.size(), 3):
		var a := q[ix[t]]
		var b := q[ix[t + 1]]
		var c := q[ix[t + 2]]
		var d := (b - a).cross(c - a)
		if absf(d) < 1e-6:
			continue
		for y in range(maxi(0, int(ceil(minf(a.y, minf(b.y, c.y)) - 0.5))), mini(H - 1, int(floor(maxf(a.y, maxf(b.y, c.y)) - 0.5))) + 1):
			for x in range(maxi(0, int(ceil(minf(a.x, minf(b.x, c.x)) - 0.5))), mini(W - 1, int(floor(maxf(a.x, maxf(b.x, c.x)) - 0.5))) + 1):
				var r := Vector2(x + 0.5, y + 0.5)
				var u := (b - a).cross(r - a) / d
				var v := (c - b).cross(r - b) / d
				var w := (a - c).cross(r - c) / d
				if u >= 0.0 and v >= 0.0 and w >= 0.0:
					into[y * W + x] = 1


func test_nobody_can_tell_by_the_outline() -> void:
	if not ResourceLoader.exists(Shade.RES):
		return
	Shade.off = true
	skel = Hero.build()
	Shade.off = false
	holder.add_child(skel)
	var by: Dictionary = load(Shade.RES).get_meta("meshes")
	var full := 0
	var few := 0
	var said := {}
	for name: String in POSES:
		_pose(POSES[name])
		var dots := [PackedByteArray(), PackedByteArray()]
		for k in 2:
			dots[k].resize(W * H)
		for n: Node in skel.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if not by.has(String(mi.name)):
				continue
			var p := _where(mi)
			var all: PackedInt32Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
			var some: PackedInt32Array = by[String(mi.name)].index
			check(p.size() == int(by[String(mi.name)].points), "%s has %d points" % [mi.name, p.size()])
			_draw(dots[0], p, all)
			_draw(dots[1], p, some)
			if name == "stands":
				full += all.size() / 3
				few += some.size() / 3
		# how far the outlines are apart, on the whole, and nowhere a piece as thick as a finger
		var other := 0
		var edge := 0
		var thick := 0
		var dark := 0
		for y in range(2, H - 2):
			for x in range(2, W - 2):
				var i := y * W + x
				var d: int = dots[0][i]
				dark += d
				if d == 1 and (dots[0][i - 1] == 0 or dots[0][i + 1] == 0 or dots[0][i - W] == 0 or dots[0][i + W] == 0):
					edge += 1
				if d != dots[1][i]:
					other += 1
					var same := true
					for dy in [-1, 0, 1]:
						for dx in [-1, 0, 1]:
							var j: int = i + dy * W + dx
							same = same and dots[0][j] != dots[1][j]
					thick += int(same)
		check(dark > 2500, "%s: %d dots of shadow, it is not in the picture" % [name, dark])
		var mm := 1000.0 * PX * other / maxf(edge, 1.0)
		said[name] = [snappedf(mm, 0.1), thick]
		check(mm < 4.0, "%s: %.1f mm apart on the whole" % [name, mm])
		check(thick == 0, "%s: %d dots in pieces of 4.5 cm" % [name, thick])
	info["mm apart on the whole and dots in pieces of 4.5 cm; triangles of all and of these"] = [said, full, few]
	check(few * 3 < full, "%d of %d triangles" % [few, full])


func test_they_are_put_on_and_only_they_throw_it() -> void:
	if not ResourceLoader.exists(Shade.RES):
		return
	Shade.off = true
	var s: Skeleton3D = Hero.build()
	Shade.off = false
	holder.add_child(s)
	var n := Shade.wear(s)
	check(n >= 4, "%d meshes have a coarse one (clothes that are shaped by the engine keep theirs)" % n)
	for c: Node in s.find_children("Shade*", "MeshInstance3D", true, false):
		var h := c as MeshInstance3D
		var mi := s.get_node(String(h.name).trim_prefix("Shade")) as MeshInstance3D
		check(h.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s" % h.name)
		check(h.skin == mi.skin and h.skeleton == mi.skeleton and h.transform.is_equal_approx(mi.transform), "%s moves as he does" % h.name)
	check(Shade.wear(s) == 0, "twice")
