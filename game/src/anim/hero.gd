class_name Hero
extends Node
## The skater's body: the figure made by tools/char, dressed. Sits under its Skeleton3D as "Dress"; whoever writes the
## pose calls dress(dt) when the pose of the frame is final.

const SCENE := "res://char/hero/hero.glb"
const BARE := "res://char/hero/hero_bare.scn"      ## the same without the materials of the file, which he never wears (tools/art/gd/bare.gd)
const Face := preload("res://src/anim/face_life.gd")
const Shade := preload("res://src/art/him_shade.gd")
const HANG := 139.06             # angle from straight up of the upper arm in the A pose the cloth was cut on, degrees
const SOLE_SHIFT := 0.0724       # the ankle is this far behind the middle of his shoe

var skel: Skeleton3D
var shaped: Array = []           # [MeshInstance3D, {shape name: index}]
var bone := {}
var fingers: Array = [[], []]            # per hand: [bone, rest rotation, axis it bends about, degrees, axis it closes about, degrees, is the thumb]
var wrist: Array = [_hand(), _hand()]    # per hand: how it hangs and swings now
var face: Face                           # null if the head has no shapes
var cloth: ClothSim                      # null without a rendering device: then the clothes are skinned and shaped, and do not swing
var _first := true

var _clock := 0.0
var _fallen := 0.0               # seconds since he came off
var _ask: WorldQuery = null       # the ground under a hand, in falls
var _twist: Array = [[], []]             # per arm: bones that turn with the hand, a third, two thirds and all of it
var _fore_len := PackedFloat32Array([0.25, 0.25])

static var still_clothes := false        # tests: skinned clothes only


static func _hand() -> Dictionary:
	return {"open": [0.0, 0.0], "grip": [0.0, 0.0], "put": [0.0, 0.0], "at": Vector3.ZERO, "v": Vector3.ZERO, "a": Vector3.ZERO, "fresh": 2, "f": 0.0, "fv": 0.0, "d": 0.0, "dv": 0.0, "roll": 0.0}


static var _asked := false


## His figure is read on a thread, and what the engine makes for it on the way as well (seconds, the very first time on a Mac): called as early as can be.
static func ask() -> void:
	if not _asked and ResourceLoader.exists(scene()):
		_asked = ResourceLoader.load_threaded_request(scene()) == OK


static func scene() -> String:
	return BARE if ResourceLoader.exists(BARE) else SCENE


## build(), as soon as it is there; pictures go on meanwhile. He is not seen yet: the picture that first drew him would wait for all that the engine has in hand (ArtDirector.warm
## shows him when it is done).
static func built() -> Skeleton3D:
	while _asked and ResourceLoader.load_threaded_get_status(scene()) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await (Engine.get_main_loop() as SceneTree).process_frame
	var s := build()
	s.visible = DisplayServer.get_name() == "headless"
	return s


static func build() -> Skeleton3D:
	if not ResourceLoader.exists(scene()):
		return Mannequin.build()
	var root: Node = ((ResourceLoader.load_threaded_get(scene()) if _asked else load(scene())) as PackedScene).instantiate()
	_asked = false
	var s: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	for n in root.find_children("*", "", true, false):
		n.owner = null
	s.get_parent().remove_child(s)
	# meshes that were put beside the skeleton
	for n in root.find_children("*", "MeshInstance3D", true, false):
		n.get_parent().remove_child(n)
		s.add_child(n)
		(n as MeshInstance3D).skeleton = NodePath("..")
	root.free()
	s.name = "Skeleton3D"
	s.transform = Transform3D.IDENTITY
	s.set_meta("sole_shift", SOLE_SHIFT)
	var h := Hero.new()
	h.name = "Dress"
	s.add_child(h)
	h.setup(s)
	return s


