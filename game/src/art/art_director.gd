class_name ArtDirector
extends Node3D
## Everything the player sees of the place. One call: await ArtDirector.dress(stage)

const Mats := preload("res://src/art/materials.gd")
const Look := preload("res://src/art/look.gd")
const Fx := preload("res://src/art/fx.gd")
const Follow := preload("res://src/art/follow.gd")
const Pigeons := preload("res://src/art/pigeons.gd")
const Trolley := preload("res://src/art/trolley.gd")
const People := preload("res://src/art/people.gd")
const Rectifier := preload("res://src/art/rectifier.gd")
const LampsAhead := preload("res://src/art/lamps_ahead.gd")
const Made := preload("res://src/art/made.gd")
const SWAP := 0.35                ## metres of play either side of a change of level of detail

var sun: DirectionalLight3D
var env: Environment
var mats := {}                         ## slot -> ShaderMaterial
var mesh_nodes: Array[MeshInstance3D] = []
var ready_ms := 0.0
var warm_ms := 0.0
var warmed := 0.0:                     ## how far warm() is, 0..1
	set(v):
		warmed = v
		progress = maxf(progress, 0.7 + 0.2 * v if v < 1.0 else 1.0)
var unseen := false                    ## nothing of the place is drawn (from dress() to warm()): the engine makes what it needs on threads meanwhile
var late: Array[Node3D] = []           ## what comes a little later on a first start: not in the tree yet
var _aside := false                    ## what is put in goes into `late`
var fx: Node3D                         ## dust (fx.gd): landed, scraped, grinding, fell

static var current: Node3D
const BLUR := 1.6
static var sun_blur := BLUR
static var there := false              ## warm() is over: a picture of the place waits for nothing any more
static var progress := 0.0             ## how far dress() and warm() are, 0..1, forwards only
static var primed := false
static var first := false              ## a first start: the engine has made nothing of this place on this Mac yet (what is small comes a little later then)
static var showing: GeometryInstance3D ## for tools: what warm() looks at
static var in_pieces := false          ## the place is put together over many pictures, with a camera there to draw each piece (main.gd; not where pictures are counted)


## Adds the looks to a stage (any Node3D). Hides the level's grey-box visuals and the placeholder sun and sky if it has them.
static func dress(stage: Node3D, opts := {}) -> Node3D:
	var t := Time.get_ticks_msec()
	var a = new()
	a.name = "Art"
	stage.add_child(a)
	current = a
	there = false
	progress = 0.0
	for n in stage.find_children("Visuals", "Node3D", true, false):
		n.visible = false
	for n in stage.find_children("*", "DirectionalLight3D", true, false):
		n.visible = false
	for n in stage.find_children("*", "WorldEnvironment", true, false):
		n.environment = null
	a.unseen = in_pieces
	if a.unseen:
		await prime(stage)
		if Buses.leaving:
			return a
		# (hidden, not left out: the engine makes what an instance needs as soon as it is there, seen or not; with the window's 3D off it would not, and with more than a thousand
		# things to be looked through by every picture it wants threads for that, which are all making)
		a.visible = false
	var go_on := stay() if a.unseen and first else Callable()
	a._light()
	await a.get_tree().process_frame
	if Buses.leaving:
		_let_go(go_on)
		return a
	await a._world()
	await a.get_tree().process_frame
	for part: Callable in [a._props, a._leaves, a._far, a._reflect, a._fx] + ([] if a.unseen and first else a._small()):
		if a.unseen and first:
			await hold()
		part.call()
		a._come_so_far(0.05)
		if in_pieces:
			await a.get_tree().process_frame
			if Buses.leaving:
				_let_go(go_on)
				return a
	_let_go(go_on)
	long_ahead = false
	await a.get_tree().process_frame
	a.ready_ms = Time.get_ticks_msec() - t
	return a


static func _let_go(c: Callable) -> void:
	if c.is_valid():
		c.call()


## What comes a little later on a first start.
func _small() -> Array[Callable]:
	return [_air, _shafts, _pigeons, _trolley, _people, _rectifier, _ahead]


const BIG_LINES := 905.0               ## so many lines inside on a notebook's whole screen (3024x1964): what the card has time for (rounds/02/world/set6_gpu.txt; the limit is 13.67 ms)


## How a picture of that size is made: at most `lines` high inside, brought up to the window. Frames are added up in time, which smooths edges and lets textures be read finer than one frame
## could. The Mac's temporal upscaler does both best but costs 0.6 ms for every million pixels it puts out (9 ms on a 5K screen): up to a notebook's whole screen it is worth fewer lines inside,
## beyond that TAA at the inner size and the spatial upscaler are used, which cost next to nothing. What either softens the sharpener brings back.
## Measured in motion against the truth (tools/art/motion.py, Nov 27): 3024x1964 with TAA at 1296 lines and the spatial upscaler has 0.66 of the truth's detail where the ground rushes by,
## the temporal one from 960 lines and the sharpener 0.80, and flickers no more, for 1.3 ms; 1920x1080 goes from 0.76 to 0.88.
static func way(size: Vector2, fx: bool, spatial: bool, lines := 1296.0) -> Dictionary:
	var px := size.x * size.y
	var h := maxf(size.y, 1.0)
	if fx and px < 6.6e6:
		var big := px >= 4.3e6
		var s := clampf(minf(lines, BIG_LINES if big else lines) / h, 0.34, 1.0)
		return {"mode": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, "taa": false, "scale": s, "mip": log(s) / log(2.0) - 0.75, "sharp": 0.65 if big else 0.55, "soft": soft(s)}
	var s := clampf(lines / h, 0.34, 1.0)
	return {"mode": Viewport.SCALING_3D_MODE_BILINEAR if s > 0.99 else Viewport.SCALING_3D_MODE_METALFX_SPATIAL if spatial else Viewport.SCALING_3D_MODE_FSR, "taa": true, "scale": s, "mip": -0.75, "sharp": 0.0, "soft": soft(s)}


## How many places of the sun's shadow map a dot asks: few, turned from picture to picture, so that frames added up in time smooth them. Where every dot of the window is drawn, only eight
## pictures are added up, and four askings leave a hatch in every soft edge, half of which stands still on the screen also when all moves (1.2 to 2.8 levels of 255 at 1920x1080, with eight of
## them half of that, with sixteen a tenth to a quarter less again; tools/art/hatch.py, Nov 27). Where the picture is brought up from fewer lines, forty are added up and it makes no
## difference (measured again with eight, sixteen and thirty-two on Nov 28), so nothing is paid for it there.
static func soft(scale: float) -> int:
	return RenderingServer.SHADOW_QUALITY_SOFT_HIGH if scale > 0.85 else RenderingServer.SHADOW_QUALITY_SOFT_LOW


## Call it on the root viewport after dress(), and again when the window changes size.
static func setup_viewport(vp: Viewport, lines := 1296.0) -> void:
	var size := Vector2(vp.get_visible_rect().size)
	if vp is Window:
		size = Vector2((vp as Window).size)
	var rd := RenderingServer.get_rendering_device()
	var w := way(size, rd != null and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL), rd != null and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL), lines)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_debanding = true
	vp.use_taa = w.taa
	vp.scaling_3d_mode = w.mode
	vp.scaling_3d_scale = w.scale
	set_mip(w.mip)
	sharpen(vp, w.sharp)
	asks(w.soft)
	# (with more askings the engine spreads them wider: as wide as it was)
	sun_blur = BLUR * (2.0 / 3.0 if w.soft == RenderingServer.SHADOW_QUALITY_SOFT_HIGH else 1.0)
	if is_instance_valid(current) and current.sun != null:
		current.sun.shadow_blur = sun_blur


static var asked := -1


## How often a dot asks the shadow maps: the sun's by `soft`, lamps' sixteen times (there is one, and only who stands near it sees it). Said once and again only when it is another:
## the engine throws all its pipelines away every time it is told, whatever it is told (set_default_specialization in 4.x), and makes each anew in the picture that wants it.
static func asks(soft: int) -> void:
	if soft == asked:
		return
	asked = soft
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)


## The sharpener: a layer over the picture, under all that is written. 0: none.
static func sharpen(vp: Viewport, amount: float) -> void:
	var l := vp.get_node_or_null(^"Sharp") as CanvasLayer
	if l == null:
		if amount <= 0.0:
			return
		l = CanvasLayer.new()
		l.name = "Sharp"
		l.layer = -8
		var r := ColorRect.new()
		r.name = "All"
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/sharp.gdshader")
		r.material = m
		l.add_child(r)
		vp.add_child.call_deferred(l)
	l.visible = amount > 0.0
	((l.get_child(0) as ColorRect).material as ShaderMaterial).set_shader_parameter("amount", amount)


