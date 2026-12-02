extends RefCounted
## One way of smoothing edges, put on a viewport (for motion.gd and gputime.gd). q: {"aa": "taa"|"mfxt"|"mfxs"|"fsr2"|"none" (several with +: msaa2, msaa4, msaa8, smaa, fxaa), "lines" (0: as many as the window's) or "scale", "mip", "shadow": 0..5, "sharp" (FSR2's), "cas": 0..1 (our own sharpener)};
## without "aa": what the game itself does in a window of that size.


static func put(vp: Window, q: Dictionary) -> void:
	var A: GDScript = load("res://src/art/art_director.gd")
	A.setup_viewport(vp)
	if q.has("shadow"):
		RenderingServer.directional_soft_shadow_filter_set_quality(int(q.shadow))
	if q.has("mip"):
		A.set_mip(float(q.mip))
	if q.has("aa"):
		var aa: PackedStringArray = String(q.aa).split("+")
		vp.msaa_3d = Viewport.MSAA_4X if aa.has("msaa4") else Viewport.MSAA_2X if aa.has("msaa2") else Viewport.MSAA_8X if aa.has("msaa8") else Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if aa.has("smaa") else Viewport.SCREEN_SPACE_AA_FXAA if aa.has("fxaa") else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = aa.has("taa")
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if aa.has("mfxt") else Viewport.SCALING_3D_MODE_METALFX_SPATIAL if aa.has("mfxs") else Viewport.SCALING_3D_MODE_FSR2 if aa.has("fsr2") else Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = float(q.scale) if q.has("scale") else 1.0 if float(q.get("lines", 0)) <= 0.0 else clampf(float(q.lines) / vp.size.y, 0.3, 2.0)
		if q.has("sharp"):
			vp.fsr_sharpness = float(q.sharp)
	if q.has("aa") or q.has("cas"):
		A.sharpen(vp, float(q.get("cas", 0.0)))
	print("mode ", q.get("name", "?"), " window ", vp.size, " scale ", snappedf(vp.scaling_3d_scale, 0.001), " mode ", vp.scaling_3d_mode, " taa ", vp.use_taa, " msaa ", vp.msaa_3d, " ssaa ", vp.screen_space_aa, " mip ", A.mip)
