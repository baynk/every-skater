extends "res://tests/cloth_audit.gd"
## What shows through what, as a camera sees it. Needs a window (a rendering device):
##   godot --fixed-fps 60 --path game --resolution 320x180 -s res://tests/cloth_seen.gd -- [--json ABS.json] [--only NAME or NAME;NAME] [--every 6] [--part moves|falls|plant] [--worst 6] [--keep ABS_DIR]
##
## Every kept frame is drawn from eight sides in flat numbers, one for each thing, and how far off it is (with the game's own vertex shaders, so with
## everything they do to hide a layer), and the graphics card counts. A pixel is about 4.6 mm across. Written before the layers were put right.
##
## Closed in: the pixels of one thing with a first other pixel of the wrong kind in all of eight directions, within REACH, that does not lie in
## front of it by more than OPEN there (what is seen through a sleeve, under a hem, between two legs is behind what is round it: no fault).
##   jeans through shirt   trousers closed in by the shirt's outside   skin through shirt    waist skin closed in by shirt
##   arm through shirt     arm skin closed in by shirt              hole in shirt         the shirt's inside closed in by its outside
##   sock through leg      sock or shin closed in by trousers       shoe through leg      shoe closed in by trousers
##   hole in leg           the trousers' inside closed in by their outside
##   shirt through leg     shirt closed in by trousers              skin through jeans    waist skin closed in by trousers
##   hand in cloth         a small piece of hand closed in by cloth shoe in deck          a small piece of shoe closed in by board
##   bare waist            waist skin seen at all (no fault: how much of him is bare)
## The wrong way round: the pixels that show one thing where the outside of the shirt lies behind it, no further than DEEP, and INSIDE of that thing
## by more than EDGE (counted as shadow volumes are: front faces nearer than the shirt less back faces nearer than it). A leg or an arm in front of
## the shirt does not count, it ends before the shirt begins; nor does a wrinkle, nor a hem that lies on something. At the outline and at the hem too.
##   jeans over shirt      trousers from the hips up (what the shirt hangs over)      skin over shirt    the arm in its sleeve, neck, waist
##   hem in leg            trousers where the last HEM of the shirt is inside of them
##
## --part plant: are they counted? A dent of so many millimetres is put into the trousers (out) and into the shirt (out, a wrinkle) of one who rolls.
## A view is at fault from SPOT pixels of one kind on. At most VIEWS_PC of the views may be, and none by more than MOST pixels.