func setup(s: Skeleton3D) -> void:
	skel = s
	for b in ["Hips", "UpperChest", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
			"LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "LeftHand", "RightHand"]:
		bone[b] = s.find_bone(b)
	for n in s.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		mi.lod_bias = 128.0
		mi.extra_cull_margin = 0.6
		var d := {}
		for k in mi.mesh.get_blend_shape_count():
			d[String(mi.mesh.get_blend_shape_name(k))] = k
		if not d.is_empty():
			shaped.append([mi, d])
		for i in mi.mesh.get_surface_count():
			var b := mi.get_active_material(i)
			if b == null and mi.mesh.has_meta("looks"):
				b = mi.mesh.get_meta("looks")[i]
			if b is BaseMaterial3D and mi.name == "LashMesh":
				mi.set_surface_override_material(i, _hair(b))
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 9.0
			elif b is BaseMaterial3D:
				mi.set_surface_override_material(i, _material(b, String(mi.name)))
	for k in 2:
		var sd: String = ["Left", "Right"][k]
		_fore_len[k] = skel.get_bone_global_rest(bone[sd + "Hand"]).origin.distance_to(skel.get_bone_global_rest(bone[sd + "LowerArm"]).origin)
	_find_fingers()
	_twist_forearms()
	_line_shoes()
	face = Face.make(s)
	_neck()
	shaped = shaped.filter(func(e: Array) -> bool: return not ["HeadMesh", "LashMesh"].has(String((e[0] as MeshInstance3D).name)))
	_start_cloth()
	Shade.wear(s)


## Shirt and trousers become moving cloth: the compute shaders do their bones and shapes, so the engine need not.
func _start_cloth() -> void:
	if still_clothes:
		return
	var ms := {}
	for e: Array in shaped:
		ms[String((e[0] as MeshInstance3D).name)] = e[0]
	cloth = ClothSim.create(skel, ms)
	if cloth == null:
		return
	for nm: String in cloth.head.mesh_at:
		var mi: MeshInstance3D = ms[nm]
		var a := mi.mesh.surface_get_arrays(0)
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
			b[k] = a[k]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		var mat: ShaderMaterial = mi.get_surface_override_material(0)
		mi.skin = null
		mi.skeleton = NodePath()
		mi.mesh = m
		mi.custom_aabb = AABB(Vector3(-1.4, -1.4, -1.4), Vector3(2.8, 3.4, 2.8))
		mi.set_surface_override_material(0, mat)
		mat.set_shader_parameter("sim_pos", cloth.pos_tex)
		mat.set_shader_parameter("sim_nrm", cloth.nrm_tex)
		mat.set_shader_parameter("sim_rows", ClothSim.rows(int(cloth.head.render)))
		mat.set_shader_parameter("sim_base", int(cloth.head.mesh_at[nm][0]))
	shaped = shaped.filter(func(e: Array) -> bool: return not cloth.head.mesh_at.has(String((e[0] as MeshInstance3D).name)))
	RenderingServer.frame_pre_draw.connect(cloth.run)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_stop_cloth()


func _stop_cloth() -> void:
	if cloth == null:
		return
	if RenderingServer.frame_pre_draw.is_connected(cloth.run):
		RenderingServer.frame_pre_draw.disconnect(cloth.run)
	cloth.free_all()
	cloth = null


## The shirt is drawn over what stands out of it by less than the first, the trousers by less than the second, and over the shoes by
## so much more.
const LIFT := [0.016, 0.009, 0.015]


func _material(b: BaseMaterial3D, mesh: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var kind := "figure"
	if mesh.begins_with("Trousers") or mesh.begins_with("Tshirt"):
		kind = "cloth"
	elif mesh.begins_with("Head") or mesh.begins_with("Arms"):
		kind = "skin"
	m.shader = load("res://src/anim/%s.gdshader" % kind)
	m.set_shader_parameter("tex_a", b.albedo_texture)
	m.set_shader_parameter("tex_n", b.normal_texture)
	m.set_shader_parameter("tex_orm", b.roughness_texture)
	m.set_shader_parameter("n_amount", b.normal_scale)
	if kind == "figure":
		m.set_shader_parameter("use_orm", true)
		m.set_shader_parameter("metal", 0.0)
	if mesh.begins_with("Shoes"):
		m.set_shader_parameter("lining", LINING)
	if mesh.begins_with("Tshirt"):
		m.set_shader_parameter("tint", TEE)
		m.set_shader_parameter("through", 0.10)
		m.set_shader_parameter("within", 0.6)
		m.set_shader_parameter("hollow", 0.9)
		m.set_shader_parameter("fuzz", 0.18)
	if mesh.begins_with("Arms"):
		m.set_shader_parameter("sink", SINK)
		m.set_shader_parameter("under", UNDER)
		m.set_shader_parameter("fore", FORE)
	if kind == "cloth":
		m.set_shader_parameter("lift", LIFT[0] if mesh.begins_with("Tshirt") else LIFT[1])
		m.set_shader_parameter("lift_low", 0.0 if mesh.begins_with("Tshirt") else LIFT[2])
		m.set_shader_parameter("inside", 0.055 if mesh.begins_with("Tshirt") else 0.05)
	Lit.place(m)
	Lit.made.append(m)
	return m


## Hairs: dark, with no light on them to speak of, and thin ends.
func _hair(b: BaseMaterial3D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = b.albedo_texture
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 0.5, 0.5)
	m.disable_receive_shadows = true
	return m


# ---- hands ----------------------------------------------------------------------------------
# In the T pose the palms face down and the fingers lie straight beside each other: everything is told from there, degrees.

## Per finger and joint (from the knuckle out): bent how far in a hand that hangs, in one that is held out for balance, round a board's edge,
## and in one put out to break a fall.
const BEND := {
	"Index": [[30.0, 22.0, 44.0, 3.0], [47.0, 38.0, 62.0, 8.0], [27.0, 21.0, 34.0, 4.0]],
	"Middle": [[38.0, 30.0, 48.0, 5.0], [54.0, 46.0, 66.0, 10.0], [30.0, 25.0, 36.0, 5.0]],
	"Ring": [[44.0, 37.0, 52.0, 7.0], [58.0, 51.0, 66.0, 12.0], [32.0, 27.0, 36.0, 6.0]],
	"Little": [[49.0, 42.0, 54.0, 8.0], [58.0, 52.0, 62.0, 14.0], [32.0, 27.0, 34.0, 7.0]],
}
## And turned how far towards the middle finger at the knuckle.
const CLOSE := {"Index": [4.0, 2.0, 2.0, -8.0], "Middle": [0.0, 0.0, 0.0, 0.0], "Ring": [4.0, 2.5, 2.0, -5.0], "Little": [8.0, 4.0, 4.0, -12.0]}
## The thumb: its root towards the hand, its root out of the palm's plane, its two joints.
const THUMB := [[8.0, 5.0, 2.0, -10.0], [12.0, 12.0, 46.0, 4.0], [10.0, 10.0, 12.0, 2.0], [18.0, 16.0, 18.0, 3.0]]
const HAND_REACH := 0.08         # the hand's own weight is this far out from the wrist
const WRIST_RATE := 21.0         # how fast a loose hand swings about the wrist (rad/s), and how soon that dies away
const WRIST_DAMP := 0.62
const PALM_TURN := 3.75           # how far a forearm and what the upper arm adds turn the palm, either way


func _find_fingers() -> void:
	for s in 2:
		var side: String = ["Left", "Right"][s]
		var sg := 1.0 if s == 0 else -1.0
		# a finger folds about -Z (left), +Z (right); in its own rest axes
		for f: String in BEND:
			var k := 0
			for j: String in ["Proximal", "Intermediate", "Distal"]:
				_finger(s, side + f + j, Vector3(0, 0, -sg), BEND[f][k], Vector3(0, sg if f == "Index" else -sg, 0), CLOSE[f] if k == 0 else [])
				k += 1
		# the thumb's two joints fold in under the palm
		var th := Vector3(0.35 * sg, 0.75 * sg, -0.55).normalized()
		_finger(s, side + "ThumbMetacarpal", Vector3(0.577, 0, -0.817 * sg), THUMB[1], Vector3(0, sg, 0), THUMB[0])
		_finger(s, side + "ThumbProximal", th, THUMB[2], Vector3.ZERO, [])
		_finger(s, side + "ThumbDistal", th, THUMB[3], Vector3.ZERO, [])


func _finger(s: int, name_: String, axis: Vector3, bend: Array, side: Vector3, close: Array) -> void:
	var i := skel.find_bone(name_)
	if i < 0:
		return
	var b := skel.get_bone_global_rest(i).basis.orthonormalized().inverse()
	fingers[s].append([i, skel.get_bone_rest(i).basis.get_rotation_quaternion(), b * axis, bend, b * side, close, name_.contains("Thumb")])


## Which way is out of a board at this place of its edge (straight sides, round ends), in its own axes.
static func deck_out(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.0, at.z - clampf(at.z, -0.28, 0.28)).normalized()


## A forearm turns along its whole length when the hand does: three bones more in each, and the skin's weights shared out between them.
func _twist_forearms() -> void:
	var mi := skel.get_node_or_null("ArmsMesh") as MeshInstance3D
	if mi == null or mi.skin == null or mi.mesh.get_surface_count() != 1 or mi.mesh.get_blend_shape_count() > 0:
		return
	var a := mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bs.size() / vs.size()
	var sk := mi.skin.duplicate() as Skin
	var at := {}                                                             # bone -> its bind
	for k in sk.get_bind_count():
		var b := sk.get_bind_bone(k)
		at[skel.find_bone(sk.get_bind_name(k)) if b < 0 else b] = k
	for s in 2:
		var side: String = ["Left", "Right"][s]
		var lo: int = bone[side + "LowerArm"]
		var ha: int = bone[side + "Hand"]
		if not at.has(lo) or not at.has(ha):
			return
		var binds: Array = [at[lo]]
		for k in 3:
			var tb := skel.add_bone(side + "ForearmTwist%d" % (k + 1))
			skel.set_bone_parent(tb, lo)
			skel.set_bone_rest(tb, Transform3D.IDENTITY)
			skel.reset_bone_pose(tb)
			_twist[s].append(tb)
			binds.append(sk.get_bind_count())
			sk.add_bind(tb, sk.get_bind_pose(at[lo]))
			if not sk.get_bind_name(at[lo]).is_empty():
				sk.set_bind_name(binds[-1], skel.get_bone_name(tb))
		var e := sk.get_bind_pose(at[lo]).affine_inverse().origin
		var d := sk.get_bind_pose(at[ha]).affine_inverse().origin - e
		for v in vs.size():
			for k in per:
				var i := v * per + k
				if bs[i] != at[lo] or ws[i] <= 0.0:
					continue
				var f := clampf(((vs[v] - e).dot(d) / d.length_squared() - 0.12) / 0.80, 0.0, 1.0) * 3.0
				var n := mini(int(f), 2)
				var w := ws[i]
				var far := w * (f - n)
				bs[i] = binds[n]
				ws[i] = w - far
				# a free place for the other share, or the smallest one's
				var low := -1
				for q in per:
					if q != k and (low < 0 or ws[v * per + q] < ws[v * per + low]):
						low = q
				if low >= 0 and ws[v * per + low] < far:
					ws[i] += ws[v * per + low]
					bs[v * per + low] = binds[n + 1]
					ws[v * per + low] = far
				else:
					ws[i] += far
				break
	a[Mesh.ARRAY_BONES] = bs
	a[Mesh.ARRAY_WEIGHTS] = ws
	a[Mesh.ARRAY_COLOR] = _deep(vs)
	for s in 2:
		var e := sk.get_bind_pose(at[bone[["LeftLowerArm", "RightLowerArm"][s]]]).affine_inverse().origin
		_fore(a, e, sk.get_bind_pose(at[bone[["LeftHand", "RightHand"][s]]]).affine_inverse().origin - e)
		if at.has(bone[["LeftUpperArm", "RightUpperArm"][s]]):
			var sh := sk.get_bind_pose(at[bone[["LeftUpperArm", "RightUpperArm"][s]]]).affine_inverse().origin
			_in_sleeve(a, sh, e - sh)
	var trunk := []
	for n: String in ["Spine", "Chest", "UpperChest"]:
		if at.has(skel.find_bone(n)):
			trunk.append([at[skel.find_bone(n)], sk.get_bind_pose(at[skel.find_bone(n)]).affine_inverse().origin.y])
	_under_shirt(a, trunk, per)
	for s in 2:
		var side: String = ["Left", "Right"][s]
		if at.has(bone[side + "Foot"]) and at.has(bone[side + "LowerLeg"]):
			_long_sock(a, 1.0 - 2.0 * s, [at[bone[side + "Foot"]], at[bone[side + "LowerLeg"]]], per)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	var mat := mi.get_active_material(0)
	mi.mesh = m
	mi.skin = sk
	mi.set_surface_override_material(0, mat)


## What lies under clothes is drawn as if it were this much further off (share of SINK): the waist, the socks, the shoulders by the collar.
const SINK := 0.05
## And the lining of a shoe so much: the sock is in front of it.
const LINING := 0.06
## He has another shirt on under the shirt, where that is drawn up off his waist: nearly its colour.
const UNDER := Color(0.700, 0.676, 0.611)
## So much of its light the shirt throws back (a fifth less than its picture has, and a little greyer): in the sun it came out white (world's helper, Nov 27).
const TEE := Color(0.810, 0.814, 0.816)
const UNDER_TOP := 1.30          # it goes up to here, in so many rows
const UNDER_ROWS := 5
const SOCK_END := 0.030          # so far down goes a sock in its shoe, in so many rows
const SOCK_ROWS := 2
## And the neck under the collar, whose edge is told at so many places round it.
const NECK := 0.03
const COLLAR := 24
## And the middle of a forearm is drawn so much nearer.
const FORE := 0.03


## What each place of the skin's mesh is: r: how much of SINK, g: under another shirt.
static func _deep(vs: PackedVector3Array) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(vs.size())
	for v in vs.size():
		var p := vs[v]
		if absf(p.x) < 0.22 and p.y > 0.80 and p.y < 1.24:
			out[v] = Color(1.0, 1.0, 0.0, 1.0)
		else:
			out[v] = Color(0.5 if p.y < 0.5 or (absf(p.x) < 0.17 and p.y > 1.28) else 0.0, 0.0, 0.0, 1.0)
	return out


## The lining of the shoes: what faces the ankle's axis there.
func _line_shoes() -> void:
	var mi := skel.get_node_or_null("ShoesMesh") as MeshInstance3D
	if mi == null or mi.mesh.get_surface_count() != 1 or mi.mesh.get_blend_shape_count() > 0:
		return
	var a := mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var co := PackedColorArray()
	co.resize(vs.size())
	var heel := 9.0
	var from := {1.0: 9.0, -1.0: 9.0}
	var to := {1.0: -9.0, -1.0: -9.0}
	for v in vs.size():
		heel = minf(heel, vs[v].z)
	for v in vs.size():
		if vs[v].z < heel + 0.10 and vs[v].y > 0.05:
			from[signf(vs[v].x)] = minf(from[signf(vs[v].x)], vs[v].x)
			to[signf(vs[v].x)] = maxf(to[signf(vs[v].x)], vs[v].x)
	for v in vs.size():
		var s := signf(vs[v].x)
		var d := vs[v] - Vector3((from[s] + to[s]) * 0.5, 0, heel + 0.065)
		d.y = 0.0
		co[v] = Color(1, 1, 1, 0.0 if vs[v].y > 0.028 and d.length() < 0.066 and ns[v].dot(d.normalized()) < -0.15 else 1.0)
	a[Mesh.ARRAY_COLOR] = co
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / vs.size() == 8 else 0)
	var mat := mi.get_active_material(0)
	var sk := mi.skin
	mi.mesh = m
	mi.skin = sk
	mi.set_surface_override_material(0, mat)


## The neck goes on under the collar, and what of it is down there is drawn further off as well.
func _neck() -> void:
	var mi := skel.get_node_or_null("HeadMesh") as MeshInstance3D
	var was := mi.mesh as ArrayMesh if mi != null else null
	var mat := mi.get_surface_override_material(0) as ShaderMaterial if mi != null else null
	var i := skel.find_bone("Neck")
	if was == null or mat == null or was.get_surface_count() != 1 or i < 0:
		return
	# the collar's edge, all the way round: the highest of the shirt there
	var o := skel.get_bone_global_rest(i).origin
	var top := PackedFloat32Array()
	top.resize(COLLAR)
	for m: MeshInstance3D in skel.find_children("Tshirt*", "MeshInstance3D", true, false):
		for p: Vector3 in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if Vector2(p.x - o.x, p.z - o.z).length() < 0.16:
				var k := posmod(roundi(atan2(p.x - o.x, p.z - o.z) / TAU * COLLAR), COLLAR)
				top[k] = maxf(top[k], p.y)
	var a := was.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var co := PackedColorArray()
	co.resize(vs.size())
	for v in vs.size():
		var f := fposmod(atan2(vs[v].x - o.x, vs[v].z - o.z) / TAU * COLLAR, COLLAR)
		var t := lerpf(top[int(f) % COLLAR], top[(int(f) + 1) % COLLAR], f - floorf(f))
		co[v] = Color(smoothstep(0.0, 0.012, t - vs[v].y), 0.0, 0.0, 1.0)
	a[Mesh.ARRAY_COLOR] = co
	var m := ArrayMesh.new()
	m.blend_shape_mode = was.blend_shape_mode
	for k in was.get_blend_shape_count():
		m.add_blend_shape(was.get_blend_shape_name(k))
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, was.surface_get_blend_shape_arrays(0), {}, was.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	m.surface_set_material(0, was.surface_get_material(0))
	mi.mesh = m
	mi.set_surface_override_material(0, mat)
	mat.set_shader_parameter("sink", NECK)


## The middle of a forearm (e: the elbow, d: from there to the wrist) is drawn a little nearer (COLOR.b: how much of FORE): where an arm that
## reaches for the board grazes a knee it is in front of it.
static func _fore(a: Array, e: Vector3, d: Vector3) -> void:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var co: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for v in vs.size():
		if (vs[v] - e).length() > d.length() * 1.2 or vs[v].y < 1.0:
			continue
		var f := (vs[v] - e).dot(d) / d.length_squared()
		co[v].b = smoothstep(0.16, 0.34, f) * (1.0 - smoothstep(0.78, 0.94, f))
	a[Mesh.ARRAY_COLOR] = co


## What no sleeve ever bares of an upper arm (s: the shoulder, d: from there to the elbow) is drawn further off: where an arm that is turned far
## in creases the sleeve at the shoulder, it is not seen in the crease.
static func _in_sleeve(a: Array, s: Vector3, d: Vector3) -> void:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var co: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for v in vs.size():
		var p := vs[v] - s
		var f := p.dot(d) / d.length_squared()
		if f > 0.0 and f < 0.75 and (p - d * f).length() < 0.10:
			co[v].r = maxf(co[v].r, 1.0 - smoothstep(0.45, 0.70, f))
	a[Mesh.ARRAY_COLOR] = co


## The strip of him that shows between belt and shirt ends a hand above the belt. The shirt under the shirt goes on from there up to the chest, so
## that whoever looks in under a shirt that is drawn up sees that, not the inside of his back. trunk: [bind, height] from the bottom up.
static func _under_shirt(a: Array, trunk: Array, per: int) -> void:
	if trunk.is_empty():
		return
	_grow(a, per, func(p: Vector3) -> bool: return absf(p.x) < 0.22 and p.y > 1.04 and p.y < 1.24, UNDER_ROWS, Color(1.0, 1.0, 0.0, 1.0),
		func(p: Vector3, mid: Vector3, f: float) -> Vector3: return Vector3(lerpf(p.x, mid.x, 0.16 * f), lerpf(p.y, UNDER_TOP, f), lerpf(p.z, mid.z, 0.22 * f)),
		func(_i: int, p: Vector3, _f: float) -> Array:
			# it hangs on the part of the trunk it is at, half and half where two of them meet
			var out := [[trunk[0][0], 1.0]]
			for k in range(1, trunk.size()):
				var up := smoothstep(float(trunk[k][1]) - 0.05, float(trunk[k][1]) + 0.07, p.y)
				for q in k:
					out[q][1] *= 1.0 - up
				out.append([trunk[k][0], up])
			return out)


## A sock ends just below the shoe's edge, and where the ankle bends that end comes out of it. It goes on from there down into the shoe, and
## ever more with the foot. leg: [bind of the foot, bind of the shin] of this side (s: 1 left, -1 right).
static func _long_sock(a: Array, s: float, leg: Array, per: int) -> void:
	var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	_grow(a, per, func(p: Vector3) -> bool: return p.x * s > 0.0 and p.y < 0.13, SOCK_ROWS, Color(0.5, 0.0, 0.0, 1.0),
		func(p: Vector3, mid: Vector3, f: float) -> Vector3: return Vector3(lerpf(p.x, mid.x, 0.16 * f), lerpf(p.y, SOCK_END, f), lerpf(p.z, mid.z, 0.10 * f)),
		func(i: int, _p: Vector3, f: float) -> Array:
			var shin := 0.0
			for k in per:
				shin += ws[i * per + k] if bs[i * per + k] == leg[1] else 0.0
			shin *= 1.0 - f
			return [[leg[0], 1.0 - shin], [leg[1], shin]])


## A mesh goes on from an open edge of it (here: which places to look at), in so many rows: place says where from the edge's own place, the edge's
## middle and how far on (0..1), hang what it hangs on.
static func _grow(a: Array, per: int, here: Callable, rows: int, col: Color, place: Callable, hang: Callable) -> void:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	# the edge: what belongs to one triangle only
	var key := func(p: Vector3) -> Vector3i: return Vector3i((p * 20000.0).round())
	var used := {}
	for t in range(0, ix.size(), 3):
		for k in 3:
			var i := ix[t + k]
			var j := ix[t + (k + 1) % 3]
			if here.call(vs[i]) and here.call(vs[j]):
				var ki: Vector3i = key.call(vs[i])
				var kj: Vector3i = key.call(vs[j])
				var back := [kj, ki]
				if used.has(back):
					used.erase(back)
				else:
					used[[ki, kj]] = [i, j]
	var rim := {}
	var mid := Vector3.ZERO
	for e: Array in used.values():
		for i: int in e:
			if not rim.has(i):
				rim[i] = []
				mid += vs[i]
	if rim.size() < 12:
		return
	mid /= rim.size()
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ta: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var co: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	for i: int in rim:
		for r in rows:
			var f := float(r + 1) / rows
			var p: Vector3 = place.call(vs[i], mid, f)
			rim[i].append(vs.size())
			vs.append(p)
			ns.append(ns[i])
			for k in 4:
				ta.append(ta[i * 4 + k])
			uv.append(uv[i])
			co.append(col)
			var w: Array = hang.call(i, p, f)
			for k in per:
				bs.append(int(w[k][0]) if k < w.size() else 0)
				ws.append(float(w[k][1]) if k < w.size() else 0.0)
	for e: Array in used.values():
		for r in rows:
			var i: int = e[0] if r == 0 else rim[e[0]][r - 1]
			var j: int = e[1] if r == 0 else rim[e[1]][r - 1]
			var i1: int = rim[e[0]][r]
			var j1: int = rim[e[1]][r]
			ix.append_array(PackedInt32Array([j, i, i1, j, i1, j1]))
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_TANGENT] = ta
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = co
	a[Mesh.ARRAY_BONES] = bs
	a[Mesh.ARRAY_WEIGHTS] = ws
	a[Mesh.ARRAY_INDEX] = ix


