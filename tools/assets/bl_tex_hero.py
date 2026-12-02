"""Blender: each texture set on a 6 x 6 m ground plane, eye height, low sun from the left (real HDRI).
run: blender -b --factory-startup -noaudio --python tools/assets/bl_tex_hero.py -- TEXDIR HDR OUTDIR set ..."""
import bpy, json, math, os, sys
a = sys.argv[sys.argv.index("--") + 1:]
tdir, hdr, outd, sets = a[0], a[1], a[2], a[3:]
os.makedirs(outd, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 20; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3
sc.render.resolution_x, sc.render.resolution_y = 440, 300
sc.view_settings.view_transform = "AgX"
try: sc.view_settings.look = "AgX - Medium High Contrast"
except Exception: pass
sc.render.image_settings.file_format = "JPEG"; sc.render.image_settings.quality = 92
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
nt = w.node_tree; bg = nt.nodes.get("Background") or nt.nodes.new("ShaderNodeBackground"); out = nt.nodes.get("World Output") or nt.nodes.new("ShaderNodeOutputWorld")
env = nt.nodes.new("ShaderNodeTexEnvironment"); mp = nt.nodes.new("ShaderNodeMapping"); tc = nt.nodes.new("ShaderNodeTexCoord")
for x, y in ((tc.outputs["Generated"], mp.inputs["Vector"]), (mp.outputs["Vector"], env.inputs["Vector"]), (env.outputs["Color"], bg.inputs["Color"]), (bg.outputs["Background"], out.inputs["Surface"])): nt.links.new(x, y)
env.image = bpy.data.images.load(os.path.abspath(hdr)); bg.inputs["Strength"].default_value = 1.4
mp.inputs["Rotation"].default_value = (0, 0, math.radians(-49.5 - 205))
bpy.ops.mesh.primitive_plane_add(size=1); pl = bpy.context.object; pl.scale = (8, 8, 1); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
for i, l in enumerate(pl.data.loops):
    v = pl.data.vertices[l.vertex_index].co; pl.data.uv_layers[0].data[i].uv = (v.x, v.y)
# a 0.11 m tall grey kerb block and a ball for scale
def flat(n, c, r):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; return m
bpy.ops.mesh.primitive_uv_sphere_add(radius=.11, segments=48, ring_count=24, location=(.75, .2, .11)); bpy.ops.object.shade_smooth(); bpy.context.object.data.materials.append(flat("g", (.18, .18, .18), .9))
cam = bpy.data.cameras.new("c"); cam.lens = 32; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
co.location = (0, -2.3, 1.45); co.rotation_euler = (math.radians(60), 0, 0)
for s in sets:
    d = f"{tdir}/{s}"
    if not os.path.exists(d + "/manifest.json"): print("MISSING", s); continue
    man = json.load(open(d + "/manifest.json")); sz = (man.get("size_m") or [2.0])[0] or 2.0
    m = bpy.data.materials.new(s); m.use_nodes = True; n = m.node_tree.nodes; L = m.node_tree.links.new; b = n["Principled BSDF"]
    t0 = n.new("ShaderNodeTexCoord"); mm = n.new("ShaderNodeMapping"); mm.inputs["Scale"].default_value = (1 / sz,) * 3; L(t0.outputs["UV"], mm.inputs["Vector"])
    def img(k, col):
        f = man["maps"].get(k)
        if not f: return None
        t = n.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.abspath(f"{d}/{f}"))
        if not col: t.image.colorspace_settings.name = "Non-Color"
        L(mm.outputs["Vector"], t.inputs["Vector"]); return t
    t = img("albedo", True); L(t.outputs["Color"], b.inputs["Base Color"])
    t = img("roughness", False)
    if t: L(t.outputs["Color"], b.inputs["Roughness"])
    t = img("metalness", False)
    if t: L(t.outputs["Color"], b.inputs["Metallic"])
    t = img("normal", False)
    if t: k = n.new("ShaderNodeNormalMap"); L(t.outputs["Color"], k.inputs["Color"]); L(k.outputs["Normal"], b.inputs["Normal"])
    pl.data.materials.clear(); pl.data.materials.append(m)
    sc.render.filepath = os.path.abspath(f"{outd}/{s}.jpg"); bpy.ops.render.render(write_still=True); print("HERO", s, flush=True)
    for im in list(bpy.data.images):
        if im.users == 0 or (im.filepath and s in im.filepath): 
            try: bpy.data.images.remove(im)
            except Exception: pass
