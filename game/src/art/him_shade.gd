extends RefCounted
## What throws his shadow: his own meshes with a fifth of the triangles. The sun's shadow draws whoever stands near four times. Which triangles are kept is found beforehand
## (tools/art/gd/him.gd, off by a few millimetres at most) and belongs to one mesh, point by point; if he has another one, it throws its shadow itself, as it did.

const RES := "res://art/props/him_shade.res"

static var off := false                ## whoever makes them, and tests that want all of him


## Puts them on. Returns how many meshes have one.
static func wear(skel: Skeleton3D) -> int:
	if off or not ResourceLoader.exists(RES):
		return 0
	var by: Dictionary = load(RES).get_meta("meshes", {})
	var done := 0
	for n: Node in skel.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not by.has(String(mi.name)) or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		# (a shape that is put on it from picture to picture would be missed; what a face does is not seen in a shadow)
		if mi.mesh.get_blend_shape_count() > 0 and not String(mi.name).begins_with("Head"):
			continue
		var d: Dictionary = by[String(mi.name)]
		var a := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if v.size() != int(d.points) or mark(v) != String(d.mark):
			push_warning("his shadow: %s is another mesh than the one its coarse triangles are for" % mi.name)
			continue
		a[Mesh.ARRAY_INDEX] = d.index
		var m := ArrayMesh.new()
		var eight: bool = a[Mesh.ARRAY_BONES] != null and (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() == v.size() * 8
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if eight else 0)
		var h := MeshInstance3D.new()
		h.name = "Shade" + String(mi.name)
		h.mesh = m
		h.skin = mi.skin
		h.skeleton = mi.skeleton
		h.transform = mi.transform
		h.custom_aabb = mi.custom_aabb
		h.extra_cull_margin = mi.extra_cull_margin
		h.layers = mi.layers
		h.gi_mode = mi.gi_mode
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		h.set_surface_override_material(0, mi.get_active_material(0))
		mi.get_parent().add_child(h)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		done += 1
	return done


static func mark(v: PackedVector3Array) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(v.to_byte_array())
	return h.finish().hex_encode()
