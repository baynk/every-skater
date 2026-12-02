"""Blender: render one thumbnail per downloaded model under a low-sun HDRI (Cycles CPU, few samples, denoised).
run: blender -b --factory-startup -noaudio --python tools/assets/bl_model_sheet.py -- MODELSDIR HDR OUTDIR [--force] [name ...]"""
import bpy, json, math, mathutils, os, sys, time
a = sys.argv[sys.argv.index("--") + 1:]
force = "--force" in a; a = [x for x in a if x != "--force"]
mdir, hdr, outd, only = a[0], a[1], a[2], a[3:]
os.makedirs(outd, exist_ok=True)
names = [n for n in sorted(os.listdir(mdir)) if os.path.exists(f"{mdir}/{n}/manifest.json") and (not only or n in only)]
PX = 320


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 14; sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4; sc.cycles.transparent_max_bounces = 24; sc.cycles.sample_clamp_indirect = 6
    sc.render.resolution_x = sc.render.resolution_y = PX
    sc.view_settings.view_transform = "AgX"
    try: sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception: pass
    sc.render.image_settings.file_format = "JPEG"; sc.render.image_settings.quality = 92
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    nt = w.node_tree; bg = nt.nodes.get("Background") or nt.nodes.new("ShaderNodeBackground")
    env = nt.nodes.new("ShaderNodeTexEnvironment"); mp = nt.nodes.new("ShaderNodeMapping"); tc = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"]); nt.links.new(mp.outputs["Vector"], env.inputs["Vector"]); nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    out = nt.nodes.get("World Output") or nt.nodes.new("ShaderNodeOutputWorld"); nt.links.new(bg.outputs["Background"], out.inputs["Surface"])
    env.image = bpy.data.images.load(os.path.abspath(hdr))
    mp.name = "SUNMAP"
    bg.inputs["Strength"].default_value = float(os.environ.get("SKY_STR", "1.4"))
    m = bpy.data.materials.new("ground"); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.22, .215, .205, 1); b.inputs["Roughness"].default_value = .9
    bpy.ops.mesh.primitive_plane_add(size=400); bpy.context.object.data.materials.append(m); bpy.context.object.name = "GROUND"
    cam = bpy.data.cameras.new("c"); cam.lens = 50; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
    return co


for n in names:
    out = os.path.abspath(f"{outd}/{n}.jpg")
    if os.path.exists(out) and not force: continue
    g = [f for f in os.listdir(f"{mdir}/{n}") if f.endswith(".glb")]
    if not g: print("NOGLB", n, flush=True); continue
    t0 = time.time()
    try:
        co = setup()
        bpy.ops.import_scene.gltf(filepath=os.path.abspath(f"{mdir}/{n}/{g[0]}"))
        ms = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "GROUND"]
        bpy.context.view_layer.update()
        lo = mathutils.Vector((1e9,) * 3); hi = -lo
        for o in ms:
            for c in o.bound_box:
                p = o.matrix_world @ mathutils.Vector(c)
                for k in range(3): lo[k] = min(lo[k], p[k]); hi[k] = max(hi[k], p[k])
        size = hi - lo; ctr = (lo + hi) / 2
        bpy.data.objects["GROUND"].location.z = lo.z - 0.001 * size.length
        rad = size.length / 2 * (1.08 if size.z > 1.8 * max(size.x, size.y) else 0.92)
        dist = rad / math.sin(math.atan(18 / 50)) * 1.02
        azd, el = -118, math.radians(16)
        if size.z < 0.25 * max(size.x, size.y): el = math.radians(38)
        if size.y > 1.5 * size.x: azd = -28   # look at the long side
        az = math.radians(azd)
        dirv = mathutils.Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el)))
        # sun from the camera's left, a little behind it (SUN_TS = 180 - sun azimuth measured from the panorama's left edge)
        bpy.context.scene.world.node_tree.nodes["SUNMAP"].inputs["Rotation"].default_value = (0, 0, math.radians(float(os.environ.get("SUN_TS", "-49.5")) - (azd - 50)))
        co.location = ctr + dirv * dist
        co.rotation_euler = (ctr - co.location).to_track_quat("-Z", "Y").to_euler()
        co.data.clip_start = dist * .01; co.data.clip_end = dist * 50 + 500
        bpy.context.scene.render.filepath = out
        bpy.ops.render.render(write_still=True)
        tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in ms)
        ims = [im for im in bpy.data.images if im.size[0] > 0 and im.filepath != os.path.abspath(hdr) and not im.name.endswith((".hdr", ".exr"))]
        json.dump(dict(dims=[round(x, 3) for x in size], lo=[round(x, 3) for x in lo], tris=tris, objs=len(ms), mats=len(set(m.name for o in ms for m in o.data.materials if m)), tex_max=max([max(i.size) for i in ims] or [0]), n_tex=len(ims)), open(out[:-4] + ".json", "w"))
        print("THUMB", n, tris, [round(x, 2) for x in size], round(time.time() - t0, 1), "s", flush=True)
    except Exception as e:
        print("FAIL", n, repr(e)[:200], flush=True)