var _ev := 1.0
const ARC_EV := 0.95                   ## before the rectifier when it burns high for him, so many stops less
const PIT_EV := 0.30                   ## while he is down in one of the hall's pits, so many more
const PITS := AABB(Vector3(11.5, -1.0, -16.0), Vector3(24.5, 3.6, 12.4))
var _pit := 0.0
const SHADE_EV := 0.40                 ## how many stops the eye opens, out of doors, while whoever rides is in the shade (within half a second)
var shade := 0.0                       ## 0 he is in the sun, 1 out of it (follow.gd asks the sun)
var _shade := 0.0
var _behind := 0.0


## Eyes open in the dark: exposure follows the baked light round the camera, and, out of doors, whether he whom one watches is in the sun.
func _process(dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null or env == null:
		return
	if _anew > 0.0:
		_anew -= dt
		adapt_now()
		return
	var t := _wanted(c)
	_ev = lerpf(_ev, t, 1.0 - exp(-dt * (2.2 if t < _ev else 1.5)))
	_shade = lerpf(_shade, shade, 1.0 - exp(-dt * 5.0))
	_behind = lerpf(_behind, shade_behind(c), 1.0 - exp(-dt * 2.4))
	_pit = lerpf(_pit, 1.0 if him.is_finite() and PITS.has_point(him) else 0.0, 1.0 - exp(-dt * 1.6))
	_front = lerpf(_front, front_lit(c), 1.0 - exp(-dt * 2.4))
	_dazzle(c, t)
	_expose(c)
	for n: Node3D in [rectifier, ahead]:
		if n != null:
			n.him = him
	_rim(c)
	_stir(dt)


const WITHIN := 0.21                   ## by a window or a door the eye is still the room's, not the light's that falls in there
const FRONT_EV := 0.32                 ## so much less is let in, out of doors, when the sun is behind the lens and lies on all that is seen (stops)
var _front := 0.0
var glare := 0.0                       ## 0..1: one has just come out of the dark


## How far the sun is behind the lens, 0..1.
static func front_lit(c: Camera3D) -> float:
	var f := -c.global_transform.basis.z
	return smoothstep(0.1, 0.95, -Vector2(f.x, f.z).normalized().dot(Vector2(Look.SUN_DIR.x, Look.SUN_DIR.z).normalized()) * Vector2(f.x, f.z).length())


## How much of what is round him and behind him, seen from here, is in the shade.
func shade_behind(c: Camera3D) -> float:
	if not him.is_finite():
		return 0.0
	var f := (him - c.global_position) * Vector3(1, 0, 1)
	f = f.normalized() if f.length() > 0.01 else -c.global_transform.basis.z
	var side := f.cross(Vector3.UP)
	var k := 0.0
	for q: Vector3 in [f * 1.5, f * 4.0, f * 7.5, f * 4.0 + side * 3.0, f * 4.0 - side * 3.0]:
		k += 1.0 - maxf(sunlit(him + q + Vector3.DOWN * 0.4), 0.0)
	return k / 5.0 if sunlit(him) >= 0.0 else 0.0


func _expose(c: Camera3D) -> void:
	var out := 1.0 - inside(c.global_position)
	# in a yard or a pool the sky's light is weak, but where he is in the sun it is the sun that counts
	var ev := lerpf(_ev, minf(_ev, 0.95), 0.75 * out * (1.0 - _shade) * (1.0 - glare))
	# (he may have the sun on him and all that is behind him be in the shade)
	# (down in the hall's pits the eye opens a little more: what is near there is concrete in the shade, and he)
	ev *= pow(2.0, PIT_EV * _pit)
	# (and before the rectifier, when it burns high for him, the eye closes: all else there is darker for it, and the light has its colour. Less where one looks away from it)
	if rectifier != null:
		ev *= pow(2.0, -ARC_EV * rectifier.here * (1.0 - out) * (0.35 + 0.65 * rectifier.seen_by(c)))
	env.tonemap_exposure = Look.EXPOSURE * ev * pow(2.0, (SHADE_EV * maxf(_shade, 0.6 * _behind) - FRONT_EV * _front) * out)


## Out of the dark: for a second everything on the sun's side is too bright (sharp.gdshader draws it over the picture).
func _dazzle(c: Camera3D, t: float) -> void:
	var out := 1.0 - inside(c.global_position)
	glare = clampf((log(_ev / t) / log(2.0) - 0.06) * 1.6, 0.0, 1.0) * out
	var l := get_viewport().get_node_or_null(^"Sharp/All") as ColorRect
	if l == null:
		return
	var m := l.material as ShaderMaterial
	m.set_shader_parameter("glare", glare)
	if glare > 0.0:
		# where the sun is in the picture, and beside it if it is not in it
		var v := c.global_transform.basis.inverse() * Look.SUN_DIR
		var half := tan(deg_to_rad(c.fov * 0.5))
		var size := get_viewport().get_visible_rect().size
		var q := Vector2(v.x, -v.y).normalized() * 1.3
		if v.z < -0.05:
			q = Vector2(v.x / -v.z / (half * size.x / maxf(size.y, 1.0)), -v.y / -v.z / half).limit_length(1.6)
		m.set_shader_parameter("sun_at", q * 0.5 + Vector2(0.5, 0.5))


## How far inside a closed room (art_inside in ambient.gdshaderinc).
static func inside(p: Vector3) -> float:
	var k := 0.0
	for i in _rooms:
		var d := (p - _room_lo[i]).min(_room_hi[i] - p)
		k = maxf(k, clampf(minf(d.x, minf(d.y, d.z)) * 1.5 + 0.5, 0.0, 1.0))
	return k


const HIS_LAYER := 14                  ## what belongs to whoever rides lies in this layer too (follow.gd), so that a light can be for him alone
var rim: OmniLight3D
var him := Vector3.INF                 ## his hips


## Out of the sun he has an edge: the light of sky or windows from behind him, on him only, as strong as the light is there; and where it is so dark that he would be lost in it (under the
## roof of the hall, in the undercroft), what the lit ground throws back, from below and before him, warm: so much that he is seen as he is at the lip, and no more.
func _rim(c: Camera3D) -> void:
	if not him.is_finite() or _shade < 0.02:
		for l: OmniLight3D in [rim, bounce]:
			if l != null:
				l.visible = false
		return
	if rim == null:
		rim = _for_him("Rim", 0.25)
		bounce = _for_him("Bounce", 0.0)
	var f := (him - c.global_position) * Vector3(1, 0, 1)
	f = f.normalized() if f.length() > 0.01 else -c.global_transform.basis.z
	var side := f.cross(Vector3.UP)
	if side.dot(Look.SUN_DIR) < 0.0:
		side = -side
	var a := ambient_at(him)
	var l := a.r * 0.3 + a.g * 0.5 + a.b * 0.2
	var ex := maxf(env.tonemap_exposure, 0.2)
	var within := inside(him)
	rim.visible = true
	rim.light_color = Color(0.80, 0.91, 1.0).lerp(Color(1.0, 0.93, 0.80), within)
	rim.global_position = him + f * 1.5 + side * 0.9 + Vector3.UP * 1.15
	rim.light_energy = RIM * _shade * maxf(l, RIM_LEAST / ex)
	bounce.global_position = him - f * 1.5 - side * 0.8 + Vector3.DOWN * 0.7
	# (of the colour the light is there, but paler: in the hall all that is behind him is as warm as that light, and a shirt as brown as the roof is not seen)
	var b := (Color(a.r, a.g, a.b) * (1.0 / maxf(maxf(a.r, a.g), maxf(a.b, 1e-4)))).lerp(Color(1.0, 0.97, 0.91), 0.7) * (bounce_for(l, ex, within) * smoothstep(0.1, 0.6, _shade))
	# before the rectifier its light, thrown back by floor and walls
	if rectifier != null and rectifier.is_inside_tree():
		var arc: Color = rectifier.on_him(him)
		var less := 1.0 - 0.75 * clampf(arc.b * 4.0, 0.0, 1.0)                   # (it takes the place of what comes back white)
		b = Color(b.r * less + arc.r, b.g * less + arc.g, b.b * less + arc.b)
		rim.light_color = rim.light_color.lerp(Color(0.66, 0.60, 1.0), clampf(arc.b * 3.0, 0.0, 0.85))
		rim.light_energy += arc.b * 1.5
	var most := maxf(maxf(b.r, b.g), b.b)
	bounce.light_color = Color(b.r / most, b.g / most, b.b / most) if most > 1e-4 else Color.WHITE
	bounce.light_energy = most
	bounce.visible = bounce.light_energy > 0.004


## How strong what the ground throws back on him is, where so much light is and the eye is open so far.
static func bounce_for(light: float, exposure: float, within := 1.0) -> float:
	return clampf(lerpf(SEEN_AT_OUT, SEEN_AT, within) / exposure - light, 0.0, BOUNCE_MOST) * BOUNCE


## A light for him alone: no shadow, nothing else in its layer.
func _for_him(n: String, shine: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = n
	l.shadow_enabled = false
	l.light_cull_mask = 1 << (HIS_LAYER - 1)
	l.omni_range = 4.0
	l.omni_attenuation = 0.6
	l.light_specular = shine
	l.light_color = Color(1.0, 0.87, 0.70)
	add_child(l)
	return l


var bounce: OmniLight3D
const RIM_LEAST := 0.16                ## (as seen: light times how far the eye is open)
const SEEN_AT := 0.43
const SEEN_AT_OUT := 0.50
const BOUNCE_MOST := 0.14
const BOUNCE := 2.0
const RIM := 5.0


var _pools: Array = []                 ## the waters: [level, rectangle]
var _dived := false


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_dive)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_dive)


