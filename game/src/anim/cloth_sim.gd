class_name ClothSim
extends RefCounted
## The skater's shirt and trousers as moving cloth, on the GPU (kernels in cloth_kernels.gd, data made by tools/char/hero/cloth_data.py).
##
## Every drawn frame: bones and shapes give each bit of cloth its target; in steps of about 1/240 s the cloth is carried on by its own
## momentum, pushed by the air, pulled towards its target, kept in one piece and out of the body; the result is written into two
## textures, which cloth.gdshader reads by VERTEX_ID. The frame before is kept beside it for true motion vectors.
##
## No rendering device (tests without a window, another renderer) or no matching data: create() gives null and Hero skins as before.

const DATA := "res://char/hero/cloth.bin"
const TW := 128                  # width of the textures
const RATE := 240.0              # steps a second
const MOST := 14                 # steps in one frame
const SOLVES := 2                # passes of the stretch solver in a step (the last one also applies the limits; the kernels are written for two)
const BUNCHES := 32              # in so many bunches are the places that are spread over each garment (a power of two, at most a bit each of 32)
const DRAWN := "XB"               # the buffer with the places as they are drawn (XA: as they move)
const CUT := 0.6                 # the skeleton moved further than this from where it was heading: a cut, not a movement

## how strongly the air acts; how much of it comes in gusts; how much tighter it draws the cloth
var air := 0.26
var gust := 0.75
var taut := 0.55
var wind := Vector3.ZERO         # what the air itself does (m/s)
## shirt and trousers: share of stretch stiffness felt when pushed together; bending stiffness (per pass)
var shirt := [0.12, 0.030]
var denim := [0.30, 0.080]
var over := 1.35                 # over-relaxation of the solver
var lie := 0.25                  # bending of what touches something (it lies smoothly)
var afloat := 0.85               # how much of its hold hanging cloth loses while he falls freely
var skip := 0                    # for tests: kinds of limb cores left out, one bit each
var high := 0.8                  # how much more the sides let go of a thigh that is right up
var smooth := 4                  # pairs of passes that draw crumpled targets smooth
var part := 0.6                  # of the middle of the shirt's front: how much of it hangs between thighs that are lifted and apart
var slide := 0.13                # how far the front of the shirt slides along a thigh that is lifted to the level, in metres
var hollow := 1.0                # the shirt hangs from his chest: where that is bent back over the hips, or to a side, or twisted, its lower half is turned after
var aside := 0.6                 # it so much of the way
var twisted := 0.5
var droop := 1.0                 # and comes down over the seat by so much of what the hips are tipped forward (over TIP), but no more than DOWN in all
var evening := 3.0               # times (odd) what that moves is evened out
var covering := 3.0              # for tests: what of the last tidying is done (1 trousers under the shirt, 2 the shirt's hem and the limbs)
var mending := 1.0               # for tests: 0 leaves the mending out
var hold := false                # for tests: stays as it is

var skel: Skeleton3D
var rd: RenderingDevice
var head := {}
var bone_id := PackedInt32Array()
var bind_pose: Array[Transform3D] = []
var shape_at := {}
var steps := 0                   # of the last frame
var frames := 0                  # drawn so far
var pos_tex := Texture2DRD.new()
var nrm_tex := Texture2DRD.new()
var mark: Mark                   # where the engine will draw the skeleton in the next picture
var _foot := [-1, -1]
var _foot_rest := [Basis.IDENTITY, Basis.IDENTITY]
var _thigh := [-1, -1]
var _knee := [-1, -1]
var _hips := -1
var _upper := -1                 # the chest among the cloth's bones
var _joints := Vector3.ZERO      # the middle of the two hip joints, as he was made
var _chest := -1
var _pipes := {}
var _shaders: Array[RID] = []
var _bufs := {}
var _texs: Array[RID] = []
var _set := {}
var _fr := PackedFloat32Array()
var _o := Vector3.ZERO           # skeleton origin last frame
var _part := [Vector3.ZERO, Vector3.ZERO]        # chest and hips: where they were, how fast, and how that changed lately
var _part_v := [Vector3.ZERO, Vector3.ZERO]
var _part_a := [0.0, 0.0]
var _part_n := 0                 # frames since the last cut
var _seen := Vector3.ZERO        # and where it was drawn
var _v := Vector3.ZERO
var _drift := Vector3.ZERO
var _mode := 1                   # 1: start again from the target, 2: the frame after that, 0: go on
var _half := 0
var _dt := 0.0
var _dirty := false
var _pc := {}                    # push constants by (x, y, z)
var _t := 0.0
var _more := PackedInt32Array()