const SPOT := 4
const VIEWS_PC := 0.5
const MOST := 60
const KINDS := ["jeans through shirt", "skin through shirt", "arm through shirt", "hole in shirt", "sock through leg", "shoe through leg", "hole in leg", "shirt through leg", "skin through jeans", "hand in cloth", "shoe in deck", "bare waist", "jeans over shirt", "skin over shirt", "hem in leg"]
const SIDE := 400
const VIEWS := 8
const EDGE := 0.004
const WAIST := 0.845           # trousers above that are under the shirt where he stands (its hem is at 0.80 to 0.83)
const COUNT := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D img;     // number / 16, (distance - 2 m) / 4 m
layout(set = 0, binding = 1) uniform sampler2D ins;     // 0.5 + trousers' faces before the shirt's outside, its distance / 2 (+ 0.5: of the hem), 0.5 + arms' faces
layout(set = 0, binding = 2, std430) restrict buffer B1 { int R[]; };
layout(set = 0, binding = 3, std430) restrict buffer B2 { uint M[]; };
layout(push_constant, std430) uniform PC { ivec4 k; } pc;
#define OPEN 0.025
#define DEEP 0.080
#define DEEP_ARM 0.050
// 1 shirt 2 its inside 3 trousers 4 their inside 5 arm 6 hand 7 yoke 8 waist 9 sock 10 head 11 shoe 12 board 13 trousers from the hips up 14 arm in its sleeve
bool in_(ivec2 p) { return !(any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, ivec2(pc.k.x)))); }
int at(ivec2 p) { return in_(p) ? int(texelFetch(img, p, 0).r * 16.0 + 0.5) : 0; }
float far(ivec2 p) { return in_(p) ? 2.0 + 4.0 * texelFetch(img, p, 0).g : 0.0; }
const ivec2 D[8] = ivec2[8](ivec2(1, 0), ivec2(1, 1), ivec2(0, 1), ivec2(-1, 1), ivec2(-1, 0), ivec2(-1, -1), ivec2(0, -1), ivec2(1, -1));
// is every first other thing in eight directions one of `by` (bits), within r, and not before it? `own`: what counts as the same thing (bits)
bool shut(ivec2 p, int own, int by, int r) {
	for (int d = 0; d < 8; d++) {
		float l = (d & 1) == 1 ? 1.414 : 1.0;
		int n = int(float(r) / l);
		bool ok = false;
		float z = far(p);
		for (int s = 1; s <= n; s++) {
			ivec2 q = p + D[d] * s;
			int b = 1 << at(q);
			if ((b & own) != 0) { z = far(q); continue; }
			ok = (b & by) != 0 && z - far(q) < OPEN;
			break;
		}
		if (!ok) return false;
	}
	return true;
}
uint mine = 0u;
void hit(int k) { atomicAdd(R[pc.k.y * 16 + k], 1); mine |= 1u << k; }
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= pc.k.x || p.y >= pc.k.x) return;
	int i = at(p);
	if (i != 0) {
		const int OU = 1 << 1, SH = 1 << 1 | 1 << 2, TR = 1 << 3 | 1 << 4 | 1 << 13, AR = 1 << 5 | 1 << 14, HA = 1 << 6, WA = 1 << 8, SO = 1 << 9, HO = 1 << 11, BO = 1 << 12;
		vec3 q = texelFetch(ins, p, 0).rgb;
		bool hem = q.g >= 0.5;
		float gap = 2.0 + 4.0 * 2.0 * (hem ? q.g - 0.5 : q.g) - far(p);
		bool over = q.g > 0.0 && gap > 0.0;
		if (i == 3 || i == 4 || i == 13) {
			if (shut(p, TR, OU, 26)) hit(0);
			if (i == 4 && shut(p, 1 << 4, 1 << 3 | 1 << 13, 26)) hit(6);
			if (i != 4 && over && q.r > 0.53 && gap < DEEP) {
				if (i == 13) hit(12);
				if (hem) hit(14);
			}
		} else if (i == 8) {
			hit(11);
			if (shut(p, WA, SH, 26)) hit(1);
			if (shut(p, WA, TR, 26)) hit(8);
		} else if (i == 5 || i == 14) {
			if (shut(p, AR | HA, SH, 18)) hit(2);
		} else if (i == 1 || i == 2) {
			if (i == 2 && shut(p, 1 << 2, 1 << 1, 26)) hit(3);
			if (shut(p, SH, TR, 26)) hit(7);
		} else if (i == 9) {
			if (shut(p, SO, TR, 26)) hit(4);
		} else if (i == 11) {
			if (shut(p, HO, TR, 26)) hit(5);
			if (shut(p, HO, BO, 12)) hit(10);
		} else if (i == 6) {
			if (shut(p, HA | AR, SH | TR, 10)) hit(9);
		}
		if ((i == 14 || i == 7 || i == 8) && over && q.b > 0.53 && gap < DEEP_ARM) hit(13);
		hit(15);
	}
	if (pc.k.z > 0) M[pc.k.y * pc.k.x * pc.k.x + p.y * pc.k.x + p.x] = mine & 0x7fffu;
}
"""
const FLAT := """
uniform int id_out;
uniform int id_in;
uniform int id_up;
uniform bool id_vertex = false;
void fragment() {
	float id = id_vertex ? id_v : float(FRONT_FACING ? (cut_y > 0.845 ? id_up : id_out) : id_in);
	ALBEDO = vec3(id / 16.0, (-VERTEX.z - 2.0) / 4.0, 0.0);
}
"""
const WALL := """
void fragment() {
	if (in_fold > 0.5) discard;
	ALBEDO = vec3(0.5, (-VERTEX.z - 2.0) / 8.0 + (cut_y < 0.86 ? 0.5 : 0.0), 0.5);
}
"""
const FACE := """
uniform vec3 id_face;
void fragment() {
	ALBEDO = id_face;
}
"""
# the inside of a folded hem is no outside: of the shirt's body, of a sleeve
const FOLD := """
	vec3 fv = vec3(abs(cut.x), cut.yz), fn = vec3(cut.x < 0.0 ? -NORMAL.x : NORMAL.x, NORMAL.yz), fr = fv - vec3(0.287, 1.268, 0.073);
	fr -= vec3(0.512, -0.858, -0.043) * dot(fr, vec3(0.512, -0.858, -0.043));
	in_fold = (cut.y < 0.86 && dot(fn.xz, fv.xz - vec2(0.0, 0.03)) < 0.0) || (dot(fv, vec3(0.625, -0.781, 0.028)) > -0.725 && cut.y > 1.0 && dot(fn, fr) < 0.0) ? 1.0 : 0.0;