## The camera should never go under water (filmer_cam keeps out of it). If one does, it sees what one sees in a brown river: nothing much.
## Looked at when every camera has moved, so that not one frame shows the dry bed.
func _dive() -> void:
	var c := get_viewport().get_camera_3d()
	if c == null or env == null:
		return
	var p := c.global_position
	var under := false
	for w: Array in _pools:
		under = under or p.y < w[0] + 0.02 and (w[1] as Rect2).has_point(Vector2(p.x, p.z))
	if under == _dived:
		return
	_dived = under
	env.fog_density = 1.1 if under else FOG
	env.fog_sky_affect = 1.0 if under else 0.0
	env.fog_aerial_perspective = 0.0 if under else 0.55
	env.fog_light_color = Color(0.26, 0.24, 0.15) if under else Color(0.80, 0.74, 0.66)
	env.fog_light_energy = 0.45 if under else 0.55
	env.fog_sun_scatter = 0.0 if under else 0.12


var _trail := PackedVector4Array()
var _trail_v := PackedVector4Array()
var _since := 0.0
var _solid: Array[ShaderMaterial] = []           ## the place's own materials


## What the engine has to have seen before it can make anything beforehand: a picture with everything in it that asks for passes of its own (the sun's shadows, a lamp's, a mirror,
## something that moves, sky, film and bloom). A handful of boxes, for a few pictures, behind the loading screen; what comes after that is made on threads as it is put in,
## whether it is seen or not (tools/art/shader_cost.py), and nobody waits for it in the picture that first draws it.
static func prime(top: Node) -> void:
	if primed:
		return
	primed = true
	first = not Made.known() and DisplayServer.get_name() != "headless"
	await Made.unpack(top)
	# (the window may have become another since: what is made from here on is made for this one)
	if top.get_viewport() is Window and DisplayServer.get_name() != "headless":
		setup_viewport(top.get_viewport())
	var was := top.get_viewport().get_camera_3d()
	var r := Node3D.new()
	r.name = "Prime"
	top.add_child(r)
	var c := Camera3D.new()
	r.add_child(c)
	c.look_at_from_position(Vector3(0.0, 1.2, 4.0), Vector3.ZERO, Vector3.UP)
	var full := look()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	var we := WorldEnvironment.new()
	we.environment = e
	r.add_child(we)
	var l := sunlight()
	l.visible = false
	r.add_child(l)
	l.look_at_from_position(Vector3.ZERO, -Look.SUN_DIR, Vector3.UP)
	l.shadow_enabled = false
	var lamp := SpotLight3D.new()
	lamp.shadow_enabled = true
	lamp.spot_range = 8.0
	lamp.position = Vector3(0.0, 2.0, 2.0)
	lamp.rotation.x = -0.7
	lamp.visible = false
	r.add_child(lamp)
	var plain := StandardMaterial3D.new()
	var boxes: Array[MeshInstance3D] = []
	for i in 3:
		var b := MeshInstance3D.new()
		b.mesh = BoxMesh.new()
		b.material_override = plain
		b.position.x = 1.4 * (i - 1)
		b.visible = false
		r.add_child(b)
		boxes.append(b)
	# one thing a picture: what the engine makes for each it makes in the picture that first wants it, and nothing answers meanwhile
	var steps: Array[Callable] = [
		func() -> void: c.make_current(),
		func() -> void:
			e.tonemap_mode = full.tonemap_mode
			e.adjustment_enabled = true
			e.adjustment_color_correction = full.adjustment_color_correction,
		func() -> void:
			e.glow_enabled = true
			e.glow_hdr_threshold = full.glow_hdr_threshold,
		func() -> void:
			for b in boxes:
				b.visible = true,
		func() -> void: we.environment = full,
		func() -> void: l.visible = true,
		func() -> void: l.shadow_enabled = true,
		func() -> void: lamp.visible = true,
	]
	if not first:
		steps.append(func() -> void: r.add_child(_glimpse(6.0)))
	for s in steps:
		if first:
			await hold()
			if Buses.leaving:
				break
		s.call()
		if first:
			await top.get_tree().process_frame
	for k in 8:
		boxes[0].position.y = 0.05 * k
		await top.get_tree().process_frame
	long_ahead = false
	r.queue_free()
	if is_instance_valid(was):
		was.make_current()


## For whoever draws the menus: something long comes in the next picture but one; and may it? (asked in every picture until it may, half a second at most).
static var long_ahead := false
static var may_go := Callable()


static func hold() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	long_ahead = true
	await tree.process_frame
	var t := Time.get_ticks_msec()
	while may_go.is_valid() and not may_go.call() and Time.get_ticks_msec() - t < 500:
		await tree.process_frame


## A mirror of nothing: the engine makes what a mirror asks for (the river's) when there is one.
static func _glimpse(size: float) -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.size = Vector3.ONE * size
	p.enable_shadows = true
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.reflection_mask = 1 << 18
	p.cull_mask = 0 if size < 1.0 else 0xFFFFF
	return p


## As many of ours as can be at work at one time, which wait: what the engine is told meanwhile stands in line behind them. While much is put in nothing is made (what is made holds
## the card's own lock by fits and starts, and every mesh that is put in waits for it: seconds in which nothing answers). Six seconds at most, whatever happens.
static func stay() -> Callable:
	var go := [false]
	var ids: Array[int] = []
	for i in _lanes():
		ids.append(WorkerThreadPool.add_task(func() -> void:
			var t := Time.get_ticks_msec()
			while not go[0] and Time.get_ticks_msec() - t < 6000:
				OS.delay_msec(3), false, "stay"))
	return func() -> void:
		go[0] = true
		# (not waited for here: those that have not had their turn yet stand at the end of a long line)
		for id in ids:
			while not WorkerThreadPool.is_task_completed(id):
				await (Engine.get_main_loop() as SceneTree).process_frame
			WorkerThreadPool.wait_for_task_completion(id)


## How many of the threads' tasks of little weight are at work at one time.
static func _lanes() -> int:
	return clampi(int(OS.get_processor_count() * float(ProjectSettings.get_setting("threading/worker_pool/low_priority_thread_ratio", 0.3))), 1, maxi(1, OS.get_processor_count() - 1))


## A mark in the line in which the engine's work stands: when so many of ours as can be at work at one time are, none of what was in the line before is.
static func mark() -> Array[int]:
	var at := [0]
	var n := _lanes()
	var lock := Mutex.new()
	var ids: Array[int] = []
	for i in n:
		ids.append(WorkerThreadPool.add_task(func() -> void:
			lock.lock()
			at[0] += 1
			lock.unlock()
			var t := Time.get_ticks_msec()
			while at[0] < n and Time.get_ticks_msec() - t < 2500:
				OS.delay_msec(2), false, "mark"))
	return ids


## Everything that the engine was told to make before the mark is made.
static func reached(ids: Array[int], upto := 0.7) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for id in ids:
		while not WorkerThreadPool.is_task_completed(id):
			await tree.process_frame
			progress += maxf(upto - progress, 0.0) * (1.0 - exp(-tree.root.get_process_delta_time() / 8.0))
		WorkerThreadPool.wait_for_task_completion(id)


## Everything that the engine was told to make beforehand is made.
static func made(_top: Node, upto := 0.7) -> void:
	await reached(mark(), upto)