## How high a place is over the ground, and which way that faces (world). Nothing near below it: 9.
func _over_ground(at: Vector3) -> Array:
	if _ask == null:
		_ask = WorldQuery.new(skel.get_world_3d())
	if not _ask.ray(at + Vector3.UP * 0.25, at + Vector3.DOWN * 0.35):
		return [9.0, Vector3.UP]
	return [(at - _ask.hit_pos).dot(_ask.hit_n), _ask.hit_n]


## Loose hands: they hang from the wrist and follow late, open a little when an arm is held out, close round the board in a grab, are put out
## in a fall, and then lie as they fell. Never a fist.
func _pose_hands(dt: float) -> void:
	var an := skel.get_parent() as RiderAnimator
	_clock += dt
	_fallen = _fallen + dt if an != null and an.sim != null and an.sim.state == SkaterSim.S.BAIL else 0.0
	var brace := smoothstep(0.02, 0.10, _fallen) * (1.0 - smoothstep(0.75, 1.25, _fallen))
	var gx := skel.global_transform if skel.is_inside_tree() else Transform3D.IDENTITY
	var rot := gx.basis.orthonormalized()
	var down := _q("UpperChest") * Vector3.DOWN
	for s in 2:
		var side: String = ["Left", "Right"][s]
		var sg := 1.0 if s == 0 else -1.0
		var hb: int = bone[side + "Hand"]
		var w: Dictionary = wrist[s]
		var elbow := _p(side + "LowerArm")
		var q := _q(side + "LowerArm")
		var fore := (_p(side + "Hand") - elbow).normalized()
		var palm := q * Vector3.DOWN
		var thumb := q * Vector3.BACK
		# what the hand does
		var grip := 0.0
		if an != null and an.grab_hand == s:
			grip = smoothstep(0.25, 0.95, an.grab_w)
		# on its way to the board it opens first
		var put := maxf(brace, 0.55 * smoothstep(0.02, 0.22, an.grab_w) * (1.0 - grip) if an != null and an.grab_hand == s else 0.0)
		var out := smoothstep(38.0, 78.0, _ang(elbow - _p(side + "UpperArm"), down)) * (1.0 - grip)
		# (who lies there does not hold his fingers out)
		out *= 1.0 - smoothstep(0.9, 1.5, _fallen)
		if _first:
			w.open = [out, 0.0]
			w.grip = [grip, 0.0]
			w.put = [put, 0.0]
		else:
			w.open = RiderAnimator.spring_f(w.open[0], w.open[1], out, 0.07, dt)
			w.grip = RiderAnimator.spring_f(w.grip[0], w.grip[1], grip, 0.035, dt)
			w.put = RiderAnimator.spring_f(w.put[0], w.put[1], put, 0.06 if put > w.put[0] else 0.16, dt)
		var op: float = clampf(w.open[0], 0.0, 1.0)
		var gr: float = clampf(w.grip[0], 0.0, 1.0)
		var br: float = clampf(w.put[0], 0.0, 1.0)
		# where its weight would have gone, and what that does to it: the hand as a pendulum on a springy wrist
		var at := gx * (elbow + fore * (_fore_len[s] + HAND_REACH))
		var v: Vector3 = (at - w.at) / maxf(dt, 1e-4)
		if _first or dt <= 0.0 or (v - w.v).length() > 14.0:
			w.v = Vector3.ZERO if _first else v
			w.a = Vector3.ZERO
			w.fresh = 2
		elif w.fresh > 0:
			w.fresh -= 1
		else:
			w.a = (w.a as Vector3).lerp((v - w.v) / dt, 1.0 - exp(-dt / 0.040))
		w.at = at
		w.v = v
		var pull := rot.inverse() * (Vector3.DOWN * 9.81 - (w.a as Vector3)).limit_length(30.0)
		var k := 1.0 / (WRIST_RATE * WRIST_RATE * HAND_REACH)
		var firm := lerpf(1.0, 0.30, gr)
		var want_f: float = (pull.dot(palm) * k + lerpf(deg_to_rad(6.0), deg_to_rad(3.0), op) - deg_to_rad(20.0) * br) * firm
		var want_d: float = (pull.dot(thumb) * k * 0.45 + deg_to_rad(-3.0)) * firm
		var n := maxi(1, ceili(minf(dt, 0.1) / 0.005))
		var h := minf(dt, 0.1) / n
		for i in n:
			w.fv += (-(w.f - want_f) * WRIST_RATE * WRIST_RATE - 2.0 * WRIST_DAMP * WRIST_RATE * w.fv) * h
			w.fv = clampf(w.fv, -11.5, 11.5)                  # a wrist does not whip
			w.f += w.fv * h
			w.dv += (-(w.d - want_d) * 1.8 * WRIST_RATE * WRIST_RATE - 2.4 * WRIST_DAMP * WRIST_RATE * w.dv) * h
			w.d += w.dv * h
		if _first:
			w.f = want_f
			w.d = want_d
		var bend := 0.80 * tanh(w.f / 0.80)
		var devi := 0.30 * tanh(w.d / 0.30)
		# a hand that would go into the ground lies on it instead, bent back at the wrist, with its fingers out
		var lay := 0.0
		var flat := bend
		if _fallen > 0.0:
			var g := _over_ground(gx * (elbow + fore * _fore_len[s]))
			var up: Vector3 = rot.inverse() * (g[1] as Vector3)
			var along := fore * cos(bend) + palm * sin(bend)
			var tip: float = g[0] + up.dot(along * 0.145 + (palm * cos(bend) - fore * sin(bend)) * (0.045 * (1.0 - br)))
			lay = smoothstep(0.08, 0.01, tip)
			var r := Vector2(up.dot(fore), up.dot(palm))
			var turn := acos(clampf(-(float(g[0]) - 0.055) / (0.17 * maxf(r.length(), 0.05)), -1.0, 1.0))
			flat = wrapf(r.angle() - turn, -PI, PI)
			var other := wrapf(r.angle() + turn, -PI, PI)
			if absf(other + 0.3) < absf(flat + 0.3):
				flat = other
			# an arm that stands on it spreads it; the hand of one that lies there stays limp, on its fingertips
			w.stand = maxf(br, smoothstep(0.30, 0.60, -up.dot(fore)))
			flat = clampf(flat - atan2(0.045 * (1.0 - float(w.stand)), 0.145), -1.72, 0.95)
		w.lay = RiderAnimator.spring_f(w.lay[0], w.lay[1], lay, 0.018 if lay > w.lay[0] else 0.10, dt) if w.has("lay") and not _first else [lay, 0.0]
		lay = clampf(w.lay[0], 0.0, 1.0)
		if lay > 0.0:
			if _fallen > 0.0:
				w.flat = flat
			bend = lerpf(bend, float(w.get("flat", bend)), lay)
			br = maxf(br, lay * float(w.get("stand", 0.0)))
		# a hand that takes hold turns its palm to the edge
		var roll := 0.0
		if gr > 0.01 and an != null:
			var board := an.C * an.board_local
			# round a side: the palm to the edge; on the nose or the tail the hand comes down on it
			var to := -(board.basis * (deck_out(an.grab_point) if absf(an.grab_point.z) < 0.28 else Vector3.UP))
			to -= fore * to.dot(fore)
			var cl := to.length()
			if cl > 0.05:
				# the shorter way round, and it stays on the one it took. (Counted from how the arm hangs; what the upper arm turns with it is in
				# it, so it may be more than a forearm does by itself.)
				var need := palm.signed_angle_to(to / cl, fore) * -sg
				if gr >= 0.05:
					need += TAU * roundf((float(w.roll) - need) / TAU)
				if gr > 0.999 and absf(need) > PALM_TURN:
					# (more than an arm turns: from the other side, then. The hand lies as it lay, only the forearm's skin goes round the other way.)
					w.roll = float(w.roll) - TAU * signf(need)
					need -= TAU * signf(need)
				need = clampf(need, -PALM_TURN, PALM_TURN) * smoothstep(0.1, 0.5, cl)
				w.roll = need if gr < 0.05 else lerpf(w.roll, need, 1.0 - exp(-dt / 0.03))
			roll = float(w.roll) * -sg * gr
		# (and one that hangs turns it to his leg: three judges saw flat hands shown palm out)
		var hang := 0.0
		if an != null and an.sim != null and an.sim.state == SkaterSim.S.RIDE and _fallen <= 0.0:
			var leg := (_p(side + "UpperLeg") + _p(side + "LowerLeg")) * 0.5 - (elbow + fore * _fore_len[s])
			leg -= fore * leg.dot(fore)
			if leg.length() > 0.04:
				var need := palm.signed_angle_to(leg.normalized(), fore)
				hang = clampf(need, -1.2, 1.2) * smoothstep(3.0, 2.2, absf(need)) * smoothstep(0.15, 0.60, fore.dot(Vector3.DOWN)) * smoothstep(0.04, 0.10, leg.length())
		w.hang = lerpf(float(w.get("hang", 0.0)), hang * (1.0 - gr) * (1.0 - br) * (1.0 - lay), 1.0 - exp(-dt / 0.10))
		roll += float(w.hang)
		# the pose the body gave the hand this frame: where nobody has written one since, the one it had
		var cur := skel.get_bone_pose_rotation(hb)
		if not w.has("wrote") or not cur.is_equal_approx(w.wrote):
			w.base = cur
		var loc := (skel.get_bone_global_rest(hb).basis.orthonormalized()).inverse()
		for j in (_twist[s] as Array).size():
			skel.set_bone_pose_rotation(_twist[s][j], Quaternion(skel.get_bone_global_rest(bone[side + "LowerArm"]).basis.orthonormalized().inverse() * Vector3(sg, 0, 0), roll * (j + 1) / 3.0))
		w.wrote = ((w.base as Quaternion) * Quaternion(loc * Vector3(sg, 0, 0), roll) * Quaternion(loc * Vector3(0, -sg, 0), devi) * Quaternion(loc * Vector3(0, 0, -sg), bend)).normalized()
		skel.set_bone_pose_rotation(hb, w.wrote)
		# fingers: what the wrist bends, they give back
		var give := rad_to_deg(bend) * -0.30 * (1.0 - gr)
		var m := 0
		# (a hand closes and opens by itself, and the two never alike)
		var curl := 1.0 + 0.24 * sin(_clock * 1.7 + s * 2.4) + 0.16 * sin(_clock * 0.83 + s * 4.1)
		for f: Array in fingers[s]:
			m += 1
			var e: Array = f[3]
			var live := sin(_clock * (0.55 + 0.07 * (m % 5)) + m * 1.7 + s * 2.1) * 2.2
			var loose: float = e[0] * [1.0, 1.14][s] + [0.0, 3.0][s] * (m % 3 - 1) + live
			var a := lerpf(lerpf(lerpf(loose, e[1] + live, 0.8 * op) * (1.0 if f[6] else curl), e[3], br), e[2], gr)
			if not f[6]:
				a = maxf(a + give * (1.0 - br), 2.0)
			var r := f[1] as Quaternion
			if not (f[5] as Array).is_empty():
				r = r * Quaternion(f[4] as Vector3, deg_to_rad(lerpf(lerpf(lerpf(f[5][0], f[5][1], op), f[5][3], br), f[5][2], gr)))
			skel.set_bone_pose_rotation(f[0], r * Quaternion(f[2] as Vector3, deg_to_rad(a)))