"""
const DENT := """
uniform vec4 dent = vec4(0.0);
uniform float dent_by = 0.0;
"""

var vps: Array[SubViewport] = []
var worst_n := 6
var keep_dir := ""
var rows: Array = []             # [play, frame, view counts]
var _g := {}
var _we: WorldEnvironment


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	every = 6
	for i in a.size() - 1:
		if a[i] == "--worst":
			worst_n = int(a[i + 1])
		elif a[i] == "--keep":
			keep_dir = a[i + 1]
	super._initialize()


## The game's own shader of a thing, with its colours taken out and its number put in. way: "" as it is drawn; "solid", "add", "sub": where it is.
static func flat_shader(sh: Shader, made: Dictionary, way := "") -> Shader:
	var key := [sh, way]
	if made.has(key):
		return made[key]
	var code := sh.code
	var at := code.find("void fragment()")
	code = code.substr(0, at)
	# the number of a vertex goes in CUSTOM0: the vertex colour is the game's own (how deep the skin is drawn)
	var mine := "varying flat float id_v;\nvarying float cut_y;\nvarying float in_fold;\nvoid vertex() {\n\tid_v = floor(CUSTOM0.r * 255.0 / 16.0 + 0.5);\n\tvec3 cut = VERTEX;\n\tcut_y = cut.y;\n"
	if code.contains("void vertex() {"):
		code = code.replace("void vertex() {", DENT + mine + FOLD)
	else:
		code += mine + "}\n"
	code = code.replace("\twpos = (MODEL_MATRIX", "\tif (dent_by != 0.0) VERTEX += NORMAL * (dent_by * smoothstep(dent.w, dent.w * 0.4, distance(cut, dent.xyz)));\n\twpos = (MODEL_MATRIX")
	var mode := "render_mode unshaded, fog_disabled,"
	if way != "":
		# nothing is drawn nearer or further off than it is
		code = code.replace("if (up + inside - far > 0.0 && !IN_SHADOW_PASS)", "if (false)").replace("if (sink > 0.0 && !IN_SHADOW_PASS)", "if (false)")
		code = code.replace("cull_disabled", "cull_back" if way != "sub" else "cull_front")
		if not code.contains("cull_"):
			mode += "cull_back," if way != "sub" else "cull_front,"
		if way == "solid":
			code += WALL
		else:
			mode += "blend_add,depth_draw_never," if way == "add" else "blend_sub,depth_draw_never,"
			code = code.replace("\tPOSITION = c;", "\tvec4 ne = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * near_by, 1.0);\n\tc.z = ne.z / ne.w * c.w;\n\tPOSITION = c;")
			code = code.replace("varying flat float id_v;", "uniform float near_by = 0.0;\nvarying flat float id_v;") + FACE
	else:
		code += FLAT
	var rm := code.find("render_mode")
	code = code.substr(0, rm) + mode + code.substr(rm + 11)
	var s := Shader.new()
	s.code = code
	made[key] = s
	return s


## The same thing once more where it is, for the second set of pictures only: the shirt as a wall, what is nearer than it counted.
func _again(mi: MeshInstance3D, ways: Array, face: Vector3, made: Dictionary) -> void:
	var d := MeshInstance3D.new()
	d.name = String(mi.name) + "_again"
	d.mesh = mi.mesh
	d.skin = mi.skin
	mi.get_parent().add_child(d)
	if not mi.skeleton.is_empty():
		d.skeleton = d.get_path_to(mi.get_node(mi.skeleton))
	d.transform = mi.transform
	d.layers = 2
	d.custom_aabb = mi.custom_aabb
	d.extra_cull_margin = mi.extra_cull_margin
	var was := mi.get_meta("was") as ShaderMaterial
	var first: ShaderMaterial = null
	for w: String in ways:
		var m := ShaderMaterial.new()
		m.shader = flat_shader(was.shader, made, w)
		for u: Dictionary in was.shader.get_shader_uniform_list():
			m.set_shader_parameter(u.name, was.get_shader_parameter(u.name))
		if w != "solid":
			m.set_shader_parameter("id_face", face)
			# (EDGE of it is left out on either side)
			m.set_shader_parameter("near_by", -EDGE if w == "add" else EDGE)
			m.render_priority = 1
		if first == null:
			first = m
			d.set_surface_override_material(0, m)
		else:
			first.next_pass = m
	mi.set_meta("again", d)


func _paint(mi: MeshInstance3D, i: int, j: int, by_vertex: bool, made: Dictionary) -> void:
	for k in mi.mesh.get_surface_count():
		var was := mi.get_active_material(k)
		if not (was is ShaderMaterial):
			mi.visible = false                      # lashes
			continue
		if k == 0:
			mi.set_meta("was", was)
		var m := ShaderMaterial.new()
		m.shader = flat_shader((was as ShaderMaterial).shader, made)
		for u: Dictionary in (was as ShaderMaterial).shader.get_shader_uniform_list():
			m.set_shader_parameter(u.name, (was as ShaderMaterial).get_shader_parameter(u.name))
		m.set_shader_parameter("id_out", i)
		m.set_shader_parameter("id_up", 13 if i == 3 else i)
		m.set_shader_parameter("id_in", j)
		m.set_shader_parameter("id_vertex", by_vertex)
		mi.set_surface_override_material(k, m)


## Everything of him in its own flat colour.
func flatten(an: RiderAnimator) -> void:
	var made := {}
	var sk := an.skel
	for n in sk.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if String(mi.name).ends_with("_again"):
			continue
		match String(mi.name):
			"TshirtMesh":
				_paint(mi, 1, 2, false, made)
				_again(mi, ["solid"], Vector3.ZERO, made)
			"TrousersMesh":
				_paint(mi, 3, 4, false, made)
				_again(mi, ["add", "sub"], Vector3(0.06, 0, 0), made)
			"ShoesMesh":
				_paint(mi, 11, 11, false, made)
			"ArmsMesh":
				_kinds(mi)
				_paint(mi, 5, 5, true, made)
				_again(mi, ["add", "sub"], Vector3(0, 0, 0.06), made)
			_:
				_paint(mi, 10, 10, false, made)
	for n in an.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if sk.is_ancestor_of(mi) or mi.mesh == null:
			continue
		for k in mi.mesh.get_surface_count():
			if mi.get_active_material(k) is ShaderMaterial:
				_paint(mi, 12, 12, false, made)
				break


## Nothing else is in the pictures, and no other light or tone.
func _alone(an: RiderAnimator) -> void:
	for n in root.find_children("*", "WorldEnvironment", true, false):
		if n != _we:
			(n as WorldEnvironment).environment = null
	for n in root.find_children("*", "VisualInstance3D", true, false):
		if not an.is_ancestor_of(n):
			(n as VisualInstance3D).visible = false
	# only one world environment counts: the last that came
	root.remove_child(_we)
	root.add_child(_we)


## Arms, hands, yoke, waist and socks are one mesh: told apart by their bones and places.
func _kinds(mi: MeshInstance3D) -> void:
	var a := mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bs.size() / vs.size()
	var hand := {}
	var limb := {}
	for k in mi.skin.get_bind_count():
		var nm := String(mi.skin.get_bind_name(k))
		if nm == "":
			nm = mi.get_node(mi.skeleton).get_bone_name(mi.skin.get_bind_bone(k))
		for p: String in ["Hand", "Thumb", "Index", "Middle", "Ring", "Little"]:
			if nm.contains(p):
				hand[k] = true
		if nm.contains("Arm") or nm.contains("Forearm") or nm.contains("Shoulder"):
			limb[k] = true
	var ids := PackedByteArray()
	for v in vs.size():
		var h := 0.0
		var l := 0.0
		for k in per:
			if hand.has(bs[v * per + k]):
				h += ws[v * per + k]
			if limb.has(bs[v * per + k]):
				l += ws[v * per + k]
		var i := 5
		if vs[v].y < 0.5:
			i = 9
		elif vs[v].y < 1.2 and absf(vs[v].x) < 0.25 and h + l < 0.3:
			i = 8
		elif h > 0.5:
			i = 6
		elif absf(vs[v].x) < 0.16 or l < 0.5:
			i = 7
		elif 0.625 * absf(vs[v].x) - 0.781 * vs[v].y + 0.028 * vs[v].z < -0.703:
			i = 14
		ids.append_array(PackedByteArray([i * 16 - int(i == 16), 0, 0, 255]))
	a[Mesh.ARRAY_CUSTOM0] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
	var mat := mi.get_active_material(0)
	mi.mesh = m
	mi.set_surface_override_material(0, mat)


func _eyes() -> void:
	if not vps.is_empty():
		return
	_we = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_we.environment = env
	root.add_child(_we)
	root.disable_3d = true
	for i in 2 * VIEWS:
		var v := SubViewport.new()
		v.size = Vector2i(SIDE, SIDE)
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		v.positional_shadow_atlas_size = 0
		v.use_debanding = false
		v.use_hdr_2d = true
		v.msaa_3d = Viewport.MSAA_DISABLED
		v.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		root.add_child(v)
		v.world_3d = root.world_3d
		var c := Camera3D.new()
		c.near = 0.1
		c.fov = 26.0
		c.cull_mask = 1 if i < VIEWS else 2
		v.add_child(c)
		c.make_current()
		vps.append(v)


func _counter() -> void:
	if not _g.is_empty():
		return
	var rd := RenderingServer.get_rendering_device()
	var src := RDShaderSource.new()
	src.source_compute = COUNT
	var spv := rd.shader_compile_spirv_from_source(src)
	assert(spv.compile_error_compute == "", spv.compile_error_compute)
	_g.sh = rd.shader_create_from_spirv(spv)
	_g.pipe = rd.compute_pipeline_create(_g.sh)
	_g.r = rd.storage_buffer_create(16 * VIEWS * 4)
	_g.m = rd.storage_buffer_create(SIDE * SIDE * VIEWS * 4)
	_g.smp = rd.sampler_create(RDSamplerState.new())
	_g.sets = []
	for i in VIEWS:
		var us: Array[RDUniform] = []
		for k in 2:
			var u := RDUniform.new()
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			u.binding = k
			u.add_id(_g.smp)
			u.add_id(RenderingServer.texture_get_rd_texture(vps[i + k * VIEWS].get_texture().get_rid(), false))
			us.append(u)
		var w := RDUniform.new()
		w.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		w.binding = 2
		w.add_id(_g.r)
		us.append(w)
		var mk := RDUniform.new()
		mk.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		mk.binding = 3
		mk.add_id(_g.m)
		us.append(mk)
		(_g.sets as Array).append(rd.uniform_set_create(us, _g.sh, 0))


func _shoot(sk: Skeleton3D, nm: String, f: int) -> void:
	if f < 6 or f % every != 0:
		return
	_eyes()
	var an := sk.get_parent() as RiderAnimator
	if not an.has_meta("flat"):
		an.set_meta("flat", true)
		flatten(an)
		_alone(an)
	_aim(sk)
	await process_frame
	await process_frame
	RenderingServer.force_draw(true, 1.0 / 60.0)
	_count(nm, f)
	if keep_dir != "" and (only != "" or f % 60 == 0):
		_picture(nm, f)


## Cameras round his hips, high and low in turn.
func _aim(sk: Skeleton3D) -> void:
	var hips := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	var fw := sk.global_basis.z
	fw.y = 0.0
	fw = fw.normalized() if fw.length() > 0.2 else Vector3.BACK
	for i in 2 * VIEWS:
		var c: Camera3D = vps[i].get_camera_3d()
		var d := fw.rotated(Vector3.UP, TAU * (i % VIEWS) / VIEWS + 0.35)
		c.global_position = hips + d * 3.9 + Vector3(0, 0.85 if i % 2 == 0 else 0.35, 0)
		c.look_at(hips)


## What the pictures drawn last show through what.
func _count(nm: String, f: int) -> void:
	_counter()
	var rd := RenderingServer.get_rendering_device()
	rd.buffer_clear(_g.r, 0, 16 * VIEWS * 4)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _g.pipe)
	for i in VIEWS:
		rd.compute_list_bind_uniform_set(cl, _g.sets[i], 0)
		var pc := PackedInt32Array([SIDE, i, int(keep_dir != ""), 0]).to_byte_array()
		rd.compute_list_set_push_constant(cl, pc, pc.size())
		rd.compute_list_dispatch(cl, SIDE / 8, SIDE / 8, 1)
	rd.compute_list_end()
	rows.append([nm, f, rd.buffer_get_data(_g.r).to_int32_array()])


## Eight views as they are, eight of the shirt with what is before it, eight with what was counted (a bit for each kind): mark.py makes them plain.
func _picture(nm: String, f: int) -> void:
	DirAccess.make_dir_recursive_absolute(keep_dir)
	var sheet := Image.create(SIDE * 4, SIDE * 6, false, Image.FORMAT_RGBA8)
	for i in 2 * VIEWS:
		var im := vps[i].get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(0, 0, SIDE, SIDE), Vector2i(i % 4 * SIDE, i / 4 * SIDE))
	var b := RenderingServer.get_rendering_device().buffer_get_data(_g.m)
	for i in VIEWS:
		var im := Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, b.slice(i * SIDE * SIDE * 4, (i + 1) * SIDE * SIDE * 4))
		sheet.blit_rect(im, Rect2i(0, 0, SIDE, SIDE), Vector2i(i % 4 * SIDE, (4 + i / 4) * SIDE))
	sheet.convert(Image.FORMAT_RGB8)
	sheet.save_png("%s/%s_%03d.png" % [keep_dir, nm.replace(" ", "_").replace("(", "").replace(")", ""), f])


func _run() -> void:
	await process_frame
	if RenderingServer.get_rendering_device() == null:
		print("no rendering device: run it with a window")
		quit(2)
		return
	build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in last_edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	if part == "plant":
		await _plant(wq, es)
		return
	if part in ["", "moves"]:
		for goofy: bool in [false, true]:
			for sc: Array in scenarios():
				var nm: String = sc[0] + (" (goofy)" if goofy else "")
				if only.contains(";") and not (nm in only.split(";")) or not only.contains(";") and only != "" and not nm.contains(only):
					continue
				if goofy and only == "" and not (sc[0] in ["ollie full", "kickflip", "treflip", "ledge crook", "manual", "revert left", "roll and push", "grab indy", "quarter pipe"]):
					continue
				await _move(sc, nm, goofy, wq, es, fps, Callable())
	if part in ["", "falls"]:
		for n in root.find_children("*", "SubViewport", true, false):
			n.queue_free()
		vps.clear()
		if not _g.is_empty():
			var rd0 := RenderingServer.get_rendering_device()
			for q: RID in _g.sets:
				if rd0.uniform_set_is_valid(q):
					rd0.free_rid(q)
			for k: String in ["r", "m", "pipe", "sh", "smp"]:
				rd0.free_rid(_g[k])
			_g = {}
		await process_frame
		await _falls()
	_tell()


## Is what is counted a fault, and nothing else? One who rolls, seen plainly (nothing drawn nearer or further off) and as the game draws him, with
## a dent of so many millimetres under his shirt, trousers out, and with a wrinkle of the shirt.
func _plant(wq: WorldQuery, es: EdgeSet) -> void:
	var d := _start(scenarios()[0], false, wq, es)
	var an: RiderAnimator = d.an
	var c: ClothSim = d.cloth
	var inp := SimInput.new()
	var none := true
	for plain: bool in [true, false]:
		c.covering = 0.0 if plain else 3.0
		for f in 50:
			for i in 2:
				d.sim.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e in d.sim.events:
					an.on_event(e)
				d.sim.events.clear()
			an.update(1.0 / 60.0, 1.0)
			c.run()
			if f % 10 == 0:
				RenderingServer.force_draw(false, 1.0 / 60.0)
		_eyes()
		if not an.has_meta("flat"):
			an.set_meta("flat", true)
			flatten(an)
			_alone(an)
		var sk := an.skel
		_aim(sk)
		for m: String in ["TshirtMesh", "TrousersMesh", "ArmsMesh"]:
			for mi: MeshInstance3D in sk.find_children(m + "*", "MeshInstance3D", true, false):
				var mat := mi.get_surface_override_material(0) as ShaderMaterial
				while mat != null:
					for u: String in ["lift", "lift_low", "inside", "sink", "fore"]:
						if plain:
							if not mat.has_meta(u):
								mat.set_meta(u, mat.get_shader_parameter(u))
							mat.set_shader_parameter(u, 0.0)
						elif mat.has_meta(u):
							mat.set_shader_parameter(u, mat.get_meta(u))
					mat = mat.next_pass as ShaderMaterial
		# place, what is dented there, what that is counted as, from how much on it must be counted where he is drawn plainly
		var elbow := sk.find_bone("LeftLowerArm")
		var upper := sk.get_bone_global_pose(sk.find_bone("LeftUpperArm")).origin.lerp(sk.get_bone_global_pose(elbow).origin, 0.55)
		for at: Array in [["left hip", Vector3(0.188, 0.92, 0.03), "TrousersMesh", [0, 12], 20.0], ["right hip", Vector3(-0.184, 0.92, 0.03), "TrousersMesh", [0, 12], 60.0], ["front", Vector3(0.01, 0.94, 0.14), "TrousersMesh", [0, 12], 120.0],
				["seat", Vector3(0.04, 0.92, -0.09), "TrousersMesh", [0, 12], 999.0], ["left thigh", Vector3(0.11, 0.80, 0.19), "TrousersMesh", [14], 80.0], ["left upper arm", upper, "ArmsMesh", [2, 13], 60.0],
				["left hip", Vector3(0.22, 0.93, 0.05), "TshirtMesh", [0, 12, 2, 13, 14], 999.0], ["front", Vector3(0.03, 0.93, 0.20), "TshirtMesh", [0, 12, 2, 13, 14], 999.0], ["seat", Vector3(0.06, 0.91, -0.115), "TshirtMesh", [0, 12, 2, 13, 14], 999.0],
				["hem", Vector3(0.08, 0.81, 0.206), "TshirtMesh", [0, 12, 2, 13, 14], 999.0], ["left sleeve", Vector3(0.29, 1.27, 0.12), "TshirtMesh", [0, 12, 2, 13, 14], 999.0]]:
			var wrinkle: bool = at[2] == "TshirtMesh"
			var line := "%-5s %-14s %-12s" % ["plain" if plain else "game", at[0], at[2]]
			for mm: float in ([10.0, 20.0, 40.0] if wrinkle else [0.0, 10.0, 20.0, 30.0, 45.0, 60.0, 80.0, 120.0, 160.0]):
				for mi: MeshInstance3D in sk.find_children(String(at[2]) + "*", "MeshInstance3D", true, false):
					var mat := mi.get_surface_override_material(0) as ShaderMaterial
					while mat != null:
						var o: Vector3 = at[1]
						mat.set_shader_parameter("dent", Vector4(o.x, o.y, o.z, 0.10 if at[2] == "ArmsMesh" else 0.06))
						mat.set_shader_parameter("dent_by", mm * 0.001)
						mat = mat.next_pass as ShaderMaterial
				await process_frame
				await process_frame
				RenderingServer.force_draw(true, 1.0 / 60.0)
				rows = []
				_count("plant", 0)
				var n := 0
				line += "  %.0f:" % mm
				for k: int in at[3]:
					var top := 0
					for v in VIEWS:
						top = maxi(top, rows[0][2][v * 16 + k])
					n = maxi(n, top)
					line += " %d" % top
				if plain and mm >= at[4] and n < SPOT:
					none = false
					line += " FAIL"
				if (mm == 0.0 or wrinkle) and n >= SPOT:
					none = false
					line += " FAIL"
				if keep_dir != "":
					_picture("plant_%s_%s_%s" % ["plain" if plain else "game", at[0], at[2]], int(mm))
				for mi: MeshInstance3D in sk.find_children(String(at[2]) + "*", "MeshInstance3D", true, false):
					var mat2 := mi.get_surface_override_material(0) as ShaderMaterial
					while mat2 != null:
						mat2.set_shader_parameter("dent_by", 0.0)
						mat2 = mat2.next_pass as ShaderMaterial
			print(line)
	print("ok" if none else "FAIL: a dent is not counted, or something else is")
	_stop(d)
	quit(0 if none else 1)


func _tell() -> void:
	var views := rows.size() * VIEWS
	print("%d frames, %d views" % [rows.size(), views])
	report["frames"] = rows.size()
	report["kinds"] = {}
	for k in KINDS.size():
		var sum := 0
		var bad := 0
		var frames_bad := 0
		var most := 0
		var list: Array = []
		for r: Array in rows:
			var top := 0
			var view := 0
			var any := false
			for v in VIEWS:
				var n: int = r[2][v * 16 + k]
				sum += n
				if n >= SPOT:
					bad += 1
					any = true
				if n > top:
					top = n
					view = v
			frames_bad += int(any)
			most = maxi(most, top)
			if top > 0:
				list.append([top, r[0], r[1], view])
		list.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
		var pc := 100.0 * bad / maxf(views, 1.0)
		var ok: bool = String(KINDS[k]) == "bare waist" or (pc <= VIEWS_PC and most <= MOST)
		report.kinds[KINDS[k]] = {"views_pc": pc, "frames_pc": 100.0 * frames_bad / maxf(rows.size(), 1.0), "mean_px": float(sum) / maxf(views, 1.0), "most_px": most, "ok": ok, "worst": list.slice(0, 20)}
		print("%-5s%-20s in %5.2f %% of views, %5.1f %% of frames; mean %6.3f px, most %4d | %s" % ["ok" if ok else "FAIL", KINDS[k], pc, 100.0 * frames_bad / maxf(rows.size(), 1.0), float(sum) / maxf(views, 1.0), most,
			", ".join(list.slice(0, worst_n).map(func(p: Array) -> String: return "%s:%d/%d %d" % [p[1], p[2], p[3], p[0]]))])
		if not ok:
			fails.append(KINDS[k])
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify(report, " "))
		fa.close()
	print("%d failures" % fails.size())
	quit(1 if fails.size() > 0 else 0)