## Everything there is gets drawn once while something covers the screen, so that no picture of a ride has to wait until the machine has made a pipeline for something it sees
## for the first time: every surface in its place, the near kinds of what has several, shadows, the river's mirror, dust, sparks, grains, water. main.gd awaits it behind the
## loading screen when the rider is there too. Some sixty pictures; ends when nothing more is being made. tools/art/firsts.py counts what is left to be made in a ride: nothing.
## `who`: his face is looked at from near by, and whatever of him moves without being skinned (the board) is shown moving: those are pipelines of their own.
func warm(who: Node = null) -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null:
		warmed = 1.0
		there = true
		return
	var t := Time.get_ticks_msec()
	var was := get_viewport().get_camera_3d()
	var c := Camera3D.new()
	c.fov = 80.0
	get_parent().add_child(c)
	if unseen:
		# (he as well: in the picture that first draws him everything in line before him would be waited for)
		var his: Array = (who.find_children("*", "Node3D", true, false) if who != null else []).filter(func(n: Node3D) -> bool: return n.visible and not n.get_parent() is Node3D)
		for n: Node3D in his:
			n.visible = false
		await made(self)
		for n: Node3D in his:
			n.visible = true
		if who != null and who.get("anim") != null and who.anim.skel != null:
			who.anim.skel.visible = true
		# (what is shown is drawn as if it had moved, which is a second kind of everything: the first pictures look at nothing)
		c.near = 0.05
		c.far = 0.06
		c.position = Vector3(0.0, 5000.0, 0.0)
		c.make_current()
		for i in 3:
			await get_tree().process_frame
		visible = true
		for i in 4:
			await get_tree().process_frame
		unseen = false
	c.make_current()
	var stops := _stops(not first)
	# (a mirror is taken once, in the first pictures it is seen in: not while the place is in pieces)
	var mirrors := find_children("*", "ReflectionProbe", true, false)
	for p: ReflectionProbe in mirrors:
		p.visible = false
	var line: Array[int] = []
	if first:
		# where he begins comes first, and a run waits for what is seen there; the rest of the place, what is small and what a mirror asks for stand behind that in the line
		var from := _starts()
		await _deeper(c, from[0], 0.3)
		await _look_at_him(c, who)
		await _let_fly(c, who)
		line = mark()
		await _round(c, stops, 0.3, 0.8)
		var g := _glimpse(0.1)
		get_parent().add_child(g)
		g.global_position = c.global_position - c.global_basis.z * 3.0
		_aside = true
		for part in _small():
			await hold()
			part.call()
			await get_tree().process_frame
		long_ahead = false
		_aside = false
		for i in 8:
			await get_tree().process_frame
		g.queue_free()
	else:
		# the place from far off, a piece more of it in every picture
		await _deeper(c, stops[0], 0.5)
		for p: ReflectionProbe in mirrors:
			p.visible = true
		await _round(c, stops, 0.5, 0.9)
		await _look_at_him(c, who)
		await _let_fly(c, who)
		line = mark()
	# what is on the screen has kinds of its own for everything before anybody rides: the engine's general ones, which it draws with until they are there, take half as long again
	await reached(line, 0.99)
	c.queue_free()
	if is_instance_valid(was):
		was.make_current()
		adapt_now()
	warm_ms = Time.get_ticks_msec() - t
	warmed = 1.0
	there = true
	_late_in()


## From one place, seeing farther in every picture.
func _deeper(c: Camera3D, stop: Array, upto: float) -> void:
	c.look_at_from_position(stop[0], stop[1], Vector3.UP)
	for k in 16:
		c.far = 20.0 * pow(45.0, (k + 1.0) / 16.0)
		warmed = upto * (k + 1) / 16.0
		c.make_current()
		await get_tree().process_frame


## All that can be looked at, one place after the other.
func _round(c: Camera3D, stops: Array, from: float, upto: float) -> void:
	for i in stops.size():
		c.look_at_from_position(stops[i][0], stops[i][1], Vector3.UP)
		showing = stops[i][3] if stops[i].size() > 3 else null
		warmed = lerpf(from, upto, float(i) / stops.size())
		for k in int(stops[i][2]):
			c.make_current()
			await get_tree().process_frame


## His face from near by.
func _look_at_him(c: Camera3D, who: Node) -> void:
	var sk: Skeleton3D = who.anim.skel if who != null and who.get("anim") != null else null
	if sk == null or sk.find_bone("Head") < 0:
		return
	for side: float in [1.0, -1.0]:
		var h := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))
		c.look_at_from_position(h.origin + h.basis.orthonormalized() * Vector3(0.25, 0.05, 0.8 * side), h.origin, Vector3.UP)
		await get_tree().process_frame
		await get_tree().process_frame


## What flies and what rolls, seen moving; till nothing more is asked for.
func _let_fly(c: Camera3D, who: Node) -> void:
	var t := Time.get_ticks_msec()
	var rolling: Array[MeshInstance3D] = []
	for m: MeshInstance3D in (who.find_children("*", "MeshInstance3D", true, false) if who != null else []):
		if m.skin == null and m.mesh != null and m.is_visible_in_tree():
			var q := MeshInstance3D.new()
			q.mesh = m.mesh
			q.material_override = m.material_override
			for i in m.get_surface_override_material_count():
				q.set_surface_override_material(i, m.get_surface_override_material(i))
			q.cast_shadow = m.cast_shadow
			add_child(q)
			rolling.append(q)
	var f := -c.global_basis.z
	for k in 8:
		for i in rolling.size():
			rolling[i].global_transform = Transform3D(Basis(Vector3.UP, 0.1 * k), c.global_position + f * 2.5 + c.global_basis.x * (0.2 * i - 0.6 + 0.03 * k))
		for q in 3:
			var p := c.global_position + f * (3.0 + q) + c.global_basis.x * (q - 1.0)
			fx.landed(p, Vector3.UP, Vector3(2, 0, 0), 1.0, "", Vector3.RIGHT)
			fx.scraped(p, Vector3(3, 0, 0), 0.05, 1.0)
			fx.grinding(p, Vector3(6, 0, 0), 0.05, "steel")
			fx.grinding(p, Vector3(6, 0, 0), 0.05, "granite")
			fx.fell(p, 1.0)
		fx.splash(c.global_position + f * 3.0, Vector3(1, -6, 0), 0.8)
		await get_tree().process_frame
	var had := -1
	var same := 0
	while same < 4 and Time.get_ticks_msec() - t < 30000:
		var n := 0
		for m: int in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
			n += int(Performance.get_monitor(m))
		same = same + 1 if n == had else 0
		had = n
		await get_tree().process_frame
	fx.clear()
	for q in rolling:
		q.queue_free()


## Where rides begin, looked at from where the camera stands: [from, at, pictures]; the first is where everybody begins.
func _starts() -> Array:
	var out := []
	var stage := get_parent()
	for s: Dictionary in (stage.meta.get("spawns", []) if stage != null and stage.get("meta") is Dictionary else []):
		var p := Vector3(s.pos[0], s.pos[1], s.pos[2])
		var v := Vector3(s.dir[0], s.dir[1], s.dir[2]).normalized()
		out.append([p - v * 3.5 + Vector3(0.0, 1.5, 0.0), p + v * 3.0 + Vector3(0.0, 0.8, 0.0), 1])
	if out.is_empty():
		out.append([Vector3(0.0, 3.0, 0.0), Vector3(5.0, 2.0, 0.0), 1])
	return out


## On a first start what is small (who looks on, birds, the trolley, dust in the light, the rectifier's arc) is put in when all that is large is there, made while he rides, and seen
## then; and the river's mirror is taken then.
func _late_in() -> void:
	if not first:
		return
	for n: Node3D in late:
		n.visible = false
		add_child(n)
		for i in 3:
			await get_tree().process_frame
			if not is_inside_tree() or Buses.leaving:
				return
	await made(self, 1.0)
	for n: Node3D in late:
		n.visible = true
		for i in 6:
			await get_tree().process_frame
			if not is_inside_tree() or Buses.leaving:
				return
	late.clear()
	for m: ReflectionProbe in find_children("*", "ReflectionProbe", true, false):
		m.visible = true
	Made.know()
	first = false


## Places to look from: [from, at, pictures].
func _stops(pools := true) -> Array:
	var out := []
	var box := AABB()
	for m in mesh_nodes:
		if not String(m.name).begins_with("x_skin"):
			box = m.get_aabb() if box.size == Vector3.ZERO else box.merge(m.get_aabb())
	var mid := box.get_center()
	out.append([mid + Vector3(0.0, 0.45, 1.0).normalized() * box.size.length() * 0.75, mid, 3])
	out.append([mid + Vector3(0.0, 0.45, -1.0).normalized() * box.size.length() * 0.75, mid, 2])
	# what is only there from near by: one of each kind
	var seen := {}
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if g.visibility_range_end <= 0.0 or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var mesh: Mesh = g.mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D else null)
		if mesh == null:
			continue
		var kind := "%s %d" % [g.get_class(), g.cast_shadow]
		for i in mesh.get_surface_count():
			var m: Material = g.material_override if g.material_override != null else mesh.surface_get_material(i)
			kind += " %s %d" % [(m as ShaderMaterial).shader.resource_path if m is ShaderMaterial else "", (mesh as ArrayMesh).surface_get_format(i) if mesh is ArrayMesh else 0]
		if seen.has(kind):
			continue
		seen[kind] = true
		var p := g.global_position
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh.instance_count > 0:
			p = g.global_transform * (g as MultiMeshInstance3D).multimesh.get_instance_transform(0).origin
		elif p.length() < 0.01:
			p = (g.global_transform * g.get_aabb()).get_center()
		var d := g.visibility_range_begin + minf(6.0, (g.visibility_range_end - g.visibility_range_begin) * 0.4)
		out.append([p + Vector3(0.6, 0.35, 0.7).normalized() * d, p + Vector3(0.0, 0.3, 0.0), 1, g])
	# the river fills its mirror, a face a picture
	for w: Array in (_pools if pools else []):
		var r: Rect2 = w[1]
		var e := Vector3(clampf(mid.x, r.position.x, r.end.x), w[0], clampf(mid.z, r.position.y, r.end.y))
		out.append([e + Vector3(-14.0, 5.0, -6.0), e + Vector3(20.0, 0.0, 10.0), 10])
	# the only lamp that burns and throws shadows
	if rectifier != null and rectifier.is_inside_tree():
		out.append([Vector3(28.9, 1.2, 4.0), Rectifier.MID, 3])
	# and where rides begin
	out.append_array(_starts())
	return out