# ---- clothes --------------------------------------------------------------------------------

static func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))


func _p(b: String) -> Vector3:
	return skel.get_bone_global_pose(bone[b]).origin


func _q(b: String) -> Basis:
	return skel.get_bone_global_pose(bone[b]).basis.orthonormalized() * skel.get_bone_global_rest(bone[b]).basis.orthonormalized().inverse()


const BENT_BACK := 0.6

## How much of each shape the clothes take in this pose. Same formulas as tools/char/hero/rigmath.py.
func weights() -> Dictionary:
	var out := {}
	var qc := _q("UpperChest")
	var qh := _q("Hips")
	var up := qc * Vector3.UP
	var dn := qh * Vector3.DOWN
	# how far the chest faces the sky; gravity is the world's, so a tilted body counts
	var sky := skel.global_transform.basis.orthonormalized().inverse() * Vector3.UP if skel.is_inside_tree() else Vector3.UP
	var lean := 90.0 - _ang(qc * Vector3.BACK, sky)
	# how far the chest is bent back over the hips: so much less do his thighs come up under the shirt
	var v := qh.inverse() * up
	var back := maxf(rad_to_deg(atan2(-v.z, maxf(v.y, 0.2))), 0.0)
	for s: String in ["Left", "Right"]:
		var knee := _p(s + "LowerLeg")
		var t := knee - _p(s + "UpperLeg")
		var k := _ang(t, _p(s + "Foot") - knee)
		var fl := _ang(t, dn)
		var c := s[0]
		out["Crouch" + c] = clampf((k - 36.0) / 84.0, 0.0, 1.1)
		out["Straight" + c] = clampf((36.0 - k) / 36.0, 0.0, 1.0)
		var arm := _ang(_p(s + "LowerArm") - _p(s + "UpperArm"), up)
		out["ArmsUp" + c] = clampf((HANG - arm) / 100.0, 0.0, 1.1)
		out["Down" + c] = clampf((arm - HANG) / 36.0, 0.0, 1.0)
		out["Bend" + c] = clampf(minf((fl - 22.0) / 24.0, (92.0 - fl) / 46.0), 0.0, 1.0)
		var spread := 90.0 - _ang(t, qh * Vector3(1.0 if s == "Left" else -1.0, 0, 0))
		out["Lap" + c] = clampf((fl - BENT_BACK * back - 46.0) / 68.0, 0.0, 1.1) * clampf((62.0 - spread) / 27.0, 0.0, 1.0)
		out["Hang" + c] = clampf((25.4 - fl) / 25.4, 0.0, 1.0)
		out["Back" + c] = clampf((lean + 8.0) / 10.6, 0.0, 1.0) * clampf((20.0 - fl) / 11.0, 0.0, 1.0)
	return out


## The pose of this frame is final.
func dress(dt: float) -> void:
	_pose_hands(dt)
	if face != null:
		face.step(dt)
	var w := weights()
	for e: Array in shaped:
		for k: String in e[1]:
			if w.has(k):
				(e[0] as MeshInstance3D).set_blend_shape_value(e[1][k], w[k])
	if cloth != null:
		cloth.pose(dt, w)
	_first = false
