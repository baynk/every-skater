"""Blender (5.3) script: grey / white / chrome balls and a brick floor + wall corner under each HDRI.

run: blender -b --factory-startup -noaudio --python tools/assets/bl_hdri.py -- MEAS.json HDRIDIR BRICKDIR WALLDIR OUTDIR [w h samples] [ids...]
The sky is turned so its sun comes from the camera's left, slightly behind; exposure is set so a white diffuse
horizontal card would sit at 0.8 before the view transform (from the measured sun and sky irradiance), AgX.
"""
import bpy, json, math, os, sys
a = sys.argv[sys.argv.index("--") + 1:]
meas, hdir, brick, wall, outd = a[:5]
W, H, SPP = (int(x) for x in a[5:8]) if len(a) >= 8 else (800, 450, 24)
ids = a[8:]
M = {r["file"].rsplit("_", 1)[0]: r for r in json.load(open(meas))}
os.makedirs(outd, exist_ok=True)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = SPP; sc.cycles.use_denoising = True
sc.cycles.max_bounces = 4; sc.cycles.sample_clamp_indirect = 8
sc.render.resolution_x, sc.render.resolution_y = W, H
sc.view_settings.view_transform = "AgX"
try: sc.view_settings.look = "AgX - Medium High Contrast"
except Exception: pass
sc.render.image_settings.file_format = "JPEG"; sc.render.image_settings.quality = 90


def pbr(name, d, scale):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; n = nt.nodes; b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord"); mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (scale, scale, scale)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    def img(kind, col):
        f = [x for x in os.listdir(d) if f"_{kind}_" in x and not x.endswith(".part")]
        if not f: return None
        t = n.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(d, f[0]))
        if not col: t.image.colorspace_settings.name = "Non-Color"
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"]); return t
    t = img("albedo", True)
    if t: nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    t = img("roughness", False)
    if t: nt.links.new(t.outputs["Color"], b.inputs["Roughness"])
    t = img("normal", False)
    if t:
        nm = n.new("ShaderNodeNormalMap"); nt.links.new(t.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m


def flat(name, col, rough=0.9, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    return m


def plane(size, loc, rot, mat):
    bpy.ops.mesh.primitive_plane_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object; o.scale = (size[0], size[1], 1)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    uv = o.data.uv_layers[0].data
    for i, l in enumerate(o.data.loops):
        v = o.data.vertices[l.vertex_index].co
        uv[i].uv = (v.x, v.y)
    o.data.materials.append(mat); return o


def sizeof(d):
    try: return json.load(open(d + "/manifest.json"))["size_m"][0]
    except Exception: return 2.0


plane((14, 14), (0, 0, 0), (0, 0, 0), pbr("brick", brick, 1 / sizeof(brick)))
plane((6, 2.6), (1.6, 2.6, 1.3), (math.pi / 2, 0, 0), pbr("wall", wall, 1 / sizeof(wall)))
for x, mat in ((-1.5, flat("grey18", (.18, .18, .18))), (-0.5, flat("white", (.8, .8, .8))), (0.5, flat("chrome", (.9, .9, .9), 0.03, 1)), (1.5, flat("bluepaint", (.02, .06, .16), .25))):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.42, segments=64, ring_count=32, location=(x, 0, .42))
    o = bpy.context.object; bpy.ops.object.shade_smooth(); o.data.materials.append(mat)
bpy.ops.mesh.primitive_cylinder_add(radius=.03, depth=3.0, location=(2.6, 1.0, .75), rotation=(0, math.pi / 2, 0)); bpy.context.object.data.materials.append(flat("rail", (.4, .4, .42), .3, 1))
for px in (1.4, 3.8):
    bpy.ops.mesh.primitive_cylinder_add(radius=.03, depth=.75, location=(px, 1.0, .375)); bpy.context.object.data.materials.append(flat("post", (.4, .4, .42), .3, 1))
cam = bpy.data.cameras.new("c"); cam.lens = 30; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co)
co.location = (-0.2, -4.6, 1.25); co.rotation_euler = (math.radians(86), 0, 0); sc.camera = co
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
nt = w.node_tree; bg = nt.nodes["Background"]
env = nt.nodes.new("ShaderNodeTexEnvironment"); mp = nt.nodes.new("ShaderNodeMapping"); tc = nt.nodes.new("ShaderNodeTexCoord")
nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"]); nt.links.new(mp.outputs["Vector"], env.inputs["Vector"]); nt.links.new(env.outputs["Color"], bg.inputs["Color"])
for i in ids or sorted(os.listdir(hdir)):
    if i not in M: continue
    f = [x for x in os.listdir(f"{hdir}/{i}") if x.endswith(".hdr")][0]
    env.image = bpy.data.images.load(os.path.abspath(f"{hdir}/{i}/{f}"))
    r = M[i]
    ts = (0.5 - r["sun_az"] / 360) * 2 * math.pi
    td = math.radians(180 + 28)          # sun from camera-left, a little behind the camera (camera looks +Y)
    mp.inputs["Rotation"].default_value = (0, 0, ts - td)
    Etot = r["E_sun_normal"] * math.sin(math.radians(max(r["sun_elev"], 1))) + r["E_sky_horizontal"]
    bg.inputs["Strength"].default_value = 0.8 * math.pi / Etot * 0.75
    sc.render.filepath = os.path.abspath(f"{outd}/{i}.jpg")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", i, flush=True)