## Once per session: await ArtDirector.dress(stage), then ArtDirector.current.follow(session). Does rider() and the dust by itself.
func follow(session: Node) -> void:
	var f := Follow.new()
	f.name = "Follow"
	f.art = self
	f.session = session
	add_child(f)


## What keeps the sky's light off the ground near whoever rides: tubes (from, to, radius), balls (middle, radius) and his board (both ends, radius).
## Nine tubes and three balls at most.
func shape(tubes: Array, balls: PackedVector4Array, board: Array) -> void:
	var q := PackedVector4Array()
	q.resize(25)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in tubes.size():
		var t: Array = tubes[i]
		lo = lo.min(t[0]).min(t[1])
		hi = hi.max(t[0]).max(t[1])
	var mid := (lo + hi) * 0.5
	var far := 0.0
	for i in 10:
		var t: Array = board if i == 9 else (tubes[i] if i < tubes.size() else [])
		if t.is_empty():
			q[12 + i] = Vector4(0, 1, 0, 0.01)
			continue
		var a: Vector3 = t[0]
		var d: Vector3 = t[1] - a
		var l := maxf(d.length(), 0.001)
		d /= l
		q[2 + i] = Vector4(a.x, a.y, a.z, t[2])
		q[12 + i] = Vector4(d.x, d.y, d.z, l)
		if i < 9:
			far = maxf(far, maxf(mid.distance_to(a), mid.distance_to(t[1])))
	for i in mini(balls.size(), 3):
		q[22 + i] = balls[i]
	if not tubes.is_empty():
		q[0] = Vector4(mid.x, mid.y, mid.z, far + 0.55)
	if not board.is_empty():
		var m: Vector3 = (board[0] + board[1]) * 0.5
		q[1] = Vector4(m.x, m.y, m.z, 0.85)
	for m in _solid:
		m.set_shader_parameter("body", q)
	if mats.has("x_wet") and not tubes.is_empty():
		var l := ambient_at(mid)
		var sun_on := (1.0 - _shade) * 0.45
		mats["x_wet"].set_shader_parameter("body", q)
		mats["x_wet"].set_shader_parameter("body_light", Vector3(l.r, l.g, l.b) + Look.SUN_COLOR * Look.SUN_ENERGY * sun_on)


## Call it every frame with the middle of the deck and its speed: fallen leaves stir.
func rider(p: Vector3, v: Vector3) -> void:
	if absf(v.x) + absf(v.z) < 0.3:
		return
	if _trail.is_empty():
		_trail.resize(12)
		_trail_v.resize(12)
		_trail.fill(Vector4(0, 0, 0, -1))
	var last := Vector3(_trail[0].x, _trail[0].y, _trail[0].z)
	if _trail[0].w < 0.0 or last.distance_to(p) > 0.4 or _since > 0.2:
		_since = 0.0
		_trail.remove_at(11)
		_trail_v.remove_at(11)
		_trail.insert(0, Vector4(p.x, p.y, p.z, 0.0))
		_trail_v.insert(0, Vector4(v.x, v.y, v.z, 0.0))


func _stir(dt: float) -> void:
	if _trail.is_empty() or not mats.has("leaf_ground"):
		return
	_since += dt
	for i in 12:
		if _trail[i].w >= 0.0:
			_trail[i].w = _trail[i].w + dt if _trail[i].w < 2.0 else -1.0
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for t in _trail:
		if t.w >= 0.0:
			lo = lo.min(Vector3(t.x, t.y, t.z))
			hi = hi.max(Vector3(t.x, t.y, t.z))
	var c := (lo + hi) * 0.5
	var q := lo.distance_to(hi) * 0.5 + 0.7
	mats["leaf_ground"].set_shader_parameter("trail_box", Vector4(c.x, c.y, c.z, q * q) if lo.x < INF else Vector4.ZERO)
	mats["leaf_ground"].set_shader_parameter("trail", _trail)
	mats["leaf_ground"].set_shader_parameter("trail_v", _trail_v)


## Somewhere else from one picture to the next (a start, put back after a fall): the eye is used to it at once.
func anew(secs := 0.35) -> void:
	_anew = secs


var _anew := 0.0


func adapt_now() -> void:
	var c := get_viewport().get_camera_3d()
	if c:
		_ev = _wanted(c)
		_shade = shade
		_behind = shade_behind(c)
		_pit = 1.0 if him.is_finite() and PITS.has_point(him) else 0.0
		_front = front_lit(c)
		_dazzle(c, _ev)
		_expose(c)


func _wanted(c: Camera3D) -> float:
	var f := -c.global_transform.basis.z
	var p := c.global_position
	var e := 0.0
	var w := 0.0
	var here := inside(p) > 0.5
	for k in 4:
		var q := p + f * (1.5 + 3.5 * k) * Vector3(1, 0.25, 1)
		# what is seen through a door does not count: the eye is in here, or out there
		if k > 0 and (inside(q) > 0.5) != here:
			break
		var a := ambient_at(q)
		var g := 1.0 / (1.0 + k * 0.6)
		e += (a.r * 0.3 + a.g * 0.5 + a.b * 0.2) * g
		w += g
	e /= w
	if here:
		# (but where he himself is in the light of a wide arch the eye goes with him: what lies outside is not burnt when it comes)
		var h := ambient_at(him) if him.is_finite() and him.distance_to(p) < 9.0 else Color.BLACK
		e = minf(e, lerpf(WITHIN, maxf(h.r * 0.3 + h.g * 0.5 + h.b * 0.2, WITHIN), 0.4))
	return clampf(pow(0.32 / maxf(e, 0.004), 0.60), 0.92, 4.2)


static var _sun_depth: Image = null
static var _sun_at := {}


## How much of the sun comes to p, 0..1 (what the sun sees of the place: tools/art/gd/sundepth.gd; roofs and trees are in it). -1: not known here.
static func sunlit(p: Vector3, wide := 0.35) -> float:
	if _sun_at.is_empty():
		_sun_at = {"none": true}
		if ResourceLoader.exists("res://art/light/sun_depth.res"):
			_sun_depth = load("res://art/light/sun_depth.res")
			_sun_at = {"eye": _sun_depth.get_meta("eye"), "right": _sun_depth.get_meta("right"), "up": _sun_depth.get_meta("up"), "along": _sun_depth.get_meta("along"), "size": float(_sun_depth.get_meta("size"))}
	if _sun_depth == null:
		return -1.0
	var v: Vector3 = p - _sun_at.eye
	var n := _sun_depth.get_width()
	var d: float = v.dot(_sun_at.along) - 0.3
	var k := n / float(_sun_at.size)
	var x: float = v.dot(_sun_at.right) * k + n * 0.5
	var y: float = n * 0.5 - v.dot(_sun_at.up) * k
	var lit := 0.0
	var r := wide * k
	for i: Vector2 in NEAR_BY:
		var a := int(x + i.x * r)
		var b := int(y + i.y * r)
		lit += 1.0 if a < 0 or b < 0 or a >= n or b >= n or _sun_depth.get_pixel(a, b).r > d else 0.0
	return lit / NEAR_BY.size()


const NEAR_BY := [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.6, 0.6), Vector2(-0.6, 0.6), Vector2(0.6, -0.6), Vector2(-0.6, -0.6)]


static func sun_dir() -> Vector3:
	return Look.SUN_DIR


func _light() -> void:
	sun = sunlight()
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -Look.SUN_DIR, Vector3.UP)
	var we := WorldEnvironment.new()
	we.name = "Env"
	env = look()
	we.environment = env
	add_child(we)


static func sunlight() -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = Look.SUN_ENERGY
	sun.light_color = Color(Look.SUN_COLOR.x, Look.SUN_COLOR.y, Look.SUN_COLOR.z).linear_to_srgb()
	sun.light_angular_distance = 0.0             # PCSS lets light through under the hall and costs 2.5 ms
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.9
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = sun_blur
	return sun