## A node's new place reaches the renderer when the tree hands out the changes, which a picture forced in the middle of a frame does not
## wait for: that one shows the pose of this frame at the place of the last. This sits with the meshes and is told when they are.
class Mark extends Node3D:
	var at := Vector3.ZERO

	func _init() -> void:
		set_notify_transform(true)

	func _enter_tree() -> void:
		at = global_position

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree():
			at = global_position


static func rows(n: int) -> int:
	return (n + TW - 1) / TW


static func create(s: Skeleton3D, meshes: Dictionary) -> ClothSim:
	var dev := RenderingServer.get_rendering_device()
	if dev == null or not FileAccess.file_exists(DATA):
		return null
	var c := ClothSim.new()
	if not c._setup(s, dev, meshes):
		return null
	c.mark = Mark.new()
	c.mark.name = "ClothMark"
	s.add_child(c.mark)
	return c


func _setup(s: Skeleton3D, dev: RenderingDevice, meshes: Dictionary) -> bool:
	skel = s
	rd = dev
	var all := FileAccess.get_file_as_bytes(DATA)
	var n := all.decode_u32(0)
	var parsed: Variant = JSON.parse_string(all.slice(4, 4 + n).get_string_from_utf8())
	if not (parsed is Dictionary):
		return false
	head = parsed
	# the mesh in the game must be the one the data was made from
	for m: String in head.check:
		if not meshes.has(m):
			return false
		var sum := 0.0
		var vs: PackedVector3Array = (meshes[m] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if vs.size() != int(head.mesh_at[m][1]):
			return false
		for q in vs:
			sum += absf(q.x) + absf(q.y) + absf(q.z)
		if absf(sum - float(head.check[m])) > 0.02 * vs.size() * 0.001 + 0.05:
			push_warning("cloth.bin is not of this hero.glb (%s): run tools/char/install_hero.sh" % m)
			return false
	var skin: Skin = (meshes[head.check.keys()[0]] as MeshInstance3D).skin
	for k in (head.bind as Array).size():
		bone_id.append(s.find_bone(head.bones[k]))
		bind_pose.append(skin.get_bind_pose(int(head.bind[k])))
		if bone_id[k] < 0:
			return false
	for k in (head.shapes as Array).size():
		shape_at[head.shapes[k]] = k
	_bunch(all, 4 + n)
	for k in 2:
		_foot[k] = s.find_bone(["LeftFoot", "RightFoot"][k])
		_thigh[k] = s.find_bone(["LeftUpperLeg", "RightUpperLeg"][k])
		_knee[k] = s.find_bone(["LeftLowerLeg", "RightLowerLeg"][k])
		_foot_rest[k] = s.get_bone_global_rest(_foot[k]).basis.orthonormalized()
	_hips = s.find_bone("Hips")
	_chest = s.find_bone("UpperChest")
	_upper = (head.bones as Array).find("UpperChest")
	_fr.resize((24 + 3 * bone_id.size() + 3) * 4)
	head["b_shirt"] = bone_id.size()
	_joints = (bind_pose[int(head.b_thl)].affine_inverse().origin + bind_pose[int(head.b_thr)].affine_inverse().origin) * 0.5
	var ok := [false]
	RenderingServer.call_on_render_thread(_make.bind(all, 4 + n, ok))
	return ok[0] if OS.get_thread_caller_id() == OS.get_main_thread_id() else true


func _make(all: PackedByteArray, at: int, ok: Array) -> void:
	for k: String in ["skin", "lay", "normals", "gap", "predict", "solve", "final", "mend", "cover", "out"]:
		var src := RDShaderSource.new()
		src.source_compute = ClothKernels.source(k, head)
		var spv := rd.shader_compile_spirv_from_source(src)
		if spv.compile_error_compute != "":
			push_error("cloth %s: %s" % [k, spv.compile_error_compute])
			return
		var sh := rd.shader_create_from_spirv(spv, "cloth_" + k)
		_shaders.append(sh)
		_pipes[k] = rd.compute_pipeline_create(sh)
	var nt := int(head.all)
	for k: String in ["stat", "idx", "shp", "tan"]:
		var size := int(head.sizes[k])
		var what := all.slice(at, at + size)
		if k == "idx":
			what.append_array(_more.to_byte_array())
		_bufs[k] = rd.storage_buffer_create(what.size(), what)
		at += size
	_bufs["fr"] = rd.storage_buffer_create(_fr.size() * 4)
	for k: String in ["T0", "T1", "TS", "XA", "XB", "XC", "V", "GP"]:
		_bufs[k] = rd.storage_buffer_create(nt * 16)
	_bufs["NX"] = rd.storage_buffer_create(nt * 32)
	var f := RDTextureFormat.new()
	f.width = TW
	f.height = 1 + 2 * rows(int(head.render))
	f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	for k in 2:
		_texs.append(rd.texture_create(f, RDTextureView.new()))
	pos_tex.texture_rd_rid = _texs[0]
	nrm_tex.texture_rd_rid = _texs[1]
	var us: Array[RDUniform] = []
	var b := 0
	for k: String in ["stat", "idx", "shp", "tan", "fr", "T0", "T1", "TS", "XA", "XB", "XC", "V", "NX", "GP"]:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = b
		u.add_id(_bufs[k])
		us.append(u)
		b += 1
	for k in 2:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.binding = b
		u.add_id(_texs[k])
		us.append(u)
		b += 1
	# a set belongs to a shader's layout: the kernels use different parts of the bindings, so each has its own
	for i in _shaders.size():
		var k: String = ["skin", "lay", "normals", "gap", "predict", "solve", "final", "mend", "cover", "out"][i]
		var need: Array[RDUniform] = []
		for j: int in ClothKernels.USES[k]:
			need.append(us[j])
		_set[k] = rd.uniform_set_create(need, _shaders[i], 0)
	ok[0] = true


## The places spread over a garment, in bunches that lie together (where each begins, then its places: number and particle): of most of them the
## kernels need only look at the ball round all of it. Goes behind the lists of cloth.bin.
func _bunch(all: PackedByteArray, at: int) -> void:
	var n := int(head.sizes.stat)
	var leads := all.slice(at + n + int(head.idx_at.ld) * 4, at + n + (int(head.idx_at.ld) + int(head.lead_s) + int(head.lead_t)) * 4).to_int32_array()
	var x := PackedVector3Array()
	for j in leads:
		x.append(Vector3(all.decode_float(at + j * 64), all.decode_float(at + j * 64 + 4), all.decode_float(at + j * 64 + 8)))
	var first := PackedInt32Array([0])
	var members := PackedInt32Array()
	for g: Array in [[0, int(head.lead_s)], [int(head.lead_s), leads.size()]]:
		var parts: Array = [range(g[0], g[1])]
		while parts.size() < BUNCHES:
			# halved, left and right first, then along whatever is longest
			var half: Array = []
			for p: Array in parts:
				var box := AABB(x[p[0]], Vector3.ZERO)
				for l: int in p:
					box = box.expand(x[l])
				var a := 0 if parts.size() == 1 else box.get_longest_axis_index()
				var by := PackedInt64Array()
				for l: int in p:
					by.append(int((x[l][a] + 9.0) * 1e6) << 10 | l)
				by.sort()
				var q := Array(by).map(func(k: int) -> int: return k & 1023)
				half.append(q.slice(0, q.size() / 2))
				half.append(q.slice(q.size() / 2))
			parts = half
		for p: Array in parts:
			for l: int in p:
				members.append(l | leads[l] << 10)
			first.append(members.size())
	head.idx_at["bunch"] = int(head.sizes.idx) / 4
	head.idx_at["member"] = int(head.sizes.idx) / 4 + first.size()
	_more = first + members


## The pose of this frame is final. `w`: how much of each shape.
func pose(dt: float, w: Dictionary) -> void:
	_dt += dt
	_dirty = true
	_weights = w


var _weights := {}


func reset() -> void:
	_mode = 1


## Works the frame out. Called when the picture is about to be drawn; tests call it themselves.
func run() -> void:
	if hold or not _dirty or not is_instance_valid(skel) or not skel.is_inside_tree():
		return
	_dirty = false
	var dt := _dt
	_dt = 0.0
	_t += dt
	var g := skel.global_transform
	var o := g.origin
	var bs := g.basis
	if dt <= 0.0:
		if _mode != 1:
			return
		dt = 1.0 / 240.0
	var moved := o - _o
	if _mode == 0 and ((moved - _v * dt).length() > CUT or dt > 0.30):
		_mode = 1
	if _mode == 1:
		moved = Vector3.ZERO
	steps = clampi(roundi(dt * RATE), 1, MOST)
	var h := dt / steps
	_v = moved / dt
	var d0 := _drift
	_drift += (wind - _v) * (0.6 * dt)
	var f := _fr
	var lift := Vector2.ZERO
	var apart := Vector2.ZERO
	var along := Vector2.ZERO
	for k in 2:
		var l := _leg(k)
		apart[k] = l.x
		lift[k] = l.y
		along[k] = l.z
	_put(0, dt, _mode, steps, h)
	_put(1, -moved.x, -moved.y, -moved.z, along.x)
	var slow := 0.8 + 0.2 * sin(_t * 2.3) + 0.15 * sin(_t * 5.1 + 1.0)
	_put(2, air, gust * slow, taut * air, 0.0)
	_put(3, wind.x, wind.y, wind.z, along.y)
	_put(4, d0.x, d0.y, d0.z, apart.x)
	_put(5, _drift.x, _drift.y, _drift.z, apart.y)
	_part_n = 0 if _mode == 1 else _part_n + 1
	var gr := _pull(bs, _chest, _held(0, g * skel.get_bone_global_pose(_chest).origin, dt))
	_put(6, gr.x, gr.y, gr.z, lift.x)
	gr = _pull(bs, _hips, _held(1, g * skel.get_bone_global_pose(_hips).origin, dt))
	_put(7, gr.x, gr.y, gr.z, lift.y)
	_put(8, shirt[0], shirt[1], over, lie)
	_put(9, denim[0], denim[1], skip, 0.0)
	for k in 2:
		var fp := skel.get_bone_global_pose(_foot[k])
		var q := bs * (fp.basis.orthonormalized() * (_foot_rest[k] as Basis).inverse())
		var up := q * Vector3.UP
		var at := bs * fp.origin
		_put(10 + k, up.x, up.y, up.z, up.dot(at) - SOLE)
	_put(12, 0.0, 1.0, 0.0, -1000.0)
	var seen := mark.at if mark != null else o
	_put(13, seen.x, seen.y, seen.z, 0.0)
	_put(14, _seen.x, _seen.y, _seen.z, 0.0)
	_seen = seen
	for k: String in shape_at:
		var i: int = shape_at[k]
		f[64 + i] = _weights.get(k, 0.0)
	# world to skeleton: the rows of the inverse are handed over as columns of a mat3
	var inv := bs.inverse()
	_put(20, inv.x.x, inv.x.y, inv.x.z, 0.0)
	_put(21, inv.y.x, inv.y.y, inv.y.z, 0.0)
	_put(22, inv.z.x, inv.z.y, inv.z.z, 0.0)
	var p := 96
	for k in bone_id.size():
		var x := skel.get_bone_global_pose(bone_id[k]) * bind_pose[k]
		var m := bs * x.basis
		var c := bs * x.origin
		f[p] = m.x.x
		f[p + 1] = m.y.x
		f[p + 2] = m.z.x
		f[p + 3] = c.x
		f[p + 4] = m.x.y
		f[p + 5] = m.y.y
		f[p + 6] = m.z.y
		f[p + 7] = c.y
		f[p + 8] = m.x.z
		f[p + 9] = m.y.z
		f[p + 10] = m.z.z
		f[p + 11] = c.z
		p += 12
	var hang := _hang()
	for k in 3:
		for j in 3:
			f[p + 4 * k + j] = (bs * hang.basis[j])[k]
		f[p + 4 * k + 3] = (bs * hang.origin)[k]
	_fr = f
	# noise repeats every 64 m: wrapped before the numbers get coarse
	for a in 3:
		if absf(_drift[a]) > 64.0:
			_drift[a] -= 64.0 * roundf(_drift[a] / 64.0)
	_o = o
	_mode = 2 if _mode == 1 else 0
	_half = 1 - _half
	frames += 1
	RenderingServer.call_on_render_thread(_dispatch.bind(_fr.to_byte_array(), steps, _half, _knees_in()))


const SOLE := 0.097              # from the ankle joint down to the sole


func _put(i: int, a: float, b: float, c: float, d: float) -> void:
	i *= 4
	_fr[i] = a
	_fr[i + 1] = b
	_fr[i + 2] = c
	_fr[i + 3] = d


## What holds hanging cloth up is the pull in it, and that goes when what it hangs from falls freely: it stays where it is and floats. The
## targets have the pull built in (they would lift the whole shirt by a hand in every jump), so as much of it is taken out again as chest
## (0) or hips (1) fall.
func _held(k: int, at: Vector3, dt: float) -> float:
	var v: Vector3 = (at - _part[k]) / dt
	_part[k] = at
	if _part_n >= 2:
		_part_a[k] = lerpf(_part_a[k], clampf((v.y - (_part_v[k] as Vector3).y) / dt, -30.0, 30.0), 1.0 - exp(-dt / 0.045))
	else:
		_part_a[k] = 0.0
	_part_v[k] = v
	return 1.0 - afloat * clampf(-float(_part_a[k]) / 9.81, 0.0, 1.0)


## Gravity as it is, less what holds it off in the targets (`held`: how much of that there is now). The targets are shapes of a body that
## stands, leans or crouches: lying down, gravity pulls another way than they were made for.
func _pull(bs: Basis, b: int, held: float) -> Vector3:
	var q := bs * (skel.get_bone_global_pose(b).basis.orthonormalized() * skel.get_bone_global_rest(b).basis.orthonormalized().inverse())
	var up := q * Vector3.UP
	var w := smoothstep(50.0, 85.0, rad_to_deg(up.angle_to(Vector3.UP)))
	return (Vector3.DOWN - Vector3.DOWN.lerp(-up, w) * held) * 9.81


const TIP := 0.21                # of the hips, forward (radians): so far the shirt hangs on them as it was cut to
const DOWN := 0.785
const UPRIGHT := [1.31, 0.87]    # lean of the chest: from the second on it is let go, at the first it is gone (one who lies)

## The hips as the shirt hangs on them: it hangs from the chest and lies on the seat. Behind a hollow back it does not stand out with them, and where
## they are tipped forward it comes down over them, as cloth does.
func _hang() -> Transform3D:
	var x := skel.get_bone_global_pose(_hips) * bind_pose[int(head.b_hips)]
	var q := x.basis.orthonormalized()
	var c := (skel.get_bone_global_pose(_chest) * bind_pose[_upper]).basis.orthonormalized()
	var d := (q.inverse() * c).get_rotation_quaternion()
	if d.w < 0.0:
		d = -d
	var v := d.get_axis() * d.get_angle() if d.w < 0.999999 else Vector3.ZERO
	var back := hollow * _over(-v.x)
	back += droop * _over(asin(clampf(-(q * Vector3.BACK).y, -1.0, 1.0)) - back - TIP)
	var w := Vector3(-minf(back, DOWN), twisted * v.y, aside * v.z) * smoothstep(UPRIGHT[0], UPRIGHT[1], (c * Vector3.UP).angle_to(Vector3.UP))
	var l := w.length()
	var r := q * Basis(w / l, l) if l > 1e-5 else q
	return Transform3D(r, x * _joints - r * _joints)


## What is over nothing, with a soft beginning.
static func _over(a: float) -> float:
	const SOFT := 0.052
	return a if a > SOFT else (a + SOFT) * (a + SOFT) / (4.0 * SOFT) if a > -SOFT else 0.0


## A thigh: how far it is out to its side where it is lifted (0 beside the other or hanging, 1 well out), how far lifted, and how far the front of
## the shirt slides along it.
func _leg(k: int) -> Vector3:
	var h := skel.get_bone_global_pose(_hips).basis.orthonormalized() * skel.get_bone_global_rest(_hips).basis.orthonormalized().inverse()
	var t := (skel.get_bone_global_pose(_knee[k]).origin - skel.get_bone_global_pose(_thigh[k]).origin).normalized()
	var out := 90.0 - rad_to_deg(t.angle_to(h * Vector3(1.0 if k == 0 else -1.0, 0, 0)))
	var up := rad_to_deg(t.angle_to(h * Vector3.DOWN))
	var fore := smoothstep(-20.0, 10.0, 90.0 - rad_to_deg(t.angle_to(h * Vector3.BACK)))
	var lifted := smoothstep(25.0, 75.0, up) * fore * (1.0 + high * smoothstep(90.0, 135.0, up) * smoothstep(40.0, 22.0, out))
	return Vector3(part * smoothstep(6.0, 30.0, out) * smoothstep(25.0, 60.0, up), lifted, slide * smoothstep(20.0, 90.0, up) * fore)


## Which knees a pose has put into the chest (4 the left, 8 the right): their trousers must not be seen at his back.
func _knees_in() -> int:
	var x := skel.get_bone_global_pose(_chest)
	var q := (x.basis.orthonormalized() * skel.get_bone_global_rest(_chest).basis.orthonormalized().inverse()).inverse()
	var r := 0
	for k in 2:
		var p := q * (skel.get_bone_global_pose(_knee[k]).origin - x.origin)
		if p.z < 0.22 and p.z > -0.40 and p.y > -0.25 and p.y < 0.50 and absf(p.x) < 0.30:
			r |= 4 << k
	return r


func _const(a: int, b: int, c: int) -> PackedByteArray:
	var key := a * 10000 + b * 100 + c
	if not _pc.has(key):
		_pc[key] = PackedInt32Array([a, b, c, 0]).to_byte_array()
	return _pc[key]


func _dispatch(fr: PackedByteArray, n: int, half: int, knees := 0) -> void:
	rd.buffer_update(_bufs["fr"], 0, fr.size(), fr)
	var cl := rd.compute_list_begin()
	var nt := groups(int(head.all))
	var nc := groups(int(head.cloth))
	_go(cl, "skin", _const(0, 0, 0), nt)
	rd.compute_list_add_barrier(cl)
	var nf := groups(int(head.cloth) + int(head.follow))
	for k in 2 + 2 * smooth if smooth > 0 else 0:
		_go(cl, "lay", _const(0 if k == 0 else (3 if k == 1 + 2 * smooth else 1 + (k - 1) % 2), int(k > 2 * smooth - 2), 0), nf)
		rd.compute_list_add_barrier(cl)
	_go(cl, "normals", _const(0, 0, 0), groups(int(head.cloth) + 2 * BUNCHES))
	rd.compute_list_add_barrier(cl)
	_go(cl, "gap", _const(0, 0, 0), nc)
	for s in n:
		rd.compute_list_add_barrier(cl)
		_go(cl, "predict", _const(s, n, 0), nt)
		for k in SOLVES:
			rd.compute_list_add_barrier(cl)
			_go(cl, "final" if k == SOLVES - 1 else "solve", _const(s, n, 0), nc)
	for k in 2 if mending > 0.0 else 0:
		rd.compute_list_add_barrier(cl)
		_go(cl, "mend", _const(k, 0, 0), nc)
	rd.compute_list_add_barrier(cl)
	_go(cl, "normals", _const(1, 0, 0), groups(int(head.cloth) + int(head.follow) + 2 * BUNCHES))
	var rounds := int(evening) | 1
	for k in 2 + rounds:
		rd.compute_list_add_barrier(cl)
		_go(cl, "cover", _const(0 if k == 0 else (2 if k > rounds else 1), int(covering) | knees, (k + 1) % 2), nc if k <= rounds else nf)
	rd.compute_list_add_barrier(cl)
	_go(cl, "out", _const(half, 0, 0), groups(int(head.render)))
	rd.compute_list_end()


static func groups(n: int) -> int:
	return (n + 63) / 64


func _go(cl: int, k: String, pc: PackedByteArray, n: int) -> void:
	rd.compute_list_bind_compute_pipeline(cl, _pipes[k])
	rd.compute_list_bind_uniform_set(cl, _set[k], 0)
	rd.compute_list_set_push_constant(cl, pc, pc.size())
	rd.compute_list_dispatch(cl, n, 1, 1)


## For tests: what is in a buffer now (T1 targets, XA cloth, V velocities, NX normals).
func read(k: String) -> PackedFloat32Array:
	return rd.buffer_get_data(_bufs[k]).to_float32_array()


func buffer(k: String) -> RID:
	return _bufs[k]


func free_all() -> void:
	if rd == null:
		return
	pos_tex.texture_rd_rid = RID()
	nrm_tex.texture_rd_rid = RID()
	var d := rd
	rd = null
	var rids: Array[RID] = []
	rids.append_array(_texs)
	for k: String in _bufs:
		rids.append(_bufs[k])
	for k: String in _pipes:
		rids.append(_pipes[k])
	rids.append_array(_shaders)
	RenderingServer.call_on_render_thread(ClothSim._free.bind(d, rids))


static func _free(d: RenderingDevice, rids: Array[RID]) -> void:
	for r in rids:
		if r.is_valid():
			d.free_rid(r)