## Sky, film, bloom and haze.
static func look() -> Environment:
	var env := Environment.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://art/shaders/sky.gdshader")
	sm.set_shader_parameter("pano", load("res://art/sky/sky.res"))
	if ResourceLoader.exists("res://art/sky/strip.res"):
		sm.set_shader_parameter("strip", load("res://art/sky/strip.res"))
		sm.set_shader_parameter("strip_on", true)
		sm.set_shader_parameter("strip_range", Look.STRIP)
	sm.set_shader_parameter("gain", Look.SKY_GAIN)
	sm.set_shader_parameter("tint", Vector3.ONE)                 # Look.SKY_TINT is for the light only
	sm.set_shader_parameter("sun_dir", Look.SUN_DIR)
	sm.set_shader_parameter("sun_col", Look.SUN_COLOR * Look.SUN_ENERGY)
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = Look.EXPOSURE
	env.tonemap_agx_white = Look.WHITE
	env.tonemap_agx_contrast = Look.CONTRAST
	env.ssao_enabled = false                     # the bake has it all; 1.7-2.2 ms for nothing that can be seen
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.4
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = FOG
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color(0.80, 0.74, 0.66)
	env.fog_light_energy = 0.55
	env.fog_sun_scatter = 0.12
	env.adjustment_enabled = true
	env.adjustment_color_correction = grade()
	return env


## The film: a soft S, deep cool shade, warm light. Display-referred, after the tone curve. `cool`, `deep`, `sunny`: how far shade and what the sun lies on go apart.
## What has a colour of its own keeps it: shade is cooled where it is not warm already, light warmed where it is not blue, and the brightest clouds not at all.
static func grade(s_curve := 0.36, sat := 1.18, warm := 1.0, s_low := 0.18, cool := 0.010, deep := 0.03, sunny := 0.026) -> ImageTexture3D:
	var n := 33
	var layers: Array[Image] = []
	for b in n:
		var im := Image.create(n, n, false, Image.FORMAT_RGBF)
		for g in n:
			for r in n:
				var c := Vector3(r, g, b) / float(n - 1)
				var q := c * c * (Vector3(3, 3, 3) - 2.0 * c)
				c = Vector3(lerpf(c.x, q.x, s_low if c.x < 0.5 else s_curve), lerpf(c.y, q.y, s_low if c.y < 0.5 else s_curve), lerpf(c.z, q.z, s_low if c.z < 0.5 else s_curve))
				var l := c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722
				var k := sat - 0.22 * smoothstep(0.55, 1.0, l)
				c = Vector3(l, l, l) + (c - Vector3(l, l, l)) * k
				var sh := pow(1.0 - l, 3.0) * smoothstep(0.0, 0.12, l) * warm
				c += Vector3(-0.006, -0.001, 0.008) * sh
				var hi := smoothstep(0.35, 0.95, l) * warm
				c *= Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.018, 1.0, 0.962), hi)
				l = c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722
				if l < 0.5:
					var m := l + (l * l * (3.0 - 2.0 * l) - l) * deep
					c *= m / maxf(l, 1e-4)
					l = m
				var br := c.z - c.x
				c += Vector3(-1.0, -0.05, 1.0) * cool * pow(1.0 - minf(l, 1.0), 3.0) * smoothstep(0.0, 0.12, l) * smoothstep(0.14, -0.02, -br)
				var lit := smoothstep(0.32, 0.60, l) * (1.0 - 0.75 * smoothstep(0.66, 0.90, l)) * smoothstep(0.10, -0.01, br)
				c *= Vector3.ONE + Vector3(1.0, 0.05, -2.2) * sunny * lit
				im.set_pixel(r, g, Color(clampf(c.x, 0, 1), clampf(c.y, 0, 1), clampf(c.z, 0, 1)))
		layers.append(im)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBF, n, n, n, false, layers)
	return t


## A bit more of it is there, for the bar of the loading screen (a level's goes from a half to nine tenths meanwhile).
func _come_so_far(part: float) -> void:
	progress = maxf(progress, minf(0.45, progress + 0.4 * part))
	var st := get_parent()
	if st.get("progress") != null:
		st.set("progress", minf(0.9, float(st.get("progress")) + 0.4 * part))


func _world() -> void:
	var lm: Texture2DArray = load("res://art/light/lightmap.res").array()
	var mk: Texture2DArray = load("res://art/light/masks.res").array() if ResourceLoader.exists("res://art/light/masks.res") else null
	var w: Resource = load("res://art/world/world.res")
	var top := Node3D.new()
	top.name = "World"
	add_child(top)
	var own := _casters()
	var shaders := {}
	for i in w.meshes.size():
		var am: ArrayMesh = w.meshes[i]
		var fresh := false
		for s in am.get_surface_count():
			var slot := am.surface_get_name(s).get_slice("~", 0)
			if not mats.has(slot):
				var m := Mats.make(slot)
				m.set_shader_parameter("lightmap", lm)
				if mk:
					m.set_shader_parameter("masks", mk)
					m.set_shader_parameter("has_masks", true)
				bind_ambient(m)
				mats[slot] = m
				if m.shader.resource_path.get_file().begins_with("world_"):
					_solid.append(m)
			am.surface_set_material(s, mats[slot])
			fresh = fresh or not shaders.has(mats[slot].shader)
			shaders[mats[slot].shader] = true
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.name = w.names[i]
		if own or w.names[i].begins_with("x_windowpanes") or w.names[i].begins_with("x_skin"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if w.names[i].begins_with("x_skin_ivynear"):
			ranges(mi, 0.0, 30.0)
		elif w.names[i].begins_with("x_skin_ivyfar"):
			ranges(mi, 30.0, 0.0)
			# (its fewer, larger leaves throw the shadows near by)
			var sh := MeshInstance3D.new()
			sh.mesh = am
			sh.name = "Shade of " + String(w.names[i])
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			sh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			ranges(sh, 0.0, 30.0)
			top.add_child(sh)
		for k: String in PIECES:
			if w.names[i].begins_with(k):                             # they fade out where they are a dot or two
				mi.visibility_range_end = PIECES[k]
				mi.visibility_range_end_margin = 6.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				_fades(am, top)
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if w.names[i].begins_with("x_skin_river"):
			mi.layers = 1 << (WATER_LAYER - 1)
		top.add_child(mi)
		mesh_nodes.append(mi)
		_come_so_far(0.6 / w.meshes.size())
		# what is new in this one the graphics card makes in a picture of its own (all of it in one took half a minute, the very first time)
		if fresh and in_pieces:
			await get_tree().process_frame
			if Buses.leaving:
				return


## What fades by distance is drawn half transparent for a few metres, and the engine makes that beforehand only for what is transparent as it is put in: one of every kind is, and is
## never seen (tools/art/shader_cost.py: without it the first that fades waits 0.4 s for its own).
func _fades(am: ArrayMesh, top: Node3D) -> void:
	var fresh := false
	for s in am.get_surface_count():
		var m := am.surface_get_material(s)
		var key := "%s %d" % [m.shader.resource_path if m is ShaderMaterial else str(m), am.surface_get_format(s)]
		fresh = fresh or not _faded.has(key)
		_faded[key] = true
	if fresh:
		var t := MeshInstance3D.new()
		t.name = "Fades"
		t.mesh = am
		t.transparency = 0.5
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		t.visible = false
		top.add_child(t)


var _faded := {}
const PIECES := {"x_dressa_": 30.0, "x_dressb_": 52.0, "x_skin_painta_": 40.0, "x_skin_paintb_": 68.0}             ## so far off small pieces are drawn (tools/art/export.py: PIECES says how small; a distance is that to the middle of their square)


## The place's shadows come from a few plain meshes of only what can cast one (tools/art/casters.py).
func _casters() -> bool:
	if not ResourceLoader.exists("res://art/world/casters.res"):
		return false
	var w: Resource = load("res://art/world/casters.res")
	var top := Node3D.new()
	top.name = "Casters"
	add_child(top)
	var plain := StandardMaterial3D.new()
	for i in w.meshes.size():
		var mi := MeshInstance3D.new()
		mi.mesh = w.meshes[i]
		mi.material_override = plain
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if w.names[i] == "fine":
			mi.visibility_range_end = 42.0
		top.add_child(mi)
	return true


func material(slot: String) -> ShaderMaterial:
	if not mats.has(slot):
		var m := Mats.make(slot)
		bind_ambient(m)
		mats[slot] = m
	return mats[slot]


func _props() -> void:
	if not ResourceLoader.exists("res://art/props/props.res"):
		return
	var w: Resource = load("res://art/props/props.res")
	var by := {}
	for i in w.meshes.size():
		var am: ArrayMesh = w.meshes[i]
		for s in am.get_surface_count():
			am.surface_set_material(s, material(am.surface_get_name(s)))
		by[w.names[i]] = am
	var top := Node3D.new()
	top.name = "Props"
	add_child(top)
	for g in w.get_meta("groups"):
		var xf := _rows(g.xforms)
		for l in g.lods:
			_place(top, by[l[0]], xf, float(l[1]), float(l[2]), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if g.get("shadow", "") != "" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if g.get("shadow", "") != "" and g.shadow != "none":
			_place(top, by[g.shadow], xf, 0.0, float(g.get("shadow_end", 0.0)), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		# far off a card that faces the sun throws it
		if g.has("cards"):
			for c: Array in g.cards.by:
				_place(top, by[c[0]], _rows(c[1]), float(g.cards.begin), 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


static func _rows(a: Array) -> Array[Transform3D]:
	var xf: Array[Transform3D] = []
	for x in a:
		xf.append(Transform3D(Basis(Vector3(x[0], x[3], x[6]), Vector3(x[1], x[4], x[7]), Vector3(x[2], x[5], x[8])), Vector3(x[9], x[10], x[11])))
	return xf


func _fx() -> void:
	fx = Fx.new()
	bind_ambient(fx.mat)
	bind_ambient(fx.wmat)
	bind_ambient(fx.gmat)
	mats["grit"] = fx.gmat
	mats["dust"] = fx.mat
	mats["splash"] = fx.wmat
	fx.water = mats.get("water")
	add_child(fx)


func _pigeons() -> void:
	var p := Pigeons.new()
	p.art = self
	bind_ambient(p.mat)
	mats["pigeon"] = p.mat
	_put(p)


func _trolley() -> void:
	var k := Trolley.new()
	bind_ambient(k.mat)
	k.mat.set_shader_parameter("grunge", Mats.tex("grunge"))
	mats["trolley"] = k.mat
	_put(k)


var people: Node3D


func _people() -> void:
	people = People.new()
	people.art = self
	for m: ShaderMaterial in people.mats:
		bind_ambient(m)
	_put(people)


var rectifier: Node3D


func _rectifier() -> void:
	rectifier = Rectifier.new()
	for m: ShaderMaterial in rectifier.mats:
		bind_ambient(m)
	rectifier.mats[0].set_shader_parameter("grunge", Mats.tex("grunge"))
	_put(rectifier)


var ahead: Node3D                      ## lamps that go on ahead of him in the dark place before the rectifier


func _ahead() -> void:
	ahead = LampsAhead.new()
	_put(ahead)


func _shafts() -> void:
	var i := 0
	while ResourceLoader.exists("res://art/light/shaft_%d.res" % i):
		var tx: Texture2D = load("res://art/light/shaft_%d.res" % i)
		var m: Dictionary = tx.get_meta("info")
		var mat := ShaderMaterial.new()
		mat.shader = load("res://art/shaders/shaft.gdshader")
		var v := func(a): return Vector3(a[0], a[1], a[2])
		mat.set_shader_parameter("sunmap", tx)
		mat.set_shader_parameter("grunge", Mats.tex("grunge"))
		mat.set_shader_parameter("su", v.call(m.u))
		mat.set_shader_parameter("sv", v.call(m.v))
		mat.set_shader_parameter("sd", v.call(m.d))
		mat.set_shader_parameter("so", Vector4(m.a0, m.b0, m.t0, m.t1))
		mat.set_shader_parameter("ssize", Vector2(float(m.w) * float(m.texel), float(m.h) * float(m.texel)))
		mat.set_shader_parameter("lo", v.call(m.lo))
		mat.set_shader_parameter("hi", v.call(m.hi))
		mat.set_shader_parameter("sun_col", Look.SUN_COLOR * Look.SUN_ENERGY)
		mats["shaft_%d" % i] = mat
		var box := BoxMesh.new()
		box.size = v.call(m.hi) - v.call(m.lo)
		box.material = mat
		var mi := MeshInstance3D.new()
		mi.name = "Shaft %s" % m.name
		mi.mesh = box
		mi.position = (v.call(m.hi) + v.call(m.lo)) * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_put(mi)
		var dust := ShaderMaterial.new()
		dust.shader = load("res://art/shaders/motes.gdshader")
		for k in ["sunmap", "su", "sv", "sd", "so", "ssize", "lo", "hi", "sun_col"]:
			dust.set_shader_parameter(k, mat.get_shader_parameter(k))
		mats["motes_%d" % i] = dust
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + i
		var qm := QuadMesh.new()
		_swarm("Motes %s" % m.name, qm, dust, 420, rng)
		i += 1


static func leaf_mesh(across: int, along: int, size := 1.0) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for j in along + 1:
		for i in across + 1:
			var x := float(i) / across - 0.5
			var z := float(j) / along - 0.5
			v.append(Vector3(x, 0.36 * x * x + 0.22 * z * z * (0.5 + z) + 0.10 * absf(x) * 0.5, z) * size)
			n.append(Vector3(-0.72 * x, 1.0, -0.44 * z).normalized())
			uv.append(Vector2(x + 0.5, z + 0.5))
	for j in along:
		for i in across:
			var a := j * (across + 1) + i
			ix.append_array([a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func every_other(b: PackedFloat32Array, row: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in range(0, b.size(), row * 2):
		out.append_array(b.slice(i, i + row))
	return out


func _leaves() -> void:
	if not ResourceLoader.exists("res://art/props/leaves.res"):
		return
	var r: Resource = load("res://art/props/leaves.res")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/leaf_ground.gdshader")
	mat.set_shader_parameter("tex", Mats.tex("leaf_atlas"))
	mats["leaf_ground"] = mat
	# near by they are bent, then flat, and from afar half as many are half as large again
	var lods := [[leaf_mesh(2, 3), 0.0, 7.0, false], [leaf_mesh(2, 1), 7.0, 14.0, false], [leaf_mesh(1, 1), 14.0, 30.0, false], [leaf_mesh(1, 1, 1.4), 30.0, 70.0, true]]
	var top := Node3D.new()
	top.name = "Leaves"
	add_child(top)
	for i in r.buffers.size():
		for l in lods:
			l[0].surface_set_material(0, mat)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = l[0]
			var rows: PackedFloat32Array = every_other(r.buffers[i], 16) if l[3] else r.buffers[i]
			mm.instance_count = rows.size() / 16
			mm.buffer = rows
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.position = r.centers[i]
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_begin = l[1]
			n.visibility_range_end = l[2]
			top.add_child(n)


## Leaves on the wind round the camera, and a flock a long way up.
func _air() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	if ResourceLoader.exists("res://art/light/height.res"):
		var ht: Texture2D = load("res://art/light/height.res")
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/leaf_wind.gdshader")
		m.set_shader_parameter("tex", Mats.tex("leaf_atlas"))
		m.set_shader_parameter("height", ht)
		m.set_shader_parameter("hbox", ht.get_meta("box"))
		bind_ambient(m)
		mats["leaf_wind"] = m
		_swarm("Wind leaves", leaf_mesh(2, 1), m, 320, rng)
	var b := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0.30), Vector3(0, 0, -0.38), Vector3(0.45, 0, 0.06), Vector3(1.0, 0, -0.16), Vector3(0.45, 0, -0.17), Vector3(-0.45, 0, 0.06), Vector3(-1.0, 0, -0.16), Vector3(-0.45, 0, -0.17), Vector3(0.10, 0, -0.55), Vector3(-0.10, 0, -0.55), Vector3(0.07, 0, 0.12), Vector3(-0.07, 0, 0.12), Vector3(0.07, 0, -0.18), Vector3(-0.07, 0, -0.18)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(range(14).map(func(_i): return Vector3.UP))
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([10, 2, 4, 10, 4, 12, 2, 3, 4, 11, 7, 5, 11, 13, 7, 5, 7, 6, 0, 10, 12, 0, 12, 13, 0, 13, 11, 12, 1, 13, 1, 8, 9])
	b.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://art/shaders/birds.gdshader")
	mats["birds"] = bm
	_swarm("Birds", b, bm, 17, rng)
	# gulls over the falls behind the gates
	var gm := ShaderMaterial.new()
	gm.shader = bm.shader
	gm.set_shader_parameter("centre", Vector3(103.0, 34.0, -80.0))
	gm.set_shader_parameter("radius", Vector2(24.0, 17.0))
	gm.set_shader_parameter("height", 16.0)
	gm.set_shader_parameter("size", 0.60)
	gm.set_shader_parameter("speed", 0.16)
	gm.set_shader_parameter("col", Vector3(0.62, 0.62, 0.60))
	mats["gulls"] = gm
	_swarm("Gulls", b.duplicate(), gm, 13, rng)


func _swarm(nm: String, mesh: Mesh, m: Material, n: int, rng: RandomNumberGenerator) -> void:
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.name = nm
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 300, 800))
	_put(node)


## Into the place, or aside for later.
func _put(n: Node3D) -> void:
	if _aside:
		late.append(n)
	else:
		add_child(n)


const WATER_LAYER := 12
const FOG := 0.0011


## The river mirrors its banks. (Rooms mirror themselves in the shaders: a probe for the hall cost 1.3 ms.)
func _reflect() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	for w in meta.get("water", []):
		if typeof(w) == TYPE_DICTIONARY and w.has("min") and w.has("max"):
			_pools.append([float(w.level), Rect2(w.min[0], w.min[1], w.max[0] - w.min[0], w.max[1] - w.min[1])])
			var lo := Vector3(w.min[0] - 90.0, w.level - 12.0, w.min[1] - 6.0)
			var hi := Vector3(w.max[0] + 90.0, w.level + 55.0, w.max[1] + 26.0)
			var p := _probe("River", lo, hi, w.level + 2.5, false)
			p.reflection_mask = 1 << (WATER_LAYER - 1)
			p.max_distance = 420.0


func _probe(nm: String, lo: Vector3, hi: Vector3, eye: float, inside: bool) -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.name = nm.validate_node_name()
	p.size = hi - lo + Vector3.ONE * 0.3
	p.position = (lo + hi) * 0.5
	p.origin_offset = Vector3(0.0, eye - p.position.y, 0.0)
	p.box_projection = true
	p.interior = inside
	p.enable_shadows = true
	p.max_distance = 140.0
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	p.reflection_mask = 1
	p.cull_mask = 0xFFFFF & ~(1 << (WATER_LAYER - 1))
	add_child(p)
	return p


## Trees as cards: woods and far banks, and the stand-ins for wood trees beyond their models' range.
func _far() -> void:
	if not ResourceLoader.exists("res://art/props/far.res"):
		return
	var r: Resource = load("res://art/props/far.res")
	var begin: PackedFloat32Array = r.get_meta("begin")
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0.0, 0.5, 0.0)
	q.material = material("treecard")
	var top := Node3D.new()
	top.name = "Far"
	add_child(top)
	for i in r.buffers.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = r.buffers[i].size() / 16
		mm.buffer = r.buffers[i]
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.position = r.centers[i]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.extra_cull_margin = 12.0
		ranges(n, begin[i], 0.0)
		top.add_child(n)


func _place(top: Node3D, mesh: Mesh, xf: Array[Transform3D], from: float, to: float, shadow: int) -> void:
	var n: GeometryInstance3D
	if xf.size() == 1:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.transform = xf[0]
		n = mi
	else:
		var c := Vector3.ZERO
		for x in xf:
			c += x.origin
		c /= xf.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, Transform3D(xf[i].basis, xf[i].origin - c))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = c
		n = mmi
	n.cast_shadow = shadow
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ranges(n, from, to)
	top.add_child(n)


## From where to where a thing is drawn (to 0: however far). What comes on comes on exactly at the change and goes off a little behind it, so that nothing flutters when the lens
## sways there, and so that of two levels of detail one is always on: with room between them both stayed off after a cut that brought the lens straight into it.
static func ranges(n: GeometryInstance3D, from: float, to: float) -> void:
	if from > 0.0:
		n.visibility_range_begin = from - SWAP
		n.visibility_range_begin_margin = SWAP
	if to > 0.0:
		n.visibility_range_end = to + SWAP
		n.visibility_range_end_margin = SWAP


static var _vol: Array = []
static var _grids: Array = []
static var _vmin: Array[Vector4] = []
static var _vsize: Array[Vector4] = []
static var _vuv0: Array[Vector4] = []
static var _vuv1: Array[Vector4] = []
static var _cpu: Array = []
static var _room_lo := PackedVector3Array()
static var _room_hi := PackedVector3Array()
static var _rooms := 0


static func _volume() -> void:
	if not _vol.is_empty() or not ResourceLoader.exists("res://art/light/vol_l.res"):
		return
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	for v in meta.get("volumes", []):
		if _rooms < 8:
			_room_lo.append(Vector3(v.box[0][0], v.box[0][1], v.box[0][2]))
			_room_hi.append(Vector3(v.box[1][0], v.box[1][1], v.box[1][2]))
			_rooms += 1
	for k in range(_rooms, 8):
		_room_lo.append(Vector3.ZERO)
		_room_hi.append(Vector3.ZERO)
	for c in 4:
		var v: Resource = load("res://art/light/vol_%s.res" % "rgbl"[c])
		_vol.append(v.volume(Image.FORMAT_RGBAH))
		if c < 3:
			_cpu.append(v.layers)
		if c == 0:
			_grids = v.get_meta("grids")
	sunlit(Vector3.ZERO)                                 # (its map is read here, not in the first picture that asks)
	for i in 6:
		if i < _grids.size():
			var g: Dictionary = _grids[i]
			_vmin.append(Vector4(g.lo[0], g.lo[1], g.lo[2], 1.0))
			_vsize.append(Vector4(g.hi[0] - g.lo[0], g.hi[1] - g.lo[1], g.hi[2] - g.lo[2], 0.0))
			# texture axes: x = x, y = plan z, slices = height
			_vuv0.append(Vector4(g.uv0[0], g.uv0[1], g.uv0[2], 0.0))
			_vuv1.append(Vector4(g.uv1[0], g.uv1[1], g.uv1[2], 0.0))
		else:
			_vmin.append(Vector4.ZERO)
			_vsize.append(Vector4.ONE)
			_vuv0.append(Vector4.ZERO)
			_vuv1.append(Vector4.ZERO)


static var mip := 0.0
static var _bound := {}


## How much finer textures are read than a pixel of one frame asks for, in levels (below 0: finer). setup_viewport() sets it.
static func set_mip(b: float) -> void:
	mip = b
	for k in _bound.keys():
		var m: ShaderMaterial = (_bound[k] as WeakRef).get_ref()
		if m == null:
			_bound.erase(k)
		else:
			m.set_shader_parameter("art_mip", b)


## Give a material that includes ambient.gdshaderinc the baked light.
static func bind_ambient(m: ShaderMaterial) -> void:
	_volume()
	_bound[m.get_instance_id()] = weakref(m)
	m.set_shader_parameter("art_mip", mip)
	m.set_shader_parameter("sun_dir", Look.SUN_DIR)
	m.set_shader_parameter("art_cube", PackedVector3Array(Look.CUBE))
	if _vol.is_empty():
		m.set_shader_parameter("art_vol_on", false)
		return
	m.set_shader_parameter("art_vol_on", true)
	m.set_shader_parameter("art_vol_r", _vol[0])
	m.set_shader_parameter("art_vol_g", _vol[1])
	m.set_shader_parameter("art_vol_b", _vol[2])
	m.set_shader_parameter("art_vol_l", _vol[3])
	m.set_shader_parameter("art_vol_min", _vmin)
	m.set_shader_parameter("art_vol_size", _vsize)
	m.set_shader_parameter("art_vol_uv0", _vuv0)
	m.set_shader_parameter("art_vol_uv1", _vuv1)
	m.set_shader_parameter("art_vols", mini(_grids.size(), 6))
	m.set_shader_parameter("art_room_lo", _room_lo)
	m.set_shader_parameter("art_room_hi", _room_hi)
	m.set_shader_parameter("art_rooms", _rooms)


## Mean irradiance / pi at a point, for exposure and for tests.
static func ambient_at(p: Vector3) -> Color:
	_volume()
	if _grids.is_empty():
		return Color(0.2, 0.22, 0.25)
	var k := 0
	for i in range(_grids.size() - 1, 0, -1):
		var g: Dictionary = _grids[i]
		if p.x > g.lo[0] and p.x < g.hi[0] and p.y > g.lo[1] and p.y < g.hi[1] and p.z > g.lo[2] and p.z < g.hi[2]:
			k = i
			break
	var q: Dictionary = _grids[k]
	var t := Vector3(clampf((p.x - q.lo[0]) / (q.hi[0] - q.lo[0]), 0, 1), clampf((p.y - q.lo[1]) / (q.hi[1] - q.lo[1]), 0, 1), clampf((p.z - q.lo[2]) / (q.hi[2] - q.lo[2]), 0, 1))
	var layers: Array = _cpu[0]
	var w: int = layers[0].get_width()
	var h: int = layers[0].get_height()
	var x := clampi(int(lerpf(q.uv0[0], q.uv1[0], t.x) * w), 0, w - 1)
	var y := clampi(int(lerpf(q.uv0[1], q.uv1[1], t.z) * h), 0, h - 1)
	var z := clampi(int(lerpf(q.uv0[2], q.uv1[2], t.y) * layers.size()), 0, layers.size() - 1)
	return Color(_cpu[0][z].get_pixel(x, y).r, _cpu[1][z].get_pixel(x, y).r, _cpu[2][z].get_pixel(x, y).r)
